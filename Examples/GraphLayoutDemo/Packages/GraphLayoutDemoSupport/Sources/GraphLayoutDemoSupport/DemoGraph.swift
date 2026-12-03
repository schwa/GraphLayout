import GraphLayout

/// A node-editor style graph: nodes with named input and output ports.
public struct DemoGraph: Hashable, Sendable {
    public struct Node: Hashable, Sendable, Identifiable {
        public var id: Int
        public var title: String
        public var inputs: [String]
        public var outputs: [String]
    }

    public struct Edge: Hashable, Sendable {
        public var source: Int
        public var output: Int
        public var target: Int
        public var input: Int
    }

    public static let nodeWidth = 150.0
    public static let headerHeight = 26.0
    public static let rowHeight = 18.0

    public var nodes: [Node] = []
    public var edges: [Edge] = []

    /// Whether ports sit on rows below the header. Only makes sense for left-to-right and right-to-left flow.
    public var portRows = true

    public init() {}

    @discardableResult
    public mutating func add(_ title: String, inputs: [String] = [], outputs: [String] = ["out"]) -> Int {
        let id = nodes.count
        nodes.append(Node(id: id, title: title, inputs: inputs, outputs: outputs))
        return id
    }

    /// Connects the source node's "out" port to the target node's input port.
    public mutating func connect(_ source: Int, to target: Int, _ input: String) {
        connect(source, "out", to: target, input)
    }

    /// Connects the source node's output port to the target node's input port, both by name.
    public mutating func connect(_ source: Int, _ output: String, to target: Int, _ input: String) {
        let outputIndex = nodes[source].outputs.firstIndex(of: output) ?? 0
        let inputIndex = nodes[target].inputs.firstIndex(of: input) ?? 0
        edges.append(Edge(source: source, output: outputIndex, target: target, input: inputIndex))
    }

    func rowCount(of node: Node) -> Int {
        portRows ? max(node.inputs.count, node.outputs.count) : 0
    }
}

extension DemoGraph: LayoutGraph {
    public var layoutNodes: [Int] {
        nodes.map(\.id)
    }

    public var layoutEdges: [LayoutEdge<Int>] {
        edges.map { LayoutEdge(source: $0.source, target: $0.target, sourcePort: $0.output, targetPort: $0.input) }
    }

    public func layoutSize(of node: Int) -> LayoutSize {
        LayoutSize(width: Self.nodeWidth, height: Self.headerHeight + Self.rowHeight * Double(rowCount(of: nodes[node])) + 6)
    }

    public func layoutPortOffset(of node: Int, port: Int, role _: LayoutPortRole) -> Double? {
        guard portRows, rowCount(of: nodes[node]) > 0 else {
            return nil
        }
        return Self.headerHeight + Self.rowHeight * (Double(port) + 0.5)
    }
}
