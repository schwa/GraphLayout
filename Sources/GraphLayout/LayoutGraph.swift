/// The minimal view of a graph that the layout needs. Conform your own graph type, or use `SimpleLayoutGraph`.
public protocol LayoutGraph {
    associatedtype NodeID: Hashable

    var layoutNodes: [NodeID] { get }
    var layoutEdges: [LayoutEdge<NodeID>] { get }
    func layoutSize(of node: NodeID) -> LayoutSize
    /// Where a port sits along its side of the node, measured from the start of that side
    /// (the top edge for horizontal layouts, the left edge for vertical ones). Nil spreads ports evenly by index.
    func layoutPortOffset(of node: NodeID, port: Int, role: LayoutPortRole) -> Double?
}

extension LayoutGraph {
    public func layoutPortOffset(of _: NodeID, port _: Int, role _: LayoutPortRole) -> Double? {
        nil
    }
}

/// Inputs are edge targets (`targetPort`); outputs are edge sources (`sourcePort`).
public enum LayoutPortRole: Hashable, Sendable {
    case input, output
}

public struct LayoutEdge<NodeID: Hashable>: Hashable {
    public var source: NodeID
    public var target: NodeID
    /// Optional port indices; 0 is the first port along the node's side. Edges with no port attach to the side's center.
    public var sourcePort: Int?
    public var targetPort: Int?

    public init(source: NodeID, target: NodeID, sourcePort: Int? = nil, targetPort: Int? = nil) {
        self.source = source
        self.target = target
        self.sourcePort = sourcePort
        self.targetPort = targetPort
    }
}

extension LayoutEdge: Sendable where NodeID: Sendable {}

public struct SimpleLayoutGraph<NodeID: Hashable>: LayoutGraph {
    public var layoutNodes: [NodeID]
    public var layoutEdges: [LayoutEdge<NodeID>]
    public var sizes: [NodeID: LayoutSize]
    public var defaultSize: LayoutSize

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

    public func layoutSize(of node: NodeID) -> LayoutSize {
        sizes[node] ?? defaultSize
    }
}

extension SimpleLayoutGraph: Sendable where NodeID: Sendable {}
