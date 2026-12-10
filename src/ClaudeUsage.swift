import Cocoa
import Carbon.HIToolbox
import ServiceManagement
import WebKit

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem!
    var menu: NSMenu!
    var timer: Timer?

    // Store state
    var currentPct: String = "..."
    var hasData = false

    // Data-driven usage items: key -> menu item
    var usageItems: [String: NSMenuItem] = [:]
    var rateItems: [String: NSMenuItem] = [:]
    var updatedItem: NSMenuItem!
    var rateLimitItem: NSMenuItem!
    var isRateLimited = false

    // Usage breakdown
    var breakdownPanel: NSPanel?
    /// The load whose finished size the panel is sized to, so the placeholder load is ignored.
    var breakdownNavigation: WKNavigation?
    var spendHistoryPanel: NSPanel?
    var spendLedgerScanInFlight = false

    // Which keys are pinned to the main menu
    var menuReady = false
    var suppressRebuild = false
    var needsMenuRebuild = false
    var pinnedKeys: Set<String> = defaultPinnedKeys {
        didSet {
            UserDefaults.standard.set(Array(pinnedKeys), forKey: "pinnedKeys")
            if menuReady && !suppressRebuild { rebuildMenu() }
        }
    }

    // More submenu items for toggling
    var moreToggleItems: [String: NSMenuItem] = [:]
    var moreMenu: NSMenu!

    // Refresh interval items
    var interval1mItem: NSMenuItem!
    var interval5mItem: NSMenuItem!
    var interval30mItem: NSMenuItem!
    var interval1hItem: NSMenuItem!

    // Notification menu items
    var alert100Item: NSMenuItem!
    var alertLimitItem: NSMenuItem!
    var alarmAfter100Item: NSMenuItem!
    var alarmAfterUsedItem: NSMenuItem!
    var alarmAfterAnyItem: NSMenuItem!
    var alarmOffItem: NSMenuItem!
    var alarmSkipItem: NSMenuItem!

    // Sound menu items
    var soundItems: [NSMenuItem] = []

    // Colors toggle
    var colorsEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(colorsEnabled, forKey: "colorsEnabled")
            colorsItem?.state = colorsEnabled ? .on : .off
        }
    }
    var colorsItem: NSMenuItem!

    // Rate insight toggle
    var rateInsightEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(rateInsightEnabled, forKey: "rateInsightEnabled")
            rateInsightItem?.state = rateInsightEnabled ? .on : .off
            for (_, item) in rateItems { item.isHidden = !rateInsightEnabled }
        }
    }
    var rateInsightItem: NSMenuItem!

    // Always show the Extra row, instead of only once the scoped weekly limit is spent
    var alwaysShowExtraUsageEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(alwaysShowExtraUsageEnabled, forKey: "alwaysShowExtraUsageEnabled")
            alwaysShowExtraUsageItem?.state = alwaysShowExtraUsageEnabled ? .on : .off
        }
    }
    var alwaysShowExtraUsageItem: NSMenuItem!

    // Open at login toggle
    var openAtLoginEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(openAtLoginEnabled, forKey: "openAtLoginEnabled")
            openAtLoginItem?.state = openAtLoginEnabled ? .on : .off
            updateLoginItem()
        }
    }
    var openAtLoginItem: NSMenuItem!

    // Usage source: 0 = Desktop cookies (default), 1 = OAuth API
    var usageSource: Int = 0 {
        didSet {
            UserDefaults.standard.set(usageSource, forKey: "usageSource")
            updateUsageSourceMenu()
        }
    }
    var usageSourceCookiesItem: NSMenuItem!
    var usageSourceOAuthItem: NSMenuItem!

    // Codex usage tracking
    var codexTrackingEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(codexTrackingEnabled, forKey: "codexTrackingEnabled")
            codexTrackingItem?.state = codexTrackingEnabled ? .on : .off
        }
    }
    var codexTrackingItem: NSMenuItem!

    // Whether Codex spend past its limits is estimated and shown, in the menu and the menu bar.
    var showCodexOverage: Bool = true {
        didSet {
            UserDefaults.standard.set(showCodexOverage, forKey: "showCodexOverage")
            showCodexOverageItem?.state = showCodexOverage ? .on : .off
            guard menuReady, showCodexOverage != oldValue else { return }
            if showCodexOverage {
                refreshCodexOverage(lastCodexUsage)
            } else {
                codexOverage = nil
                previousCodexOverageCredits = nil
                codexStatusDisplayMode = .percentage
                codexStatusText = currentCodexStatusText()
                updateCodexExtraItem()
                updateStatusItemTitle()
            }
        }
    }
    var showCodexOverageItem: NSMenuItem!

    // Dollars per Codex credit, used to price the overage estimate.
    var codexCreditPrice: Double = CodexOverageCore.defaultPricePerCredit {
        didSet {
            UserDefaults.standard.set(codexCreditPrice, forKey: "codexCreditPrice")
            updateCodexCreditPriceMenu()
            updateCodexExtraItem()
            if menuReady {
                codexStatusText = currentCodexStatusText()
                updateStatusItemTitle()
            }
        }
    }
    var codexCreditPriceItems: [NSMenuItem] = []

    // Whether the Codex Extra row lists credits beside its dollar estimate.
    var showCodexCredits: Bool = false {
        didSet {
            UserDefaults.standard.set(showCodexCredits, forKey: "showCodexCredits")
            showCodexCreditsItem?.state = showCodexCredits ? .on : .off
            updateCodexExtraItem()
        }
    }
    var showCodexCreditsItem: NSMenuItem!
    var codexCreditPriceCustomItem: NSMenuItem!

    // How far back the Codex Extra row counts overage.
    var codexOveragePeriod: CodexOveragePeriod = .defaultPeriod {
        didSet {
            UserDefaults.standard.set(codexOveragePeriod.rawValue, forKey: "codexOveragePeriod")
            updateCodexOveragePeriodMenu()
            guard menuReady, codexOveragePeriod != oldValue else { return }
            // A longer period holds more credits, which must not read as new spend in the menu bar.
            previousCodexOverageCredits = nil
            refreshCodexOverage(lastCodexUsage)
        }
    }
    var codexOveragePeriodItems: [NSMenuItem] = []

    // Credits Codex drew past its limits in the chosen period, estimated from local sessions,
    // and the Codex reading it was estimated against.
    var codexOverage: CodexOverageEstimate?
    var lastCodexUsage: CodexUsage?

    // Whether a Codex thread sent a request on Fast in the last 15 minutes; tags the Codex header.
    var codexFastActive = false
    var codexHeaderItem: NSMenuItem?

    // Codex's menu bar reading and whether its overage estimate currently owns that text.
    var codexStatusWindow: CodexRateWindow?
    var codexStatusDisplayMode: StatusDisplayMode = .percentage
    var previousCodexStatusUtilization: Double?
    var previousCodexOverageCredits: Double?

    // Cursor usage tracking
    var cursorTrackingEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(cursorTrackingEnabled, forKey: "cursorTrackingEnabled")
            cursorTrackingItem?.state = cursorTrackingEnabled ? .on : .off
        }
    }
    var cursorTrackingItem: NSMenuItem!

    // Opencode usage tracking
    var opencodeTrackingEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(opencodeTrackingEnabled, forKey: "opencodeTrackingEnabled")
            opencodeTrackingItem?.state = opencodeTrackingEnabled ? .on : .off
        }
    }
    var opencodeTrackingItem: NSMenuItem!

    // Whether the last Codex fetch produced usage data.
    var codexAvailable = false

    // Whether the last Cursor fetch produced usage data.
    var cursorAvailable = false

    // Month-to-date opencode spend, and whether the section lists every model or just the top few.
    var opencodeUsage: OpencodeUsage?
    var opencodeExpanded = false

    // Status item text per provider, plus which provider currently owns the status item.
    var claudeStatusText: String?
    var codexStatusText: String?
    var cursorStatusText: String?
    var opencodeStatusText: String?
    var menuBarOwnership: MenuBarOwnership = .claudeDefault

    // Current interval in seconds
    var refreshInterval: TimeInterval = 300 {
        didSet {
            UserDefaults.standard.set(refreshInterval, forKey: "refreshInterval")
            updateIntervalMenu()
            restartTimer()
        }
    }

    // Notification preferences
    var alert100Enabled: Bool = true {
        didSet { UserDefaults.standard.set(alert100Enabled, forKey: "alert100Enabled") }
    }
    var alertLimitEnabled: Bool = true {
        didSet { UserDefaults.standard.set(alertLimitEnabled, forKey: "alertLimitEnabled") }
    }
    // 0=Off, 1=After 100%, 2=After any used, 3=After any session
    var alarmCondition: Int = 0 {
        didSet {
            UserDefaults.standard.set(alarmCondition, forKey: "alarmCondition")
            updateAlarmMenu()
        }
    }
    var alarmSkipIfPrevZero: Bool = false {
        didSet { UserDefaults.standard.set(alarmSkipIfPrevZero, forKey: "alarmSkipIfPrevZero") }
    }
    var selectedSoundName: String = "Tink" {
        didSet {
            UserDefaults.standard.set(selectedSoundName, forKey: "selectedSoundName")
            updateSoundMenu()
        }
    }

    // Local key monitor for menu shortcuts (x, c, r) when menu is open
    var menuKeyMonitor: Any?

    // Global hotkey
    var hotKeyRef: EventHotKeyRef?
    var eventHandlerRef: EventHandlerRef?
    var lastMenuCloseTime: Date = .distantPast
    var hotkeyKeyCode: UInt32 = UInt32(kVK_ANSI_X) // default: X (Cmd+Shift+X)
    var hotkeyModifiers: UInt32 = UInt32(cmdKey | shiftKey) // default: Cmd+Shift
    var hotkeyCurrentItem: NSMenuItem!
    var hotkeyRecordItem: NSMenuItem!
    var hotkeyRemoveItem: NSMenuItem!

    // Transition tracking
    var previousFiveHourUtil: Double = -1
    /// Whether `previousFiveHourUtil` came from the 5-hour window or the weekly fallback.
    var lastClaudeStatusWasSession = true
    var previousExtraUtil: Double = -1
    var previousSpentCredits: Double?
    var lastScopedWeeklyUtilization: Double?
    var lastOverallWeeklyUtilization: Double?
    var statusDisplayMode: StatusDisplayMode = .percentage
    var lastKnownResetDate: Date?
    var lastSessionFinalUtil: Double = 0
    var previousSessionHadUsage: Bool = false
    var alarmIsPlaying: Bool = false
    var alarmCheckTimer: Timer?
    var lastFetchDate: Date?

    // In-app updater (see AppDelegate+Updater.swift)
    let buildSource = BuildSource.current()
    var updateCheckTimer: Timer?
    var latestUpdateHash: String?
    var updateMenuState: UpdateMenuState = .hidden
    var updateItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon
        NSApp.setActivationPolicy(.accessory)

        // Migrate usage history from UserDefaults to persistent file
        migrateUserDefaultsHistory()

        // Load saved preferences
        let ud = UserDefaults.standard
        let savedInterval = ud.double(forKey: "refreshInterval")
        if savedInterval > 0 { refreshInterval = savedInterval }

        if ud.object(forKey: "alert100Enabled") != nil {
            alert100Enabled = ud.object(forKey: "alert100Enabled") as? Bool ?? true
        }
        if ud.object(forKey: "alertLimitEnabled") != nil {
            alertLimitEnabled = ud.object(forKey: "alertLimitEnabled") as? Bool ?? true
        }
        alarmCondition = ud.object(forKey: "alarmCondition") as? Int ?? 0
        if ud.object(forKey: "alarmSkipIfPrevZero") != nil {
            alarmSkipIfPrevZero = ud.object(forKey: "alarmSkipIfPrevZero") as? Bool ?? false
        }
        selectedSoundName = ud.object(forKey: "selectedSoundName") as? String ?? "Tink"
        if ud.object(forKey: "colorsEnabled") != nil {
            colorsEnabled = ud.bool(forKey: "colorsEnabled")
        }
        if ud.object(forKey: "rateInsightEnabled") != nil {
            rateInsightEnabled = ud.bool(forKey: "rateInsightEnabled")
        }
        if ud.object(forKey: "alwaysShowExtraUsageEnabled") != nil {
            alwaysShowExtraUsageEnabled = ud.bool(forKey: "alwaysShowExtraUsageEnabled")
        }
        if ud.object(forKey: "openAtLoginEnabled") != nil {
            openAtLoginEnabled = ud.bool(forKey: "openAtLoginEnabled")
        }
        if ud.object(forKey: "usageSource") != nil {
            usageSource = ud.integer(forKey: "usageSource")
        } else {
            usageSource = 0 // default: Desktop cookies
        }
        if ud.object(forKey: "codexTrackingEnabled") != nil {
            codexTrackingEnabled = ud.bool(forKey: "codexTrackingEnabled")
        }
        if ud.object(forKey: "showCodexOverage") != nil {
            showCodexOverage = ud.bool(forKey: "showCodexOverage")
        }
        if let savedPrice = ud.object(forKey: "codexCreditPrice") as? Double, savedPrice > 0 {
            codexCreditPrice = savedPrice
        }
        if ud.object(forKey: "showCodexCredits") != nil {
            showCodexCredits = ud.bool(forKey: "showCodexCredits")
        }
        if let savedPeriod = ud.string(forKey: "codexOveragePeriod").flatMap(CodexOveragePeriod.init(rawValue:)) {
            codexOveragePeriod = savedPeriod
        }
        if ud.object(forKey: "cursorTrackingEnabled") != nil {
            cursorTrackingEnabled = ud.bool(forKey: "cursorTrackingEnabled")
        }
        if ud.object(forKey: "opencodeTrackingEnabled") != nil {
            opencodeTrackingEnabled = ud.bool(forKey: "opencodeTrackingEnabled")
        }
        menuBarOwnership = loadMenuBarOwnership()

        if let saved = ud.object(forKey: "pinnedKeys") as? [String] {
            // Existing installs predate the Codex category, so pin it once on upgrade.
            var restored = Set(saved)
            if !ud.bool(forKey: "codexPinMigrated") {
                restored.formUnion(codexCategoryKeys)
                ud.set(true, forKey: "codexPinMigrated")
            }
            // Codex gained a session limit window after the first Codex pin migration.
            if !ud.bool(forKey: "codexFiveHourPinMigrated") {
                restored.insert("codex_five_hour")
                ud.set(true, forKey: "codexFiveHourPinMigrated")
            }
            // The Codex overage estimate arrived after both Codex pin migrations.
            if !ud.bool(forKey: "codexExtraPinMigrated") {
                restored.insert(codexExtraKey)
                ud.set(true, forKey: "codexExtraPinMigrated")
            }
            // Existing installs predate the Cursor category, so pin it once on upgrade.
            if !ud.bool(forKey: "cursorPinMigrated") {
                restored.formUnion(cursorCategoryKeys)
                ud.set(true, forKey: "cursorPinMigrated")
            }
            // The API replaced the per-model weekly fields with a single scoped limit.
            if !ud.bool(forKey: "scopedWeeklyPinMigrated") {
                restored.insert(scopedWeeklyKey)
                restored.remove("seven_day_sonnet")
                ud.set(true, forKey: "scopedWeeklyPinMigrated")
            }
            pinnedKeys = restored
        } else {
            ud.set(true, forKey: "codexPinMigrated")
            ud.set(true, forKey: "codexFiveHourPinMigrated")
            ud.set(true, forKey: "codexExtraPinMigrated")
            ud.set(true, forKey: "cursorPinMigrated")
            ud.set(true, forKey: "scopedWeeklyPinMigrated")
        }

        // Create status item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "..."

        // Create usage menu items and rate sub-items for all categories
        for key in allCategoryKeys {
            let label = categoryLabel(for: key)
            let item = NSMenuItem(title: "\(label): ...", action: #selector(noop), keyEquivalent: "")
            item.target = self
            // The scoped weekly row only applies to plans with a per-model weekly limit, and the
            // Codex overage row only to spend past a limit; both stay hidden until a fetch has one.
            item.isHidden = key == scopedWeeklyKey || key == codexExtraKey
            usageItems[key] = item

            // An estimate in dollars has no utilization rate, and Rate Insight would otherwise
            // reveal an empty row beneath it.
            guard key != codexExtraKey else { continue }

            let rateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            rateItem.isEnabled = false
            rateItem.isHidden = true
            rateItems[key] = rateItem
        }
        updatedItem = NSMenuItem(title: "Updated: --", action: nil, keyEquivalent: "")
        rateLimitItem = NSMenuItem(title: "Rate limited. Try again later.", action: nil, keyEquivalent: "")
        rateLimitItem.isEnabled = false
        updateItem = NSMenuItem(title: "", action: #selector(updateItemClicked), keyEquivalent: "")
        updateItem.target = self
        updateItem.isHidden = true

        applyExtraUsageRowVisibility()

        // Build the full menu
        menu = NSMenu()
        menu.delegate = self
        buildMenu()
        menuReady = true

        // Set menu directly for proper display
        statusItem.menu = menu

        // Update checkmarks
        updateIntervalMenu()
        updateNotificationMenu()
        updateAlarmMenu()
        updateSoundMenu()
        updateUsageSourceMenu()

        // Initial fetch
        refresh()

        // Start timer
        restartTimer()
        startUpdateChecks()

        // Load saved hotkey
        if ud.object(forKey: "hotkeyKeyCode") != nil {
            hotkeyKeyCode = UInt32(ud.integer(forKey: "hotkeyKeyCode"))
            hotkeyModifiers = UInt32(ud.integer(forKey: "hotkeyModifiers"))
        }

        // Register global hotkey
        installHotkeyHandler()
        if hotkeyKeyCode != UInt32.max {
            registerGlobalHotkey()
        }

        // Subscribe to sleep/wake notifications
        let wsnc = NSWorkspace.shared.notificationCenter
        wsnc.addObserver(self, selector: #selector(handleSleep), name: NSWorkspace.willSleepNotification, object: nil)
        wsnc.addObserver(self, selector: #selector(handleWake), name: NSWorkspace.didWakeNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(handleSleep), name: NSNotification.Name("com.apple.screenIsLocked"), object: nil)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(handleWake), name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)
    }

    // MARK: - Global Hotkey

    func installHotkeyHandler() {
        var eventType = EventTypeSpec(eventClass: UInt32(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { (_, event, _) -> OSStatus in
            let app = NSApplication.shared.delegate as! AppDelegate
            if Date().timeIntervalSince(app.lastMenuCloseTime) > 0.5 {
                app.showMenu()
            }
            return noErr
        }, 1, &eventType, nil, &eventHandlerRef)
    }

    func registerGlobalHotkey() {
        unregisterGlobalHotkey()
        guard hotkeyKeyCode != UInt32.max else { return }
        let hotKeyID = EventHotKeyID(signature: OSType(0x434C5553), id: 1)
        RegisterEventHotKey(hotkeyKeyCode, hotkeyModifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        updateHotkeyMenu()
    }

    func unregisterGlobalHotkey() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    func saveHotkeyPrefs() {
        UserDefaults.standard.set(Int(hotkeyKeyCode), forKey: "hotkeyKeyCode")
        UserDefaults.standard.set(Int(hotkeyModifiers), forKey: "hotkeyModifiers")
    }

    func updateHotkeyMenu() {
        if hotkeyKeyCode == UInt32.max {
            hotkeyCurrentItem?.title = "Current: None"
            hotkeyRemoveItem?.isEnabled = false
        } else {
            hotkeyCurrentItem?.title = "Current: \(hotkeyDisplayString())"
            hotkeyRemoveItem?.isEnabled = true
        }
    }

    func hotkeyDisplayString() -> String {
        guard hotkeyKeyCode != UInt32.max else { return "None" }
        var parts: [String] = []
        if hotkeyModifiers & UInt32(cmdKey) != 0 { parts.append("Cmd") }
        if hotkeyModifiers & UInt32(shiftKey) != 0 { parts.append("Shift") }
        if hotkeyModifiers & UInt32(optionKey) != 0 { parts.append("Opt") }
        if hotkeyModifiers & UInt32(controlKey) != 0 { parts.append("Ctrl") }
        parts.append(keyCodeToString(hotkeyKeyCode))
        return parts.joined(separator: "+")
    }

    func keyCodeToString(_ keyCode: UInt32) -> String {
        let map: [UInt32: String] = [
            UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C",
            UInt32(kVK_ANSI_D): "D", UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
            UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H", UInt32(kVK_ANSI_I): "I",
            UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
            UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O",
            UInt32(kVK_ANSI_P): "P", UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
            UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T", UInt32(kVK_ANSI_U): "U",
            UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
            UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
            UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2",
            UInt32(kVK_ANSI_3): "3", UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
            UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8",
            UInt32(kVK_ANSI_9): "9",
            UInt32(kVK_F1): "F1", UInt32(kVK_F2): "F2", UInt32(kVK_F3): "F3",
            UInt32(kVK_F4): "F4", UInt32(kVK_F5): "F5", UInt32(kVK_F6): "F6",
            UInt32(kVK_F7): "F7", UInt32(kVK_F8): "F8", UInt32(kVK_F9): "F9",
            UInt32(kVK_F10): "F10", UInt32(kVK_F11): "F11", UInt32(kVK_F12): "F12",
            UInt32(kVK_Space): "Space", UInt32(kVK_Return): "Return",
            UInt32(kVK_Tab): "Tab", UInt32(kVK_Escape): "Esc",
            UInt32(kVK_ANSI_Minus): "-", UInt32(kVK_ANSI_Equal): "=",
            UInt32(kVK_ANSI_LeftBracket): "[", UInt32(kVK_ANSI_RightBracket): "]",
            UInt32(kVK_ANSI_Semicolon): ";", UInt32(kVK_ANSI_Quote): "'",
            UInt32(kVK_ANSI_Comma): ",", UInt32(kVK_ANSI_Period): ".",
            UInt32(kVK_ANSI_Slash): "/", UInt32(kVK_ANSI_Backslash): "\\",
            UInt32(kVK_ANSI_Grave): "`",
        ]
        return map[keyCode] ?? "Key\(keyCode)"
    }

    /// Convert NSEvent modifier flags to Carbon modifier mask
    func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var mods: UInt32 = 0
        if flags.contains(.command) { mods |= UInt32(cmdKey) }
        if flags.contains(.shift) { mods |= UInt32(shiftKey) }
        if flags.contains(.option) { mods |= UInt32(optionKey) }
        if flags.contains(.control) { mods |= UInt32(controlKey) }
        return mods
    }

    func menuWillOpen(_ menu: NSMenu) {
        installMenuKeyMonitor()
    }

    func menuDidClose(_ menu: NSMenu) {
        uninstallMenuKeyMonitor()
        lastMenuCloseTime = Date()
        if !hasData {
            statusItem.button?.title = "..."
        }
    }

    func installMenuKeyMonitor() {
        uninstallMenuKeyMonitor()
        menuKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard mods.isEmpty else { return event }
            switch event.keyCode {
            case UInt16(kVK_ANSI_X):
                self.closeMenu()
                return nil
            case UInt16(kVK_ANSI_C):
                self.copyUsage()
                return nil
            case UInt16(kVK_ANSI_R):
                self.refresh()
                return nil
            default:
                return event
            }
        }
    }

    func uninstallMenuKeyMonitor() {
        if let monitor = menuKeyMonitor {
            NSEvent.removeMonitor(monitor)
            menuKeyMonitor = nil
        }
    }

    @objc func noop() {}

    @objc func closeMenu() {
        menu.cancelTracking()
    }

    func showMenu() {
        guard let button = statusItem.button else { return }
        if needsMenuRebuild {
            rebuildMenu()
            needsMenuRebuild = false
        }
        button.performClick(nil)
    }

    // MARK: - Menu Building

}

