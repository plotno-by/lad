/**
 * @see https://developer.apple.com/documentation/security/secstaticcodecheckvalidity(_:_:_:)
 * @see https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/RequirementLang/RequirementLang.html
 * @see x-man-page://8/duetexpertd
 * @see x-man-page://8/linkd
 * @see x-man-page://8/suggestd
 * @see x-man-page://8/intelligenceplatformd
 * @see x-man-page://8/knowledgeconstructiond
 * @see x-man-page://8/mds
 * @see x-man-page://8/mdworker
 * @see x-man-page://8/WindowServer
 * @see x-man-page://8/photoanalysisd
 * @see x-man-page://8/photolibraryd
 * @see x-man-page://8/cloudphotod
 * @see x-man-page://8/backupd
 * @see x-man-page://8/cloudd
 * @see x-man-page://8/bird
 * @see x-man-page://8/fileproviderd
 * @see x-man-page://8/softwareupdated
 * @see x-man-page://8/syspolicyd
 * @see https://support.apple.com/en-us/102321
 * @see https://support.apple.com/en-us/102184
 * @see https://support.apple.com/en-us/101559
 * @see https://developer.apple.com/library/archive/documentation/Darwin/Conceptual/FSEvents_ProgGuide/TechnologyOverview/TechnologyOverview.html
 * @see https://eclecticlight.co/2026/02/10/in-the-background-spotlight-indexing/
 * @see https://eclecticlight.co/2025/05/04/last-week-on-my-mac-checking-code-can-take-longer-now/
 */
import Foundation
import Security

/** Description of processes of macOS that do the same work. */
struct SystemProcess {
    let names: Set<String>
    /** Tells what the processes do. */
    let about: Phrase
    /** Tells why their load is normal. */
    let reason: Phrase
    /** Tells what to do when the load stays. */
    let advice: Phrase
}

/** Advice for a load that does not pass. */
private let restartAdvice = Phrase("If it does not pass for a long time, restart the Mac.", "Доўга не праходзіць: перазагрузіце Mac.", "Долго не проходит: перезагрузите Mac.")
/** Advice for work that ends sooner on external power. */
private let powerAdvice = Phrase("To finish sooner, leave the Mac plugged in and awake.", "Каб скончылася хутчэй, пакіньце Mac уключаным і падключаным да сілкавання.", "Чтобы закончилось быстрее, оставьте Mac включённым и подключённым к питанию.")
/** Advice for the exchange with iCloud. */
private let syncAdvice = Phrase("Leave the Mac on power and Wi-Fi overnight.", "Пакіньце Mac на ноч з сілкаваннем і Wi-Fi.", "Оставьте Mac на ночь с питанием и Wi-Fi.")

/** Reason for a process whose sources tell only its purpose. */
private let backgroundReason = Phrase("It is a part of macOS and works in the background.", "Гэта частка macOS, працуе ў фоне.", "Это часть macOS, работает в фоне.")

/** Processes of macOS that often load the Mac. */
let systemProcesses = [
    SystemProcess(
        names: ["duetexpertd"],
        about: Phrase("Adapts macOS and Siri suggestions to your habits.", "Падладжвае macOS і падказкі Siri пад вашы звычкі.", "Подстраивает macOS и подсказки Siri под ваши привычки."),
        reason: Phrase("Short bursts of load are normal.", "Кароткая нагрузка для яго звычайная.", "Короткая нагрузка для него обычна."), advice: restartAdvice),
    SystemProcess(
        names: ["linkd"],
        about: Phrase("Lets Siri and Shortcuts work with your apps.", "Дае Siri і Shortcuts працаваць з вашымі праграмамі.", "Даёт Siri и «Быстрым командам» работать с вашими программами."),
        reason: backgroundReason, advice: restartAdvice),
    SystemProcess(
        names: ["suggestd"],
        about: Phrase("Prepares suggestions for Siri and the keyboard.", "Рыхтуе падказкі для Siri і клавіятуры.", "Готовит подсказки для Siri и клавиатуры."),
        reason: Phrase("It goes through your mail, messages and other content.", "Для гэтага разбірае пошту, паведамленні і іншыя даныя.", "Для этого разбирает почту, сообщения и другие данные."), advice: restartAdvice),
    SystemProcess(
        names: ["intelligenceplatformd", "knowledgeconstructiond"],
        about: Phrase("Analyzes the content of the Mac for the smart features of macOS.", "Аналізуе даныя на Mac для разумных функцый macOS.", "Анализирует данные на Mac для умных функций macOS."),
        reason: Phrase("The analysis runs on the Mac itself, so it loads the CPU.", "Аналіз ідзе на самім Mac, таму нагружае працэсар.", "Анализ идёт на самом Mac, поэтому нагружает процессор."), advice: restartAdvice),
    SystemProcess(
        names: ["mds", "mds_stores", "mdworker", "mdworker_shared", "corespotlightd"],
        about: Phrase("Indexes files for Spotlight search.", "Індэксуе файлы для пошуку Spotlight.", "Индексирует файлы для поиска Spotlight."),
        reason: Phrase("After a macOS update or with many new files this can take hours or even days.", "Пасля абнаўлення macOS або калі шмат новых файлаў, гэта займае гадзіны, часам дні.", "После обновления macOS или при большом числе новых файлов это занимает часы, иногда дни."), advice: powerAdvice),
    SystemProcess(
        names: ["fseventsd"],
        about: Phrase("Tells apps which folders have changed.", "Паведамляе праграмам, у якіх папках нешта змянілася.", "Сообщает программам, в каких папках что-то изменилось."),
        reason: Phrase("The load grows while many files are copied or installed.", "Нагрузка расце, калі капіюецца або ўсталёўваецца шмат файлаў.", "Нагрузка растёт, когда копируется или устанавливается много файлов."), advice: restartAdvice),
    SystemProcess(
        names: ["WindowServer"],
        about: Phrase("Draws windows and everything else on the screen.", "Малюе вокны і ўсё астатняе на экране.", "Рисует окна и всё остальное на экране."),
        reason: Phrase("The more windows and displays, the higher the load.", "Чым больш вокнаў і экранаў, тым большая нагрузка.", "Чем больше окон и экранов, тем выше нагрузка."),
        advice: Phrase("If the Mac is slow, close the windows you do not need.", "Калі Mac тармозіць, закрыйце лішнія вокны.", "Если Mac тормозит, закройте лишние окна.")),
    SystemProcess(
        names: ["photoanalysisd", "mediaanalysisd"],
        about: Phrase("Recognizes people, objects and text in your photos.", "Распазнае людзей, прадметы і тэкст на вашых фота.", "Распознаёт людей, предметы и текст на ваших фото."),
        reason: Phrase("A large library takes long to analyze.", "Вялікая медыятэка аналізуецца доўга.", "Большая медиатека анализируется долго."), advice: powerAdvice),
    SystemProcess(
        names: ["photolibraryd"],
        about: Phrase("Manages the Photos library.", "Кіруе медыятэкай праграмы «Фота».", "Управляет медиатекой программы «Фото»."),
        reason: backgroundReason, advice: restartAdvice),
    SystemProcess(
        names: ["cloudphotod"],
        about: Phrase("Syncs photos with iCloud.", "Сінхранізуе фота з iCloud.", "Синхронизирует фото с iCloud."),
        reason: Phrase("A large library takes long to sync.", "Вялікая медыятэка сінхранізуецца доўга.", "Большая медиатека синхронизируется долго."), advice: syncAdvice),
    SystemProcess(
        names: ["backupd"],
        about: Phrase("Creates a Time Machine backup.", "Стварае рэзервовую копію Time Machine.", "Создаёт резервную копию Time Machine."),
        reason: Phrase("The first backup is the longest, the next ones are faster.", "Першая копія самая доўгая, наступныя хутчэйшыя.", "Первая копия самая долгая, следующие быстрее."),
        advice: Phrase("Do not disconnect the disk until the backup is ready.", "Не адключайце дыск, пакуль копія не гатовая.", "Не отключайте диск, пока копия не готова.")),
    SystemProcess(
        names: ["cloudd", "bird"],
        about: Phrase("Syncs files and app data with iCloud.", "Сінхранізуе файлы і даныя праграм з iCloud.", "Синхронизирует файлы и данные программ с iCloud."),
        reason: Phrase("The load grows when there is a lot to sync.", "Нагрузка расце, калі даных шмат.", "Нагрузка растёт, когда данных много."), advice: restartAdvice),
    SystemProcess(
        names: ["fileproviderd"],
        about: Phrase("Connects iCloud Drive and other cloud storage to Finder.", "Звязвае iCloud Drive і іншыя воблачныя дыскі з Finder.", "Связывает iCloud Drive и другие облачные диски с Finder."),
        reason: Phrase("The load grows when many files are synced.", "Нагрузка расце, калі сінхранізуецца шмат файлаў.", "Нагрузка растёт, когда синхронизируется много файлов."), advice: restartAdvice),
    SystemProcess(
        names: ["softwareupdated"],
        about: Phrase("Checks for macOS updates and installs them.", "Шукае і ўсталёўвае абнаўленні macOS.", "Ищет и устанавливает обновления macOS."),
        reason: backgroundReason, advice: restartAdvice),
    SystemProcess(
        names: ["syspolicyd", "XprotectService"],
        about: Phrase("Checks apps for malware before they open.", "Правярае праграмы на шкодны код перад запускам.", "Проверяет программы на вредоносный код перед запуском."),
        reason: Phrase("The load grows when you open new apps.", "Нагрузка расце, калі вы адкрываеце новыя праграмы.", "Нагрузка растёт, когда вы открываете новые программы."), advice: restartAdvice),
]

/** Folders that only macOS can change. */
private let systemFolders = ["/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/bin/"]
/** Folder inside the system one where the volumes with the files of the user are mounted. */
private let volumesFolder = "/System/Volumes/"

/** Paths of the programs whose signature is already checked. */
private var signedPaths = Set<String>()
/** Protects the checked paths from simultaneous access. */
private let signedPathsLock = NSLock()

/**
 * Tells whether a program is signed by Apple as a part of macOS.
 *
 * - returns the remembered result for a checked path
 * - checks the signature of the file against the requirement of Apple
 * - remembers the path of a program that passes
 */
private func isSignedByApple(_ path: String) -> Bool {
    signedPathsLock.lock()
    defer { signedPathsLock.unlock() }
    if signedPaths.contains(path) {
        return true
    }
    var code: SecStaticCode?
    var requirement: SecRequirement?
    guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code,
        SecRequirementCreateWithString("anchor apple" as CFString, [], &requirement) == errSecSuccess, let requirement,
        SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess
    else {
        return false
    }
    signedPaths.insert(path)
    return true
}

/**
 * Finds the description of a running process of macOS.
 *
 * - asks the kernel for the real path of the program
 * - finds the description by the name of the file
 * - checks the folder and the signature of the file
 */
func systemProcess(_ pid: Int) -> SystemProcess? {
    var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
    guard proc_pidpath(Int32(pid), &buffer, UInt32(buffer.count)) > 0 else {
        return nil
    }
    let path = String(cString: buffer)
    let name = (path as NSString).lastPathComponent
    guard let process = systemProcesses.first(where: { $0.names.contains(name) }),
        systemFolders.contains(where: path.hasPrefix), !path.hasPrefix(volumesFolder), isSignedByApple(path)
    else {
        return nil
    }
    return process
}
