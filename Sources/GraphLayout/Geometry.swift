/// A point in layout space. The y-axis points down.
public struct LayoutPoint: Hashable, Sendable {
    /// The horizontal coordinate.
    public var x: Double
    /// The vertical coordinate.
    public var y: Double

    /// Creates a point.
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// A width and height.
public struct LayoutSize: Hashable, Sendable {
    /// The horizontal extent.
    public var width: Double
    /// The vertical extent.
    public var height: Double

    /// Creates a size.
    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

/// A rectangle in layout space.
public struct LayoutRect: Hashable, Sendable {
    /// The top-left corner.
    public var origin: LayoutPoint
    /// The width and height.
    public var size: LayoutSize

    /// Creates a rectangle.
    public init(origin: LayoutPoint, size: LayoutSize) {
        self.origin = origin
        self.size = size
    }

    /// The center point.
    public var center: LayoutPoint {
        LayoutPoint(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
    }
}

#if canImport(CoreGraphics)
import CoreGraphics

extension LayoutPoint {
    /// Creates a point from a Core Graphics point.
    public init(_ point: CGPoint) {
        self.init(x: Double(point.x), y: Double(point.y))
    }

    /// The point as a Core Graphics point.
    public var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }
}

extension LayoutSize {
    /// Creates a size from a Core Graphics size.
    public init(_ size: CGSize) {
        self.init(width: Double(size.width), height: Double(size.height))
    }

    /// The size as a Core Graphics size.
    public var cgSize: CGSize {
        CGSize(width: width, height: height)
    }
}

extension LayoutRect {
    /// Creates a rectangle from a Core Graphics rectangle.
    public init(_ rect: CGRect) {
        self.init(origin: LayoutPoint(rect.origin), size: LayoutSize(rect.size))
    }

    /// The rectangle as a Core Graphics rectangle.
    public var cgRect: CGRect {
        CGRect(origin: origin.cgPoint, size: size.cgSize)
    }
}
#endif
