/// The result of a layout: where each node goes and how each edge is drawn.
///
/// Coordinates start at the origin, and the y-axis points down.
public struct GraphGeometry<NodeID: Hashable> {
    /// The frame of each node.
    public var nodeFrames: [NodeID: LayoutRect]
    /// A polyline for each edge, indexed like `layoutEdges`, from source to target, including both endpoints.
    /// Layered layout routes between port positions; the other layouts draw straight lines between node centers.
    /// Empty for self-loops and edges that reference unknown nodes.
    public var edgeRoutes: [[LayoutPoint]]
    /// The layer of each node in layered layouts, or its depth in tree layouts. Empty for other layouts.
    public var layers: [NodeID: Int]
    /// The size of the bounding box of all nodes and edge routes.
    public var size: LayoutSize
}

extension GraphGeometry: Sendable where NodeID: Sendable {}
