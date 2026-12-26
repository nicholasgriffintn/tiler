import Foundation

enum Orientation: String, CaseIterable {
  case landscape = "Landscape"
  case portrait = "Portrait"

  init(_ frame: CGRect) {
    self = frame.width >= frame.height ? .landscape : .portrait
  }
}

enum Action: String, CaseIterable {
  case left, right, up, down
  case topLeft, topRight, bottomLeft, bottomRight
  case firstThird, centerThird, lastThird
  case firstTwoThirds, centerTwoThirds, lastTwoThirds
  case previousDisplay, nextDisplay
  case maximize, center, restore

  static let groups: [[Action]] = [
    [.left, .right, .up, .down],
    [.topLeft, .topRight, .bottomLeft, .bottomRight],
    [.firstThird, .centerThird, .lastThird],
    [.firstTwoThirds, .centerTwoThirds, .lastTwoThirds],
    [.previousDisplay, .nextDisplay],
    [.maximize, .center, .restore],
  ]

  func title(_ orientation: Orientation) -> String {
    let horizontal = orientation == .landscape
    switch self {
    case .left: return "Left half"
    case .right: return "Right half"
    case .up: return "Top half"
    case .down: return "Bottom half"
    case .topLeft: return "Top left"
    case .topRight: return "Top right"
    case .bottomLeft: return "Bottom left"
    case .bottomRight: return "Bottom right"
    case .firstThird: return horizontal ? "Left third" : "Top third"
    case .centerThird: return "Centre third"
    case .lastThird: return horizontal ? "Right third" : "Bottom third"
    case .firstTwoThirds: return horizontal ? "Left two thirds" : "Top two thirds"
    case .centerTwoThirds: return "Centre two thirds"
    case .lastTwoThirds: return horizontal ? "Right two thirds" : "Bottom two thirds"
    case .previousDisplay: return "Previous display"
    case .nextDisplay: return "Next display"
    case .maximize: return "Maximise"
    case .center: return "Centre"
    case .restore: return "Restore"
    }
  }
}

struct Display {
  let frame: CGRect
  let area: CGRect

  var orientation: Orientation { Orientation(frame) }

  static func containing(_ window: CGRect, in displays: [Display]) -> Int? {
    displays.indices.max {
      window.intersection(displays[$0].frame).area < window.intersection(displays[$1].frame).area
    }
  }

  func target(_ action: Action, window: CGRect, gap: CGFloat) -> CGRect {
    let bounds = area.insetBy(dx: gap, dy: gap)
    if action == .center {
      return CGRect(
        x: (bounds.midX - window.width / 2).rounded(),
        y: (bounds.midY - window.height / 2).rounded(),
        width: window.width, height: window.height
      ).fitted(in: bounds)
    }

    func tile(_ x: Int, _ y: Int, _ width: Int, _ height: Int) -> CGRect {
      let dx = (bounds.width + gap) / 6
      let dy = (bounds.height + gap) / 6
      let left = (CGFloat(x) * dx).rounded()
      let top = (CGFloat(y) * dy).rounded()
      return CGRect(
        x: bounds.minX + left, y: bounds.minY + top,
        width: (CGFloat(x + width) * dx).rounded() - left - gap,
        height: (CGFloat(y + height) * dy).rounded() - top - gap
      )
    }

    func strip(_ offset: Int, _ length: Int) -> CGRect {
      orientation == .landscape ? tile(offset, 0, length, 6) : tile(0, offset, 6, length)
    }

    switch action {
    case .left: return tile(0, 0, 3, 6)
    case .right: return tile(3, 0, 3, 6)
    case .up: return tile(0, 0, 6, 3)
    case .down: return tile(0, 3, 6, 3)
    case .topLeft: return tile(0, 0, 3, 3)
    case .topRight: return tile(3, 0, 3, 3)
    case .bottomLeft: return tile(0, 3, 3, 3)
    case .bottomRight: return tile(3, 3, 3, 3)
    case .firstThird: return strip(0, 2)
    case .centerThird: return strip(2, 2)
    case .lastThird: return strip(4, 2)
    case .firstTwoThirds: return strip(0, 4)
    case .centerTwoThirds: return strip(1, 4)
    case .lastTwoThirds: return strip(2, 4)
    case .maximize: return bounds
    case .previousDisplay, .nextDisplay, .restore, .center: return window
    }
  }

  func transfer(_ window: CGRect, to other: Display) -> CGRect {
    let dx = other.area.width / area.width
    let dy = other.area.height / area.height
    return CGRect(
      x: other.area.minX + ((window.minX - area.minX) * dx).rounded(),
      y: other.area.minY + ((window.minY - area.minY) * dy).rounded(),
      width: (window.width * dx).rounded(), height: (window.height * dy).rounded()
    ).fitted(in: other.area)
  }
}
