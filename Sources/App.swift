/**
 * @see https://developer.apple.com/documentation/swiftui/app
 * @see https://developer.apple.com/documentation/swiftui/imagerenderer
 * @see https://developer.apple.com/documentation/corelocation/cllocationmanager
 * @see https://developer.apple.com/documentation/appkit/nsapplication/occlusionstate-swift.property
 * @see https://developer.apple.com/documentation/foundation/timer/tolerance
 * @see https://developer.apple.com/documentation/servicemanagement/smappservice
 * @see https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldterminateafterlastwindowclosed(_:)
 * @see https://developer.apple.com/documentation/foundation/operationqueue/maxconcurrentoperationcount
 * @see https://github.com/SDWebImage/SDWebImage/blob/HEAD/SDWebImage/Core/SDWebImageDownloader.m
 * @see https://tailwindcss.com/docs/colors
 */
import CoreLocation
import ServiceManagement
import SwiftUI

/** Purpose of a section, which sets its mark. */
enum Purpose {
    /** Answers whether all is well. */
    case health
    /** Informs and advises. */
    case advice
    /** Shows what takes the disk. */
    case space
}

/** Section of the window with the function that collects it. */
struct SectionKind {
    let name: Phrase
    let purpose: Purpose
    let collect: () -> Report
    /** Sets the section and the ones after it apart from the sections before it. */
    var startsGroup = false
    /** Reads many files, so it runs after the quick sections. */
    var isHeavy = false
    /** Measures the load, so it runs after all other sections. */
    var isLast = false
    /** Label of the button that starts the section, when it does not start by itself. */
    var buttonPhrase: Phrase?
    /** Address of the page of the macOS settings where the user changes what the rows show. */
    var settings: String?
    /** Name of that page for the first line of the section. */
    var settingsPhrase: Phrase?
    /** Draws the values of the rows with digits of equal width. The sections about the disk do it anyway. */
    var hasEqualDigits = false
    /** Tells that the sidebar shows a size or a number of items. The overview and the sections about the network have none. */
    var hasNumber = true
    /** Name of the file with the icon. */
    var icon: String {
        name.en.lowercased().replacingOccurrences(of: " ", with: "-").replacingOccurrences(of: "_", with: "-")
    }
    /** Title in the current language. */
    var title: String {
        name.text
    }
    /** Tells that a button starts the section. */
    var isManual: Bool {
        buttonPhrase != nil
    }
    /** Tells that the section holds the files that the cleaning deletes. */
    var isCleanable: Bool {
        [cachesPhrase.en, cleanablePhrase.en, buildsPhrase.en].contains(name.en)
    }
    /** Seconds between two automatic checks. */
    var interval: Double {
        purpose == .space ? diskInterval : quickInterval
    }
}

/** Seconds between the checks of the sections that read little. */
let quickInterval = 120.0

/** Seconds between the checks of the sections that read the disk. */
let diskInterval = 3600.0

/** Seconds between the searches for sections whose check is due. */
let timerInterval = 30.0

/** Seconds that a browser gets to open its windows or to quit. */
private let browserDelay = 3.0

/** Title of the section whose size is marked on the disk bar. */
let cleanablePhrase = Phrase("Junk files", "Часовыя файлы", "Временные файлы")

/** Title of the section with the caches, which the cleaning deletes too. */
let cachesPhrase = Phrase("Caches", "Кэшы", "Кеши")

/** Title of the section with the deleted files. */
let trashPhrase = Phrase("Trash", "Сметніца", "Корзина")

/** Title of the section with the builds, which the cleaning deletes too. */
let buildsPhrase = Phrase("Project builds", "Зборкі праектаў", "Сборки проектов")

/** Largest height of a snapshot in pixels that the renderer can draw. */
let pictureHeight = 16000.0

/** Sections in the order of display. */
let sections = [
    SectionKind(name: Phrase("Overview", "Агляд", "Обзор"), purpose: .health, collect: collectMac, hasNumber: false),
    SectionKind(name: Phrase("Network", "Сетка", "Сеть"), purpose: .advice, collect: collectNetwork, startsGroup: true, hasNumber: false),
    SectionKind(name: Phrase("Wi-Fi", "Wi-Fi", "Wi-Fi"), purpose: .health, collect: collectWifi, hasNumber: false),
    SectionKind(name: Phrase("VPN", "VPN", "VPN"), purpose: .advice, collect: collectVpn, settings: "x-apple.systempreferences:com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension", settingsPhrase: Phrase("VPN in macOS", "VPN у macOS", "VPN в macOS"), hasNumber: false),
    SectionKind(name: Phrase("Large files", "Вялікія файлы", "Большие файлы"), purpose: .space, collect: collectLargeFiles, startsGroup: true),
    SectionKind(name: Phrase("Downloads", "Загрузкі", "Загрузки"), purpose: .space, collect: collectDownloads),
    SectionKind(name: trashPhrase, purpose: .space, collect: collectTrash),
    SectionKind(name: Phrase("Apps", "Праграмы", "Программы"), purpose: .space, collect: collectApplications, isHeavy: true),
    SectionKind(name: Phrase("Leftovers", "Рэшткі праграм", "Остатки программ"), purpose: .space, collect: collectLeftovers, isHeavy: true),
    SectionKind(name: cachesPhrase, purpose: .space, collect: collectCaches, isHeavy: true),
    SectionKind(name: cleanablePhrase, purpose: .space, collect: collectCleanable, isHeavy: true),
    SectionKind(name: Phrase("Device backups", "Копіі прылад", "Копии устройств"), purpose: .space, collect: collectBackups, isHeavy: true),
    SectionKind(name: Phrase("Attachments", "Укладанні", "Вложения"), purpose: .space, collect: collectAttachments, isHeavy: true),
    SectionKind(name: Phrase("Snapshots", "Здымкі дыска", "Снимки диска"), purpose: .space, collect: collectSnapshots),
    SectionKind(name: Phrase("Duplicates", "Дублікаты", "Дубликаты"), purpose: .space, collect: collectDuplicates, isHeavy: true, buttonPhrase: Phrase("Find", "Знайсці", "Найти")),
    SectionKind(name: buildsPhrase, purpose: .space, collect: collectBuilds, startsGroup: true, isHeavy: true),
    SectionKind(name: Phrase("Docker images", "Вобразы Docker", "Образы Docker"), purpose: .space, collect: collectDocker),
    SectionKind(name: Phrase("Xcode files", "Файлы Xcode", "Файлы Xcode"), purpose: .space, collect: collectXcode, isHeavy: true),
    SectionKind(name: Phrase("Processes", "Працэсы", "Процессы"), purpose: .advice, collect: collectProcesses, startsGroup: true, isLast: true, hasEqualDigits: true),
    SectionKind(name: Phrase("Browser tabs", "Укладкі браўзера", "Вкладки браузера"), purpose: .advice, collect: collectTabs),
    SectionKind(name: Phrase("Browser extensions", "Пашырэнні браўзераў", "Расширения браузеров"), purpose: .advice, collect: collectExtensions),
    SectionKind(name: Phrase("Startup apps", "Аўтазапуск", "Автозапуск"), purpose: .advice, collect: collectStartup, settings: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension", settingsPhrase: Phrase("Login items in macOS", "Аб’екты ўваходу macOS", "Объекты входа macOS")),
    SectionKind(name: Phrase("System tasks", "Сістэмныя задачы", "Системные задачи"), purpose: .health, collect: collectBackground),
    SectionKind(name: Phrase("Malware", "Шкодныя праграмы", "Вредоносные программы"), purpose: .health, collect: collectThreats, startsGroup: true),
]

/** Question that the window asks before an action. */
enum Question: Identifiable {
    case clean
    /** Work in the background for the chosen rule. */
    case background(Schedule)
    /** Return to the state before the first launch. */
    case reset
    /** Removal of an item, whether its app is running and has to quit first, and the data that can go with it. */
    case removal(Removal, isRunning: Bool, data: AppData?)
    /** Deletion of files forever. */
    case erasure(Erasure)
    /** Tells that a deletion has left something. */
    case erasureFailure(Erasure)
    /** End of a process by force, after it has not quit by itself. */
    case forcing(ProcessTarget)
    /** Tells that a process runs even after it was forced to quit. */
    case stillRunning(ProcessTarget)
    /** Removal of a program from the startup. */
    case startup(StartupProgram)
    /** Reason why the startup of a program was not changed. */
    case startupFailure(StartupProgram, StartupFailure)
    /** Reason why an item was not removed. */
    case failure(Removal, RemovalFailure)

    var id: String {
        switch self {
        case .clean: return "clean"
        case .background: return "background"
        case .reset: return "reset"
        case .removal: return "removal"
        case .erasure: return "erasure"
        case .erasureFailure: return "erasureFailure"
        case .failure: return "failure"
        case .forcing: return "forcing"
        case .stillRunning: return "stillRunning"
        case .startup: return "startup"
        case .startupFailure: return "startupFailure"
        }
    }
}

/** Reports of all sections and the location permission that Wi-Fi needs. */
final class Model: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var reports: [Int: Report] = [:]
    /** Sections that are being collected. */
    @Published var loading = Set<Int>()
    /** Times when the sections were last collected. */
    @Published var checked: [Int: Date] = [:]
    /** Sections that are being collected, with or without a sign in the window. */
    private var running = Set<Int>()
    /** Sections to collect once more when their check ends. */
    private var stale = Set<Int>()
    /** Sections to collect every time the user returns to the window, because the user changes their data in the settings. */
    private var followed = Set<Int>()
    /** Keys of the items that the cleaning skips. */
    @Published private(set) var excluded = excludedKeys()
    /** Rule of the automatic cleaning. */
    @Published private(set) var schedule = Schedule(rawValue: UserDefaults.standard.string(forKey: "schedule") ?? "") ?? .never
    @Published var question: Question?
    /** Shows the list of the cleaning rules. */
    @Published var isChoosingRule = false
    /** Title of the row whose process is explained. */
    @Published var explained: String?
    /** Remaining steps of the access wizard, the current one first. */
    @Published var steps: [Access] = []
    /** Number of all steps of the open wizard. */
    @Published private(set) var stepCount = 0
    /** Tells that macOS waits for the answer of the user. */
    @Published private(set) var isRequesting = false
    @Published var isCleaning = false {
        didSet {
            Model.isCleaningNow = isCleaning
        }
    }
    /** Paths that are being moved to the Trash. */
    @Published var removing = Set<String>()
    /** Processes that have been asked to end. */
    @Published var ending = Set<pid_t>()
    /** Key of the program whose startup is being changed. */
    @Published var changing: String?
    /** Tabs that are being closed. */
    @Published var closing: [TabTarget] = []
    /** Tells that the open tabs are being read for a comparison with the list. */
    var isComparingTabs = false
    /** Sections to collect again when the user returns from the browser. */
    var awaited = Set<Int>()
    /** Tells the delegate of the app that files are being deleted. */
    private(set) static var isCleaningNow = false
    /** Tells that the window was closed during the cleaning and nothing else keeps the app running. */
    private var closesAfterCleaning: Bool {
        schedule == .never && !Updates.shared.isUpdating && !NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
    }
    /** Time and result of the last cleaning. */
    @Published var cleaned: (date: Date, size: Int64)? = {
        guard let date = UserDefaults.standard.object(forKey: "cleanedAt") as? Date else {
            return nil
        }
        return (date, Int64(UserDefaults.standard.integer(forKey: "cleanedSize")))
    }()
    /** Tells that the cleaning already ran since the last input of the user. */
    private var isIdleCleaned = false
    private let meter = LoadMeter()
    /** Tells that the Mac was busy when the timer fired last. */
    private var isBusy = false
    /** Tells that the user has not accepted the current version of the agreement. */
    @Published private(set) var needsAgreement = Agreement.accepted < Agreement.current.version
    /** Language of the window. */
    @Published private(set) var language = Language.current
    /** Sections that carry out the button of their report. */
    @Published var acting = Set<Int>()
    /** Section that the window shows. A picture can show another one by its English title. */
    @Published var selected = sections.firstIndex { $0.name.en == UserDefaults.standard.string(forKey: "open") } ?? 0
    /** Title of the row that the search has found. */
    @Published var found: String?
    /** Text of the search. */
    @Published var search = UserDefaults.standard.string(forKey: "search") ?? ""
    /** Shows the menu above the version. */
    @Published var isMenuOpen = false
    @Published var hasAccess = hasFullAccess()
    /** Turns true after the user opens the settings, because the permission may need a restart. */
    @Published var needsRestart = false
    private let location = CLLocationManager()
    /** Runs the checks and the cleaning one by one, so the app never loads the Mac with several of them at once. */
    let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .utility
        return queue
    }()

    override init() {
        super.init()
        // The load is counted from here, so the first measurement is ready together with the window.
        _ = SystemLoad.shared
        if !needsAgreement {
            if UserDefaults.standard.object(forKey: "accessWizard") == nil {
                Access.asked = [Access.downloads.rawValue, Access.startup.rawValue]
                UserDefaults.standard.set(true, forKey: "accessWizard")
            }
            start()
        }
    }

    /** Saves the acceptance of the agreement and starts the work of the app. */
    func acceptAgreement() {
        guard needsAgreement else {
            return
        }
        UserDefaults.standard.set(Agreement.current.version, forKey: "agreement")
        if UserDefaults.standard.object(forKey: "accessWizard") == nil {
            UserDefaults.standard.set(false, forKey: "accessWizard")
        }
        needsAgreement = false
        start()
    }

    /** Opens the access wizard with the given steps. */
    func openSteps(_ steps: [Access]) {
        stepCount = steps.count
        self.steps = steps
        if steps.isEmpty {
            UserDefaults.standard.set(true, forKey: "accessWizard")
        }
    }

    /** Goes to the next step whose permission has no answer yet, or closes the wizard. */
    func nextStep() {
        let rest = steps.dropFirst()
        if let index = rest.firstIndex(where: { !$0.isDecided }) {
            steps = Array(rest[index...])
        } else {
            finishSteps()
        }
    }

    /** Closes the access wizard and does not open it again by itself. */
    func finishSteps() {
        steps = []
        UserDefaults.standard.set(true, forKey: "accessWizard")
    }

    /**
     * Shows the request of macOS for the current step.
     *
     * - opens the settings for the full disk access
     * - waits for the answer in the background
     * - collects the section of the permission and goes to the next step
     */
    func requestAccess() {
        guard let access = steps.first, !isRequesting else {
            return
        }
        guard access != .disk else {
            openAccessSettings()
            return
        }
        isRequesting = true
        if access == .location {
            location.requestWhenInUseAuthorization()
            DispatchQueue.main.asyncAfter(deadline: .now() + locationTimeout) {
                if self.isRequesting, self.steps.first == .location {
                    self.finishRequest(.location)
                }
            }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            access.request()
            DispatchQueue.main.async { self.finishRequest(access) }
        }
    }

    /** Collects the sections of an answered permission and goes to the next step. */
    private func finishRequest(_ access: Access) {
        isRequesting = false
        for index in sections.indices where sections[index].name.en == access.section || reports[index]?.access == access {
            reload(index)
        }
        if steps.first == access {
            nextStep()
        }
    }

    /**
     * Starts the work of the app after the acceptance of the agreement.
     *
     * - follows the activity and the visibility of the window
     * - starts the timer and the first checks
     * - opens the access wizard until the user has gone through it
     */
    private func start() {
        location.delegate = self
        Updates.shared.start { Model.isCleaningNow }
        NotificationCenter.default.addObserver(
            self, selector: #selector(checkAccess), name: NSApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshDue), name: NSApplication.didChangeOcclusionStateNotification, object: nil)
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(followBrowser), name: name, object: nil)
        }
        let timer = Timer(timeInterval: timerInterval, target: self, selector: #selector(runDue), userInfo: nil, repeats: true)
        timer.tolerance = timerInterval / 3
        RunLoop.main.add(timer, forMode: .common)
        let tabTimer = Timer(timeInterval: tabInterval, target: self, selector: #selector(compareTabs), userInfo: nil, repeats: true)
        tabTimer.tolerance = tabInterval / 5
        RunLoop.main.add(tabTimer, forMode: .common)
        if let title = UserDefaults.standard.string(forKey: "press"), let index = sections.firstIndex(where: { $0.name.en == title }) {
            load(index, pressing: true)
        }
        if UserDefaults.standard.string(forKey: "snapshot") != nil {
            refresh()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.refreshDue()
                if !UserDefaults.standard.bool(forKey: "accessWizard") {
                    DispatchQueue.global(qos: .userInitiated).async {
                        let steps = Access.undecided
                        DispatchQueue.main.async { self.openSteps(steps) }
                    }
                }
            }
        }
    }

    /** Collects the browser tabs again when a browser has opened or closed, once it has had time to do so. */
    @objc private func followBrowser(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        guard ["com.google.Chrome", "com.apple.Safari"].contains(app?.bundleIdentifier) else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + browserDelay) {
            self.tabSection.map(self.reload)
        }
    }

    /**
     * Checks the permissions again when the user returns to the window.
     *
     * - collects the incomplete sections, the followed sections and the processes again
     * - collects the extensions again after their page was opened in the browser
     * - collects every section when the full disk access appears
     */
    @objc private func checkAccess() {
        refreshDue()
        for (index, report) in reports where report.isIncomplete {
            load(index)
        }
        followed.forEach(reload)
        awaited.forEach(reload)
        awaited = []
        sections.indices.filter { sections[$0].isLast && reports[$0] != nil }.forEach(reload)
        guard !hasAccess, hasFullAccess() else {
            return
        }
        hasAccess = true
        if steps.first == .disk {
            nextStep()
        }
        refresh()
    }

    /**
     * Changes the language of the window.
     *
     * - saves the language
     * - drops the reports, because their texts are in the previous language
     * - collects the sections that start by themselves
     */
    func choose(_ language: Language) {
        guard language != self.language else {
            return
        }
        Language.current = language
        UserDefaults.standard.set(language.rawValue, forKey: "language")
        self.language = language
        guard !needsAgreement else {
            return
        }
        reports = [:]
        checked = [:]
        stale = running
        loading.formUnion(running)
        refresh()
    }

    /** Opens the list of applications with full disk access in the settings. */
    func openAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
            needsRestart = true
        }
    }

    /** Opens the page of the settings for a section and follows the section from then on. */
    func openSettings(for index: Int) {
        if let url = sections[index].settings.flatMap({ URL(string: $0) }) {
            NSWorkspace.shared.open(url)
            followed.insert(index)
        }
    }

    /** Starts a new copy of the app and quits this one, without the access wizard after that, unless an update is being installed. */
    func restart() {
        guard !Updates.shared.isInstalling else {
            return
        }
        UserDefaults.standard.set(true, forKey: "accessWizard")
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            if error == nil {
                DispatchQueue.main.async { NSApp.terminate(nil) }
            }
        }
    }

    /** Collects every section that starts by itself. */
    func refresh() {
        for index in sections.indices where !sections[index].isManual {
            load(index)
        }
    }

    /**
     * Collects the sections whose interval has passed.
     *
     * - stops when no part of the window is visible
     * - skips the sections that a button starts
     * - repeats a check only when the Mac is not busy
     */
    @objc private func refreshDue() {
        guard NSApp.occlusionState.contains(.visible) else {
            return
        }
        for index in sections.indices where !sections[index].isManual {
            guard let date = checked[index] else {
                load(index)
                continue
            }
            if !isBusy, Date().timeIntervalSince(date) >= sections[index].interval {
                load(index, isSilent: true)
            }
        }
    }

    /**
     * Runs the work of the timer.
     *
     * - measures the load of the Mac
     * - starts the cleaning when its rule allows it and the Mac is not busy
     * - collects the sections whose interval has passed
     */
    @objc private func runDue() {
        isBusy = meter.isBusy()
        let isIdle = secondsWithoutInput() >= idleTime
        if !isIdle {
            isIdleCleaned = false
        }
        let isDue: Bool
        switch schedule {
        case .never: isDue = false
        case .idle: isDue = isIdle && !isIdleCleaned
        case .daily: isDue = !(cleaned.map { Calendar.current.isDateInToday($0.date) } ?? false)
        }
        if isDue, !isBusy {
            isIdleCleaned = isIdle
            startCleaning()
        }
        refreshDue()
    }

    /**
     * Deletes the chosen files, or without a choice those of the automatic cleaning, and measures the disk again.
     *
     * - works on the queue of the checks
     * - does nothing while an update is being installed
     * - checks the load of the Mac once more before an automatic cleaning
     * - stops the cleaning of the idle Mac when the user returns
     */
    func startCleaning(_ chosen: CleanOrder? = nil) {
        let isAutomatic = chosen == nil
        guard !isCleaning, !Updates.shared.isInstalling else {
            return
        }
        let needsIdle = isAutomatic && schedule == .idle
        isCleaning = true
        queue.addOperation {
            if isAutomatic {
                let meter = LoadMeter()
                Thread.sleep(forTimeInterval: 2)
                guard !meter.isBusy(), !needsIdle || secondsWithoutInput() >= idleTime else {
                    DispatchQueue.main.async { self.isCleaning = false }
                    return
                }
            }
            let order = chosen ?? .automatic(withLeftovers: UserDefaults.standard.bool(forKey: "cleansLeftovers"))
            let size = clean(order) { !needsIdle || secondsWithoutInput() >= idleTime }
            DispatchQueue.main.async {
                self.cleaned = (Date(), size)
                UserDefaults.standard.set(Date(), forKey: "cleanedAt")
                UserDefaults.standard.set(Int(size), forKey: "cleanedSize")
                self.isCleaning = false
                let changed = Set(CleanPart.allCases.filter { $0 != .duplicates || order.removals.contains { if case .file(.copies) = $0.kind { return true } else { return false } } }.map(\.section))
                for index in sections.indices where index == 0 || changed.contains(index) {
                    self.reload(index)
                }
                if self.closesAfterCleaning {
                    NSApp.terminate(nil)
                }
            }
        }
    }

    /**
     * Excludes the items of a row from the cleaning, or returns them.
     *
     * - returns an item together with every key that protects it
     * - saves the keys
     * - collects the section and the cleanable files again
     */
    func toggleExclusion(_ row: Row, in index: Int) {
        if row.isExcluded(in: excluded) {
            row.keys.forEach { excluded.subtract(protectingKeys($0, in: excluded)) }
        } else {
            excluded.formUnion(row.keys)
        }
        UserDefaults.standard.set(excluded.sorted(), forKey: "excluded")
        for section in sections.indices where section == index || sections[section].isCleanable {
            reload(section)
        }
    }

    /** Collects a section without a sign in the window, once more if its check is already running. */
    func reload(_ index: Int) {
        if running.contains(index) {
            stale.insert(index)
        } else {
            load(index, isSilent: true)
        }
    }

    /** Changes the rule of the cleaning, after a question that shows what it deletes. */
    func choose(_ rule: Schedule) {
        if rule == .never {
            save(rule)
            try? SMAppService.mainApp.unregister()
        } else {
            question = .background(rule)
        }
    }

    /**
     * Turns on the work in the background.
     *
     * - saves the rule of the cleaning and the agreement to clean the leftovers
     * - adds the app to the login items
     * - opens the login items in the settings when macOS waits for a permission there
     */
    func allowBackground(_ rule: Schedule) {
        save(rule)
        UserDefaults.standard.set(true, forKey: "cleansLeftovers")
        try? SMAppService.mainApp.register()
        if SMAppService.mainApp.status != .enabled {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    private func save(_ rule: Schedule) {
        schedule = rule
        UserDefaults.standard.set(rule.rawValue, forKey: "schedule")
    }

    /** Returns the place of a check in the queue: the open section, then the quick ones, then those that read many files. */
    private func priority(of index: Int) -> Operation.QueuePriority {
        index == selected ? .veryHigh : sections[index].isLast ? .veryLow : sections[index].isHeavy ? .low : .normal
    }

    /**
     * Collects one section on a background queue and publishes its report.
     *
     * - waits for the other checks, except when a button starts another app
     * - carries out the button of the report if it is pressed
     * - shows the progress unless the check is silent
     */
    func load(_ index: Int, pressing: Bool = false, isSilent: Bool = false) {
        guard running.insert(index).inserted else {
            return
        }
        if !isSilent {
            loading.insert(index)
        }
        let language = self.language
        let check = {
            var report = sections[index].collect()
            let excludable = report.rows.filter { !$0.keys.isEmpty }
            if !excludable.isEmpty, excludable.count == report.rows.count, excludable.allSatisfy({ $0.isExcluded(in: excludedKeys()) }) {
                report.verdict = tr("All excluded", "Усё ў выключэннях", "Всё в исключениях")
            }
            if pressing, let action = report.action {
                DispatchQueue.main.async { self.acting.insert(index) }
                action.run()
                report = sections[index].collect()
                if report.action != nil {
                    report.verdict = action.failure
                    report.note = action.failureNote
                }
            }
            DispatchQueue.main.async {
                if language == self.language {
                    self.reports[index] = report
                    self.checked[index] = Date()
                }
                self.running.remove(index)
                self.loading.remove(index)
                self.acting.remove(index)
                if self.stale.remove(index) != nil, !sections[index].isManual || self.reports[index] != nil {
                    self.load(index, isSilent: self.reports[index] != nil)
                }
                self.saveSnapshot()
            }
        }
        guard !pressing || sections[index].isHeavy else {
            DispatchQueue.global(qos: .utility).async(execute: check)
            return
        }
        // The measurement of the load mostly waits, so it only takes its turn and does not hold the queue.
        let operation = BlockOperation {
            sections[index].isLast ? DispatchQueue.global(qos: .utility).async(execute: check) : check()
        }
        operation.queuePriority = priority(of: index)
        queue.addOperation(operation)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if isRequesting, steps.first == .location, manager.authorizationStatus != .notDetermined {
            finishRequest(.location)
            return
        }
        if let index = sections.firstIndex(where: { $0.name.en == "Wi-Fi" }), reports[index] != nil {
            load(index)
        }
    }

    /** Saves the whole window as a picture to the path given at launch, with personal text hidden. */
    private func saveSnapshot() {
        guard running.isEmpty, let path = UserDefaults.standard.string(forKey: "snapshot") else {
            return
        }
        MainActor.assumeIsolated {
            let renderer = ImageRenderer(content: Content(model: self, isPicture: true)
                .frame(width: 1080).frame(minHeight: 860).environment(\.colorScheme, .dark))
            renderer.scale = 1
            renderer.scale = min(2, pictureHeight / CGFloat(renderer.cgImage?.height ?? 1))
            if let image = renderer.cgImage {
                let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                try? data?.write(to: URL(fileURLWithPath: path))
            }
        }
    }
}

/** Keeps the app running for the automatic cleaning. */
final class Delegate: NSObject, NSApplicationDelegate {
    /** Hides the window when macOS starts the app at login. */
    func applicationDidFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        if event?.eventID == kAEOpenApplication, event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem {
            NSApp.hide(nil)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ application: NSApplication) -> Bool {
        !Model.isCleaningNow && !Updates.shared.isUpdating && Schedule(rawValue: UserDefaults.standard.string(forKey: "schedule") ?? "") ?? .never == .never
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Updates.shared.terminateReply()
    }
}

/** Name of the window, under which macOS remembers its size. It differs from the name of the old narrow window. */
let windowName = "sections"

@main
struct LadApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate
    @StateObject private var model = Model()

    var body: some Scene {
        Window("\(appName)", id: windowName) {
            Group {
                if model.needsAgreement {
                    AgreementView(model: model)
                } else {
                    main
                }
            }
            .ignoresSafeArea(.container, edges: .top)
            .background(Palette.background)
            .background(WindowButtons())
            .preferredColorScheme(.dark)
            // macOS adds the 32 points of the title bar to the smallest height, which makes 480.
            .frame(minWidth: 820, minHeight: 448)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 860)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(tr("Check for Updates…", "Праверыць абнаўленні…", "Проверить обновления…"), action: Updates.shared.check)
                    .disabled(model.needsAgreement || releasesAddress == nil)
            }
            CommandGroup(after: .toolbar) {
                Button(tr("Refresh", "Абнавіць", "Обновить")) {
                    model.refresh()
                }
                .disabled(model.needsAgreement)
                .keyboardShortcut("r", modifiers: isDevelopment ? [.command, .control] : .command)
            }
        }
    }

    /** Contents of the window after the acceptance of the agreement. */
    private var main: some View {
        Content(model: model)
        .overlay(alignment: .bottomTrailing) { UpdateMessage(language: model.language, isMain: model.hasAccess) }
        .modifier(Questions(model: model))
    }
}
