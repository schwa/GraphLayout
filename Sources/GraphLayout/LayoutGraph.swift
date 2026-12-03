/// The minimal view of a graph that the layout needs. Conform your own graph type, or use `SimpleLayoutGraph`.
public protocol LayoutGraph {
    associatedtype NodeID: Hashable

    var layoutNodes: [NodeID] { get }
    var layoutEdges: [LayoutEdge<NodeID>] { get }
    func layoutSize(of node: NodeID) -> LayoutSize
}

public struct LayoutEdge<NodeID: Hashable>: Hashable {
    public var source: NodeID
    public var target: NodeID
    /// Optional port indices. Used only to order nodes so edges cross less; 0 is the first port along the node's side.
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
