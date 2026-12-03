/// Internal model for the layered pipeline. Always laid out left to right:
/// x is the rank axis, y is the order axis. Callers' directions are applied at the end.
struct LayeredGraph {
    enum NodeKind {
        case real
        /// Carries a long edge through a layer.
        case longEdge
        /// Lets a reversed edge turn around before/after its endpoint.
        case turnaround
    }

    struct Node {
        var kind: NodeKind
        var width: Double
        var height: Double
        var layer = 0
        var x = 0.0
        var y = 0.0
        var westPorts: [Int] = []
        var eastPorts: [Int] = []

        var isDummy: Bool { kind != .real }
    }

    enum Side {
        case west, east
    }

    struct Port {
        var node: Int
        var side: Side
        /// Offset from the node's top edge.
        var offset: Double
    }

    /// An edge between adjacent layers: from an east port in layer k to a west port in layer k + 1.
    struct Segment {
        var source: Int
        var target: Int
        var points: [LayoutPoint] = []
    }

    struct RouteStep {
        var segment: Int
        var forward: Bool
    }

    var nodes: [Node] = []
    var ports: [Port] = []
    var segments: [Segment] = []
    var layers: [[Int]] = []
    /// For each input edge, the segments from the original source to the original target.
    var routes: [[RouteStep]] = []
    var realNodeCount = 0

    // Derived adjacency, rebuilt by `buildAdjacency()`.
    var incoming: [[Int]] = []
    var outgoing: [[Int]] = []

    mutating func addNode(_ kind: NodeKind, width: Double = 0, height: Double = 0, layer: Int) -> Int {
        var node = Node(kind: kind, width: width, height: height)
        node.layer = layer
        nodes.append(node)
        return nodes.count - 1
    }

    mutating func addPort(node: Int, side: Side, offset: Double) -> Int {
        ports.append(Port(node: node, side: side, offset: offset))
        switch side {
        case .west: nodes[node].westPorts.append(ports.count - 1)
        case .east: nodes[node].eastPorts.append(ports.count - 1)
        }
        return ports.count - 1
    }

    mutating func addSegment(from source: Int, to target: Int) -> Int {
        segments.append(Segment(source: source, target: target))
        return segments.count - 1
    }

    mutating func buildAdjacency() {
        incoming = Array(repeating: [], count: nodes.count)
        outgoing = Array(repeating: [], count: nodes.count)
        for (index, segment) in segments.enumerated() {
            outgoing[ports[segment.source].node].append(index)
            incoming[ports[segment.target].node].append(index)
        }
    }

    func sourceNode(_ segment: Int) -> Int {
        ports[segments[segment].source].node
    }

    func targetNode(_ segment: Int) -> Int {
        ports[segments[segment].target].node
    }

    /// Port position as a fraction of node height, for ordering. Zero-height nodes use 0.5.
    func portFraction(_ port: Int) -> Double {
        let height = nodes[ports[port].node].height
        guard height > 0 else {
            return 0.5
        }
        return min(max(ports[port].offset / height, 0), 1)
    }

    var isInnerSegment: (Int) -> Bool {
        { segment in nodes[sourceNode(segment)].isDummy && nodes[targetNode(segment)].isDummy }
    }
}
