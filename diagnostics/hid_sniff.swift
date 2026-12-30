import Foundation
import IOKit.hid

final class State {
    static var counts: [String: Int] = [:]
    static var lastUsage: [String: String] = [:]
}

let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
let m1: [String: Int] = [kIOHIDDeviceUsagePageKey: 1, kIOHIDDeviceUsageKey: 4]
let m2: [String: Int] = [kIOHIDDeviceUsagePageKey: 1, kIOHIDDeviceUsageKey: 5]
IOHIDManagerSetDeviceMatchingMultiple(mgr, [m1, m2] as CFArray)

IOHIDManagerRegisterInputValueCallback(mgr, { _, _, _, value in
    let elem = IOHIDValueGetElement(value)
    let dev = IOHIDElementGetDevice(elem)
    var name = "?"
    if let p = IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String { name = p }
    State.counts[name, default: 0] += 1
    State.lastUsage[name] = "page \(IOHIDElementGetUsagePage(elem)) usage \(IOHIDElementGetUsage(elem)) val \(IOHIDValueGetIntegerValue(value))"
}, nil)

IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
let r = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
print("manager open result: \(r) (0 = ok)")
if let devs = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice> {
    for d in devs {
        let p = IOHIDDeviceGetProperty(d, kIOHIDProductKey as CFString) as? String ?? "?"
        print("matched device: \(p)")
    }
}
setbuf(stdout, nil)
let start = Date()
for _ in 0..<30 {
    _ = CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 5.0, false)
    let t = Int(Date().timeIntervalSince(start))
    print("t+\(t)s counts: \(State.counts)  last: \(State.lastUsage)")
}
print("done")
