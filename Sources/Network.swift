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
    ("Yandex", "https://ya.ru/robots.txt"),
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

/**
 * Describes the probes in words.
 *
 * - looks for a problem from the router to the single sites
 * - sets the state and the text of the report
 */
func describeResponse(router: Probe?, sites: [Probe], in report: inout Report) {
    guard let fastest = sites.compactMap(\.time).min() else {
        report.isBad = true
        report.verdict = tr("Sites do not answer", "Сайты не адказваюць", "Сайты не отвечают")
        report.tip = tr("Check the Wi-Fi or the cable.", "Праверце Wi-Fi або кабель.", "Проверьте Wi-Fi или кабель.")
        return
    }
    let answered = sites.filter { $0.time != nil }
    if let router, let time = router.time, time > slowRouter || router.lost > 1 {
        report.isBad = true
        report.verdict = tr("The router answers slowly", "Роўтар адказвае павольна", "Роутер отвечает медленно")
        report.tip = tr("Move closer or restart it.", "Сядзьце бліжэй або перазагрузіце яго.", "Сядьте ближе или перезагрузите его.")
    } else if answered.count < sites.count {
        report.state = .limited
        report.verdict = tr("Some sites do not open", "Частка сайтаў не адкрываецца", "Часть сайтов не открывается")
        report.note = tr("The internet works.", "Інтэрнэт працуе.", "Интернет работает.")
    } else if fastest > slowSite {
        let step = isVpnActive() ? tr(" Try turning off the VPN.", " Паспрабуйце выключыць VPN.", " Попробуйте выключить VPN.") : tr(" It does not look like a Wi-Fi problem, ask your provider.", " Падобна, справа не ў Wi-Fi, спытайце правайдара.", " Похоже, дело не в Wi-Fi, спросите провайдера.")
        report.isBad = true
        report.verdict = tr("Sites answer slowly", "Сайты адказваюць павольна", "Сайты отвечают медленно")
        let effect = tr("Calls may have pauses.", "У званках магчымыя паўзы.", "В звонках возможны паузы.")
        if router?.time == nil, !isVpnActive() {
            report.note = effect
        } else {
            report.tip = effect + step
        }
    } else if answered.allSatisfy({ $0.lost > 0 }) {
        report.isBad = true
        report.verdict = tr("Sites do not answer every time", "Сайты адказваюць не кожны раз", "Сайты отвечают не каждый раз")
        report.note = tr("The sound may drop in calls.", "У званках можа прападаць гук.", "В звонках может пропадать звук.")
    } else if answered.contains(where: { $0.lost > 0 || ($0.time ?? 0) > slowSite }) {
        report.state = .advising
        report.verdict = answered.contains { ($0.time ?? 0) > slowSite }
            ? tr("Some sites answer slowly", "Частка сайтаў адказвае павольна", "Часть сайтов отвечает медленно")
            : tr("Some sites do not answer every time", "Частка сайтаў адказвае не кожны раз", "Часть сайтов отвечает не каждый раз")
        report.tip = tr("The sites themselves are most likely the cause.", "Хутчэй за ўсё, справа ў саміх сайтах.", "Скорее всего, дело в самих сайтах.")
    } else {
        report.verdict = tr("Enough for calls", "Хопіць для званкоў", "Хватит для звонков")
    }
}

/**
 * Measures the response of the router and of several sites at the same time.
 *
 * - probes every address
 * - describes the result in words
 * - puts the rows that need attention first when the report calls for it
 */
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
            return Row(title: title, value: tr("No answer", "Не адказаў", "Не ответил"), measurement: "", warning: true)
        }
        let isSlow = time > limit
        let value = isSlow ? tr("Slow", "Павольна", "Медленно") : probe.lost > 0 ? tr("Not every time", "Не кожны раз", "Не каждый раз") : tr("Fast", "Хутка", "Быстро")
        let duration = max(1, Int(time.rounded()))
        let loss = probe.lost == 0 ? "" : tr("No answer \(probe.lost) of \(probe.total), ", "Без адказу \(probe.lost) з \(probe.total), ", "Без ответа \(probe.lost) из \(probe.total), ")
        return Row(title: title, value: value, measurement: loss + tr("\(duration) ms", "\(duration) мс", "\(duration) мс"), warning: isSlow || probe.lost > 0)
    }
    if let router {
        report.rows.append(row(tr("Router", "Роўтар", "Роутер"), router, limit: slowRouter))
    }
    report.rows += zip(probedSites, sites).map { row($0.0, $1, limit: slowSite) }
    describeResponse(router: router, sites: sites, in: &report)
    if report.isBad || report.state == .advising {
        report.rows = report.rows.filter(\.warning) + report.rows.filter { !$0.warning }
    }
    if router != nil, router?.time == nil {
        report.notice = tr("To check the router, turn on \(appName) in the settings: \(SettingsPage.localNetwork.path).", "Каб праверыць роўтар, уключыце \(appName) у наладах: \(SettingsPage.localNetwork.path).", "Чтобы проверить роутер, включите \(appName) в Настройках: \(SettingsPage.localNetwork.path).")
        report.isIncomplete = true
    }
    return report
}

/**
 * Describes the measured speed in words.
 *
 * - names the speed by the download, or by the upload when only the upload is low
 * - tells what the speed is enough for
 */
func describeSpeed(down: Double, up: Double, in report: inout Report) {
    let hasCalls = up >= callSpeed
    report.isBad = down < filmSpeed || !hasCalls
    if down < pageSpeed {
        report.verdict = tr("Almost none", "Амаль няма", "Почти нет")
        report.note = tr("Even pages will take long to open.", "Нават старонкі будуць адкрывацца доўга.", "Даже страницы будут открываться долго.")
        return
    }
    if down < callSpeed {
        report.verdict = tr("Very low", "Вельмі нізкая", "Очень низкая")
        report.note = tr("Enough only for pages and mail.", "Хопіць толькі для старонак і пошты.", "Хватит только для страниц и почты.")
        return
    }
    if down >= filmSpeed, !hasCalls {
        report.verdict = tr("Low upload", "Нізкая адпраўка", "Низкая отправка")
    } else {
        report.verdict = down >= bestFilmSpeed ? tr("Good", "Добрая", "Хорошая") : down >= filmSpeed ? tr("Fine", "Нармальная", "Нормальная") : tr("Low", "Нізкая", "Низкая")
    }
    let calls = hasCalls
        ? tr("Enough for video calls.", "Для відэазванкоў хопіць.", "Для видеозвонков хватит.") : tr("You will be hard to see in video calls.", "У відэазванках вас будзе дрэнна відаць.", "В видеозвонках вас будет плохо видно.")
    let films = down >= bestFilmSpeed
        ? tr("Enough for movies in the highest quality. ", "Хопіць для фільмаў у найвышэйшай якасці. ", "Хватит для фильмов в самом высоком качестве. ")
        : down >= filmSpeed
            ? tr("Enough for movies in good quality. ", "Хопіць для фільмаў у добрай якасці. ", "Хватит для фильмов в хорошем качестве. ") : tr("Movies may stop. ", "Фільмы могуць спыняцца. ", "Фильмы могут останавливаться. ")
    report.note = films + calls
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
        report.verdict = tr("Could not measure", "Вымераць не ўдалося", "Измерить не получилось")
        report.tip = report.isBad ? tr("Check your internet connection.", "Праверце інтэрнэт.", "Проверьте интернет.") : nil
        report.note = report.isBad ? nil : tr("The internet works.", "Інтэрнэт працуе.", "Интернет работает.")
        report.state = .unchecked
        return report
    }
    let megabits = (down: down / 1_000_000, up: up / 1_000_000)
    describeSpeed(down: megabits.down, up: megabits.up, in: &report)
    report.rows = [
        Row(title: tr("Download speed", "Хуткасць спампоўвання", "Скорость скачивания"), value: tr("about \(Int(megabits.down.rounded())) Mbps", "прыкладна \(Int(megabits.down.rounded())) Мбіт/с", "примерно \(Int(megabits.down.rounded())) Мбит/с"), warning: megabits.down < filmSpeed),
        Row(title: tr("Upload speed", "Хуткасць адпраўкі", "Скорость отправки"), value: tr("about \(Int(megabits.up.rounded())) Mbps", "прыкладна \(Int(megabits.up.rounded())) Мбіт/с", "примерно \(Int(megabits.up.rounded())) Мбит/с"), warning: megabits.up < callSpeed),
    ]
    report.notice = isVpnActive() ? tr("Measured through the VPN. It may be faster without it.", "Вымералі праз VPN. Без яго можа быць хутчэй.", "Измерили через VPN. Без него может быть быстрее.") : nil
    return report
}
