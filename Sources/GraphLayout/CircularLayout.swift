import Foundation

/// Places nodes in input order around a circle, starting at the top and going clockwise (y down).
public struct CircularLayout: GraphLayoutAlgorithm, Sendable {
    /// The minimum gap between neighboring nodes on the circle.
    public var spacing: Double
    /// Minimum radius. The radius grows as needed so nodes don't overlap.
    public var minimumRadius: Double

    /// Creates a circular layout.
    public init(spacing: Double = 20, minimumRadius: Double = 0) {
        self.spacing = spacing
        self.minimumRadius = minimumRadius
    }

    public func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID> {
        let indexed = IndexedGraph(graph)
        let count = indexed.count
        guard count > 1 else {
            return indexed.makeGeometry(centers: Array(repeating: LayoutPoint(x: 0, y: 0), count: count))
        }
        // Give each node an arc share proportional to its diagonal.
        let diagonals = indexed.sizes.map { ($0.width * $0.width + $0.height * $0.height).squareRoot() + spacing }
        let circumference = diagonals.reduce(0, +)
        var radius = max(minimumRadius, circumference / (2 * .pi))
        // Chords are shorter than arcs, so grow until neighbours clear each other.
        func chordsFit() -> Bool {
            (0..<count).allSatisfy { index in
                let next = (index + 1) % count
                let arc = (diagonals[index] + diagonals[next]) / 2
                let chord = 2 * radius * sin(min(arc / circumference * .pi, .pi / 2))
                return chord >= arc - spacing
            }
        }
        while !chordsFit() {
            radius *= 1.05
        }
        var centers: [LayoutPoint] = []
        var arc = 0.0
        for diagonal in diagonals {
            let angle = (arc + diagonal / 2) / circumference * 2 * .pi - .pi / 2
            centers.append(LayoutPoint(x: radius * cos(angle), y: radius * sin(angle)))
            arc += diagonal
        }
        return indexed.makeGeometry(centers: centers)
    }
}
