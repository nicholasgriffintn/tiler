import Foundation

extension CGRect {
  var area: CGFloat { isNull ? 0 : width * height }

  func fitted(in bounds: CGRect) -> CGRect {
    let width = min(width, bounds.width)
    let height = min(height, bounds.height)
    return CGRect(
      x: min(max(minX, bounds.minX), bounds.maxX - width),
      y: min(max(minY, bounds.minY), bounds.maxY - height),
      width: width, height: height
    )
  }

  func flipped(around height: CGFloat) -> CGRect {
    CGRect(x: minX, y: height - maxY, width: width, height: self.height)
  }
}
