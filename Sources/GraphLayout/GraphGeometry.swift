public struct GraphGeometry<NodeID: Hashable> {
    public var nodeFrames: [NodeID: LayoutRect]
    /// A polyline for each edge, indexed like `layoutEdges`, from source to target, including both endpoints.
    /// Layered layout routes between port positions; the other layouts draw straight lines between node centers.
    /// Empty for self-loops and edges that reference unknown nodes.
    public var edgeRoutes: [[LayoutPoint]]
    public var layers: [NodeID: Int]
    public var size: LayoutSize
}

extension GraphGeometry: Sendable where NodeID: Sendable {}
