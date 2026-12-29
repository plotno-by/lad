/**
 * @see https://ss64.com/mac/route.html
 * @see https://curl.se/docs/manpage.html
 */
import Foundation

/** Sites that tell whether the internet works. */
let knownSites = [
    "https://www.google.com/generate_204",
    "https://captive.apple.com/hotspot-detect.html",
    "https://www.wikipedia.org/",
    "https://ya.ru/robots.txt",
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

/** Tells whether at least one of the known sites answers. */
func hasInternet() -> Bool {
    let lock = NSLock()
    var isAnswered = false
    DispatchQueue.concurrentPerform(iterations: knownSites.count) { index in
        let status = run("/usr/bin/curl", ["-s", "-I", "-m", "3", "-A", "Mozilla/5.0", "-o", "/dev/null", "-w", "%{http_code}", knownSites[index]], timeout: 4).output
        if let code = Int(status), code > 0 {
            lock.withLock { isAnswered = true }
        }
    }
    return isAnswered
}
