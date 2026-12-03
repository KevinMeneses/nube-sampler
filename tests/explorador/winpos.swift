// Imprime "id x y w h" (puntos de pantalla) de la ventana del proceso <pid> cuyo título contiene <texto>.
// Uso: swift winpos.swift <pid> <texto>
import CoreGraphics
let pid = Int(CommandLine.arguments[1])!, want = CommandLine.arguments[2]
let l = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]]
for w in l {
  guard let p = w["kCGWindowOwnerPID"] as? Int, p == pid, let n = w["kCGWindowName"] as? String, n.contains(want),
        let b = w["kCGWindowBounds"] as? [String: Double], (b["Width"] ?? 0) > 300 else { continue }
  print(w["kCGWindowNumber"]!, Int(b["X"]!), Int(b["Y"]!), Int(b["Width"]!), Int(b["Height"]!)); break
}
