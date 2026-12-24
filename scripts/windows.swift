import CoreGraphics
import Foundation
// Prints "x,y,w,h" of the union of the on-screen windows owned by the given pid.
let pid = Int32(CommandLine.arguments[1])!
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
var rects: [(Int, CGRect)] = []
for w in list where (w[kCGWindowOwnerPID as String] as? Int32) == pid {
    let b = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
    if b.width > 200 && b.height > 150 { rects.append((w[kCGWindowNumber as String] as! Int, b)) }
}
guard !rects.isEmpty else { exit(1) }
let u = rects.dropFirst().reduce(rects[0].1) { $0.union($1.1) }
print("\(Int(u.minX)),\(Int(u.minY)),\(Int(u.width)),\(Int(u.height))")
