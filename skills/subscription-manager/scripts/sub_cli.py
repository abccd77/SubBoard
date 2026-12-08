#!/usr/bin/env python3
"""
跨平台个人订阅会员管理 CLI (Win / Mac 通用，零第三方依赖)
兼容 SubBoard macOS 原生 WidgetKit App (v2 SubscriptionLedger Schema)
默认数据文件: ~/.subscriptions/subscriptions.json
配置文件: ~/.subscriptions/config.json
"""

import argparse
import calendar
import datetime as dt
import json
import os
import platform
import shutil
import subprocess
import sys
import uuid
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

DEFAULT_DIR = Path.home() / ".subscriptions"
CONFIG_FILE = DEFAULT_DIR / "config.json"
DEFAULT_DATA_FILE = DEFAULT_DIR / "subscriptions.json"

DEFAULT_RATES: Dict[str, float] = {
    "CNY": 1.0,
    "USD": 6.68,
    "HKD": 0.853,
    "EUR": 7.25,
    "GBP": 8.67,
    "JPY": 0.0416,
    "TWD": 0.202,
    "SGD": 5.17,
    "KRW": 0.0051,
    "TRY": 0.16,
    "NGN": 0.0042,
}

CURRENCY_SYMBOLS: Dict[str, str] = {
    "CNY": "¥",
    "USD": "$",
    "HKD": "HK$",
    "EUR": "€",
    "GBP": "£",
    "JPY": "¥",
    "TWD": "NT$",
    "SGD": "S$",
    "KRW": "₩",
}

DEFAULT_SETTINGS: Dict[str, Any] = {
    "language": "zh",
    "base_currency": "CNY",
    "widget_theme": "stack",
    "default_front_mode": "total",
    "auto_reset_seconds": 20,
}

CYCLE_LABELS = {
    "monthly": "月付",
    "quarterly": "季付",
    "yearly": "年付",
    "weekly": "周付",
    "lifetime": "买断",
}

VALID_THEMES = ("stack", "dotmatrix", "boardingpass")
LEGACY_THEME_MAP = {
    "aurora": "stack",
    "swiss": "stack",
    "screentime": "stack",
    "reminders": "stack",
    "calendar": "stack",
    "receipt": "boardingpass",
    "hardware": "dotmatrix",
    "stocks": "dotmatrix",
    "weather": "dotmatrix",
}
VALID_FRONT_MODES = ("total", "nextDue")
VALID_LANGUAGES = ("zh", "en")


def parse_bool(value: str) -> bool:
    v = value.strip().lower()
    if v in ("true", "1", "yes", "y", "on"):
        return True
    if v in ("false", "0", "no", "n", "off"):
        return False
    raise argparse.ArgumentTypeError(f"无效的布尔值: {value}（请使用 true 或 false）")


def currency_symbol(code: str) -> str:
    c = code.upper()
    return CURRENCY_SYMBOLS.get(c, f"{c} ")


def load_config() -> Dict[str, Any]:
    if CONFIG_FILE.exists():
        try:
            return json.loads(CONFIG_FILE.read_text(encoding="utf-8"))
        except Exception:
            pass
    return {
        "data_path": str(DEFAULT_DATA_FILE),
        "base_currency": "CNY",
        "exchange_rates": DEFAULT_RATES.copy(),
    }


def save_config(cfg: Dict[str, Any]) -> None:
    DEFAULT_DIR.mkdir(parents=True, exist_ok=True)
    CONFIG_FILE.write_text(json.dumps(cfg, ensure_ascii=False, indent=2), encoding="utf-8")


def get_data_path(cfg: Dict[str, Any]) -> Path:
    env_path = os.environ.get("SUBSCRIPTIONS_DATA_FILE")
    if env_path:
        return Path(env_path).expanduser()
    return Path(cfg.get("data_path", str(DEFAULT_DATA_FILE))).expanduser()


def normalize_settings(raw_settings: Optional[Dict[str, Any]], fallback_base_currency: str = "CNY") -> Dict[str, Any]:
    src = raw_settings if isinstance(raw_settings, dict) else {}
    lang = src.get("language", DEFAULT_SETTINGS["language"])
    if lang not in VALID_LANGUAGES:
        lang = "zh"
    base_currency = str(
        src.get("base_currency") or src.get("baseCurrency") or fallback_base_currency or "CNY"
    ).upper()
    theme = src.get("widget_theme") or src.get("widgetTheme") or DEFAULT_SETTINGS["widget_theme"]
    theme = LEGACY_THEME_MAP.get(theme, theme)
    if theme not in VALID_THEMES:
        theme = "stack"
    front = src.get("default_front_mode") or src.get("defaultFrontMode") or DEFAULT_SETTINGS["default_front_mode"]
    if front not in VALID_FRONT_MODES:
        front = "total"
    raw_reset = src.get("auto_reset_seconds")
    if raw_reset is None:
        raw_reset = src.get("autoResetSeconds", DEFAULT_SETTINGS["auto_reset_seconds"])
    try:
        auto_reset = max(0, int(raw_reset))
    except (TypeError, ValueError):
        auto_reset = 20

    return {
        "language": lang,
        "base_currency": base_currency,
        "widget_theme": theme,
        "default_front_mode": front,
        "auto_reset_seconds": auto_reset,
    }


def normalize_item(raw: Dict[str, Any]) -> Dict[str, Any]:
    item: Dict[str, Any] = {
        "id": raw.get("id") or f"sub_{uuid.uuid4().hex[:8]}",
        "name": raw.get("name") or "Subscription",
        "brand_id": raw.get("brand_id") if raw.get("brand_id") is not None else raw.get("brandId"),
        "category": raw.get("category") or "Other",
        "price": float(raw.get("price", 0.0)),
        "currency": str(raw.get("currency") or "CNY").upper(),
        "cycle": raw.get("cycle") or "monthly",
        "next_billing": raw.get("next_billing") if raw.get("next_billing") is not None else raw.get("nextBilling"),
        "auto_renew": bool(raw.get("auto_renew", raw.get("autoRenew", True))),
        "status": raw.get("status") or "active",
        "show_in_widget": bool(raw.get("show_in_widget", raw.get("showInWidget", True))),
        "channel": raw.get("channel") or "",
        "note": raw.get("note") or "",
        "custom_color_hex": raw.get("custom_color_hex")
        or raw.get("customColorHex")
        or raw.get("color")
        or None,
        "custom_icon_symbol": raw.get("custom_icon_symbol") or raw.get("customIconSymbol") or None,
    }
    if item["next_billing"] == "":
        item["next_billing"] = None
    if item["brand_id"] == "":
        item["brand_id"] = None
    if item["custom_color_hex"] == "":
        item["custom_color_hex"] = None
    if item["custom_icon_symbol"] == "":
        item["custom_icon_symbol"] = None
    return item


def default_ledger(cfg: Dict[str, Any]) -> Dict[str, Any]:
    base_currency = str(cfg.get("base_currency", "CNY")).upper()
    rates = DEFAULT_RATES.copy()
    rates.update(cfg.get("exchange_rates", {}))
    settings = normalize_settings(None, fallback_base_currency=base_currency)
    return {
        "version": 2,
        "updated_at": dt.datetime.now().isoformat(timespec="seconds"),
        "base_currency": settings["base_currency"],
        "settings": settings,
        "exchange_rates": rates,
        "subscriptions": [],
    }


def load_ledger() -> Tuple[Dict[str, Any], Dict[str, Any], Path]:
    cfg = load_config()
    path = get_data_path(cfg)
    if path.exists():
        raw = json.loads(path.read_text(encoding="utf-8"))
        fallback_base = raw.get("base_currency") or cfg.get("base_currency", "CNY")
        settings = normalize_settings(raw.get("settings"), fallback_base_currency=fallback_base)
        rates = DEFAULT_RATES.copy()
        rates.update({k.upper(): float(v) for k, v in cfg.get("exchange_rates", {}).items()})
        rates.update({k.upper(): float(v) for k, v in raw.get("exchange_rates", {}).items()})
        subs = [normalize_item(s) for s in raw.get("subscriptions", []) if isinstance(s, dict)]
        data = {
            "version": max(2, int(raw.get("version", 2))),
            "updated_at": raw.get("updated_at") or dt.datetime.now().isoformat(timespec="seconds"),
            "base_currency": settings["base_currency"],
            "settings": settings,
            "exchange_rates": rates,
            "subscriptions": subs,
        }
        return data, cfg, path
    return default_ledger(cfg), cfg, path


def sync_macos_widget_mirrors(data_path: Path, trigger_reload: bool = True) -> None:
    """在 macOS 上将最新 JSON 镜像到原生 Widget 容器和 Application Support 目录"""
    if platform.system() != "Darwin" or not data_path.exists():
        return

    mirror_targets = [
        Path.home() / "Library" / "Application Support" / "SubBoard" / "subscriptions.json",
        Path.home() / "Library" / "Containers" / "com.subboard.app.widget" / "Data" / "Documents" / "subscriptions.json",
        Path.home() / "Library" / "Containers" / "com.subboard.app" / "Data" / "Documents" / "subscriptions.json",
    ]

    for target in mirror_targets:
        try:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(data_path, target)
        except Exception:
            pass

    if trigger_reload:
        for app_path in [
            Path.home() / "Applications" / "SubBoard.app" / "Contents" / "MacOS" / "SubBoard",
            Path("/Applications/SubBoard.app/Contents/MacOS/SubBoard"),
        ]:
            if app_path.exists():
                try:
                    subprocess.Popen(
                        [str(app_path), "--reload-widgets"],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )
                except Exception:
                    pass
                break


def save_ledger(data: Dict[str, Any], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    settings = normalize_settings(data.get("settings"), fallback_base_currency=data.get("base_currency", "CNY"))
    data["version"] = 2
    data["settings"] = settings
    data["base_currency"] = settings["base_currency"]
    data["updated_at"] = dt.datetime.now().isoformat(timespec="seconds")
    data["subscriptions"] = [normalize_item(s) for s in data.get("subscriptions", [])]
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    sync_macos_widget_mirrors(path, trigger_reload=True)


def to_monthly_price(price: float, cycle: str) -> float:
    if cycle == "monthly":
        return price
    if cycle == "quarterly":
        return price / 3.0
    if cycle == "yearly":
        return price / 12.0
    if cycle == "weekly":
        return price * 52.0 / 12.0
    return 0.0  # lifetime 不计入周期性月支出


def convert_currency(amount: float, src_currency: str, dst_currency: str, rates: Dict[str, float]) -> float:
    src = src_currency.upper()
    dst = dst_currency.upper()
    if src == dst:
        return amount
    src_rate = rates.get(src, DEFAULT_RATES.get(src, 1.0))
    dst_rate = rates.get(dst, DEFAULT_RATES.get(dst, 1.0))
    if dst_rate <= 0:
        return amount
    return (amount * src_rate) / dst_rate


def add_months(d: dt.date, months: int) -> dt.date:
    month = d.month - 1 + months
    year = d.year + month // 12
    month = month % 12 + 1
    day = min(d.day, calendar.monthrange(year, month)[1])
    return dt.date(year, month, day)


def compute_next_billing(sub: Dict[str, Any], today: dt.date) -> Optional[dt.date]:
    raw = sub.get("next_billing")
    if not raw or sub.get("cycle") == "lifetime":
        return None
    try:
        d = dt.date.fromisoformat(raw)
    except ValueError:
        return None
    if sub.get("auto_renew", True) and sub.get("status", "active") == "active":
        cycle = sub.get("cycle", "monthly")
        guard = 0
        while d < today and guard < 120:
            guard += 1
            if cycle == "monthly":
                d = add_months(d, 1)
            elif cycle == "quarterly":
                d = add_months(d, 3)
            elif cycle == "yearly":
                d = add_months(d, 12)
            elif cycle == "weekly":
                d = d + dt.timedelta(days=7)
            else:
                break
    return d


def cmd_init(args: argparse.Namespace) -> None:
    data, cfg, path = load_ledger()
    if path.exists() and not args.force:
        print(f"账本已存在: {path}（如需覆盖请加 --force）")
        save_ledger(data, path)
        return

    today = dt.date.today()
    if args.sample:
        data["subscriptions"] = [
            {
                "id": "sub_chatgpt_plus",
                "name": "ChatGPT Plus",
                "brand_id": "chatgpt",
                "category": "AI",
                "price": 20.0,
                "currency": "USD",
                "cycle": "monthly",
                "next_billing": (today + dt.timedelta(days=3)).isoformat(),
                "auto_renew": True,
                "status": "active",
                "show_in_widget": True,
                "channel": "Apple App Store",
                "note": "日常对话与分析主力",
                "custom_color_hex": None,
                "custom_icon_symbol": None,
            },
            {
                "id": "sub_icloud_200g",
                "name": "iCloud+ 200GB",
                "brand_id": "icloud",
                "category": "Apple",
                "price": 21.0,
                "currency": "CNY",
                "cycle": "monthly",
                "next_billing": (today + dt.timedelta(days=7)).isoformat(),
                "auto_renew": True,
                "status": "active",
                "show_in_widget": True,
                "channel": "Apple ID",
                "note": "家庭共享云盘与相册备份",
                "custom_color_hex": None,
                "custom_icon_symbol": None,
            },
            {
                "id": "sub_spotify",
                "name": "Spotify Premium",
                "brand_id": "spotify",
                "category": "Music",
                "price": 10.99,
                "currency": "USD",
                "cycle": "monthly",
                "next_billing": (today + dt.timedelta(days=10)).isoformat(),
                "auto_renew": True,
                "status": "active",
                "show_in_widget": True,
                "channel": "Credit Card",
                "note": "音乐流媒体",
                "custom_color_hex": None,
                "custom_icon_symbol": None,
            },
            {
                "id": "sub_bilibili",
                "name": "哔哩哔哩大会员",
                "brand_id": "bilibili",
                "category": "Video",
                "price": 148.0,
                "currency": "CNY",
                "cycle": "yearly",
                "next_billing": (today + dt.timedelta(days=12)).isoformat(),
                "auto_renew": False,
                "status": "active",
                "show_in_widget": True,
                "channel": "微信支付",
                "note": "大促年卡",
                "custom_color_hex": None,
                "custom_icon_symbol": None,
            },
            {
                "id": "sub_88vip",
                "name": "淘宝 88VIP",
                "brand_id": "taobao_88vip",
                "category": "Shopping",
                "price": 88.0,
                "currency": "CNY",
                "cycle": "yearly",
                "next_billing": (today + dt.timedelta(days=45)).isoformat(),
                "auto_renew": True,
                "status": "active",
                "show_in_widget": True,
                "channel": "支付宝",
                "note": "含网易云音乐、夸克网盘、优酷/芒果权益",
                "custom_color_hex": None,
                "custom_icon_symbol": None,
            },
        ]
    save_config(cfg)
    save_ledger(data, path)
    print(f"已初始化订阅账本 (v2): {path}（共 {len(data['subscriptions'])} 条记录）")


def cmd_add(args: argparse.Namespace) -> None:
    data, _, path = load_ledger()
    sub_id = args.id or f"sub_{uuid.uuid4().hex[:8]}"
    item = normalize_item({
        "id": sub_id,
        "name": args.name,
        "brand_id": args.brand or None,
        "category": args.category,
        "price": float(args.price),
        "currency": args.currency.upper(),
        "cycle": args.cycle,
        "next_billing": args.next_billing or None,
        "auto_renew": parse_bool(args.auto_renew),
        "status": args.status,
        "show_in_widget": parse_bool(args.show_in_widget),
        "channel": args.channel or "",
        "note": args.note or "",
        "custom_color_hex": args.color or None,
        "custom_icon_symbol": args.icon or None,
    })
    data["subscriptions"].append(item)
    save_ledger(data, path)
    widget_flag = "小组件显示" if item["show_in_widget"] else "小组件隐藏"
    print(
        f"已添加订阅 [{sub_id}] {item['name']} "
        f"({item['currency']} {item['price']:g}/{CYCLE_LABELS.get(item['cycle'], item['cycle'])}, {widget_flag})"
    )


def cmd_update(args: argparse.Namespace) -> None:
    data, _, path = load_ledger()
    target = None
    for s in data["subscriptions"]:
        if (args.id and s["id"] == args.id) or (
            args.name_match and s["name"].lower() == args.name_match.lower()
        ):
            target = s
            break
    if not target:
        print(f"未找到订阅: {args.id or args.name_match}", file=sys.stderr)
        sys.exit(1)

    for field in ["name", "category", "currency", "cycle", "next_billing", "status", "channel", "note"]:
        val = getattr(args, field, None)
        if val is not None:
            if field == "currency":
                target[field] = val.upper()
            elif field == "next_billing" and val == "":
                target[field] = None
            else:
                target[field] = val

    if args.brand is not None:
        target["brand_id"] = args.brand or None
    if args.color is not None:
        target["custom_color_hex"] = args.color or None
    if args.icon is not None:
        target["custom_icon_symbol"] = args.icon or None
    if args.price is not None:
        target["price"] = float(args.price)
    if args.auto_renew is not None:
        target["auto_renew"] = parse_bool(args.auto_renew)
    if args.show_in_widget is not None:
        target["show_in_widget"] = parse_bool(args.show_in_widget)

    save_ledger(data, path)
    print(f"已更新订阅 [{target['id']}] {target['name']}")


def cmd_delete(args: argparse.Namespace) -> None:
    data, _, path = load_ledger()
    before = len(data["subscriptions"])
    data["subscriptions"] = [s for s in data["subscriptions"] if s["id"] != args.id]
    if len(data["subscriptions"]) == before:
        print(f"未找到订阅 ID: {args.id}", file=sys.stderr)
        sys.exit(1)
    save_ledger(data, path)
    print(f"已删除订阅: {args.id}")


def cmd_list(args: argparse.Namespace) -> None:
    data, _, _ = load_ledger()
    rates = data["exchange_rates"]
    base_currency = data["settings"]["base_currency"]
    sym = currency_symbol(base_currency)
    today = dt.date.today()
    items = data["subscriptions"]

    if args.status != "all":
        items = [s for s in items if s.get("status", "active") == args.status]
    if args.category:
        items = [s for s in items if s.get("category") == args.category]
    if args.widget_only:
        items = [s for s in items if s.get("show_in_widget", True)]

    enriched = []
    for s in items:
        nb = compute_next_billing(s, today)
        days_left = (nb - today).days if nb else 99999
        monthly_base = convert_currency(to_monthly_price(s["price"], s["cycle"]), s["currency"], base_currency, rates)
        enriched.append((s, nb, days_left, monthly_base))

    if args.sort == "next_billing":
        enriched.sort(key=lambda x: x[2])
    elif args.sort == "price":
        enriched.sort(key=lambda x: x[3], reverse=True)
    elif args.sort == "name":
        enriched.sort(key=lambda x: x[0]["name"].lower())

    if args.json:
        print(json.dumps([x[0] for x in enriched], ensure_ascii=False, indent=2))
        return

    if not enriched:
        print("当前没有符合条件的订阅记录。")
        return

    print(
        f"{'ID':<16} {'名称':<18} {'分类':<10} {'价格':<15} "
        f"{'折合月均(' + base_currency + ')':<14} {'下次续费':<12} {'剩余':<8} {'小组件':<6} {'状态'}"
    )
    print("-" * 116)
    for s, nb, days_left, monthly_base in enriched:
        price_str = f"{s['currency']} {s['price']:g}/{CYCLE_LABELS.get(s['cycle'], s['cycle'])}"
        nb_str = nb.isoformat() if nb else "-"
        days_str = f"{days_left}天" if nb else "-"
        w_str = "显示" if s.get("show_in_widget", True) else "隐藏"
        print(
            f"{s['id']:<16} {s['name']:<18} {s['category']:<10} {price_str:<15} "
            f"{sym}{monthly_base:<13.1f} {nb_str:<12} {days_str:<8} {w_str:<6} {s.get('status', 'active')}"
        )


def cmd_summary(_: argparse.Namespace) -> None:
    data, _, path = load_ledger()
    rates = data["exchange_rates"]
    settings = data["settings"]
    base_currency = settings["base_currency"]
    sym = currency_symbol(base_currency)
    today = dt.date.today()

    active = [s for s in data["subscriptions"] if s.get("status", "active") == "active"]
    widget_visible = [s for s in active if s.get("show_in_widget", True)]

    monthly_total = 0.0
    by_category: Dict[str, float] = {}
    upcoming_7d = []

    for s in active:
        m = convert_currency(to_monthly_price(s["price"], s["cycle"]), s["currency"], base_currency, rates)
        monthly_total += m
        cat = s.get("category", "Other")
        by_category[cat] = by_category.get(cat, 0.0) + m
        nb = compute_next_billing(s, today)
        if nb and 0 <= (nb - today).days <= 7:
            upcoming_7d.append((s["name"], (nb - today).days, s["currency"], s["price"]))

    yearly_total = monthly_total * 12.0
    print(f"账本路径: {path}")
    print(
        f"当前设置: 语言={settings['language']} | 基准币种={base_currency} | "
        f"主题={settings['widget_theme']} | 首卡={settings['default_front_mode']} | "
        f"自动回弹={settings['auto_reset_seconds']}s"
    )
    print(f"生效订阅: {len(active)} 项（小组件显示 {len(widget_visible)} 项）/ 总计 {len(data['subscriptions'])} 项")
    print(f"折合月均支出: {sym}{monthly_total:.2f}")
    print(f"折合年度总计: {sym}{yearly_total:.2f}")
    print("\n分类月均占比:")
    for cat, val in sorted(by_category.items(), key=lambda x: x[1], reverse=True):
        pct = (val / monthly_total * 100) if monthly_total > 0 else 0
        print(f"  - {cat}: {sym}{val:.2f}/月 ({pct:.1f}%)")
    if upcoming_7d:
        print("\n未来 7 天内即将续费:")
        for name, d, cur, pr in sorted(upcoming_7d, key=lambda x: x[1]):
            print(f"  - {name}: {d} 天后 ({cur} {pr:g})")


def cmd_upcoming(args: argparse.Namespace) -> None:
    data, _, _ = load_ledger()
    today = dt.date.today()
    rows = []
    for s in data["subscriptions"]:
        if s.get("status", "active") != "active":
            continue
        nb = compute_next_billing(s, today)
        if nb:
            diff = (nb - today).days
            if diff <= args.days:
                rows.append((diff, nb, s))
    rows.sort(key=lambda x: x[0])
    if not rows:
        print(f"未来 {args.days} 天内没有需要续费的订阅。")
        return
    print(f"未来 {args.days} 天内即将续费 ({len(rows)} 项):")
    for diff, nb, s in rows:
        flag = " [紧急]" if diff <= 3 else ""
        renew_txt = "自动续费" if s.get("auto_renew", True) else "手动续费"
        print(
            f"  - {nb.isoformat()} ({diff}天后){flag}: {s['name']} | "
            f"{s['currency']} {s['price']:g} | {renew_txt} | 渠道: {s.get('channel') or '未填'}"
        )


def cmd_settings(args: argparse.Namespace) -> None:
    data, cfg, path = load_ledger()
    settings = data["settings"]
    changed = False

    if args.lang is not None:
        settings["language"] = args.lang
        changed = True
    if args.base_currency is not None:
        settings["base_currency"] = args.base_currency.upper()
        cfg["base_currency"] = settings["base_currency"]
        save_config(cfg)
        changed = True
    if args.theme is not None:
        settings["widget_theme"] = args.theme
        changed = True
    if args.front is not None:
        settings["default_front_mode"] = args.front
        changed = True
    if args.auto_reset is not None:
        settings["auto_reset_seconds"] = max(0, int(args.auto_reset))
        changed = True

    if changed:
        data["settings"] = settings
        save_ledger(data, path)
        print("已更新 SubBoard 设置并同步至 macOS 小组件:")
    print(json.dumps(settings, ensure_ascii=False, indent=2))


def cmd_config(args: argparse.Namespace) -> None:
    cfg = load_config()
    if args.data_path:
        old_path = get_data_path(cfg)
        new_path = Path(args.data_path).expanduser()
        cfg["data_path"] = str(new_path)
        save_config(cfg)
        if old_path.exists() and not new_path.exists():
            new_path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(old_path, new_path)
            print(f"已迁移原账本到: {new_path}")
        sync_macos_widget_mirrors(new_path)
    if args.rate:
        data, _, data_path = load_ledger()
        for pair in args.rate:
            k, v = pair.split("=", 1)
            code = k.upper()
            rate = float(v)
            cfg.setdefault("exchange_rates", DEFAULT_RATES.copy())[code] = rate
            data.setdefault("exchange_rates", DEFAULT_RATES.copy())[code] = rate
        save_config(cfg)
        if data_path.exists():
            save_ledger(data, data_path)
    print(json.dumps(cfg, ensure_ascii=False, indent=2))


def cmd_sync(_: argparse.Namespace) -> None:
    data, _, path = load_ledger()
    if path.exists():
        # 确保持久化为最新 v2 schema 并镜像到小组件
        save_ledger(data, path)
        print(f"已同步数据到 macOS 原生小组件镜像: {path}")
    else:
        print(f"账本尚未创建: {path}（可运行 `sub_cli.py init --sample` 初始化）")


def main() -> None:
    parser = argparse.ArgumentParser(description="个人订阅会员管理 CLI (SubBoard v2)")
    sub = parser.add_subparsers(dest="command", required=True)

    p_init = sub.add_parser("init", help="初始化订阅账本")
    p_init.add_argument("--sample", action="store_true", help="写入示例订阅数据")
    p_init.add_argument("--force", action="store_true", help="覆盖已有账本")
    p_init.set_defaults(func=cmd_init)

    p_add = sub.add_parser("add", help="添加订阅")
    p_add.add_argument("--id", help="自定义 ID")
    p_add.add_argument("--name", required=True, help="会员名称")
    p_add.add_argument("--brand", default="", help="品牌预设 ID（如 chatgpt/icloud/spotify/bilibili/taobao_88vip）")
    p_add.add_argument("--category", default="Other", help="分类")
    p_add.add_argument("--price", required=True, type=float, help="单周期价格")
    p_add.add_argument("--currency", default="CNY", help="币种，如 CNY/USD/HKD/EUR/GBP/JPY/TWD/SGD/KRW")
    p_add.add_argument("--cycle", default="monthly", choices=["monthly", "quarterly", "yearly", "weekly", "lifetime"])
    p_add.add_argument("--next-billing", dest="next_billing", default="", help="下次续费日 YYYY-MM-DD")
    p_add.add_argument("--auto-renew", dest="auto_renew", default="true", help="是否自动续费 true/false")
    p_add.add_argument("--status", default="active", choices=["active", "paused", "cancelled"])
    p_add.add_argument("--show-in-widget", dest="show_in_widget", default="true", help="是否在桌面小组件显示 true/false")
    p_add.add_argument("--channel", default="", help="扣款渠道（Apple/支付宝/微信/信用卡等）")
    p_add.add_argument("--note", default="", help="备注")
    p_add.add_argument("--color", default="", help="自定义展示色 Hex（如 #6366F1）")
    p_add.add_argument("--icon", default="", help="自定义 SF Symbol 图标名")
    p_add.set_defaults(func=cmd_add)

    p_upd = sub.add_parser("update", help="更新订阅")
    p_upd.add_argument("--id", help="订阅 ID")
    p_upd.add_argument("--name-match", dest="name_match", help="按名称匹配")
    p_upd.add_argument("--name", help="新名称")
    p_upd.add_argument("--brand", help="品牌预设 ID")
    p_upd.add_argument("--category")
    p_upd.add_argument("--price", type=float)
    p_upd.add_argument("--currency")
    p_upd.add_argument("--cycle", choices=["monthly", "quarterly", "yearly", "weekly", "lifetime"])
    p_upd.add_argument("--next-billing", dest="next_billing")
    p_upd.add_argument("--auto-renew", dest="auto_renew")
    p_upd.add_argument("--status", choices=["active", "paused", "cancelled"])
    p_upd.add_argument("--show-in-widget", dest="show_in_widget", help="是否在桌面小组件显示 true/false")
    p_upd.add_argument("--channel")
    p_upd.add_argument("--note")
    p_upd.add_argument("--color", help="自定义展示色 Hex")
    p_upd.add_argument("--icon", help="自定义 SF Symbol 图标名")
    p_upd.set_defaults(func=cmd_update)

    p_del = sub.add_parser("delete", help="删除订阅")
    p_del.add_argument("--id", required=True)
    p_del.set_defaults(func=cmd_delete)

    p_list = sub.add_parser("list", help="列出订阅")
    p_list.add_argument("--status", default="active", choices=["active", "paused", "cancelled", "all"])
    p_list.add_argument("--category", default="")
    p_list.add_argument("--widget-only", dest="widget_only", action="store_true", help="仅显示开启小组件展示的订阅")
    p_list.add_argument("--sort", default="next_billing", choices=["next_billing", "price", "name"])
    p_list.add_argument("--json", action="store_true")
    p_list.set_defaults(func=cmd_list)

    p_sum = sub.add_parser("summary", help="开销统计摘要")
    p_sum.set_defaults(func=cmd_summary)

    p_up = sub.add_parser("upcoming", help="即将续费提醒")
    p_up.add_argument("--days", type=int, default=14)
    p_up.set_defaults(func=cmd_upcoming)

    p_set = sub.add_parser("settings", help="查看或修改 App 与小组件设置")
    p_set.add_argument("--lang", choices=list(VALID_LANGUAGES), help="界面语言 zh|en")
    p_set.add_argument("--base-currency", dest="base_currency", help="统计基准币种，如 CNY/USD/HKD/EUR/JPY")
    p_set.add_argument("--theme", choices=list(VALID_THEMES), help="小组件主题 stack|dotmatrix|boardingpass")
    p_set.add_argument("--front", choices=list(VALID_FRONT_MODES), help="默认首页卡片 total|nextDue")
    p_set.add_argument("--auto-reset", dest="auto_reset", type=int, help="翻卡后自动回弹秒数（0 表示关闭，默认 20）")
    p_set.set_defaults(func=cmd_settings)

    p_cfg = sub.add_parser("config", help="查看或修改同步路径与汇率配置")
    p_cfg.add_argument("--data-path", dest="data_path", help="自定义数据文件路径（可指向云盘实现 Win/Mac 同步）")
    p_cfg.add_argument("--rate", nargs="*", help="自定义汇率，如 USD=7.25 JPY=0.048")
    p_cfg.set_defaults(func=cmd_config)

    p_sync = sub.add_parser("sync", help="手动同步数据到 macOS 原生桌面小组件")
    p_sync.set_defaults(func=cmd_sync)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
