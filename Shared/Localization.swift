import Foundation

public enum L10n {
    private static let zh: [String: String] = [
        // Navigation
        "nav.subscriptions": "账单管理",
        "nav.stats": "统计图表",
        "nav.calendar": "扣费日历",
        "nav.settings": "设置",
        "nav.refreshWidget": "刷新桌面小组件",
        "app.title": "SubBoard",
        "app.subtitle": "桌面订阅管家",

        // Totals & KPIs
        "total.monthly": "月均订阅",
        "total.yearly": "预计年开销",
        "total.activeCount": "生效订阅",
        "total.avgPerSub": "单均月费",
        "total.summary": "总计费用",
        "total.nextDue": "最近即将扣费",
        "total.upcoming": "即将扣费",
        "total.monthlyOutflow": "本月预计扣款",
        "total.dayOutflow": "当日扣款",
        "total.perMonth": "每月",
        "total.perYear": "每年",
        "total.itemsUnit": "项",
        "total.widgetVisible": "小组件展示",

        // Widget
        "widget.title": "订阅看板",
        "widget.description": "在桌面查看订阅总计、即将扣费账单与分类开销。",
        "widget.tapToFlip": "点击翻页",
        "widget.noItems": "暂无订阅项目",
        "widget.addInApp": "在 SubBoard 中添加订阅",
        "widget.nextRenewal": "下次扣费",
        "widget.categoryBreakdown": "分类占比",
        "widget.allSubscriptions": "全部订阅",
        "widget.monthlySpend": "月均支出",
        "widget.swissIndex": "订阅总览",
        "widget.dotBillingDays": "本月扣款日",
        "widget.passHeader": "订阅登机牌",
        "widget.passGate": "下期扣款",
        "widget.passSeat": "周期",
        "tier.select": "选择会员档位",
        "tier.plan": "会员档位",

        // Stats
        "stats.title": "消费统计",
        "stats.categoryDistribution": "分类支出占比",
        "stats.cycleSplit": "计费周期分布",
        "stats.topSubscriptions": "订阅费用排行",
        "stats.monthlyCycle": "按月计费",
        "stats.yearlyCycle": "按年计费",
        "stats.otherCycle": "其他周期",

        // Calendar
        "calendar.title": "扣费日历",
        "calendar.today": "今天",
        "calendar.noChargesOnDay": "当天无计划扣费",
        "calendar.scheduledCharges": "计划扣费项目",
        "calendar.autoRenewOn": "自动续费",
        "calendar.autoRenewOff": "手动续费",
        "calendar.weekdays": "一,二,三,四,五,六,日",

        // Settings
        "settings.title": "偏好设置",
        "settings.language": "界面语言",
        "settings.widgetTheme": "小组件视觉主题",
        "settings.frontMode": "小组件默认首页卡片",
        "settings.autoReset": "翻页后自动回到首页",
        "settings.displayMode": "小组件信息密度",
        "settings.desktopSize": "桌面悬浮叠卡尺寸",
        "settings.baseCurrency": "基准统计货币",
        "settings.exchangeRates": "自定义汇率（兑换人民币）",
        "settings.dataManagement": "数据与同步",
        "settings.openDataFolder": "在访达中打开数据目录",
        "settings.resetSample": "恢复示例数据",
        "settings.autoResetOff": "关闭",

        // Fields & Editor
        "field.name": "订阅名称",
        "field.category": "分类",
        "field.price": "金额",
        "field.currency": "币种",
        "field.cycle": "周期",
        "field.nextBilling": "下次扣费日",
        "field.hasNextBilling": "设置扣费日期",
        "field.autoRenew": "自动续费",
        "field.showInWidget": "在小组件显示",
        "field.channel": "扣费渠道",
        "field.note": "备注",
        "field.status": "状态",
        "field.customColor": "自定义主题色",
        "field.customIcon": "自定义图标 (SF Symbol)",
        "field.searchPresets": "搜索热门应用（如 ChatGPT、网易云、iCloud…）",
        "field.presetLibrary": "热门应用预设库",
        "field.customDetails": "账单详情",
        "field.allCategories": "全部",

        // Actions
        "action.add": "添加订阅",
        "action.edit": "编辑",
        "action.delete": "删除",
        "action.save": "保存",
        "action.cancel": "取消",
        "action.import": "导入 JSON",
        "action.export": "导出 JSON",
        "action.viewCalendar": "查看扣费日历",
        "action.viewStats": "查看统计图表",
        "action.addTitle": "添加新订阅",
        "action.editTitle": "编辑订阅",

        // Status
        "status.active": "生效中",
        "status.paused": "已暂停",
        "status.cancelled": "已取消",

        // Empty states
        "empty.subscriptions": "还没有订阅记录，点击右上角添加你的第一项订阅。",
        "empty.search": "没有匹配的预设应用，可直接在下方自定义填写。"
    ]

    private static let en: [String: String] = [
        // Navigation
        "nav.subscriptions": "Subscriptions",
        "nav.stats": "Statistics",
        "nav.calendar": "Calendar",
        "nav.settings": "Settings",
        "nav.refreshWidget": "Refresh Widget",
        "app.title": "SubBoard",
        "app.subtitle": "Subscription Manager",

        // Totals & KPIs
        "total.monthly": "Monthly Spend",
        "total.yearly": "Yearly Total",
        "total.activeCount": "Active Subs",
        "total.avgPerSub": "Avg / Sub",
        "total.summary": "Total Spend",
        "total.nextDue": "Next Upcoming Charge",
        "total.upcoming": "Upcoming",
        "total.monthlyOutflow": "Monthly Outflow",
        "total.dayOutflow": "Day Total",
        "total.perMonth": "/ mo",
        "total.perYear": "/ yr",
        "total.itemsUnit": "active",
        "total.widgetVisible": "In Widget",

        // Widget
        "widget.title": "SubBoard",
        "widget.description": "Track subscription spend, upcoming charges, and category breakdown on your desktop.",
        "widget.tapToFlip": "Click to flip",
        "widget.noItems": "No Subscriptions",
        "widget.addInApp": "Add subscriptions in SubBoard",
        "widget.nextRenewal": "Next due",
        "widget.categoryBreakdown": "Categories",
        "widget.allSubscriptions": "All Subscriptions",
        "widget.monthlySpend": "Monthly Spend",
        "widget.swissIndex": "SUBSCRIPTION INDEX",
        "widget.dotBillingDays": "BILLING DAYS",
        "widget.passHeader": "SUB PASS",
        "widget.passGate": "NEXT GATE",
        "widget.passSeat": "CYCLE",
        "tier.select": "Select Plan Tier",
        "tier.plan": "Plan Tier",

        // Stats
        "stats.title": "Spending Statistics",
        "stats.categoryDistribution": "Category Breakdown",
        "stats.cycleSplit": "Billing Cycle Split",
        "stats.topSubscriptions": "Top Subscriptions",
        "stats.monthlyCycle": "Monthly",
        "stats.yearlyCycle": "Yearly",
        "stats.otherCycle": "Other",

        // Calendar
        "calendar.title": "Billing Calendar",
        "calendar.today": "Today",
        "calendar.noChargesOnDay": "No scheduled charges on this day",
        "calendar.scheduledCharges": "Scheduled Charges",
        "calendar.autoRenewOn": "Auto-renew",
        "calendar.autoRenewOff": "Manual",
        "calendar.weekdays": "Mon,Tue,Wed,Thu,Fri,Sat,Sun",

        // Settings
        "settings.title": "Settings",
        "settings.language": "Language",
        "settings.widgetTheme": "Widget Theme",
        "settings.frontMode": "Default Front Card",
        "settings.autoReset": "Auto-Reset Flip Timer",
        "settings.displayMode": "Widget Display Mode",
        "settings.desktopSize": "Desktop Stack Size",
        "settings.baseCurrency": "Base Currency",
        "settings.exchangeRates": "Exchange Rates (to CNY)",
        "settings.dataManagement": "Data & Sync",
        "settings.openDataFolder": "Reveal Data Folder in Finder",
        "settings.resetSample": "Reset to Sample Data",
        "settings.autoResetOff": "Off",

        // Fields & Editor
        "field.name": "Name",
        "field.category": "Category",
        "field.price": "Price",
        "field.currency": "Currency",
        "field.cycle": "Billing Cycle",
        "field.nextBilling": "Next Billing Date",
        "field.hasNextBilling": "Set billing date",
        "field.autoRenew": "Auto-Renew",
        "field.showInWidget": "Show in Widget",
        "field.channel": "Payment Channel",
        "field.note": "Notes",
        "field.status": "Status",
        "field.customColor": "Custom Accent Color",
        "field.customIcon": "Custom Icon (SF Symbol)",
        "field.searchPresets": "Search popular apps (ChatGPT, Spotify, iCloud…)",
        "field.presetLibrary": "Preset App Library",
        "field.customDetails": "Subscription Details",
        "field.allCategories": "All",

        // Actions
        "action.add": "Add Subscription",
        "action.edit": "Edit",
        "action.delete": "Delete",
        "action.save": "Save",
        "action.cancel": "Cancel",
        "action.import": "Import JSON",
        "action.export": "Export JSON",
        "action.viewCalendar": "Open Billing Calendar",
        "action.viewStats": "Open Statistics",
        "action.addTitle": "New Subscription",
        "action.editTitle": "Edit Subscription",

        // Status
        "status.active": "Active",
        "status.paused": "Paused",
        "status.cancelled": "Cancelled",

        // Empty states
        "empty.subscriptions": "No subscriptions yet. Click Add to track your first subscription.",
        "empty.search": "No matching presets. You can still enter custom details below."
    ]

    public static func isChinese(_ lang: String) -> Bool {
        lang.lowercased().hasPrefix("zh")
    }

    public static func t(_ key: String, lang: String) -> String {
        if isChinese(lang) {
            return zh[key] ?? en[key] ?? key
        } else {
            return en[key] ?? zh[key] ?? key
        }
    }

    public static func cycleLabel(_ cycle: BillingCycle, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch cycle {
        case .monthly: return zhMode ? "按月" : "Monthly"
        case .quarterly: return zhMode ? "按季" : "Quarterly"
        case .yearly: return zhMode ? "按年" : "Yearly"
        case .weekly: return zhMode ? "按周" : "Weekly"
        case .lifetime: return zhMode ? "买断" : "Lifetime"
        }
    }

    public static func cycleShortSuffix(_ cycle: BillingCycle, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch cycle {
        case .monthly: return zhMode ? "/月" : "/mo"
        case .quarterly: return zhMode ? "/季" : "/qtr"
        case .yearly: return zhMode ? "/年" : "/yr"
        case .weekly: return zhMode ? "/周" : "/wk"
        case .lifetime: return zhMode ? " 买断" : " once"
        }
    }

    public static func categoryLabel(_ category: String, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch category.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "AI", "AI与效率": return zhMode ? "AI 与效率" : "AI"
        case "Music", "音乐": return zhMode ? "音乐" : "Music"
        case "Video", "影音娱乐", "视频": return zhMode ? "影音视频" : "Video"
        case "Apple", "苹果生态": return zhMode ? "Apple 服务" : "Apple"
        case "Cloud", "云服务", "云服务与开发": return zhMode ? "云存储" : "Cloud"
        case "Shopping", "购物生活", "电商生活": return zhMode ? "购物生活" : "Shopping"
        case "Dev", "开发与设计": return zhMode ? "开发设计" : "Dev"
        case "Social", "社交", "社交社区": return zhMode ? "社交社区" : "Social"
        case "Gaming", "游戏": return zhMode ? "游戏" : "Gaming"
        case "Other", "其他": return zhMode ? "其他" : "Other"
        default: return category
        }
    }

    public static func themeLabel(_ theme: WidgetTheme, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch theme {
        case .stack: return zhMode ? "3D 立体叠卡" : "3D Card Stack"
        case .dotmatrix: return zhMode ? "点阵扣款日历" : "Dot-Matrix Calendar"
        case .boardingpass: return zhMode ? "订阅登机牌" : "Boarding Pass"
        }
    }

    public static func themeSubtitle(_ theme: WidgetTheme, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch theme {
        case .stack: return zhMode ? "点击直接翻卡，3D 光影品牌叠卡" : "Interactive 3D lit brand card stack"
        case .dotmatrix: return zhMode ? "高对比点阵月历，扣款日品牌点亮" : "High-contrast 31-day glowing dot calendar"
        case .boardingpass: return zhMode ? "航空票根撕裂线与下期登机门" : "Airline ticket cutout & renewal gate"
        }
    }

    public static func frontModeLabel(_ mode: DefaultFrontMode, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch mode {
        case .total: return zhMode ? "总计费用 (Total Summary)" : "Total Summary"
        case .nextDue: return zhMode ? "最近即将扣费项目 (Next Due)" : "Next Upcoming Charge"
        }
    }

    public static func displayModeLabel(_ mode: WidgetDisplayMode, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch mode {
        case .compact: return zhMode ? "简洁" : "Compact"
        case .detailed: return zhMode ? "详细" : "Detailed"
        }
    }

    public static func desktopSizeLabel(_ size: DesktopWidgetSize, lang: String) -> String {
        let zhMode = isChinese(lang)
        switch size {
        case .small: return zhMode ? "小" : "Small"
        case .medium: return zhMode ? "中" : "Medium"
        case .large: return zhMode ? "大" : "Large"
        }
    }

    public static func autoResetLabel(seconds: Int, lang: String) -> String {
        if seconds <= 0 {
            return t("settings.autoResetOff", lang: lang)
        }
        return isChinese(lang) ? "\(seconds) 秒" : "\(seconds)s"
    }

    public static func dueBadge(days: Int?, lang: String) -> String {
        let zhMode = isChinese(lang)
        guard let days else {
            return zhMode ? "无日期" : "No date"
        }
        if days == 0 {
            return zhMode ? "今天扣费" : "Due today"
        } else if days == 1 {
            return zhMode ? "明天扣费" : "Tomorrow"
        } else if days > 1 {
            return zhMode ? "\(days)天后" : "In \(days)d"
        } else {
            let overdue = abs(days)
            return zhMode ? "已过\(overdue)天" : "\(overdue)d ago"
        }
    }

    public static func monthYearTitle(year: Int, month: Int, lang: String) -> String {
        if isChinese(lang) {
            return "\(year)年 \(month)月"
        }
        let cal = Calendar.current
        if let date = cal.date(from: DateComponents(year: year, month: month, day: 1)) {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: date)
        }
        return "\(year)-\(String(format: "%02d", month))"
    }

    public static func weekdayHeaders(lang: String) -> [String] {
        t("calendar.weekdays", lang: lang).split(separator: ",").map(String.init)
    }
}
