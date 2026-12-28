import Foundation

@main
struct TilerTests {
  static func main() {
    // Inspect the request without executing it or changing any permissions.
    for id in [nil, "", "another.app"] {
      precondition((try? AccessibilityRepair.resetProcess(for: id)) == nil)
    }
    let id = "local.nicholasgriffin.Tiler"
    let reset = try! AccessibilityRepair.resetProcess(for: id)
    precondition(reset.arguments == ["reset", "Accessibility", id])
    print("Passed Tiler-only Accessibility reset checks")

    let frame = CGRect(x: -1513, y: -200, width: 1513, height: 982)
    let visible = CGRect(x: -1513, y: -168, width: 1513, height: 900)
    let screen = Display(frame: frame, area: visible)
    let portrait = Display(
      frame: CGRect(x: 0, y: 0, width: 900, height: 1600),
      area: CGRect(x: 0, y: 24, width: 900, height: 1560))
    let window = CGRect(x: -750, y: 0, width: 800, height: 500)
    precondition(Display.containing(window, in: [portrait, screen]) == 1)
    precondition(
      CGRect(x: -100, y: 1000, width: 500, height: 600).flipped(around: 1000).minY == -600)
    for gap: CGFloat in [0, 7, 32] {
      let left = screen.target(.left, window: window, gap: gap)
      let right = screen.target(.right, window: window, gap: gap)
      precondition(left.maxX + gap == right.minX)
      precondition(left.union(right) == visible.insetBy(dx: gap, dy: gap))
      let tiles = [Action.firstThird, .centerThird, .lastThird].map {
        portrait.target($0, window: window, gap: gap)
      }
      precondition(tiles[0].maxY + gap == tiles[1].minY)
      precondition(tiles[1].maxY + gap == tiles[2].minY)
      precondition(
        tiles[1].union(tiles[2]) == portrait.target(.lastTwoThirds, window: window, gap: gap))
    }
    precondition(screen.transfer(visible, to: portrait) == portrait.area)
    precondition(screen.target(.center, window: window, gap: 0).size == window.size)
    precondition(screen.target(.bottomRight, window: window, gap: 0).maxY == visible.maxY)
    print("Passed layout, spacing and display checks")

    let suite = "TilerTests.\(UUID().uuidString)"
    guard let store = UserDefaults(suiteName: suite) else { fatalError("Cannot open preferences") }
    defer { store.removePersistentDomain(forName: suite) }
    var bindings = Bindings(defaults: store)
    let original = bindings[.landscape]
    let portraitKeys = bindings[.portrait]
    precondition(bindings.assign(original[.left], to: .right, in: .landscape) == .left)
    precondition(bindings[.landscape] == original)
    precondition(bindings.assign(nil, to: .left, in: .landscape) == nil)
    precondition(bindings.assign(original[.left], to: .right, in: .landscape) == nil)
    bindings.save(.landscape, defaults: store)
    var saved = Bindings(defaults: store)
    precondition(saved[.landscape][.left] == nil && saved[.landscape][.right] == original[.left])
    precondition(saved[.portrait] == portraitKeys)
    saved.reset(.landscape)
    precondition(saved[.landscape] == original)
    print("Passed duplicate, reassignment, persistence and profile reset checks")
  }
}
