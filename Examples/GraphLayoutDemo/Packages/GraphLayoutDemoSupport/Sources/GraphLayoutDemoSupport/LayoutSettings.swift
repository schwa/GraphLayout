import GraphLayout

/// The algorithm and options the demo lays out with.
public struct LayoutSettings: Hashable, Sendable {
    public enum Algorithm: String, CaseIterable, Identifiable, Sendable {
        case layered = "Layered"
        case tree = "Tree"
        case forceDirected = "Force-Directed"
        case circular = "Circular"
        case grid = "Grid"

        public var id: Self { self }
    }

    public var algorithm: Algorithm = .layered
    public var direction: LayoutDirection = .leftToRight
    public var edgeRouting: LayeredLayout.EdgeRoutingStrategy = .orthogonal
    public var layering: LayeredLayout.LayeringStrategy = .networkSimplex
    public var cycleBreaking: LayeredLayout.CycleBreakingStrategy = .greedy
    public var rankSpacing = 60.0
    public var nodeSpacing = 24.0
    public var edgeSpacing = 10.0
    public var wraps = false
    public var targetAspectRatio = 1.0

    public init() {}

    /// Whether ports can sit on rows: only when edges flow sideways into node sides.
    public var usesPortRows: Bool {
        algorithm == .layered && (direction == .leftToRight || direction == .rightToLeft)
    }

    public func layout(_ graph: DemoGraph) -> GraphGeometry<Int> {
        var graph = graph
        graph.portRows = graph.portRows && usesPortRows
        let algorithm: any GraphLayoutAlgorithm = switch self.algorithm {
        case .layered:
            LayeredLayout(
                direction: direction,
                cycleBreaking: cycleBreaking,
                layering: layering,
                edgeRouting: edgeRouting,
                rankSpacing: rankSpacing,
                nodeSpacing: nodeSpacing,
                edgeSpacing: edgeSpacing,
                targetAspectRatio: wraps ? targetAspectRatio : nil
            )
        case .tree:
            TreeLayout(direction: direction, levelSpacing: rankSpacing, siblingSpacing: nodeSpacing)
        case .forceDirected:
            ForceDirectedLayout(edgeLength: rankSpacing, spacing: nodeSpacing)
        case .circular:
            CircularLayout(spacing: nodeSpacing)
        case .grid:
            GridLayout(spacing: nodeSpacing)
        }
        return algorithm.layout(graph)
    }
}

extension LayoutDirection: @retroactive CaseIterable {
    public static var allCases: [Self] { [.leftToRight, .rightToLeft, .topToBottom, .bottomToTop] }
}
