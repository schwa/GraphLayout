/// An algorithm that places the nodes and routes the edges of a graph.
///
/// All layouts are deterministic: the same graph gives the same geometry.
public protocol GraphLayoutAlgorithm {
    /// Returns node frames and edge routes for a graph.
    func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID>
}

/// The direction of flow in a layered or tree layout.
public enum LayoutDirection: Sendable {
    /// Flow goes from left to right.
    case leftToRight
    /// Flow goes from right to left.
    case rightToLeft
    /// Flow goes from top to bottom.
    case topToBottom
    /// Flow goes from bottom to top.
    case bottomToTop

    var isHorizontal: Bool {
        self == .leftToRight || self == .rightToLeft
    }

    /// Splits a size into (rank, order) extents. Rank runs along the direction.
    func extents(of size: LayoutSize) -> (rank: Double, order: Double) {
        isHorizontal ? (size.width, size.height) : (size.height, size.width)
    }

    func point(rank: Double, order: Double, rankTotal: Double) -> LayoutPoint {
        switch self {
        case .leftToRight: LayoutPoint(x: rank, y: order)
        case .rightToLeft: LayoutPoint(x: rankTotal - rank, y: order)
        case .topToBottom: LayoutPoint(x: order, y: rank)
        case .bottomToTop: LayoutPoint(x: order, y: rankTotal - rank)
        }
    }
}

/// The caller's graph mapped to dense integer indices. Duplicate IDs keep the first; edges to unknown nodes become nil.
struct IndexedGraph<NodeID: Hashable> {
    struct Edge {
        var source: Int
        var target: Int
        var sourcePort: Int?
        var targetPort: Int?
    }

    var ids: [NodeID] = []
    var sizes: [LayoutSize] = []
    var edges: [Edge?] = []
    let portOffset: (Int, Int, LayoutPortRole) -> Double?

    init<Graph: LayoutGraph>(_ graph: Graph) where Graph.NodeID == NodeID {
        var indexByID: [NodeID: Int] = [:]
        for id in graph.layoutNodes where indexByID[id] == nil {
            indexByID[id] = ids.count
            ids.append(id)
            sizes.append(graph.layoutSize(of: id))
        }
        edges = graph.layoutEdges.map { edge in
            guard let source = indexByID[edge.source], let target = indexByID[edge.target] else {
                return nil
            }
            return Edge(source: source, target: target, sourcePort: edge.sourcePort, targetPort: edge.targetPort)
        }
        let ids = ids
        portOffset = { node, port, role in graph.layoutPortOffset(of: ids[node], port: port, role: role) }
    }

    var count: Int { ids.count }

    /// Builds geometry from node centers, shifting everything so the bounding box starts at the origin.
    /// Without explicit routes, edges become straight lines between node centers.
    func makeGeometry(centers: [LayoutPoint], edgeRoutes: [[LayoutPoint]]? = nil, layers: [Int]? = nil) -> GraphGeometry<NodeID> {
        let edgeRoutes = edgeRoutes ?? edges.map { edge in
            guard let edge, edge.source != edge.target else {
                return []
            }
            return [centers[edge.source], centers[edge.target]]
        }
        var minX = Double.infinity, minY = Double.infinity
        var maxX = -Double.infinity, maxY = -Double.infinity
        for (center, size) in zip(centers, sizes) {
            minX = min(minX, center.x - size.width / 2)
            minY = min(minY, center.y - size.height / 2)
            maxX = max(maxX, center.x + size.width / 2)
            maxY = max(maxY, center.y + size.height / 2)
        }
        for point in edgeRoutes.joined() {
            minX = min(minX, point.x)
            minY = min(minY, point.y)
            maxX = max(maxX, point.x)
            maxY = max(maxY, point.y)
        }
        if !minX.isFinite {
            minX = 0; minY = 0; maxX = 0; maxY = 0
        }
        var frames: [NodeID: LayoutRect] = [:]
        for (index, id) in ids.enumerated() {
            let size = sizes[index]
            let origin = LayoutPoint(x: centers[index].x - size.width / 2 - minX, y: centers[index].y - size.height / 2 - minY)
            frames[id] = LayoutRect(origin: origin, size: size)
        }
        let routes = edgeRoutes.map { route in
            route.map { LayoutPoint(x: $0.x - minX, y: $0.y - minY) }
        }
        var layerMap: [NodeID: Int] = [:]
        if let layers {
            for (index, id) in ids.enumerated() {
                layerMap[id] = layers[index]
            }
        }
        return GraphGeometry(nodeFrames: frames, edgeRoutes: routes, layers: layerMap, size: LayoutSize(width: maxX - minX, height: maxY - minY))
    }
}
