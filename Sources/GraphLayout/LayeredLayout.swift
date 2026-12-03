/// Sugiyama-style layered layout for directed graphs.
public struct LayeredLayout: GraphLayoutAlgorithm, Sendable {
    public typealias Direction = LayoutDirection

    /// Which end of the graph is packed tight. `.sinks` keeps each node close to its consumers (good for dataflow graphs).
    public enum RankAlignment: Sendable {
        case sources, sinks
    }

    public var direction: Direction
    public var alignment: RankAlignment
    public var rankSpacing: Double
    public var nodeSpacing: Double
    public var edgeSpacing: Double
    public var crossingIterations: Int
    public var straighteningIterations: Int

    public init(
        direction: Direction = .leftToRight,
        alignment: RankAlignment = .sinks,
        rankSpacing: Double = 60,
        nodeSpacing: Double = 20,
        edgeSpacing: Double = 10,
        crossingIterations: Int = 24,
        straighteningIterations: Int = 32
    ) {
        self.direction = direction
        self.alignment = alignment
        self.rankSpacing = rankSpacing
        self.nodeSpacing = nodeSpacing
        self.edgeSpacing = edgeSpacing
        self.crossingIterations = crossingIterations
        self.straighteningIterations = straighteningIterations
    }

    public func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID> {
        let indexed = IndexedGraph(graph)
        let nodes = indexed.sizes.map { size -> LayeredLayoutEngine.Node in
            let extents = direction.extents(of: size)
            return .init(rankExtent: extents.rank, orderExtent: extents.order, isDummy: false)
        }
        let edges = indexed.edges.map { edge in
            edge.map { LayeredLayoutEngine.Edge(source: $0.source, target: $0.target, sourcePort: $0.sourcePort, targetPort: $0.targetPort) }
        }

        var engine = LayeredLayoutEngine(nodes: nodes, edges: edges, configuration: self)
        engine.run()

        func point(_ node: Int) -> LayoutPoint {
            direction.point(rank: engine.rankCenter[node], order: engine.orderCenter[node], rankTotal: engine.totalRankExtent)
        }
        let centers = (0..<indexed.count).map(point)
        let routes = engine.edgeDummies.map { $0.map(point) }
        return indexed.makeGeometry(centers: centers, edgeRoutes: routes, layers: Array(engine.layer.prefix(indexed.count)))
    }
}
