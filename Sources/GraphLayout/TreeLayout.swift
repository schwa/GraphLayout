/// Tidy tree layout. Builds a spanning forest from roots (nodes with no incoming edges, then any unvisited node);
/// edges outside the forest are ignored for placement. Each parent is centered over its children.
public struct TreeLayout: GraphLayoutAlgorithm, Sendable {
    /// The direction from roots to leaves.
    public var direction: LayoutDirection
    /// The gap between levels.
    public var levelSpacing: Double
    /// The minimum gap between neighboring subtrees.
    public var siblingSpacing: Double
    /// Edges point from child to parent (e.g. dataflow into an output node) instead of parent to child.
    public var edgesPointToParent: Bool

    /// Creates a tree layout.
    public init(direction: LayoutDirection = .topToBottom, levelSpacing: Double = 40, siblingSpacing: Double = 20, edgesPointToParent: Bool = false) {
        self.direction = direction
        self.levelSpacing = levelSpacing
        self.siblingSpacing = siblingSpacing
        self.edgesPointToParent = edgesPointToParent
    }

    public func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID> {
        let indexed = IndexedGraph(graph)
        let count = indexed.count
        var childrenCandidates = Array(repeating: [Int](), count: count)
        var hasParent = Array(repeating: false, count: count)
        for edge in indexed.edges {
            guard let edge, edge.source != edge.target else {
                continue
            }
            let (parent, child) = edgesPointToParent ? (edge.target, edge.source) : (edge.source, edge.target)
            childrenCandidates[parent].append(child)
            hasParent[child] = true
        }

        var children = Array(repeating: [Int](), count: count)
        var depth = Array(repeating: 0, count: count)
        var visited = Array(repeating: false, count: count)
        var roots: [Int] = []
        let rootCandidates = (0..<count).filter { !hasParent[$0] } + Array(0..<count)
        for root in rootCandidates where !visited[root] {
            roots.append(root)
            visited[root] = true
            var queue = [root]
            var head = 0
            while head < queue.count {
                let node = queue[head]
                head += 1
                for child in childrenCandidates[node] where !visited[child] {
                    visited[child] = true
                    children[node].append(child)
                    depth[child] = depth[node] + 1
                    queue.append(child)
                }
            }
        }

        let extents = indexed.sizes.map { direction.extents(of: $0) }
        let maxDepth = depth.max() ?? 0
        var levelExtent = Array(repeating: 0.0, count: maxDepth + 1)
        for node in 0..<count {
            levelExtent[depth[node]] = max(levelExtent[depth[node]], extents[node].rank)
        }
        var levelCenter: [Double] = []
        var cursor = 0.0
        for extent in levelExtent {
            levelCenter.append(cursor + extent / 2)
            cursor += extent + levelSpacing
        }
        let rankTotal = cursor - levelSpacing

        // Contours: per depth, the min and max order coordinate a subtree occupies.
        typealias Contour = [Int: (low: Double, high: Double)]
        var order = Array(repeating: 0.0, count: count)

        func shift(_ node: Int, by amount: Double) {
            order[node] += amount
            for child in children[node] {
                shift(child, by: amount)
            }
        }

        func place(_ node: Int) -> Contour {
            let halfExtent = extents[node].order / 2
            guard !children[node].isEmpty else {
                order[node] = 0
                return [depth[node]: (-halfExtent, halfExtent)]
            }
            var merged: Contour = [:]
            for child in children[node] {
                var contour = place(child)
                if !merged.isEmpty {
                    var offset = -Double.infinity
                    for (level, span) in contour {
                        if let existing = merged[level] {
                            offset = max(offset, existing.high + siblingSpacing - span.low)
                        }
                    }
                    if offset.isFinite {
                        shift(child, by: offset)
                        contour = contour.mapValues { ($0.low + offset, $0.high + offset) }
                    }
                }
                for (level, span) in contour {
                    if let existing = merged[level] {
                        merged[level] = (min(existing.low, span.low), max(existing.high, span.high))
                    } else {
                        merged[level] = span
                    }
                }
            }
            order[node] = (order[children[node][0]] + order[children[node][children[node].count - 1]]) / 2
            merged[depth[node]] = (order[node] - halfExtent, order[node] + halfExtent)
            return merged
        }

        var forestHigh = -Double.infinity
        for root in roots {
            let contour = place(root)
            let low = contour.values.map(\.low).min() ?? 0
            let offset = forestHigh.isFinite ? forestHigh + siblingSpacing - low : -low
            shift(root, by: offset)
            forestHigh = (contour.values.map(\.high).max() ?? 0) + offset
        }

        let centers = (0..<count).map { direction.point(rank: levelCenter[depth[$0]], order: order[$0], rankTotal: rankTotal) }
        return indexed.makeGeometry(centers: centers, layers: depth)
    }
}
