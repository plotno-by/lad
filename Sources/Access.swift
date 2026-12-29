/**
 * @see https://developer.apple.com/documentation/applicationservices/3025784-aedeterminepermissiontoautomatet
 * @see https://developer.apple.com/documentation/corelocation/cllocationmanager/requestwheninuseauthorization()
 * @see https://developer.apple.com/documentation/appkit/nswindow/preventsapplicationterminationwhenmodal
 */
import AppKit
import CoreLocation
import SwiftUI

/** Longest wait for the answer to a request of macOS in seconds. */
let answerTimeout = 600.0

/** Longest wait for the answer about the location in seconds. */
let locationTimeout = 60.0

/** Permission of macOS that a section needs, in the order of the steps. */
enum Access: String, CaseIterable, Identifiable {
    case downloads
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

    /** Tells whether the request makes sense: the browser is running. */
    var isAvailable: Bool {
        if let browser {
            return !NSRunningApplication.runningApplications(withBundleIdentifier: browser).isEmpty
        }
        return true
    }

    /** Tells whether the user has already answered, so that the section causes no request of macOS. */
    var isDecided: Bool {
        switch self {
        case .downloads: return hasFullAccess() || Access.asked.contains(rawValue)
        case .startup: return Access.asked.contains(rawValue)
        case .location: return CLLocationManager().authorizationStatus != .notDetermined
        case .chrome, .safari: return browser.map(isAutomationDecided) ?? true
        case .disk: return hasFullAccess()
        }
    }

    /** English title of the section that uses the permission. */
    var section: String? {
        switch self {
        case .downloads: return "Downloads"
        case .location: return "Wi-Fi"
        case .startup: return "Startup apps"
        case .chrome, .safari: return "Browser tabs"
        case .disk: return nil
        }
    }

    var title: String {
        switch self {
        case .downloads: return tr("Access to Downloads", "Доступ да «Загрузак»", "Доступ к «Загрузкам»")
        case .location: return tr("Wi-Fi network name", "Імя сеткі Wi-Fi", "Имя сети Wi-Fi")
        case .startup: return tr("Startup apps", "Аўтазапуск", "Автозапуск")
        case .chrome: return tr("Chrome tabs", "Укладкі Chrome", "Вкладки Chrome")
        case .safari: return tr("Safari tabs", "Укладкі Safari", "Вкладки Safari")
        case .disk: return tr("Full disk access", "Поўны доступ да дыска", "Полный доступ к диску")
        }
    }

    /** Explains what the permission gives to the user. */
    var reason: String {
        switch self {
        case .downloads: return tr("\(appName) will periodically analyze how much disk space the Downloads folder takes up.", "\(appName) будзе перыядычна аналізаваць, колькі месца на дыску займае папка «Загрузкі».", "\(appName) будет периодически анализировать, сколько места на диске занимает папка «Загрузки».")
        case .location: return tr("macOS shows it only with access to your location.", "macOS паказвае яго толькі з доступам да геалакацыі.", "macOS показывает его только с доступом к геолокации.")
        case .startup: return tr("\(appName) will check what opens when the Mac starts. Unnecessary startup apps slow down the computer.", "\(appName) будзе правяраць, што запускаецца пры загрузцы Mac. Лішнія праграмы пры старце запавольваюць камп’ютар.", "\(appName) будет проверять, что запускается при загрузке Mac. Лишние программы при старте замедляют компьютер.")
        case .chrome, .safari:
            let name = self == .chrome ? "Chrome" : "Safari"
            return tr("\(appName) will show how many tabs are open in \(name). A large number of browser tabs can significantly slow down the computer.", "\(appName) пакажа, колькі ўкладак адкрыта ў \(name). Вялікая колькасць укладак у браўзерах можа істотна запавольваць камп’ютар.", "\(appName) покажет, сколько вкладок открыто в \(name). Большое количество вкладок в браузерах может существенно замедлять компьютер.")
        case .disk:
            return tr(
                "Full disk access is needed to find Messages and Mail attachments, iPhone and iPad backups, Chrome extensions and when you last looked at your browser tabs. Turn on \(appName) in the list, then come back here.",
                "Поўны доступ да дыска патрэбны, каб знайсці ўкладанні «Паведамленняў» і «Пошты», рэзервовыя копіі iPhone і iPad, пашырэнні Chrome і час, калі вы апошні раз глядзелі ўкладкі. Уключыце \(appName) у спісе і вярніцеся сюды.",
                "Полный доступ к диску нужен, чтобы найти вложения «Сообщений» и «Почты», резервные копии iPhone и iPad, расширения Chrome и время, когда вы последний раз смотрели вкладки. Включите \(appName) в списке и вернитесь сюда.")
        }
    }

    /** Tells in the section what is missing without the permission. */
    var gap: String {
        switch self {
        case .downloads: return tr("Allow access to see its size.", "Дазвольце доступ, каб убачыць памер папкі.", "Разрешите доступ, чтобы увидеть размер папки.")
        case .location: return tr("The network name is hidden.", "Імя сеткі схавана.", "Имя сети скрыто.")
        case .startup: return tr("Part of the list is hidden.", "Частка спіса схавана.", "Часть списка скрыта.")
        case .chrome: return tr("Allow access to see Chrome tabs.", "Дазвольце доступ, каб убачыць укладкі Chrome.", "Разрешите доступ, чтобы увидеть вкладки Chrome.")
        case .safari: return tr("Allow access to see Safari tabs.", "Дазвольце доступ, каб убачыць укладкі Safari.", "Разрешите доступ, чтобы увидеть вкладки Safari.")
        case .disk:
            return tr("To see when tabs were last viewed, allow full disk access.", "Каб бачыць час прагляду ўкладак, дазвольце поўны доступ да дыска.", "Чтобы видеть время просмотра вкладок, разрешите полный доступ к диску.")
        }
    }

    /**
     * Shows the request of macOS and waits for the answer. It runs outside the main thread.
     *
     * - does nothing when the browser is gone
     * - reads what the permission protects, which makes macOS ask
     * - remembers the request when macOS does not report its answer
     */
    func request() {
        guard isAvailable else {
            return
        }
        switch self {
        case .downloads: _ = folderState(home + "/Downloads")
        case .startup: _ = run("/usr/bin/osascript", ["-e", startupScript], timeout: answerTimeout)
        case .chrome: _ = openTabs("Google Chrome", timeout: answerTimeout)
        case .safari: _ = openTabs("Safari", timeout: answerTimeout)
        case .location, .disk: return
        }
        Access.asked.insert(rawValue)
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
                Note(text: needsRestart ? tr("Turned on \(appName)? Restart it to apply the access.", "Уключылі \(appName)? Перазапусціце, каб доступ запрацаваў.", "Включили \(appName)? Перезапустите, чтобы доступ заработал.") : access.reason)
                    .frame(minHeight: 40, alignment: .top)
            }
            HStack(spacing: 8) {
                if model.stepCount > 1 {
                    Note(text: tr("Step \(number) of \(model.stepCount)", "Крок \(number) з \(model.stepCount)", "Шаг \(number) из \(model.stepCount)"), size: 12)
                }
                Spacer(minLength: 16)
                Button(tr("Skip", "Прапусціць", "Пропустить"), action: model.nextStep)
                    .buttonStyle(ControlStyle(isQuiet: true))
                Button(label, action: needsRestart ? model.restart : model.requestAccess)
                    .buttonStyle(ControlStyle(isAccent: true)).keyboardShortcut(.defaultAction)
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
            return tr("Waiting for macOS…", "Чаканне macOS…", "Ожидание macOS…")
        }
        if needsRestart {
            return tr("Restart", "Перазапусціць", "Перезапустить")
        }
        return access == .disk ? tr("Open settings", "Адкрыць налады", "Открыть настройки") : tr("Continue", "Працягнуць", "Продолжить")
    }
}
