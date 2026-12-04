/// Sugiyama-style layered layout for directed graphs with ports.
///
/// The layout runs these phases: cycle breaking, layering, crossing minimization,
/// Brandes–Köpf placement, and edge routing. Edges flow along ``direction``.
/// Ports set by ``LayoutEdge/sourcePort`` and ``LayoutEdge/targetPort`` sit on the
/// node sides that face along the flow.
///
/// ```swift
/// let geometry = LayeredLayout(direction: .topToBottom, edgeRouting: .polyline).layout(graph)
/// ```
public struct LayeredLayout: GraphLayoutAlgorithm, Sendable {
    /// The direction that edges flow in.
    public typealias Direction = LayoutDirection

    /// How the layout removes cycles before it assigns layers.
    public enum CycleBreakingStrategy: Sendable {
        /// Eades–Lin–Smyth heuristic; reverses few edges.
        case greedy
        /// Reverses depth-first back edges, following input order.
        case depthFirst
    }

    /// How the layout assigns nodes to layers.
    public enum LayeringStrategy: Sendable {
        /// Minimizes total edge length (Gansner et al.).
        case networkSimplex
        /// Packs nodes toward the sources.
        case longestPath
        /// Packs nodes toward the sinks, so each node sits next to its consumers.
        case longestPathToSinks
    }

    /// The shape of edge routes.
    public enum EdgeRoutingStrategy: Sendable {
        /// Horizontal and vertical segments only.
        case orthogonal
        /// Straight segments through the edge's bend points.
        case polyline
    }

    /// The direction that edges flow in.
    public var direction: Direction
    /// How the layout removes cycles.
    public var cycleBreaking: CycleBreakingStrategy
    /// How the layout assigns nodes to layers.
    public var layering: LayeringStrategy
    /// The shape of edge routes.
    public var edgeRouting: EdgeRoutingStrategy
    /// Minimum gap between layers. Orthogonal routing widens gaps that need more room.
    public var rankSpacing: Double
    /// The gap between neighboring nodes in a layer.
    public var nodeSpacing: Double
    /// Gap between parallel edges, and between edges and nodes.
    public var edgeSpacing: Double
    /// The number of crossing-minimization runs. Runs after the first start from a shuffled order,
    /// and the layout keeps the run with the fewest crossings.
    public var crossingMinimizationRestarts: Int
    /// Whether a final pass swaps neighboring nodes when that removes crossings.
    public var greedySwitch: Bool
    /// The seed for the randomized restarts. The same seed gives the same layout.
    public var randomSeed: UInt64
    /// Preferred width / height. When set, the layout wraps runs of layers into stacked rows
    /// (columns for vertical directions) to get close to it. `nil` never wraps.
    public var targetAspectRatio: Double?

    /// Creates a layered layout.
    public init(
        direction: Direction = .leftToRight,
        cycleBreaking: CycleBreakingStrategy = .greedy,
        layering: LayeringStrategy = .networkSimplex,
        edgeRouting: EdgeRoutingStrategy = .orthogonal,
        rankSpacing: Double = 40,
        nodeSpacing: Double = 20,
        edgeSpacing: Double = 10,
        crossingMinimizationRestarts: Int = 7,
        greedySwitch: Bool = true,
        randomSeed: UInt64 = 1,
        targetAspectRatio: Double? = nil
    ) {
        self.direction = direction
        self.cycleBreaking = cycleBreaking
        self.layering = layering
        self.edgeRouting = edgeRouting
        self.rankSpacing = rankSpacing
        self.nodeSpacing = nodeSpacing
        self.edgeSpacing = edgeSpacing
        self.crossingMinimizationRestarts = crossingMinimizationRestarts
        self.greedySwitch = greedySwitch
        self.randomSeed = randomSeed
        self.targetAspectRatio = targetAspectRatio
    }

    public func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID> {
        let indexed = IndexedGraph(graph)
        let edges = indexed.edges.map { edge in
            edge.map { LayeredGraph.InputEdge(source: $0.source, target: $0.target, sourcePort: $0.sourcePort, targetPort: $0.targetPort) }
        }
        var layered = LayeredGraph.build(
            extents: indexed.sizes.map { direction.extents(of: $0) },
            edges: edges,
            portOffset: indexed.portOffset,
            configuration: self
        )
        var minimizer = CrossingMinimizer(graph: layered)
        layered = minimizer.run(restarts: crossingMinimizationRestarts, seed: randomSeed, greedySwitch: greedySwitch)

        let y = BrandesKoepf(graph: layered, nodeSpacing: nodeSpacing, edgeSpacing: edgeSpacing).place()
        for node in layered.nodes.indices {
            layered.nodes[node].y = y[node]
        }
        EdgeRouter(configuration: self).route(&layered)
        if let targetAspectRatio {
            let rankOverOrder = direction.isHorizontal ? targetAspectRatio : 1 / targetAspectRatio
            Wrapper(edgeSpacing: edgeSpacing, chunkSpacing: rankSpacing).wrap(&layered, aspectRatio: rankOverOrder)
        }

        let routes = layered.routes.map { layered.polyline(for: $0) }
        var rankTotal = layered.nodes.reduce(0) { max($0, $1.x + $1.width) }
        for point in routes.joined() {
            rankTotal = max(rankTotal, point.x)
        }
        func transform(_ point: LayoutPoint) -> LayoutPoint {
            direction.point(rank: point.x, order: point.y, rankTotal: rankTotal)
        }
        let centers = (0..<indexed.count).map { index in
            let node = layered.nodes[index]
            return transform(LayoutPoint(x: node.x + node.width / 2, y: node.y + node.height / 2))
        }
        return indexed.makeGeometry(
            centers: centers,
            edgeRoutes: routes.map { $0.map(transform) },
            layers: (0..<indexed.count).map { layered.nodes[$0].layer }
        )
    }
}
