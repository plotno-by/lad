/**
 * Signatures come from published reports, each entry names its source.
 * Entries with an osquery source are based on the osx-attacks pack of osquery, used under the Apache License 2.0.
 *
 * @see https://github.com/osquery/osquery/blob/master/packs/osx-attacks.conf
 * @see https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/CreatingLaunchdJobs.html
 */
import Foundation

/** Published traces of a malicious or advertising program. An asterisk stands for any text. */
struct Threat {
    let name: String
    let kind: Phrase
    /** Labels of launch items, without the extension of the file. */
    var labels: [String] = []
    /** Paths of files and programs. A tilde stands for the home folder. */
    var paths: [String] = []
    let source: String
}

/** Known programs that are common on the Mac or were widely reported. */
let threats = [
    Threat(
        name: "Atomic Stealer (AMOS)", kind: Phrase("steals passwords", "крадзе паролі", "крадёт пароли"), labels: ["com.finder.helper"], paths: ["~/.mainhelper"],
        source: "https://www.microsoft.com/en-us/security/blog/2026/05/06/clickfix-campaign-uses-fake-macos-utilities-lures-deliver-infostealers/"),
    Threat(
        name: "SHub (Reaper)", kind: Phrase("steals passwords", "крадзе паролі", "крадёт пароли"),
        paths: ["~/Library/Application Support/Google/GoogleUpdate.app/Contents/MacOS/GoogleUpdate"],
        source: "https://www.microsoft.com/en-us/security/blog/2026/05/06/clickfix-campaign-uses-fake-macos-utilities-lures-deliver-infostealers/"),
    Threat(
        name: "MacSync / PamStealer", kind: Phrase("steals passwords", "крадзе паролі", "крадёт пароли"), labels: ["com.apple.finder.agent"],
        source: "https://www.jamf.com/blog/pamstealer-wavel-macos-infostealer/"),
    Threat(
        name: "ICMacOS", kind: Phrase("steals passwords", "крадзе паролі", "крадёт пароли"), labels: ["com.apple.systemupdater"],
        source: "https://cybersecuritynews.com/icmacos-malware-evolves/"),
    Threat(
        name: "Sapphire Sleet", kind: Phrase("lets a stranger control the Mac", "дае чужому кіраваць Mac", "даёт чужому управлять Mac"),
        labels: ["com.google.webkit.service", "com.apple.identification"],
        paths: ["~/Library/Application Support/iCloud/icloudz", "~/Library/Identification/.verify"],
        source: "https://www.microsoft.com/en-us/security/blog/2026/04/16/dissecting-sapphire-sleets-macos-intrusion-from-lure-to-compromise/"),
    Threat(
        name: "Genieo", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"),
        labels: ["com.genieo.completer.*", "com.genieo.engine", "com.genieoinnovation.macextension*", "com.installer.completer.*"],
        source: "osquery: http://www.thesafemac.com/arg-genieo/"),
    Threat(
        name: "Bundlore", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"),
        labels: ["com.WebShoppy.*", "com.WebShopper.*", "com.SoftwareUpdater.*", "com.WebTools.*", "com.crossrider.*", "cinema-plus*", "shopy-mate_*"],
        source: "osquery: http://www.thesafemac.com/arg-bundlore/"),
    Threat(
        name: "VSearch", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["com.vsearch.agent", "com.vsearch.daemon", "com.vsearch.helper"],
        source: "osquery: http://www.thesafemac.com/arg-downlite/"),
    Threat(
        name: "Conduit", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["com.conduit.loader.agent", "com.perion.searchprotectd"],
        source: "osquery: http://www.thesafemac.com/arg-conduit/"),
    Threat(
        name: "Buca Apps", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["com.webhelper"], source: "osquery: http://www.thesafemac.com/arg-buca-apps/"),
    Threat(
        name: "Spigot", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["com.spigot.*"], source: "osquery: http://www.thesafemac.com/arg-spigot/"),
    Threat(
        name: "PremierOpinion", kind: Phrase("spies on you", "сочыць за вамі", "следит за вами"), labels: ["PremierOpinion", "PremierOpinionAgent"],
        source: "osquery: http://www.thesafemac.com/arg-premier-opinion/"),
    Threat(
        name: "SearchInstUpdater", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["com.updater.mc*", "com.updater.watch.mc*"],
        source: "osquery: osx-attacks.conf"),
    Threat(
        name: "Mughthesec", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["com.Mughthesec"],
        source: "osquery: https://objective-see.com/blog/blog_0x20.html"),
    Threat(
        name: "SearchAwesome", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["spid", "spid-uninstall"], paths: ["/Applications/spi.app", "~/Library/SPI"],
        source: "osquery: https://blog.malwarebytes.com/threat-analysis/2018/10/mac-malware-intercepts-encrypted-web-traffic-for-ad-injection/"),
    Threat(
        name: "MacSearch", kind: Phrase("shows ads", "паказвае рэкламу", "показывает рекламу"), labels: ["tapufind"], source: "osquery: osx-attacks.conf"),
    Threat(
        name: "WireLurker", kind: Phrase("does harm disguised as an ordinary app", "шкодзіць пад выглядам звычайнай праграмы", "вредит под видом обычной программы"),
        labels: ["com.apple.machook_damon", "com.apple.globalupdate", "com.apple.appstore.plughelper", "com.apple.MailServiceAgentHelper", "com.apple.systemkeychain-helper", "com.apple.periodic-dd-mm-yy"],
        source: "osquery: https://github.com/PaloAltoNetworks-BD/WireLurkerDetector"),
    Threat(
        name: "KeRanger", kind: Phrase("locks files and demands money", "блакуе файлы і патрабуе грошы", "блокирует файлы и требует деньги"), paths: ["~/Library/kernel_service", "~/Library/.kernel_*"],
        source: "osquery: http://researchcenter.paloaltonetworks.com/2016/03/new-os-x-ransomware-keranger-infected-transmission-bittorrent-client-installer/"),
    Threat(
        name: "Proton", kind: Phrase("lets a stranger control the Mac", "дае чужому кіраваць Mac", "даёт чужому управлять Mac"),
        labels: ["com.Eltima.UpdaterAgent", "com.apple.xpcd", "fr.handbrake.activity_agent"],
        paths: ["~/Library/RenderFiles/activity_agent.app", "/Library/.rand/updateragent.app"],
        source: "osquery: https://objective-see.com/blog/blog_0x1D.html"),
    Threat(
        name: "Dok", kind: Phrase("sees what you do on the internet", "бачыць, што вы робіце ў інтэрнэце", "видит, что вы делаете в интернете"), labels: ["com.apple.Safari.proxy"], paths: ["/Users/Shared/AppStore.app"],
        source: "osquery: http://blog.checkpoint.com/2017/04/27/osx-malware-catching-wants-read-https-traffic/"),
    Threat(
        name: "FruitFly", kind: Phrase("spies on you", "сочыць за вамі", "следит за вами"), labels: ["com.client.client"],
        source: "osquery: https://blog.malwarebytes.com/threat-analysis/2017/01/new-mac-backdoor-using-antiquated-code/"),
    Threat(
        name: "Eleanor", kind: Phrase("lets a stranger control the Mac", "дае чужому кіраваць Mac", "даёт чужому управлять Mac"),
        labels: ["com.getdropbox.dropbox.integritycheck", "com.getdropbox.dropbox.timegrabber", "com.getdropbox.dropbox.usercontent"],
        source: "osquery: https://blog.malwarebytes.com/cybercrime/2016/07/new-mac-backdoor-malware-eleanor/"),
    Threat(
        name: "Keydnap", kind: Phrase("steals passwords", "крадзе паролі", "крадёт пароли"), labels: ["com.apple.iCloud.sync.daemon", "com.geticloud.icloud.photo"],
        source: "osquery: http://www.welivesecurity.com/2016/07/06/new-osxkeydnap-malware-hungry-credentials"),
    Threat(
        name: "Mokes", kind: Phrase("spies on you", "сочыць за вамі", "следит за вами"),
        paths: ["~/Library/App Store/storeuserd", "~/Library/com.apple.spotlight/SpotlightHelper", "~/Library/Dock/com.apple.dock.cache", "~/Library/Skype/SkypeHelper", "~/Library/Dropbox/DropboxCache", "~/Library/Google/Chrome/nacld", "~/Library/Firefox/Profiles/profiled"],
        source: "osquery: https://securelist.com/blog/research/75990/the-missing-piece-sophisticated-os-x-backdoor-discovered/"),
    Threat(
        name: "iWorm", kind: Phrase("lets a stranger control the Mac", "дае чужому кіраваць Mac", "даёт чужому управлять Mac"), labels: ["com.JavaW"], paths: ["/Library/Application Support/JavaW"],
        source: "osquery: https://www.virusbtn.com/virusbulletin/archive/2014/10/vb201410-iWorm"),
    Threat(
        name: "ColdRoot", kind: Phrase("lets a stranger control the Mac", "дае чужому кіраваць Mac", "даёт чужому управлять Mac"), labels: ["com.apple.audio.driver"], paths: ["/private/var/tmp/com.apple.audio.driver.app"],
        source: "osquery: https://objective-see.com/blog/blog_0x2A.html"),
]

/** Program that starts by itself, described by a property list. */
struct LaunchItem {
    let file: String
    let label: String
    let program: String
}

/** Reads the launch items of the user and of the system administrator. */
func readLaunchItems(root: String = "", user: String = home) -> [LaunchItem] {
    ["\(user)/Library/LaunchAgents", "\(root)/Library/LaunchAgents", "\(root)/Library/LaunchDaemons"].flatMap { folder in
        ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).map { file in
            let job = NSDictionary(contentsOfFile: folder + "/" + file)
            let command = [job?["Program"] as? String].compactMap { $0 } + (job?["ProgramArguments"] as? [String] ?? [])
            return LaunchItem(file: folder + "/" + file, label: job?["Label"] as? String ?? "", program: command.joined(separator: "\n"))
        }
    }
}

/** Compares a text with a pattern, ignoring the case. */
func matches(_ text: String, _ pattern: String) -> Bool {
    fnmatch(pattern, text, FNM_CASEFOLD) == 0
}

/** Finds existing files for a pattern with asterisks. */
func existingFiles(_ pattern: String) -> [String] {
    var result = glob_t()
    defer { globfree(&result) }
    guard glob(pattern, 0, nil, &result) == 0 else {
        return []
    }
    return (0..<Int(result.gl_pathc)).compactMap { result.gl_pathv[$0].map { String(cString: $0) } }
}

/**
 * Finds the traces of known programs.
 *
 * - compares the names, labels and programs of launch items
 * - looks for the published paths on the disk
 * - compares the full paths of running processes, never a name alone
 */
func findThreats(items: [LaunchItem], processes: [ProcessEntry], root: String = "", user: String = home) -> [(threat: Threat, traces: [String])] {
    threats.compactMap { threat in
        let paths = threat.paths.map { $0.hasPrefix("~") ? user + $0.dropFirst() : root + $0 }
        var traces: [String] = []
        for item in items {
            let name = ((item.file as NSString).lastPathComponent as NSString).deletingPathExtension
            let isLabel = threat.labels.contains { matches(name, $0) || matches(item.label, $0) }
            let isProgram = item.program.split(separator: "\n").contains { part in paths.contains { matches(String(part), $0) || matches(String(part), $0 + "/*") } }
            if isLabel || isProgram {
                traces.append(tr("starts with the Mac: ", "запускаецца разам з Mac: ", "запускается вместе с Mac: ") + shortPath(item.file))
            }
        }
        traces += paths.flatMap(existingFiles).map { tr("is on the disk: ", "ляжыць на дыску: ", "лежит на диске: ") + shortPath($0) }
        for process in processes where paths.contains(where: { matches(process.path, $0) || matches(process.path, $0 + "/*") }) {
            traces.append(tr("is running now: \(process.name)", "працуе зараз: \(process.name)", "работает сейчас: \(process.name)"))
        }
        return traces.isEmpty ? nil : (threat, traces)
    }
}

/** Compares the processes, launch items and files of the Mac with the list of known programs. */
func collectThreats() -> Report {
    var report = Report()
    let items = readLaunchItems()
    let processes = readProcesses()
    let found = findThreats(items: items, processes: processes)
    report.isBad = !found.isEmpty
    report.verdict = found.isEmpty
        ? tr("None of the \(threats.count) malicious programs that \(appName) knows were found.", "Ніводнай з \(threats.count) шкодных праграм, якія ведае \(appName), не знайшлі.", "Ни одной из \(threats.count) вредоносных программ, которые знает \(appName), не нашли.")
        : tr("There seems to be malware on the Mac. Do not enter passwords here, check the Mac with an antivirus. If the malware steals passwords, change them on another device.", "Падобна, на Mac шкодная праграма. Не ўводзьце тут паролі, праверце Mac антывірусам. Калі яна крадзе паролі, змяніце іх з іншай прылады.", "Похоже, на Mac вредоносная программа. Не вводите здесь пароли, проверьте Mac антивирусом. Если она крадёт пароли, смените их с другого устройства.")
    report.rows = found.map {
        Row(title: tr("Looks like \($0.threat.name)", "Падобна на \($0.threat.name)", "Похоже на \($0.threat.name)"), detail: "\($0.threat.kind.text); \($0.traces.joined(separator: ", "))", value: tr("check it", "праверце", "проверьте"), warning: true)
    }
    report.notice = tr("\(appName) may miss new malware and does not replace an antivirus.", "Новыя шкодныя праграмы \(appName) можа не заўважыць, антывірус ён не замяняе.", "Новые вредоносные программы \(appName) может не заметить, антивирус он не заменяет.")
    return report
}
