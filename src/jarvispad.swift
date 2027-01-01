// JarvisPad daemon — Pro Controller (GCController) -> UDP 127.0.0.1:28900 -> xinput9_1_0.dll in TM prefix
import Foundation
import GameController
import Darwin

setbuf(stdout, nil)
let PORT: UInt16 = 28900
let sock = socket(AF_INET, SOCK_DGRAM, 0)
var addr = sockaddr_in()
addr.sin_family = sa_family_t(AF_INET)
addr.sin_port = PORT.bigEndian
addr.sin_addr.s_addr = inet_addr("127.0.0.1")

var seq: UInt32 = 0
func send(_ st: (b: UInt16, lt: UInt8, rt: UInt8, lx: Int16, ly: Int16, rx: Int16, ry: Int16)) {
    seq &+= 1
    var p = Data("JPAD".utf8)
    withUnsafeBytes(of: seq.littleEndian) { p.append(contentsOf: $0) }
    withUnsafeBytes(of: st.b.littleEndian) { p.append(contentsOf: $0) }
    p.append(st.lt); p.append(st.rt)
    for v in [st.lx, st.ly, st.rx, st.ry] { withUnsafeBytes(of: v.littleEndian) { p.append(contentsOf: $0) } }
    _ = p.withUnsafeBytes { raw in
        withUnsafeBytes(of: &addr) { a in
            sendto(sock, raw.baseAddress, p.count, 0, a.baseAddress!.assumingMemoryBound(to: sockaddr.self), socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
}

func ax(_ v: Float) -> Int16 { Int16(max(-32767, min(32767, v * 32767))) }

var pad: GCExtendedGamepad? = nil
func adopt(_ c: GCController?) {
    pad = c?.extendedGamepad
    print(pad != nil ? "► pad: \(c?.vendorName ?? "?") — streaming" : "► no pad — waiting (press a button on the controller)")
}

NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { n in
    if pad == nil, let c = n.object as? GCController { adopt(c) }
}
NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { n in
    if let c = n.object as? GCController, c.extendedGamepad === pad { adopt(GCController.controllers().first(where: { $0.extendedGamepad != nil && $0.extendedGamepad !== pad })) }
}
adopt(GCController.controllers().first(where: { $0.extendedGamepad != nil }))

let timer = DispatchSource.makeTimerSource(queue: .main)
timer.schedule(deadline: .now(), repeating: .milliseconds(8))  // ~120 Hz
timer.setEventHandler {
    guard let g = pad else { return }
    var b: UInt16 = 0
    if g.dpad.up.isPressed { b |= 0x0001 }
    if g.dpad.down.isPressed { b |= 0x0002 }
    if g.dpad.left.isPressed { b |= 0x0004 }
    if g.dpad.right.isPressed { b |= 0x0008 }
    if g.buttonMenu.isPressed { b |= 0x0010 }
    if g.buttonOptions?.isPressed == true { b |= 0x0020 }
    if g.leftThumbstickButton?.isPressed == true { b |= 0x0040 }
    if g.rightThumbstickButton?.isPressed == true { b |= 0x0080 }
    if g.leftShoulder.isPressed { b |= 0x0100 }
    if g.rightShoulder.isPressed { b |= 0x0200 }
    if g.buttonA.isPressed { b |= 0x1000 }
    if g.buttonB.isPressed { b |= 0x2000 }
    if g.buttonX.isPressed { b |= 0x4000 }
    if g.buttonY.isPressed { b |= 0x8000 }
    send((b: b,
          lt: UInt8(max(0, min(255, g.leftTrigger.value * 255))),
          rt: UInt8(max(0, min(255, g.rightTrigger.value * 255))),
          lx: ax(g.leftThumbstick.xAxis.value), ly: ax(g.leftThumbstick.yAxis.value),
          rx: ax(g.rightThumbstick.xAxis.value), ry: ax(g.rightThumbstick.yAxis.value)))
}
timer.resume()
print("JarvisPad daemon up — UDP -> 127.0.0.1:\(PORT) @120Hz. Ctrl-C to quit.")
RunLoop.main.run()
