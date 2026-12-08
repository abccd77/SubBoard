#!/usr/bin/env python3
"""Download official 256x256 PNG app icons for all 32 SubBoard BrandCatalog presets."""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "Resources" / "BrandIcons"
OUT_DIR.mkdir(parents=True, exist_ok=True)

HEADERS = {
    "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
}

# Each entry: brand_id -> dict with optional bundle_id, term, country, direct_urls, fallback_colors, monogram
BRANDS: dict[str, dict] = {
    "chatgpt": {"bundle_id": "com.openai.chat", "term": "ChatGPT", "country": "us"},
    "claude": {"bundle_id": "com.anthropic.claude", "term": "Claude by Anthropic", "country": "us"},
    "cursor": {
        "direct_urls": [
            "https://www.cursor.com/apple-touch-icon.png",
            "https://cursor.com/apple-touch-icon.png",
            "https://www.google.com/s2/favicons?domain=cursor.com&sz=256",
        ],
        "fallback_colors": ("#11131A", "#4F6BFF"),
        "monogram": "Cu",
    },
    "gemini": {"bundle_id": "com.google.Gemini", "term": "Google Gemini", "country": "us"},
    "midjourney": {
        "direct_urls": [
            "https://www.midjourney.com/apple-touch-icon.png",
            "https://www.google.com/s2/favicons?domain=midjourney.com&sz=256",
        ],
        "fallback_colors": ("#17153B", "#6C4AB6"),
        "monogram": "MJ",
    },
    "apple_one": {
        "bundle_id": "com.apple.store.Jolly",
        "term": "Apple Store",
        "country": "us",
        "fallback_colors": ("#1D1D1F", "#636366"),
        "monogram": "A1",
    },
    "icloud": {
        "direct_urls": [
            "https://www.icloud.com/system/icloud.com/current/static/apple-touch-icon.png",
            "https://www.google.com/s2/favicons?domain=icloud.com&sz=256",
        ],
        "bundle_id": "com.apple.DocumentsApp",
        "term": "iCloud",
        "country": "us",
        "fallback_colors": ("#1E4E8C", "#64B5F6"),
        "monogram": "iC",
    },
    "apple_music": {"bundle_id": "com.apple.Music", "term": "Apple Music", "country": "us"},
    "spotify": {"bundle_id": "com.spotify.client", "term": "Spotify", "country": "us"},
    "netease_music": {"bundle_id": "com.netease.cloudmusic", "term": "网易云音乐", "country": "cn"},
    "qq_music": {"bundle_id": "com.tencent.QQMusic", "term": "QQ音乐", "country": "cn"},
    "netflix": {"bundle_id": "com.netflix.Netflix", "term": "Netflix", "country": "us"},
    "youtube": {"bundle_id": "com.google.ios.youtube", "term": "YouTube", "country": "us"},
    "disney_plus": {"bundle_id": "com.disney.disneyplus", "term": "Disney+", "country": "us"},
    "bilibili": {"bundle_id": "tv.danmaku.bilianime", "term": "哔哩哔哩", "country": "cn"},
    "iqiyi": {"bundle_id": "com.qiyi.iphone", "term": "爱奇艺", "country": "cn"},
    "tencent_video": {"bundle_id": "com.tencent.live4iphone", "term": "腾讯视频", "country": "cn"},
    "youku": {"bundle_id": "com.youku.YouKu", "term": "优酷", "country": "cn"},
    "mango_tv": {"bundle_id": "com.hunantv.imgotv", "term": "芒果TV", "country": "cn"},
    "taobao_88vip": {"bundle_id": "com.taobao.taobao4iphone", "term": "淘宝", "country": "cn"},
    "jd_plus": {"bundle_id": "com.360buy.jdmobile", "term": "京东", "country": "cn"},
    "baidu_netdisk": {"bundle_id": "com.baidu.netdisk", "term": "百度网盘", "country": "cn"},
    "quark_drive": {"bundle_id": "com.quark.browser", "term": "夸克", "country": "cn"},
    "dropbox": {"bundle_id": "com.getdropbox.Dropbox", "term": "Dropbox", "country": "us"},
    "onepassword": {"bundle_id": "com.1password.1password", "term": "1Password", "country": "us"},
    "notion": {"bundle_id": "notion.id", "term": "Notion", "country": "us"},
    "figma": {"bundle_id": "com.figma.mirror", "term": "Figma", "country": "us"},
    "github_copilot": {"bundle_id": "com.github.stormcrow", "term": "GitHub", "country": "us"},
    "adobe_cc": {"bundle_id": "com.adobe.cc.ios", "term": "Adobe Creative Cloud", "country": "us"},
    "microsoft_365": {"bundle_id": "com.microsoft.officemobile", "term": "Microsoft 365", "country": "us"},
    "xbox_game_pass": {"bundle_id": "com.microsoft.smartglass", "term": "Xbox", "country": "us"},
    "ps_plus": {"bundle_id": "com.playstation.eu.playstationadhoc", "term": "PlayStation App", "country": "us"},
}


def fetch_bytes(url: str, timeout: int = 12) -> bytes | None:
    try:
        req = urllib.request.Request(url, headers=HEADERS)
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if resp.status == 200:
                data = resp.read()
                if len(data) > 200:
                    return data
    except Exception:
        return None
    return None


def itunes_artwork_url(bundle_id: str | None, term: str | None, country: str) -> str | None:
    urls_to_try = []
    if bundle_id:
        urls_to_try.append(
            f"https://itunes.apple.com/lookup?bundleId={urllib.parse.quote(bundle_id)}&country={country}"
        )
    if term:
        urls_to_try.append(
            f"https://itunes.apple.com/search?term={urllib.parse.quote(term)}&entity=software&country={country}&limit=3"
        )
    for api_url in urls_to_try:
        raw = fetch_bytes(api_url)
        if not raw:
            continue
        try:
            payload = json.loads(raw.decode("utf-8"))
            results = payload.get("results", [])
            if results:
                art = results[0].get("artworkUrl512") or results[0].get("artworkUrl100") or results[0].get("artworkUrl60")
                if art:
                    return art.replace("100x100bb", "256x256bb").replace("512x512bb", "256x256bb")
        except Exception:
            continue
    return None


def convert_to_png_256(raw: bytes, dst: Path) -> bool:
    with tempfile.NamedTemporaryFile(delete=False) as tf:
        tf.write(raw)
        tmp_path = Path(tf.name)
    try:
        # Use macOS sips to convert any image format (jpg/png/ico/webp) to crisp 256x256 PNG
        res = subprocess.run(
            ["sips", "-s", "format", "png", "-z", "256", "256", str(tmp_path), "--out", str(dst)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if res.returncode == 0 and dst.exists() and dst.stat().st_size > 200:
            return True
    finally:
        tmp_path.unlink(missing_ok=True)
    return False


def generate_fallback_png(dst: Path, colors: tuple[str, str], monogram: str) -> bool:
    """Render a clean 256x256 gradient PNG via Swift/AppKit if all remote fetches fail."""
    c1, c2 = colors
    swift_code = f'''
import AppKit
let size = NSSize(width: 256, height: 256)
let img = NSImage(size: size)
img.lockFocus()
func hex(_ s: String) -> NSColor {{
    let cleaned = s.replacingOccurrences(of: "#", with: "")
    var v: UInt64 = 0; Scanner(string: cleaned).scanHexInt64(&v)
    return NSColor(srgbRed: CGFloat((v >> 16) & 255)/255, green: CGFloat((v >> 8) & 255)/255, blue: CGFloat(v & 255)/255, alpha: 1)
}}
let grad = NSGradient(starting: hex("{c1}"), ending: hex("{c2}"))!
grad.draw(in: NSRect(origin: .zero, size: size), angle: -45)
let style = NSMutableParagraphStyle(); style.alignment = .center
let attrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 108, weight: .bold),
    .foregroundColor: NSColor.white,
    .paragraphStyle: style
]
let str = NSAttributedString(string: "{monogram}", attributes: attrs)
let textSize = str.size()
str.draw(in: NSRect(x: 0, y: (256 - textSize.height)/2, width: 256, height: textSize.height))
img.unlockFocus()
if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {{
    try png.write(to: URL(fileURLWithPath: "{dst}"))
}}
'''
    res = subprocess.run(["swift", "-e", swift_code], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return res.returncode == 0 and dst.exists() and dst.stat().st_size > 200


def main() -> int:
    ok = 0
    failed = []
    for brand_id, cfg in BRANDS.items():
        dst = OUT_DIR / f"{brand_id}.png"
        downloaded = False

        # 1. Try direct URLs first if specified (for web/desktop services)
        for direct in cfg.get("direct_urls", []):
            raw = fetch_bytes(direct)
            if raw and convert_to_png_256(raw, dst):
                print(f"[OK direct] {brand_id} <- {direct}")
                downloaded = True
                break

        # 2. Try iTunes API
        if not downloaded and (cfg.get("bundle_id") or cfg.get("term")):
            art_url = itunes_artwork_url(cfg.get("bundle_id"), cfg.get("term"), cfg.get("country", "us"))
            if art_url:
                raw = fetch_bytes(art_url)
                if raw and convert_to_png_256(raw, dst):
                    print(f"[OK itunes] {brand_id} <- {art_url}")
                    downloaded = True

        # 3. Fallback rendered PNG
        if not downloaded:
            colors = cfg.get("fallback_colors", ("#1E293B", "#6366F1"))
            monogram = cfg.get("monogram", brand_id[:2].upper())
            if generate_fallback_png(dst, colors, monogram):
                print(f"[OK fallback] {brand_id}")
                downloaded = True

        if downloaded:
            ok += 1
        else:
            failed.append(brand_id)
            print(f"[FAIL] {brand_id}", file=sys.stderr)

    print(f"\nCompleted: {ok}/{len(BRANDS)} icons ready in {OUT_DIR}")
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
