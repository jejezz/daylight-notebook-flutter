// macOS: time from process start until the main window is on screen, and memory a few seconds later.
// Same measure as tool/spikes/perf/startup.ps1 (Windows): the window is shown only after the first Flutter frame
// (conventions/window-placement.md §5). Needs no screen-recording permission: only window owner/bounds are read.
//
//   flutter build macos --release
//   swift tool/perf/startup_macos.swift "build/macos/Build/Products/Release/Daylight Notebook.app" [runs] [settleSeconds]
//
// The app uses its real data folder and settings (release identifier). Run it on a machine without a real install,
// or back that data up first.

import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
  print("usage: startup_macos.swift <App.app> [runs] [settleSeconds]")
  exit(2)
}
let bundle = URL(fileURLWithPath: args[1])
let runs = args.count > 2 ? Int(args[2]) ?? 5 : 5
let settle = args.count > 3 ? Double(args[3]) ?? 4 : 4
guard let executable = Bundle(url: bundle)?.executableURL else {
  print("not an app bundle: \(bundle.path)")
  exit(2)
}

func windowOnScreen(pid: pid_t) -> Bool {
  guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
    return false
  }
  return list.contains { w in
    guard (w[kCGWindowOwnerPID as String] as? pid_t) == pid, (w[kCGWindowLayer as String] as? Int) == 0,
      let b = w[kCGWindowBounds as String] as? [String: CGFloat]
    else { return false }
    return (b["Height"] ?? 0) > 100 && (b["Width"] ?? 0) > 100
  }
}

func rssMB(pid: pid_t) -> Double {
  let ps = Process()
  ps.executableURL = URL(fileURLWithPath: "/bin/ps")
  ps.arguments = ["-o", "rss=", "-p", "\(pid)"]
  let pipe = Pipe()
  ps.standardOutput = pipe
  try? ps.run()
  ps.waitUntilExit()
  let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
  return (Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0) / 1024
}

print("| run | window ms | RSS MB |")
print("|---|---|---|")
var times: [Double] = []
for run in 1...runs {
  let process = Process()
  process.executableURL = executable
  process.standardOutput = FileHandle.nullDevice
  process.standardError = FileHandle.nullDevice
  let start = DispatchTime.now()
  try process.run()
  var visible: Double? = nil
  while visible == nil {
    if windowOnScreen(pid: process.processIdentifier) {
      visible = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e6
    } else if !process.isRunning || Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) > 30e9 {
      print("window did not appear")
      exit(1)
    } else {
      usleep(2000)
    }
  }
  Thread.sleep(forTimeInterval: settle)
  let rss = rssMB(pid: process.processIdentifier)
  print(String(format: "| %d | %.0f | %.0f |", run, visible!, rss))
  times.append(visible!)
  NSRunningApplication(processIdentifier: process.processIdentifier)?.terminate()
  let deadline = Date().addingTimeInterval(10)
  while process.isRunning && Date() < deadline { usleep(50000) }
  if process.isRunning { process.terminate() }
  Thread.sleep(forTimeInterval: 1)
}
let sorted = times.sorted()
print(String(format: "median %.0f ms, min %.0f ms, max %.0f ms", sorted[sorted.count / 2], sorted.first!, sorted.last!))
