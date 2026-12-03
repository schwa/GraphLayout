/// The minimal view of a graph that the layout needs.
///
/// Conform your own graph type, or use ``SimpleLayoutGraph``.
///
/// ```swift
/// extension MyGraph: LayoutGraph {
///     var layoutNodes: [Node.ID] { nodes.map(\.id) }
///     var layoutEdges: [LayoutEdge<Node.ID>] {
///         connections.map { LayoutEdge(source: $0.from, target: $0.to, sourcePort: $0.output, targetPort: $0.input) }
///     }
///     func layoutSize(of node: Node.ID) -> LayoutSize { LayoutSize(width: 120, height: 60) }
/// }
/// ```
public protocol LayoutGraph {
    /// The type that identifies a node.
    associatedtype NodeID: Hashable

    /// The nodes to lay out. Some layouts use this order.
    var layoutNodes: [NodeID] { get }
    /// The edges between nodes. Edges that reference unknown nodes are ignored.
    var layoutEdges: [LayoutEdge<NodeID>] { get }
    /// Returns the size of a node.
    func layoutSize(of node: NodeID) -> LayoutSize
    /// Where a port sits along its side of the node, measured from the start of that side
    /// (the top edge for horizontal layouts, the left edge for vertical ones). Nil spreads ports evenly by index.
    func layoutPortOffset(of node: NodeID, port: Int, role: LayoutPortRole) -> Double?
}

extension LayoutGraph {
    /// Returns nil, so ports are spread evenly by index.
    public func layoutPortOffset(of _: NodeID, port _: Int, role _: LayoutPortRole) -> Double? {
        nil
    }
}

/// Inputs are edge targets (`targetPort`); outputs are edge sources (`sourcePort`).
public enum LayoutPortRole: Hashable, Sendable {
    /// A port where an edge ends.
    case input
    /// A port where an edge starts.
    case output
}

/// A directed edge between two nodes, with optional ports.
public struct LayoutEdge<NodeID: Hashable>: Hashable {
    /// The node the edge starts at.
    public var source: NodeID
    /// The node the edge ends at.
    public var target: NodeID
    /// Optional port indices; 0 is the first port along the node's side. Edges with no port attach to the side's center.
    public var sourcePort: Int?
    /// The port index on the target node. See ``sourcePort``.
    public var targetPort: Int?

    /// Creates an edge.
    public init(source: NodeID, target: NodeID, sourcePort: Int? = nil, targetPort: Int? = nil) {
        self.source = source
        self.target = target
        self.sourcePort = sourcePort
        self.targetPort = targetPort
    }
}

extension LayoutEdge: Sendable where NodeID: Sendable {}

/// A ready-made ``LayoutGraph`` that stores its nodes, edges, and sizes.
public struct SimpleLayoutGraph<NodeID: Hashable>: LayoutGraph {
    /// The nodes to lay out.
    public var layoutNodes: [NodeID]
    /// The edges between nodes.
    public var layoutEdges: [LayoutEdge<NodeID>]
    /// Sizes for nodes that don't use ``defaultSize``.
    public var sizes: [NodeID: LayoutSize]
    /// The size of nodes that have no entry in ``sizes``.
    public var defaultSize: LayoutSize

    /// Creates a graph.
    public init(
        nodes: [NodeID],
        edges: [LayoutEdge<NodeID>],
        sizes: [NodeID: LayoutSize] = [:],
        defaultSize: LayoutSize = LayoutSize(width: 100, height: 40)
    ) {
        self.layoutNodes = nodes
        self.layoutEdges = edges
        self.sizes = sizes
        self.defaultSize = defaultSize
    }

    /// Returns the node's entry in ``sizes``, or ``defaultSize``.
    public func layoutSize(of node: NodeID) -> LayoutSize {
        sizes[node] ?? defaultSize
    }
}

extension SimpleLayoutGraph: Sendable where NodeID: Sendable {}
