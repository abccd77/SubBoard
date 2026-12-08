# SubBoard — Native macOS Liquid Glass Subscription Widget & AI Agent Skill

<p align="center">
  <img src="https://img.shields.io/badge/Platform-macOS%2014%2B%20Only-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14+ Only" />
  <img src="https://img.shields.io/badge/Swift-6.0%20Zero%20Xcode-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6 Zero Xcode" />
  <img src="https://img.shields.io/badge/Agent%20Skill-macOS%20Exclusive-5E5CE6?style=for-the-badge" alt="macOS Exclusive Agent Skill" />
  <img src="https://img.shields.io/badge/License-MIT-30D158?style=for-the-badge" alt="MIT License" />
</p>

<p align="center">
  <strong>Apple-grade macOS 14+ Liquid Glass scroll-wheel desktop stack, official WidgetKit extension, SwiftUI subscription manager, and macOS-dedicated AI Agent Skill.</strong><br/>
  <strong>【macOS 专用】零 Xcode 依赖的 macOS 液态玻璃滚轮叠卡桌面组件 + 原生 WidgetKit 扩展 + AI Agent 订阅管家 Skill。</strong>
</p>

> [!IMPORTANT]
> **macOS 专用（macOS 14.0+ Exclusive）**：本仓库包含的桌面液态玻璃贴片、菜单栏常驻应用、原生 WidgetKit 扩展及配套 `subscription-manager` AI Agent Skill 均面向 **macOS 14.0 (Sonoma) 及以上系统**设计，暂不提供 Windows 桌面端支持。

<p align="center">
  <img src="./docs/images/hero-showcase.png" alt="SubBoard macOS Liquid Glass Desktop Widgets — 3D Stack, Dot-Matrix Calendar, Boarding Pass" width="100%" />
</p>

<p align="center">
  <a href="#中文文档">中文文档</a> ·
  <a href="#安装-ai-agent-skillmacOS-专用">安装 Skill</a> ·
  <a href="#一键编译与安装零-xcode">安装 App</a> ·
  <a href="#architecture--架构设计">架构设计</a> ·
  <a href="#english-documentation">English</a>
</p>

---

## 中文文档

### 核心特性（macOS 14+ 专用）

- **双模式原生桌面小组件体验**：
  - **主推模式 — 无边框透明液态玻璃滚轮叠卡（Desktop Scroll Stack）**：直接悬浮于桌面，支持**鼠标悬停 + 滚轮 / 触控板丝滑弹簧翻卡**、点击任意卡片直达切换、移开自动回弹至默认首卡；关闭主窗口后自动**常驻顶部菜单栏（Menu Bar）**，不占 Dock，桌面贴片持续在线。
  - **官方配套 — macOS 原生 WidgetKit 扩展**：完整支持 Small / Medium / Large 三种尺寸与 macOS 失焦 Vibrant/Accented 渲染模式；内置 **3 套精选主题**——`3D 立体叠卡 (stack)`、`点阵扣款日历 (dotmatrix)`、`订阅票根 (boardingpass)`，支持基于 `AppIntents` 的桌面点击翻卡与自动回弹。
- **苹果风液态玻璃统计仪表盘 & 7 列扣费日历**：
  - 环形分类统计图采用**由快到慢的苹果式减速扫圈动画**与沿弧渐变，支持直接悬停/点击圆环扇区联动筛选、一键切换「月均 / 年度」视角、排行点击直达编辑。
  - 通过 `Window("SubBoard", id: "main")` 严格单窗口复用，点击桌面贴片快捷按钮（`subboard://stats` / `subboard://calendar`）直接激活已有窗口跳转，绝不重复弹窗。

<p align="center">
  <img src="./docs/images/stats-dashboard.png" alt="SubBoard macOS Analytics Dashboard" width="100%" />
</p>

- **32 款国内外主流品牌预设（79 个多档位套餐）& 原生 App 图标**：覆盖 ChatGPT、Claude、Cursor、Gemini、iCloud+、Apple One、Spotify、网易云音乐、QQ 音乐、Netflix、YouTube Premium、哔哩哔哩、爱奇艺、腾讯视频、淘宝 88VIP、京东 Plus、百度网盘、夸克网盘等 32 个品牌 79 个档位，内置 256×256 官方 App Store 图标（`Resources/BrandIcons/`）。
- **9 种币种 & 5 种周期 + 中英双语切换**：每条订阅独立记录原币种（CNY / USD / HKD / EUR / GBP / JPY / TWD / SGD / KRW）与计费周期（月付 / 季付 / 年付 / 周付 / 买断），自动按可编辑汇率折算；App、菜单栏与小组件支持 **简体中文 / English** 一键同步切换。
- **零 Xcode 依赖**：仅需 macOS Command Line Tools (`swiftc`)，一条命令完成编译、AppIntents 元数据生成、签名、安装与系统小组件注册。

---

### 安装 AI Agent Skill（macOS 专用）

本仓库内置 `skills/subscription-manager/`（兼容 Antigravity / Claude Code / Codex / Cursor 等 Agent），支持一句话记账、查账、退订审计与实时联动 macOS 桌面小组件：

```bash
# 方式一：通过 skills CLI 一键全局安装（推荐）
npx skills add abccd77/SubBoard -g -y

# 方式二：手动复制到全局 Skills 目录
git clone https://github.com/abccd77/SubBoard.git
mkdir -p ~/.agents/skills
cp -R SubBoard/skills/subscription-manager ~/.agents/skills/subscription-manager
```

---

### 一键编译与安装（零 Xcode）

环境要求：
- **macOS 14.0 (Sonoma) 或更高版本（仅限 macOS）**
- macOS Command Line Tools（如未安装，运行 `xcode-select --install`）
- Python 3（macOS 自带）

```bash
git clone https://github.com/abccd77/SubBoard.git
cd SubBoard
./build_and_install.sh
```

脚本会自动完成：
1. 编译 `Shared/*.swift` + `App/*.swift` 为 `SubBoard.app`，并打包 `AppIcon.icns` 与 32 个原生 `BrandIcons/*.png`
2. 编译 `Shared/*.swift` + `WidgetExtension/*.swift` 为原生 WidgetKit 扩展 `.appex`，并自动通过 `scripts/gen_appintents_metadata.py` 生成 `Metadata.appintents`
3. 自动检测本机 Apple Development 证书（或回退 Ad-hoc）完成 `codesign` 签名并安装至 `/Applications/SubBoard.app`
4. 通过 `lsregister`、`pluginkit` 注册并同步账本数据

安装完成后：
- 打开 `/Applications/SubBoard.app`：默认开启**液态玻璃滚轮桌面叠卡**与**菜单栏常驻图标**，关闭主窗口后桌面叠卡继续运行。
- 如需添加官方原生 WidgetKit 小组件：在桌面空白处右键 → **编辑小组件（Edit Widgets）** → 搜索 **SubBoard** 添加即可。

---

### CLI 使用示例

```bash
# 初始化示例账本
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py init --sample

# 添加订阅（支持品牌 ID 与是否在小组件显示）
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py add \
  --name "Cursor Pro" \
  --brand cursor \
  --category "AI" \
  --price 20 \
  --currency USD \
  --cycle monthly \
  --next-billing 2026-12-20 \
  --show-in-widget true \
  --channel "Stripe" \
  --note "AI 编程主力"

# 查看月度/年度开销汇总与即将续费提醒
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py summary
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py list --sort next_billing
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py upcoming --days 14

# 调整 App 与桌面小组件设置（语言、主题、默认首卡、自动回弹秒数）
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py settings \
  --lang zh \
  --theme stack \
  --front nextDue \
  --auto-reset 20

# 多台 Mac 通过 iCloud Drive 同步账本
python3 ~/.agents/skills/subscription-manager/scripts/sub_cli.py config \
  --data-path "$HOME/Library/Mobile Documents/com~apple~CloudDocs/Subscriptions/subscriptions.json"
```

---

## Architecture / 架构设计

```mermaid
flowchart LR
    CLI["sub_cli.py\n(macOS CLI & Agent Skill)"]
    Ledger[("~/.subscriptions/subscriptions.json\n(or iCloud Drive)")]
    App["SubBoard.app\n(Menu Bar Resident + Single-Window SwiftUI:\nList / Stats / Calendar / Settings\n+ Liquid Glass Scroll-Wheel Desktop Stack)"]
    Mirror[("Widget Sandbox Mirror\n~/Library/Containers/com.subboard.app.widget/\nData/Documents/subscriptions.json")]
    Widget["SubBoardWidgetExtension.appex\n(Official WidgetKit + AppIntents:\n3D Stack / Dot-Matrix / Boarding Pass)"]

    CLI <--> Ledger
    App <--> Ledger
    CLI -- "sync + --reload-widgets" --> Mirror
    App -- "saveLedger + WidgetCenter.reload" --> Mirror
    Mirror --> Widget
    Widget -- "subboard://stats | subboard://calendar" --> App
```

### 目录结构

```text
SubBoard/
├── Shared/                          # 共享 Swift 6 数据层、多语言、32 品牌/79 档位预设与图标加载
├── App/                             # macOS 原生 SwiftUI 宿主应用与无边框液态玻璃桌面贴片
├── WidgetExtension/                 # macOS 14+ 官方原生 WidgetKit 扩展与 AppIntents
├── Resources/                       # AppIcon.icns 与 32 张 256×256 官方 App 图标
├── docs/images/                     # 项目展示配图
├── scripts/                         # 零 Xcode 构建辅助脚本（AppIntents 元数据/图标生成）
├── skills/subscription-manager/     # macOS 专用 AI Agent Skill 与 Python CLI
│   ├── SKILL.md
│   ├── scripts/sub_cli.py
│   └── references/catalog.md
├── build_and_install.sh             # 零 Xcode 一键编译、签名、安装与注册脚本
├── LICENSE
└── README.md
```

---

## English Documentation

> **Platform Requirement: macOS 14.0+ Only.** SubBoard's Liquid Glass desktop stack, Menu Bar app, WidgetKit extension, and the bundled `subscription-manager` AI Agent Skill are built exclusively for macOS.

### Install Agent Skill (macOS Only)

```bash
npx skills add abccd77/SubBoard -g -y
```

### Build & Install macOS App (Zero Xcode)

```bash
git clone https://github.com/abccd77/SubBoard.git
cd SubBoard
./build_and_install.sh
```

Launch `/Applications/SubBoard.app` to enable the Liquid Glass scroll-wheel desktop stack and Menu Bar controls, or right-click your desktop → **Edit Widgets** → search **SubBoard** to add the native WidgetKit extension.

---

## License

Released under the [MIT License](./LICENSE).
