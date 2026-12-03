extension LayeredGraph {
    struct InputEdge {
        var source: Int
        var target: Int
        var sourcePort: Int?
        var targetPort: Int?
    }

    /// Builds the layered graph: ports, cycle breaking, layering, and dummy nodes.
    /// `extents` are (rank, order) sizes of the real nodes. `portOffset` returns caller-supplied offsets along the order axis.
    static func build(
        extents: [(rank: Double, order: Double)],
        edges: [InputEdge?],
        portOffset: (Int, Int, LayoutPortRole) -> Double?,
        configuration: LayeredLayout
    ) -> LayeredGraph {
        var graph = LayeredGraph()
        graph.realNodeCount = extents.count
        for extent in extents {
            _ = graph.addNode(.real, layer: 0, width: extent.rank, height: extent.order)
        }
        graph.routes = Array(repeating: [], count: edges.count)

        let validEdges = edges.enumerated().compactMap { index, edge -> (Int, InputEdge)? in
            guard let edge, edge.source != edge.target else {
                return nil
            }
            return (index, edge)
        }

        // Ports. Key -1 is the side's center port for edges without a port index.
        func createPorts(_ keysByNode: [Set<Int>], role: LayoutPortRole, side: Side) -> [[Int: Int]] {
            var result = Array(repeating: [Int: Int](), count: extents.count)
            for (node, keys) in keysByNode.enumerated() where !keys.isEmpty {
                let height = extents[node].order
                let count = (keys.max() ?? -1) + 1
                let offsets = keys.map { key -> (Int, Double) in
                    if key < 0 {
                        return (key, height / 2)
                    }
                    return (key, portOffset(node, key, role) ?? (Double(key) + 0.5) / Double(count) * height)
                }
                for (key, offset) in offsets.sorted(by: { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 < $1.0 }) {
                    result[node][key] = graph.addPort(node: node, side: side, offset: offset)
                }
            }
            return result
        }
        var inputKeys = Array(repeating: Set<Int>(), count: extents.count)
        var outputKeys = Array(repeating: Set<Int>(), count: extents.count)
        for (_, edge) in validEdges {
            outputKeys[edge.source].insert(edge.sourcePort ?? -1)
            inputKeys[edge.target].insert(edge.targetPort ?? -1)
        }
        let inputPorts = createPorts(inputKeys, role: .input, side: .west)
        let outputPorts = createPorts(outputKeys, role: .output, side: .east)

        // Cycle breaking and layering on real nodes.
        let simpleEdges = validEdges.map { SimpleEdge(from: $0.1.source, to: $0.1.target) }
        let reversed: Set<Int> = switch configuration.cycleBreaking {
        case .greedy: CycleBreaking.greedy(nodeCount: extents.count, edges: simpleEdges)
        case .depthFirst: CycleBreaking.depthFirst(nodeCount: extents.count, edges: simpleEdges)
        }
        let acyclic = simpleEdges.enumerated().map { index, edge in
            reversed.contains(index) ? SimpleEdge(from: edge.to, to: edge.from) : edge
        }
        var layer: [Int] = switch configuration.layering {
        case .networkSimplex: Layering.networkSimplex(nodeCount: extents.count, edges: acyclic)
        case .longestPath: Layering.longestPathFromSources(nodeCount: extents.count, edges: acyclic)
        case .longestPathToSinks: Layering.longestPathToSinks(nodeCount: extents.count, edges: acyclic)
        }
        if !reversed.isEmpty {
            layer = layer.map { $0 + 1 }
        }
        for node in 0..<extents.count {
            graph.nodes[node].layer = layer[node]
        }

        // Dummy nodes so every segment joins adjacent layers.
        func addDummy(_ kind: NodeKind, layer: Int) -> (node: Int, west: Int, east: Int) {
            let node = graph.addNode(kind, layer: layer)
            return (node, graph.addPort(node: node, side: .west, offset: 0), graph.addPort(node: node, side: .east, offset: 0))
        }
        for (edgeIndex, (inputIndex, edge)) in validEdges.enumerated() {
            guard let sourcePort = outputPorts[edge.source][edge.sourcePort ?? -1],
                  let targetPort = inputPorts[edge.target][edge.targetPort ?? -1] else {
                continue
            }
            if !reversed.contains(edgeIndex) {
                var steps: [RouteStep] = []
                var previous = sourcePort
                for dummyLayer in (layer[edge.source] + 1)..<layer[edge.target] {
                    let dummy = addDummy(.longEdge, layer: dummyLayer)
                    steps.append(RouteStep(segment: graph.addSegment(from: previous, to: dummy.west), forward: true))
                    previous = dummy.east
                }
                steps.append(RouteStep(segment: graph.addSegment(from: previous, to: targetPort), forward: true))
                graph.routes[inputIndex] = steps
            } else {
                // Target sits left of source. Leave the source to the east, run back west, and enter the target from the west.
                let targetLayer = layer[edge.target]
                let sourceLayer = layer[edge.source]
                let start = addDummy(.turnaround, layer: sourceLayer + 1)
                let end = addDummy(.turnaround, layer: targetLayer - 1)
                var steps = [RouteStep(segment: graph.addSegment(from: sourcePort, to: start.west), forward: true)]
                var previous = start.west
                for dummyLayer in stride(from: sourceLayer, through: targetLayer, by: -1) {
                    let dummy = addDummy(.longEdge, layer: dummyLayer)
                    steps.append(RouteStep(segment: graph.addSegment(from: dummy.east, to: previous), forward: false))
                    previous = dummy.west
                }
                steps.append(RouteStep(segment: graph.addSegment(from: end.east, to: previous), forward: false))
                steps.append(RouteStep(segment: graph.addSegment(from: end.east, to: targetPort), forward: true))
                graph.routes[inputIndex] = steps
            }
        }

        // Drop empty layers.
        let used = Set(graph.nodes.map(\.layer)).sorted()
        var remap = Array(repeating: 0, count: (used.last ?? -1) + 1)
        for (index, value) in used.enumerated() {
            remap[value] = index
        }
        graph.layers = Array(repeating: [], count: used.count)
        for node in graph.nodes.indices {
            graph.nodes[node].layer = remap[graph.nodes[node].layer]
            graph.layers[graph.nodes[node].layer].append(node)
        }
        graph.buildAdjacency()
        return graph
    }
}
