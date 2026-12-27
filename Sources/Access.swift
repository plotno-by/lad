/**
 * @see https://developer.apple.com/documentation/applicationservices/3025784-aedeterminepermissiontoautomatet
 * @see https://developer.apple.com/documentation/corelocation/cllocationmanager/requestwheninuseauthorization()
 * @see https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy
 * @see https://developer.apple.com/documentation/appkit/nswindow/preventsapplicationterminationwhenmodal
 */
import AppKit
import CoreLocation
import SwiftUI

/** Longest wait for the answer to a request of macOS in seconds. */
let answerTimeout = 600.0

/** Longest wait for the answer about the location in seconds. */
let locationTimeout = 60.0

/** Longest wait for the router in seconds, because macOS does not report the answer about the local network. */
let routerTimeout = 60.0

/** Permission of macOS that a section needs, in the order of the steps. */
enum Access: String, CaseIterable, Identifiable {
    case downloads
    case localNetwork
    case location
    case startup
    case chrome
    case safari
    case disk

    var id: String {
        rawValue
    }

    /** Requests that macOS has already shown and whose answer it does not report. */
    static var asked: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "asked") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "asked") }
    }

    /** Permissions that can be requested now and have no answer yet. */
    static var undecided: [Access] {
        allCases.filter { $0.isAvailable && !$0.isDecided }
    }

    /** Identifier of the browser whose tabs are counted. */
    private var browser: String? {
        switch self {
        case .chrome: return "com.google.Chrome"
        case .safari: return "com.apple.Safari"
        default: return nil
        }
    }

    /** Tells whether the request makes sense: the browser is running, the router exists. */
    var isAvailable: Bool {
        if let browser {
            return !NSRunningApplication.runningApplications(withBundleIdentifier: browser).isEmpty
        }
        return self != .localNetwork || routerAddress() != nil
    }

    /** Tells whether the user has already answered, so that the section causes no request of macOS. */
    var isDecided: Bool {
        switch self {
        case .downloads: return hasFullAccess() || Access.asked.contains(rawValue)
        case .localNetwork, .startup: return Access.asked.contains(rawValue)
        case .location: return CLLocationManager().authorizationStatus != .notDetermined
        case .chrome, .safari: return browser.map(isAutomationDecided) ?? true
        case .disk: return hasFullAccess()
        }
    }

    /** English title of the section that uses the permission. */
    var section: String? {
        switch self {
        case .downloads: return "Old files in Downloads"
        case .localNetwork: return "Response time (ping)"
        case .location: return "Wi-Fi"
        case .startup: return "Starts with the Mac"
        case .chrome, .safari: return "Browser tabs"
        case .disk: return nil
        }
    }

    var title: String {
        switch self {
        case .downloads: return tr("Access to Downloads", "Доступ да «Загрузак»", "Доступ к «Загрузкам»")
        case .localNetwork: return tr("Access to the local network", "Доступ да лакальнай сеткі", "Доступ к локальной сети")
        case .location: return tr("Wi-Fi network name", "Імя сеткі Wi-Fi", "Имя сети Wi-Fi")
        case .startup: return tr("Apps that start with the Mac", "Праграмы, якія запускаюцца разам з Mac", "Программы, которые запускаются вместе с Mac")
        case .chrome: return tr("Chrome tabs", "Укладкі Chrome", "Вкладки Chrome")
        case .safari: return tr("Safari tabs", "Укладкі Safari", "Вкладки Safari")
        case .disk: return tr("Full disk access", "Поўны доступ да дыска", "Полный доступ к диску")
        }
    }

    /** Explains what the permission gives to the user. */
    var reason: String {
        switch self {
        case .downloads: return tr("\(appName) will find files you have not opened for a long time and show how much space they take. It deletes nothing there.", "\(appName) знойдзе файлы, якія вы даўно не адкрывалі, і пакажа, колькі месца яны займаюць. Адтуль ён нічога не выдаляе.", "\(appName) найдёт файлы, которые вы давно не открывали, и покажет, сколько места они занимают. Оттуда он ничего не удаляет.")
        case .localNetwork: return tr("\(appName) will check the router and tell whether the Wi-Fi or the provider is slow.", "\(appName) праверыць роўтар і падкажа, што тармозіць: Wi-Fi ці правайдар.", "\(appName) проверит роутер и подскажет, что тормозит: Wi-Fi или провайдер.")
        case .location: return tr("macOS shows it only with access to your location. \(appName) does not read the location itself.", "macOS паказвае яго толькі з доступам да геалакацыі. Само месцазнаходжанне \(appName) не чытае.", "macOS показывает его только с доступом к геолокации. Само местоположение \(appName) не читает.")
        case .startup: return tr("\(appName) will show what opens at login. macOS will ask about controlling System Events, but \(appName) only reads the list.", "\(appName) пакажа, што адкрываецца пры ўваходзе. macOS спытае пра кіраванне System Events, але \(appName) толькі прачытае спіс.", "\(appName) покажет, что открывается при входе. macOS спросит про управление System Events, но \(appName) только прочитает список.")
        case .chrome, .safari:
            let name = self == .chrome ? "Chrome" : "Safari"
            return tr("\(appName) will show how many tabs are open and taking memory. macOS will ask about controlling \(name), but \(appName) only counts the tabs.", "\(appName) пакажа, колькі ўкладак адкрыта і займае памяць. macOS спытае пра кіраванне \(name), але \(appName) толькі палічыць укладкі.", "\(appName) покажет, сколько вкладок открыто и занимает память. macOS спросит про управление \(name), но \(appName) только посчитает вкладки.")
        case .disk: return tr("\(appName) will show how much space Messages and Mail attachments take. Turn on \(appName) in the list that opens, then come back here.", "\(appName) пакажа, колькі месца займаюць укладанні «Паведамленняў» і «Пошты». Уключыце \(appName) у спісе, які адкрыецца, і вярніцеся сюды.", "\(appName) покажет, сколько места занимают вложения «Сообщений» и «Почты». Включите \(appName) в списке, который откроется, и вернитесь сюда.")
        }
    }

    /** Tells in the section what is missing without the permission. */
    var gap: String {
        switch self {
        case .downloads: return tr("Allow access to see old files.", "Дазвольце доступ, каб убачыць старыя файлы.", "Разрешите доступ, чтобы увидеть старые файлы.")
        case .localNetwork: return tr("The router is not checked.", "Роўтар не правераны.", "Роутер не проверен.")
        case .location: return tr("The network name is hidden.", "Імя сеткі схавана.", "Имя сети скрыто.")
        case .startup: return tr("Apps that open at login are not shown.", "Праграмы, якія адкрываюцца пры ўваходзе, не паказаны.", "Программы, которые открываются при входе, не показаны.")
        case .chrome: return tr("Chrome tabs are not counted.", "Укладкі Chrome не палічаны.", "Вкладки Chrome не посчитаны.")
        case .safari: return tr("Safari tabs are not counted.", "Укладкі Safari не палічаны.", "Вкладки Safari не посчитаны.")
        case .disk: return ""
        }
    }

    /**
     * Shows the request of macOS and waits for the answer. It runs outside the main thread.
     *
     * - does nothing when the browser or the router is gone
     * - reads what the permission protects, which makes macOS ask
     * - remembers the request when macOS does not report its answer
     */
    func request() {
        guard isAvailable else {
            return
        }
        switch self {
        case .downloads: _ = folderState(home + "/Downloads")
        case .localNetwork:
            guard waitForRouter() else {
                return
            }
        case .startup: _ = run("/usr/bin/osascript", ["-e", startupScript], timeout: answerTimeout)
        case .chrome: _ = countTabs("Google Chrome", timeout: answerTimeout)
        case .safari: _ = countTabs("Safari", timeout: answerTimeout)
        case .location, .disk: return
        }
        Access.asked.insert(rawValue)
    }

    /**
     * Waits until the user answers about the local network.
     *
     * - pings the router until it answers
     * - stops when the window becomes active again after the request
     * - returns false when there is no router
     */
    private func waitForRouter() -> Bool {
        guard let address = routerAddress() else {
            return false
        }
        let end = Date().addingTimeInterval(routerTimeout)
        var wasInactive = false
        while Date() < end {
            if run("/sbin/ping", ["-n", "-c", "1", "-t", "1", address], timeout: 3).status == 0 {
                return true
            }
            let isActive = DispatchQueue.main.sync { NSApp.isActive }
            if wasInactive, isActive {
                return true
            }
            wasInactive = wasInactive || !isActive
            Thread.sleep(forTimeInterval: 0.5)
        }
        return true
    }
}

/** Tells whether the user has answered about the control of a running app. */
private func isAutomationDecided(_ identifier: String) -> Bool {
    let target = NSAppleEventDescriptor(bundleIdentifier: identifier)
    let status = AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, false)
    return status == noErr || status == OSStatus(errAEEventNotPermitted)
}

/** Lets the app quit while the dialog that contains the view is open. */
struct QuitPermission: NSViewRepresentable {
    /** View that changes its window as soon as it gets one. */
    final class Holder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.preventsApplicationTerminationWhenModal = false
        }
    }

    func makeNSView(context: Context) -> Holder {
        Holder()
    }

    func updateNSView(_ view: Holder, context: Context) {}
}

/** Dialog that requests the permissions one by one. */
struct AccessView: View {
    @ObservedObject var model: Model
    let access: Access

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(access.title).typography(18, .semibold).accessibilityAddTraits(.isHeader)
                Text(needsRestart ? tr("Turned on \(appName)? Restart it to apply the access.", "Уключылі \(appName)? Перазапусціце яго, каб доступ запрацаваў.", "Включили \(appName)? Перезапустите его, чтобы доступ заработал.") : access.reason)
                    .typography(14).foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 60, alignment: .top)
            }
            HStack(spacing: 8) {
                Button(label, action: needsRestart ? model.restart : model.requestAccess)
                    .buttonStyle(ControlStyle(isMain: true)).keyboardShortcut(.defaultAction)
                Button(tr("Skip", "Прапусціць", "Пропустить"), action: model.nextStep)
                    .buttonStyle(ControlStyle(isQuiet: true))
                Spacer(minLength: 16)
                if model.stepCount > 1 {
                    Text(tr("Step \(number) of \(model.stepCount)", "Крок \(number) з \(model.stepCount)", "Шаг \(number) из \(model.stepCount)"))
                        .typography(12).foregroundStyle(Palette.muted)
                }
            }
            .disabled(model.isRequesting)
            .opacity(model.isRequesting ? 0.5 : 1)
        }
        .padding(24)
        .frame(width: 448, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card)
        .background(Button("", action: model.finishSteps).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true))
    }

    private var needsRestart: Bool {
        access == .disk && model.needsRestart
    }

    private var number: Int {
        model.stepCount - model.steps.count + 1
    }

    private var label: String {
        if model.isRequesting {
            return tr("Waiting for macOS…", "Чакаю адказу macOS…", "Жду ответа macOS…")
        }
        if needsRestart {
            return tr("Restart", "Перазапусціць", "Перезапустить")
        }
        return access == .disk ? tr("Open Settings", "Адкрыць налады", "Открыть Настройки") : tr("Continue", "Працягнуць", "Продолжить")
    }
}
