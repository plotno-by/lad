/**
 * @see https://keith.github.io/xcode-man-pages/networkQuality.8.html
 * @see https://developer.apple.com/documentation/foundation/urlsession
 * @see https://learn.microsoft.com/en-us/training/modules/plan-optimize-network-performance-for-teams-phone-system/2-understand-teams-network-requirements
 * @see https://help.netflix.com/en/node/306
 * @see https://library.zoom.com/admin-corner/network-management/quality-of-service-and-network-best-practices-explainer/calculating-bandwidth-usage-for-zoom-meetings-and-phone
 * @see https://www.fcc.gov/consumers/guides/broadband-speed-guide
 * @see https://vfastinternet.freshdesk.com/support/solutions/articles/203000053913
 */
import Foundation

/** Response time of a site in milliseconds that Microsoft names as the limit for calls over the whole path. */
let slowSite = 100.0
/** Response time of the router in milliseconds above which an internet provider calls Wi-Fi slow. */
let slowRouter = 30.0
/** Download in megabits per second that Netflix recommends for films in 4K. */
let bestFilmSpeed = 15.0
/** Download in megabits per second that Netflix recommends for films in 1080p. */
let filmSpeed = 5.0
/** Download and upload in megabits per second that Zoom needs for a call of two people in 720p. */
let callSpeed = 1.2
/** Download in megabits per second that the FCC names for web pages and mail. */
let pageSpeed = 1.0
/** Number of probes for each address. */
let probeCount = 10
/** Number of lost probes after which the site is not probed further. */
let lostLimit = 3
/** Longest duration of the probes of one site in seconds. */
let probeDuration = 8.0
/** Longest duration of the speed measurement in seconds. */
let speedDuration = 8
/** Sites whose response time is measured. */
let probedSites = [
    ("Google", "https://www.google.com/generate_204"),
    ("Apple", "https://captive.apple.com/hotspot-detect.html"),
    ("Wikipedia", "https://www.wikipedia.org/"),
]

/** Returns the interface through which the internet goes. */
func internetInterface() -> String? {
    run("/sbin/route", ["-n", "get", "1.1.1.1"], timeout: 5).output.split(separator: "\n").first { $0.contains("interface:") }?
        .split(separator: ":").last?.trimmingCharacters(in: .whitespaces)
}

/** Tells whether an interface belongs to a VPN. */
func isTunnel(_ interface: String) -> Bool {
    ["utun", "ppp", "ipsec"].contains { interface.hasPrefix($0) }
}

/** Tells whether the internet goes through a VPN. */
func isVpnActive() -> Bool {
    internetInterface().map(isTunnel) ?? false
}

/** Returns the address of the router, also when the default route leads into a VPN. */
func routerAddress() -> String? {
    let interfaces = run("/usr/sbin/scutil", ["--nwi"], timeout: 5).output.split(separator: "\n")
        .filter { $0.contains(" : flags") }.compactMap { $0.split(separator: " ").first.map(String.init) }
    for interface in interfaces where !isTunnel(interface) {
        let address = run("/usr/sbin/ipconfig", ["getoption", interface, "router"], timeout: 5).output.trimmingCharacters(in: .whitespacesAndNewlines)
        if !address.isEmpty {
            return address
        }
    }
    return nil
}

/** Result of several probes: the average time in milliseconds, the number of lost probes and of all probes. */
struct Probe {
    var time: Double?
    var lost: Int
    var total = probeCount
}

/** Measures the response of the router with ping. */
func probeRouter(_ address: String) -> Probe {
    let output = run("/sbin/ping", ["-n", "-c", "\(probeCount)", "-i", "0.2", "-t", "5", address], timeout: 10).output
    let times = output.split(separator: "\n").compactMap { line in
        line.range(of: "time=").flatMap { Double(line[$0.upperBound...].split(separator: " ").first ?? "") }
    }
    return Probe(time: times.isEmpty ? nil : times.reduce(0, +) / Double(times.count), lost: probeCount - times.count)
}

/**
 * Measures the response of a site with short web requests.
 *
 * - opens the connection with a request that does not count
 * - repeats the request over the open connection
 * - stops when too many requests stay without an answer or the time is over
 * - averages the time from the request to the answer
 */
func probeSite(_ url: URL) -> Probe {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0"]
    configuration.timeoutIntervalForRequest = 3
    let session = URLSession(configuration: configuration)
    defer { session.invalidateAndCancel() }
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
    request.httpMethod = "HEAD"
    var times: [Double] = []
    var lost = 0
    let end = Date().addingTimeInterval(probeDuration)
    for index in 0...probeCount {
        let done = DispatchSemaphore(value: 0)
        let start = DispatchTime.now().uptimeNanoseconds
        var time: Double?
        session.dataTask(with: request) { _, _, error in
            if error == nil {
                time = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            }
            done.signal()
        }.resume()
        done.wait()
        if index == 0, time == nil {
            return Probe(time: nil, lost: probeCount)
        }
        if index > 0, let time {
            times.append(time)
        }
        if index > 0, time == nil {
            lost += 1
        }
        if lost == lostLimit || Date() > end {
            break
        }
    }
    return Probe(time: times.isEmpty ? nil : times.reduce(0, +) / Double(times.count), lost: lost, total: max(1, times.count + lost))
}

/** Tells whether at least one of the probed sites answers. */
func hasInternet() -> Bool {
    let lock = NSLock()
    var isAnswered = false
    DispatchQueue.concurrentPerform(iterations: probedSites.count) { index in
        let status = run("/usr/bin/curl", ["-s", "-I", "-m", "3", "-A", "Mozilla/5.0", "-o", "/dev/null", "-w", "%{http_code}", probedSites[index].1], timeout: 4).output
        if let code = Int(status), code > 0 {
            lock.withLock { isAnswered = true }
        }
    }
    return isAnswered
}

/** Explains the probes in words. */
func describeResponse(router: Probe?, sites: [Probe]) -> (text: String, isBad: Bool) {
    guard let fastest = sites.compactMap(\.time).min() else {
        return (tr("The checked sites did not answer. Check the Wi-Fi or the cable.", "Правераныя сайты не адказалі. Праверце Wi-Fi або кабель.", "Проверенные сайты не ответили. Проверьте Wi-Fi или кабель."), true)
    }
    if let router, let time = router.time, time > slowRouter || router.lost > 1 {
        return (tr("The router seems to answer slowly. Move closer or restart it.", "Падобна, роўтар адказвае павольна. Сядзьце бліжэй або перазагрузіце яго.", "Похоже, роутер отвечает медленно. Сядьте ближе или перезагрузите его."), true)
    }
    let answered = sites.filter { $0.time != nil }
    if answered.count < sites.count {
        return (tr("The internet works, but some sites do not open.", "Інтэрнэт працуе, але частка сайтаў не адкрываецца.", "Интернет работает, но часть сайтов не открывается."), false)
    }
    if fastest > slowSite {
        let reason = isVpnActive() ? tr("Try turning off the VPN.", "Паспрабуйце выключыць VPN.", "Попробуйте выключить VPN.") : tr("It does not look like a Wi-Fi problem, ask your provider.", "Падобна, справа не ў Wi-Fi, спытайце правайдара.", "Похоже, дело не в Wi-Fi, спросите провайдера.")
        return (tr("Sites answer slowly, calls may have pauses. ", "Сайты адказваюць павольна, у званках магчымыя паўзы. ", "Сайты отвечают медленно, в звонках возможны паузы. ") + (router?.time == nil && !isVpnActive() ? "" : reason), true)
    }
    if answered.allSatisfy({ $0.lost > 0 }) {
        return (tr("Sites do not answer every time, the sound may drop in calls.", "Сайты адказваюць не кожны раз, у званках можа прападаць гук.", "Сайты отвечают не каждый раз, в звонках может пропадать звук."), true)
    }
    if answered.contains(where: { $0.lost > 0 || ($0.time ?? 0) > slowSite }) {
        return (tr("Some sites answer slowly or not every time. The sites themselves are most likely the cause.", "Частка сайтаў адказвае павольна або не кожны раз. Хутчэй за ўсё, справа ў іх.", "Часть сайтов отвечает медленно или не каждый раз. Скорее всего, дело в них."), false)
    }
    return (tr("Sites answer quickly enough for calls.", "Сайты адказваюць хутка, для званкоў гэтага дастаткова.", "Сайты отвечают быстро, для звонков этого достаточно."), false)
}

/** Measures the response of the router and of several sites at the same time. */
func collectResponse() -> Report {
    var report = Report()
    let isAllowed = Access.localNetwork.isDecided
    let address = isAllowed ? routerAddress() : nil
    if !isAllowed, Access.localNetwork.isAvailable {
        report.access = .localNetwork
    }
    var router: Probe?
    var sites = [Probe](repeating: Probe(time: nil, lost: probeCount), count: probedSites.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: probedSites.count + 1) { index in
        if index == probedSites.count {
            let result = address.map(probeRouter)
            lock.withLock { router = result }
        } else if let url = URL(string: probedSites[index].1) {
            let result = probeSite(url)
            lock.withLock { sites[index] = result }
        }
    }
    func row(_ title: String, _ probe: Probe, limit: Double) -> Row {
        guard let time = probe.time else {
            return Row(title: title, value: tr("no answer", "не адказаў", "не ответил"), warning: true)
        }
        let isSlow = time > limit
        let value = isSlow ? tr("slow", "павольна", "медленно") : probe.lost > 0 ? tr("not every time", "не кожны раз", "не каждый раз") : tr("fast", "хутка", "быстро")
        let loss = probe.lost == 0 ? "" : tr(", no answer \(probe.lost) of \(probe.total)", ", без адказу \(probe.lost) з \(probe.total)", ", без ответа \(probe.lost) из \(probe.total)")
        return Row(title: title, detail: tr("\(max(1, Int(time.rounded()))) ms", "\(max(1, Int(time.rounded()))) мс", "\(max(1, Int(time.rounded()))) мс") + loss, value: value, warning: isSlow || probe.lost > 0)
    }
    if let router {
        report.rows.append(row(tr("Router", "Роўтар", "Роутер"), router, limit: slowRouter))
    }
    report.rows += zip(probedSites, sites).map { row($0.0, $1, limit: slowSite) }
    (report.verdict, report.isBad) = describeResponse(router: router, sites: sites)
    if router != nil, router?.time == nil {
        report.notice = tr("To check the router, turn on \(appName) in the settings: \(SettingsPage.localNetwork.path).", "Каб праверыць роўтар, уключыце \(appName) у наладах: \(SettingsPage.localNetwork.path).", "Чтобы проверить роутер, включите \(appName) в Настройках: \(SettingsPage.localNetwork.path).")
        report.isIncomplete = true
    }
    return report
}

/** Explains the measured speed in words. */
func describeSpeed(down: Double, up: Double) -> (text: String, isBad: Bool) {
    let calls = up < callSpeed ? tr(" You will be hard to see in video calls.", " У відэазванках вас будзе дрэнна відаць.", " В видеозвонках вас будет плохо видно.") : ""
    if down >= bestFilmSpeed {
        return (tr("The internet is good: enough for movies in the highest quality\(calls.isEmpty ? " and video calls." : "." + calls)", "Інтэрнэт добры: хопіць для фільмаў у найвышэйшай якасці\(calls.isEmpty ? " і відэазванкоў." : "." + calls)", "Интернет хороший: хватит для фильмов в самом высоком качестве\(calls.isEmpty ? " и видеозвонков." : "." + calls)"), !calls.isEmpty)
    }
    if down >= filmSpeed {
        return (tr("The internet is fine: enough for movies in good quality\(calls.isEmpty ? " and video calls." : "." + calls)", "Інтэрнэт нармальны: хопіць для фільмаў у добрай якасці\(calls.isEmpty ? " і відэазванкоў." : "." + calls)", "Интернет нормальный: хватит для фильмов в хорошем качестве\(calls.isEmpty ? " и видеозвонков." : "." + calls)"), !calls.isEmpty)
    }
    if down >= callSpeed {
        return (tr("The internet is slow: movies may stop, but it is enough for pages\(calls.isEmpty ? " and a video call." : "." + calls)", "Інтэрнэт павольны: фільмы могуць спыняцца, але для старонак\(calls.isEmpty ? " і відэазванка хопіць." : " хопіць." + calls)", "Интернет медленный: фильмы могут останавливаться, но для страниц\(calls.isEmpty ? " и видеозвонка хватит." : " хватит." + calls)"), true)
    }
    return (down >= pageSpeed ? tr("The internet is poor: enough only for pages and mail.", "Інтэрнэт дрэнны: хопіць толькі для старонак і пошты.", "Интернет плохой: хватит только для страниц и почты.") : tr("The internet is very poor: even pages will take long to open.", "Інтэрнэт вельмі дрэнны: нават старонкі будуць адкрывацца доўга.", "Интернет очень плохой: даже страницы будут открываться долго."), true)
}

/** Measures the speed of the internet with the tool of macOS. */
func collectSpeed() -> Report {
    var report = Report()
    let output = run("/usr/bin/networkQuality", ["-c", "-s", "-M", "\(speedDuration)"], timeout: Double(speedDuration) * 3).output
    let result = (try? JSONSerialization.jsonObject(with: Data(output.utf8))) as? [String: Any]
    guard let down = (result?["dl_throughput"] as? NSNumber)?.doubleValue, let up = (result?["ul_throughput"] as? NSNumber)?.doubleValue,
        down > 0, up > 0
    else {
        report.isBad = !hasInternet()
        report.verdict = report.isBad
            ? tr("Could not measure the speed. Check your internet connection.", "Вымераць хуткасць не ўдалося. Праверце інтэрнэт.", "Измерить скорость не получилось. Проверьте интернет.")
            : tr("Could not measure the speed. The internet works.", "Вымераць хуткасць не ўдалося. Інтэрнэт працуе.", "Измерить скорость не получилось. Интернет работает.")
        return report
    }
    let megabits = (down: down / 1_000_000, up: up / 1_000_000)
    (report.verdict, report.isBad) = describeSpeed(down: megabits.down, up: megabits.up)
    report.rows = [
        Row(title: tr("Download speed", "Хуткасць спампоўвання", "Скорость скачивания"), detail: tr("movies, pages, files", "фільмы, старонкі, файлы", "фильмы, страницы, файлы"), value: tr("about \(Int(megabits.down.rounded())) Mbps", "прыкладна \(Int(megabits.down.rounded())) Мбіт/с", "примерно \(Int(megabits.down.rounded())) Мбит/с"), warning: megabits.down < filmSpeed),
        Row(title: tr("Upload speed", "Хуткасць адпраўкі", "Скорость отправки"), detail: tr("video calls, sending files", "відэазванкі, адпраўка файлаў", "видеозвонки, отправка файлов"), value: tr("about \(Int(megabits.up.rounded())) Mbps", "прыкладна \(Int(megabits.up.rounded())) Мбіт/с", "примерно \(Int(megabits.up.rounded())) Мбит/с"), warning: megabits.up < callSpeed),
    ]
    report.notice = isVpnActive() ? tr("Measured through the VPN. It may be faster without it.", "Вымералі праз VPN. Без яго можа быць хутчэй.", "Измерили через VPN. Без него может быть быстрее.") : nil
    return report
}
