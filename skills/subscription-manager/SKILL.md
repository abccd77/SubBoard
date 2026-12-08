---
name: subscription-manager
description: >-
  【macOS 专用】SubBoard 订阅会员大全与个人订阅管家（macOS 14+ Exclusive）。当 macOS 用户想记录、查询、修改、退订或审计个人订阅会员，
  统计月度/年度订阅开销，查看即将续费提醒，对比国内外主流会员（AI 工具、影音娱乐、电商生活、
  云服务、游戏等）的价格档位与省钱攻略，或同步数据与设置到 macOS 原生液态玻璃桌面贴片与 WidgetKit 小组件（SubBoard）时使用此 Skill。
---

# 订阅会员大全与管家 · SubBoard (macOS 专用)

> **平台要求：本 Skill 为 macOS 专用（macOS 14.0+ / Apple Silicon & Intel）**，深度适配 [SubBoard](https://github.com/abccd77/SubBoard) 原生液态玻璃桌面贴片、菜单栏常驻应用与 macOS 原生 WidgetKit 小组件，暂不提供 Windows 桌面端支持。

本 Skill 提供 **个人订阅账本管理**、**主流会员权益比价百科** 与 **macOS 桌面小组件实时联动** 一体化能力，采用与 `SubBoard.app` 完全一致的 JSON (v2) 格式，所有变更自动镜像同步到 macOS 原生小组件沙盒并刷新桌面显示。

## 核心文件与路径

- **CLI 管理脚本**：[sub_cli.py](./scripts/sub_cli.py)（纯 Python 3 标准库，macOS 自带 Python 零依赖直接运行）
- **主流会员权益与省钱参考库**：[catalog.md](./references/catalog.md)（按需查阅，覆盖 AI/效率、国内影音生活、海外流媒体/游戏、云服务/开发者）
- **默认数据文件**：`~/.subscriptions/subscriptions.json`（可通过 `~/.subscriptions/config.json` 中的 `data_path` 指向 iCloud Drive 等目录实现多台 Mac 同步）
- **配套 macOS 桌面应用**：[github.com/abccd77/SubBoard](https://github.com/abccd77/SubBoard)（克隆后运行 `./build_and_install.sh` 零 Xcode 一键安装至 `/Applications/SubBoard.app`）

## 触发场景与执行流程

### 1. 记录 / 修改 / 删除个人订阅
当用户说“我新开了 Cursor Pro $20/月”“帮我记一个 88VIP 88元/年”“把这个账单从桌面小组件隐藏”“把 Netflix 改成暂停”时：

1. 使用 CLI 添加或更新记录（所有金额保留原币种，统计时自动折算为 `settings.base_currency`）：
   ```bash
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py add \
     --name "Cursor Pro" \
     --brand cursor \
     --category "AI" \
     --price 20 \
     --currency USD \
     --cycle monthly \
     --next-billing 2026-12-20 \
     --auto-renew true \
     --show-in-widget true \
     --channel "Stripe" \
     --note "AI编程IDE"
   ```
   - `brand` 支持 32 个内置品牌预设 ID（如 `chatgpt`、`claude`、`cursor`、`gemini`、`midjourney`、`apple_one`、`icloud`、`apple_music`、`spotify`、`netease_music`、`qq_music`、`netflix`、`youtube`、`disney_plus`、`bilibili`、`iqiyi`、`tencent_video`、`youku`、`mango_tv`、`taobao_88vip`、`jd_plus`、`baidu_netdisk`、`quark_drive`、`dropbox`、`onepassword`、`notion`、`figma`、`github_copilot`、`adobe_cc`、`microsoft_365`、`xbox_game_pass`、`ps_plus`）
   - `category` 推荐值：`AI`、`Music`、`Video`、`Apple`、`Cloud`、`Shopping`、`Dev`、`Gaming`、`Other`（也兼容中文旧分类）
   - `cycle` 支持：`monthly`（月付）、`quarterly`（季付）、`yearly`（年付）、`weekly`（周付）、`lifetime`（买断）
   - `currency` 支持：`CNY`、`USD`、`HKD`、`EUR`、`GBP`、`JPY`、`TWD`、`SGD`、`KRW` 等（可在 `config` 自定义汇率）
   - `--show-in-widget true|false` 控制该订阅是否出现在 macOS 桌面小组件中
2. 修改或删除：
   ```bash
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py update --id <id> --show-in-widget false
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py update --id <id> --status paused
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py delete --id <id>
   ```
3. 每次写入后，CLI 会自动将最新 JSON 镜像到 macOS 原生小组件沙盒目录，并触发 `SubBoard.app --reload-widgets` 刷新桌面小组件。

### 2. 配置小组件主题、语言、默认首卡与自动回弹
当用户说“把小组件换成点阵扣款日历主题”“换成票根登机牌主题”“默认首页显示最近扣费项”“切到英文”“翻卡后 30 秒自动回弹”时：
```bash
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py settings \
  --lang zh \
  --theme stack \
  --front nextDue \
  --auto-reset 20
```
- `--lang`: `zh` | `en`
- `--theme`: `stack`（3D 立体叠卡）| `dotmatrix`（点阵扣款日历）| `boardingpass`（订阅票根）
- `--front`: `total`（总计费用概览）| `nextDue`（最近即将扣费项目）
- `--auto-reset`: 自动回弹秒数（`0` 关闭，常用 `15` / `20` / `30` / `60`）
- `--base-currency`: 基准统计币种（如 `CNY`、`USD`、`HKD` 等）

### 3. 查询订阅清单、开销统计与续费审计
当用户问“我每个月订阅花多少钱”“最近有什么要续费”“帮我审计一下哪些会员可以砍掉”时：

1. 运行统计命令：
   ```bash
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py summary
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py list --sort next_billing
   python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py upcoming --days 14
   ```
2. 如果是**订阅审计 / 省钱优化**：
   - 检查是否存在**同质化重复订阅**（如同时付费多个大模型、多个音乐平台或网盘）
   - 结合 [catalog.md](./references/catalog.md) 给出**年付折扣、家庭组/拼车、联合会员（如 88VIP / 京东 Plus 送视频会员）、替代方案**建议。

### 4. 会员权益对比与选型咨询
当用户问“ChatGPT Plus 和 Claude Pro 选哪个”“88VIP 值不值得开”“国内视频会员怎么买最划算”时：

1. 先阅读 [catalog.md](./references/catalog.md) 获取结构化对比框架与省钱思路。
2. 由于会员价格与权益常有变动，**涉及具体最新价格或近期促销时，务必使用 `search_web` 核实最新官方定价**，不要只凭旧记忆回答。
3. 结合用户已购订阅清单（可先执行 `list` 查看），避免推荐用户已拥有或权益重叠的会员。

### 5. 配置多台 Mac 同步路径（iCloud Drive / 云盘）
当用户想把账本放到 iCloud Drive 或云盘实现多台 Mac 同步时：
```bash
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py config --data-path "$HOME/Library/Mobile Documents/com~apple~CloudDocs/Subscriptions/subscriptions.json"
```
配置后，CLI 仍会在 macOS 上自动维护小组件同步镜像，保证桌面贴片与 WidgetKit 小组件实时更新。

## 回复规范
- 展示开销统计时，同时给出**折合月均花费**和**年度总花费**（统一折算为基准币种，同时保留外币原价）。
- 展示即将续费项时，标出剩余天数（3 天内用醒目提示）。
- 涉及取消/退订建议时，提醒用户检查对应扣款渠道（Apple App Store 订阅、支付宝/微信自动扣费、Stripe/信用卡）。
