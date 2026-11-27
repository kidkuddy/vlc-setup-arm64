import Foundation

/// Port VLC's web interface listens on; the phone app connects here.
let vlcWebPort = 8080

/// Parses `lsof -F pc` output ("p<pid>" then "c<command>" lines) into listeners.
func parseListeners(_ lsofOutput: String) -> [(pid: Int, name: String)] {
    var result: [(Int, String)] = []
    var pid: Int?
    for line in lsofOutput.split(separator: "\n") {
        if line.hasPrefix("p") { pid = Int(line.dropFirst()) }
        else if line.hasPrefix("c"), let p = pid { result.append((p, String(line.dropFirst()))) }
    }
    return result
}

/// The program other than VLC listening on VLC's web port, e.g. "node (pid 27800)".
/// Only sees this user's processes (lsof without root).
func webPortBlocker() -> String? {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
    p.arguments = ["-nP", "-iTCP:\(vlcWebPort)", "-sTCP:LISTEN", "-F", "pc"]
    p.standardOutput = out
    p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return nil }
    let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    return parseListeners(text).first { $0.name != "VLC" }.map { "\($0.name) (pid \($0.pid))" }
}

func webPortBlockedMessage(_ blocker: String) -> String {
    "\(blocker) is using port \(vlcWebPort), which VLC's web interface needs, so your phone can't reach VLC.\n\nQuit that program, then restart VLC."
}
