public struct GraphGeometry<NodeID: Hashable> {
    public var nodeFrames: [NodeID: LayoutRect]
    /// Bend points for each edge, indexed like `layoutEdges`, ordered from source to target.
    /// Endpoints are not included so callers can attach edges to their own port positions.
    /// Empty for adjacent-layer edges, self-loops, and edges that reference unknown nodes.
    public var edgeRoutes: [[LayoutPoint]]
    public var layers: [NodeID: Int]
    public var size: LayoutSize
}

extension GraphGeometry: Sendable where NodeID: Sendable {}
