// clic sintetico que actualiza el estado del boton del sistema (fuente hidSystemState): REAPER lee mouse_cap de ese
// estado, y con los eventos de cliclick a veces queda "apretado" segundos tras soltar (medido en tests/explorador).
// uso: clic x y [veces, 0 = solo mover] [ms apretado] [ms entre clics]   (veces 2 = doble clic, con clickState 1 y 2)
import Foundation
import CoreGraphics

let a = CommandLine.arguments
let x = Double(a[1])!, y = Double(a[2])!
let times = a.count > 3 ? Int(a[3])! : 1
let hold = a.count > 4 ? UInt32(a[4])! : 80
let gap = a.count > 5 ? UInt32(a[5])! : 90
let src = CGEventSource(stateID: .hidSystemState)
let p = CGPoint(x: x, y: y)
CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
usleep(30_000)
for k in stride(from: 1, through: times, by: 1) {   // veces 0 = solo mover
    for t in [CGEventType.leftMouseDown, .leftMouseUp] {
        let e = CGEvent(mouseEventSource: src, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!
        e.setIntegerValueField(.mouseEventClickState, value: Int64(k))
        e.post(tap: .cghidEventTap)
        usleep((t == .leftMouseDown ? hold : gap) * 1000)
    }
}
