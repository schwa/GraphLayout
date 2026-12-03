import Foundation

/// Fruchterman–Reingold force-directed layout. Deterministic: same input gives same output.
/// Edge direction and ports are ignored. A final pass pushes overlapping nodes apart.
public struct ForceDirectedLayout: GraphLayoutAlgorithm, Sendable {
    /// Preferred gap between connected nodes' edges.
    public var edgeLength: Double
    /// The number of simulation steps.
    public var iterations: Int
    /// The minimum gap between nodes after overlap removal.
    public var spacing: Double

    /// Creates a force-directed layout.
    public init(edgeLength: Double = 60, iterations: Int = 300, spacing: Double = 10) {
        self.edgeLength = edgeLength
        self.iterations = iterations
        self.spacing = spacing
    }

    public func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID> {
        let indexed = IndexedGraph(graph)
        let count = indexed.count
        guard count > 0 else {
            return indexed.makeGeometry(centers: [])
        }
        let radii = indexed.sizes.map { ($0.width * $0.width + $0.height * $0.height).squareRoot() / 2 }
        let ideal = edgeLength + 2 * radii.reduce(0, +) / Double(count)
        let pairs = indexed.edges.compactMap { edge -> (Int, Int)? in
            guard let edge, edge.source != edge.target else {
                return nil
            }
            return (edge.source, edge.target)
        }

        // Start on a golden-angle spiral so the result doesn't depend on a random seed.
        var x = (0..<count).map { ideal * Double($0).squareRoot() * cos(Double($0) * 2.399963) }
        var y = (0..<count).map { ideal * Double($0).squareRoot() * sin(Double($0) * 2.399963) }

        var temperature = ideal * Double(count).squareRoot()
        let cooling = pow(0.01, 1 / Double(max(iterations, 1)))
        for _ in 0..<iterations {
            var dx = Array(repeating: 0.0, count: count)
            var dy = Array(repeating: 0.0, count: count)
            for first in 0..<count {
                for second in (first + 1)..<count {
                    var deltaX = x[first] - x[second]
                    var deltaY = y[first] - y[second]
                    var distance = (deltaX * deltaX + deltaY * deltaY).squareRoot()
                    if distance < 1e-6 {
                        deltaX = Double(first - second) * 1e-3 + 1e-3
                        deltaY = 1e-3
                        distance = (deltaX * deltaX + deltaY * deltaY).squareRoot()
                    }
                    let gap = max(distance - radii[first] - radii[second], 1)
                    let force = ideal * ideal / gap
                    dx[first] += deltaX / distance * force
                    dy[first] += deltaY / distance * force
                    dx[second] -= deltaX / distance * force
                    dy[second] -= deltaY / distance * force
                }
            }
            for (source, target) in pairs {
                let deltaX = x[source] - x[target]
                let deltaY = y[source] - y[target]
                let distance = max((deltaX * deltaX + deltaY * deltaY).squareRoot(), 1e-6)
                let gap = max(distance - radii[source] - radii[target], 0)
                let force = gap * gap / ideal
                dx[source] -= deltaX / distance * force
                dy[source] -= deltaY / distance * force
                dx[target] += deltaX / distance * force
                dy[target] += deltaY / distance * force
            }
            for node in 0..<count {
                let length = (dx[node] * dx[node] + dy[node] * dy[node]).squareRoot()
                guard length > 0 else {
                    continue
                }
                let step = min(length, temperature)
                x[node] += dx[node] / length * step
                y[node] += dy[node] / length * step
            }
            temperature *= cooling
        }

        removeOverlaps(x: &x, y: &y, sizes: indexed.sizes)
        return indexed.makeGeometry(centers: (0..<count).map { LayoutPoint(x: x[$0], y: y[$0]) })
    }

    /// Pushes overlapping boxes apart along the axis of least overlap until none overlap.
    func removeOverlaps(x: inout [Double], y: inout [Double], sizes: [LayoutSize]) {
        let count = x.count
        for _ in 0..<1_000 {
            var moved = false
            for first in 0..<count {
                for second in (first + 1)..<count {
                    let overlapX = (sizes[first].width + sizes[second].width) / 2 + spacing - abs(x[first] - x[second])
                    let overlapY = (sizes[first].height + sizes[second].height) / 2 + spacing - abs(y[first] - y[second])
                    guard overlapX > 1e-9, overlapY > 1e-9 else {
                        continue
                    }
                    moved = true
                    if overlapX < overlapY {
                        let sign: Double = x[first] < x[second] || (x[first] == x[second] && first < second) ? -1 : 1
                        x[first] += sign * overlapX / 2
                        x[second] -= sign * overlapX / 2
                    } else {
                        let sign: Double = y[first] < y[second] || (y[first] == y[second] && first < second) ? -1 : 1
                        y[first] += sign * overlapY / 2
                        y[second] -= sign * overlapY / 2
                    }
                }
            }
            if !moved {
                return
            }
        }
    }
}
