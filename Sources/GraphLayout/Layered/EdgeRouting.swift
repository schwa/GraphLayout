/// Assigns x coordinates to layers and routes segments, either as straight polylines
/// or orthogonally with vertical runs in slots between layers.
struct EdgeRouter {
    let configuration: LayeredLayout

    func portPoint(_ graph: LayeredGraph, _ port: Int) -> LayoutPoint {
        let data = graph.ports[port]
        let node = graph.nodes[data.node]
        return LayoutPoint(x: data.side == .west ? node.x : node.x + node.width, y: node.y + data.offset)
    }

    func route(_ graph: inout LayeredGraph) {
        let layerCount = graph.layers.count
        var segmentsByGap = Array(repeating: [Int](), count: max(layerCount - 1, 0))
        for segment in graph.segments.indices {
            segmentsByGap[graph.nodes[graph.sourceNode(segment)].layer].append(segment)
        }
        let layerWidths = graph.layers.map { nodes in nodes.map { graph.nodes[$0].width }.max() ?? 0 }

        // Slots depend only on y, so compute them before x.
        var slotAssignments: [[Int: Int]] = []
        var slotCounts: [Int] = []
        for segments in segmentsByGap {
            let (assignment, slots) = configuration.edgeRouting == .orthogonal ? assignSlots(graph, segments) : ([:], 0)
            slotAssignments.append(assignment)
            slotCounts.append(slots)
        }

        var layerX: [Double] = []
        var cursor = 0.0
        var gapWidths: [Double] = []
        for layer in 0..<layerCount {
            layerX.append(cursor)
            cursor += layerWidths[layer]
            if layer < layerCount - 1 {
                let slots = slotCounts[layer]
                let needed = slots > 0 ? 2 * configuration.edgeSpacing + Double(slots - 1) * configuration.edgeSpacing : 0
                let gapWidth = max(configuration.rankSpacing, needed)
                gapWidths.append(gapWidth)
                cursor += gapWidth
            }
        }
        for (layer, nodes) in graph.layers.enumerated() {
            for node in nodes {
                graph.nodes[node].x = layerX[layer] + (layerWidths[layer] - graph.nodes[node].width) / 2
            }
        }

        for (gap, segments) in segmentsByGap.enumerated() {
            let gapStart = layerX[gap] + layerWidths[gap]
            let span = Double(max(slotCounts[gap] - 1, 0)) * configuration.edgeSpacing
            let firstSlotX = gapStart + (gapWidths[gap] - span) / 2
            for segment in segments {
                let start = portPoint(graph, graph.segments[segment].source)
                let end = portPoint(graph, graph.segments[segment].target)
                if let slot = slotAssignments[gap][segment] {
                    let x = firstSlotX + Double(slot) * configuration.edgeSpacing
                    graph.segments[segment].points = [start, LayoutPoint(x: x, y: start.y), LayoutPoint(x: x, y: end.y), end]
                } else {
                    graph.segments[segment].points = [start, end]
                }
            }
        }
    }

    /// Groups segments sharing a source port into hyperedges and orders their vertical runs to reduce crossings.
    /// Returns a slot per segment that needs a vertical run, and the slot count.
    func assignSlots(_ graph: LayeredGraph, _ segments: [Int]) -> ([Int: Int], Int) {
        struct HyperEdge {
            var segments: [Int] = []
            var incoming: [Double] = []
            var outgoing: [Double] = []
            var low = Double.infinity
            var high = -Double.infinity
        }
        var bySource: [Int: Int] = [:]
        var hyperEdges: [HyperEdge] = []
        for segment in segments {
            let sourceY = portPoint(graph, graph.segments[segment].source).y
            let targetY = portPoint(graph, graph.segments[segment].target).y
            let source = graph.segments[segment].source
            let index = bySource[source] ?? {
                hyperEdges.append(HyperEdge(incoming: [sourceY], low: sourceY, high: sourceY))
                bySource[source] = hyperEdges.count - 1
                return hyperEdges.count - 1
            }()
            hyperEdges[index].segments.append(segment)
            hyperEdges[index].outgoing.append(targetY)
            hyperEdges[index].low = min(hyperEdges[index].low, targetY)
            hyperEdges[index].high = max(hyperEdges[index].high, targetY)
        }
        let tolerance = 1e-3
        let routed = hyperEdges.indices.filter { hyperEdges[$0].high - hyperEdges[$0].low > tolerance }
        guard !routed.isEmpty else {
            return ([:], 0)
        }

        let conflictThreshold = configuration.edgeSpacing / 2
        func conflicts(_ first: [Double], _ second: [Double]) -> Int {
            first.reduce(0) { count, a in count + second.filter { abs(a - $0) < conflictThreshold }.count }
        }
        func crossings(_ positions: [Double], _ edge: HyperEdge) -> Int {
            positions.filter { $0 >= edge.low && $0 <= edge.high }.count
        }

        // Dependency a -> b means a's vertical run goes left of b's.
        var dependencies: [SimpleEdge] = []
        for (firstIndex, first) in routed.enumerated() {
            for (secondIndex, second) in routed.enumerated().dropFirst(firstIndex + 1) {
                let a = hyperEdges[first]
                let b = hyperEdges[second]
                let aLeft = conflicts(a.outgoing, b.incoming) + 16 * (crossings(a.outgoing, b) + crossings(b.incoming, a))
                let bLeft = conflicts(b.outgoing, a.incoming) + 16 * (crossings(b.outgoing, a) + crossings(a.incoming, b))
                let localFirst = firstIndex
                let localSecond = secondIndex
                if aLeft < bLeft {
                    dependencies.append(SimpleEdge(from: localFirst, to: localSecond))
                } else if bLeft < aLeft {
                    dependencies.append(SimpleEdge(from: localSecond, to: localFirst))
                } else if aLeft > 0 {
                    dependencies.append(SimpleEdge(from: localFirst, to: localSecond))
                    dependencies.append(SimpleEdge(from: localSecond, to: localFirst))
                }
            }
        }
        let reversed = CycleBreaking.greedy(nodeCount: routed.count, edges: dependencies)
        let acyclic = dependencies.enumerated().compactMap { index, edge -> SimpleEdge? in
            guard reversed.contains(index) else {
                return edge
            }
            // A reversed two-way tie would duplicate its partner; drop it instead.
            return dependencies.contains { $0.from == edge.to && $0.to == edge.from } ? nil : SimpleEdge(from: edge.to, to: edge.from)
        }
        let slots = Layering.longestPathFromSources(nodeCount: routed.count, edges: acyclic)
        var assignment: [Int: Int] = [:]
        for (localIndex, hyperEdge) in routed.enumerated() {
            for segment in hyperEdges[hyperEdge].segments {
                assignment[segment] = slots[localIndex]
            }
        }
        return (assignment, (slots.max() ?? -1) + 1)
    }
}

extension LayeredGraph {
    /// Joins a route's segment polylines and removes duplicate and collinear points.
    func polyline(for steps: [RouteStep]) -> [LayoutPoint] {
        var points: [LayoutPoint] = []
        for step in steps {
            let segmentPoints = segments[step.segment].points
            points.append(contentsOf: step.forward ? segmentPoints : segmentPoints.reversed())
        }
        var result: [LayoutPoint] = []
        for point in points {
            if let last = result.last, abs(last.x - point.x) < 1e-6, abs(last.y - point.y) < 1e-6 {
                continue
            }
            while result.count >= 2 {
                let a = result[result.count - 2]
                let b = result[result.count - 1]
                let cross = (b.x - a.x) * (point.y - a.y) - (b.y - a.y) * (point.x - a.x)
                guard abs(cross) < 1e-6 else {
                    break
                }
                result.removeLast()
            }
            if let last = result.last, abs(last.x - point.x) < 1e-6, abs(last.y - point.y) < 1e-6 {
                continue
            }
            result.append(point)
        }
        return result
    }
}
