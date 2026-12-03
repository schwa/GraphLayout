/// Brandes–Köpf node placement along the order axis, extended for node heights and port offsets:
/// nodes in a block are shifted so the ports they connect through line up.
struct BrandesKoepf {
    let graph: LayeredGraph
    let nodeSpacing: Double
    let edgeSpacing: Double

    func gap(_ first: Int, _ second: Int) -> Double {
        graph.nodes[first].isDummy || graph.nodes[second].isDummy ? edgeSpacing : nodeSpacing
    }

    /// Returns the top y of every node.
    func place() -> [Double] {
        let marked = typeOneConflicts()
        var variants: [(y: [Double], topDown: Bool)] = []
        for leftToRight in [true, false] {
            for topDown in [true, false] {
                variants.append((layout(leftToRight: leftToRight, topDown: topDown, marked: marked), topDown))
            }
        }
        let heights = graph.nodes.map(\.height)
        func bounds(_ y: [Double]) -> (low: Double, high: Double) {
            var low = Double.infinity
            var high = -Double.infinity
            for node in y.indices {
                low = min(low, y[node])
                high = max(high, y[node] + heights[node])
            }
            return (low, high)
        }
        let allBounds = variants.map { bounds($0.y) }
        guard let smallest = allBounds.indices.min(by: { allBounds[$0].high - allBounds[$0].low < allBounds[$1].high - allBounds[$1].low }) else {
            return []
        }
        // Align every variant to the smallest one, then take the average of the two median candidates per node.
        let aligned = variants.indices.map { index -> [Double] in
            let shift = variants[index].topDown ? allBounds[smallest].low - allBounds[index].low : allBounds[smallest].high - allBounds[index].high
            return variants[index].y.map { $0 + shift }
        }
        let balanced = graph.nodes.indices.map { node -> Double in
            let candidates = aligned.map { $0[node] }.sorted()
            return (candidates[1] + candidates[2]) / 2
        }
        return isValid(balanced) ? balanced : aligned[smallest]
    }

    func isValid(_ y: [Double]) -> Bool {
        for nodes in graph.layers {
            for (first, second) in zip(nodes, nodes.dropFirst())
            where y[second] < y[first] + graph.nodes[first].height + gap(first, second) - 1e-6 {
                return false
            }
        }
        return true
    }

    /// Marks non-inner segments that cross inner segments (dummy to dummy), so long edges stay straight.
    func typeOneConflicts() -> Set<Int> {
        var position = Array(repeating: 0, count: graph.nodes.count)
        for nodes in graph.layers {
            for (index, node) in nodes.enumerated() {
                position[node] = index
            }
        }
        func key(_ port: Int) -> Double {
            Double(position[graph.ports[port].node]) + graph.portFraction(port) * 0.9
        }
        var byLayer = Array(repeating: [Int](), count: graph.layers.count)
        for segment in graph.segments.indices {
            byLayer[graph.nodes[graph.sourceNode(segment)].layer].append(segment)
        }
        var marked = Set<Int>()
        for segments in byLayer {
            let inner = segments.filter(graph.isInnerSegment)
            let outer = segments.filter { !graph.isInnerSegment($0) }
            for innerSegment in inner {
                for outerSegment in outer {
                    let sourceDelta = key(graph.segments[innerSegment].source) - key(graph.segments[outerSegment].source)
                    let targetDelta = key(graph.segments[innerSegment].target) - key(graph.segments[outerSegment].target)
                    if sourceDelta * targetDelta < 0 {
                        marked.insert(outerSegment)
                    }
                }
            }
        }
        return marked
    }

    func layout(leftToRight: Bool, topDown: Bool, marked: Set<Int>) -> [Double] {
        let count = graph.nodes.count
        let layers = (leftToRight ? graph.layers : graph.layers.reversed()).map { topDown ? $0 : $0.reversed() }
        var position = Array(repeating: 0, count: count)
        for nodes in layers {
            for (index, node) in nodes.enumerated() {
                position[node] = index
            }
        }
        func offset(_ port: Int) -> Double {
            let port = graph.ports[port]
            return topDown ? port.offset : graph.nodes[port.node].height - port.offset
        }

        // Vertical alignment into blocks.
        var root = Array(0..<count)
        var align = Array(0..<count)
        var innerShift = Array(repeating: 0.0, count: count)
        for nodes in layers.dropFirst() {
            var lastPosition = -1
            for node in nodes {
                let neighbors = (leftToRight ? graph.incoming[node] : graph.outgoing[node]).map { segment in
                    let segmentData = graph.segments[segment]
                    let (neighborPort, selfPort) = leftToRight ? (segmentData.source, segmentData.target) : (segmentData.target, segmentData.source)
                    return (segment: segment, neighbor: graph.ports[neighborPort].node, neighborPort: neighborPort, selfPort: selfPort)
                }
                .sorted { position[$0.neighbor] != position[$1.neighbor] ? position[$0.neighbor] < position[$1.neighbor] : offset($0.neighborPort) < offset($1.neighborPort) }
                guard !neighbors.isEmpty else {
                    continue
                }
                let medians = neighbors.count.isMultiple(of: 2) ? [neighbors.count / 2 - 1, neighbors.count / 2] : [neighbors.count / 2]
                for median in medians where align[node] == node {
                    let candidate = neighbors[median]
                    let upper = candidate.neighbor
                    if !marked.contains(candidate.segment) && lastPosition < position[upper] {
                        align[upper] = node
                        root[node] = root[upper]
                        align[node] = root[node]
                        lastPosition = position[upper]
                        innerShift[node] = innerShift[upper] + offset(candidate.neighborPort) - offset(candidate.selfPort)
                    }
                }
            }
        }

        // Horizontal compaction: place blocks within classes, then shift classes.
        var predecessor = Array(repeating: -1, count: count)
        for nodes in layers {
            for (above, below) in zip(nodes, nodes.dropFirst()) {
                predecessor[below] = above
            }
        }
        func separation(_ above: Int, _ below: Int) -> Double {
            innerShift[above] + graph.nodes[above].height + gap(above, below) - innerShift[below]
        }
        var y = Array(repeating: 0.0, count: count)
        var placed = Array(repeating: false, count: count)
        var sink = Array(0..<count)
        var classConstraints: [(upperRoot: Int, lowerRoot: Int, separation: Double)] = []
        func placeBlock(_ blockRoot: Int) {
            guard !placed[blockRoot] else {
                return
            }
            placed[blockRoot] = true
            y[blockRoot] = 0
            var member = blockRoot
            repeat {
                let above = predecessor[member]
                if above >= 0 {
                    let upperRoot = root[above]
                    placeBlock(upperRoot)
                    if sink[blockRoot] == blockRoot {
                        sink[blockRoot] = sink[upperRoot]
                    }
                    if sink[blockRoot] != sink[upperRoot] {
                        classConstraints.append((upperRoot, blockRoot, separation(above, member)))
                    } else {
                        y[blockRoot] = max(y[blockRoot], y[upperRoot] + separation(above, member))
                    }
                }
                member = align[member]
            } while member != blockRoot
        }
        for node in 0..<count where root[node] == node {
            placeBlock(node)
        }

        // Longest path over the class graph. Relaxation also copes with any cycles.
        var classShift: [Int: Double] = [:]
        for node in 0..<count where root[node] == node {
            classShift[sink[node]] = 0
        }
        for _ in 0..<(classShift.count + 1) {
            var changed = false
            for constraint in classConstraints {
                let upperClass = sink[constraint.upperRoot]
                let lowerClass = sink[constraint.lowerRoot]
                let required = classShift[upperClass]! + y[constraint.upperRoot] + constraint.separation - y[constraint.lowerRoot]
                if required > classShift[lowerClass]! + 1e-9 {
                    classShift[lowerClass] = required
                    changed = true
                }
            }
            if !changed {
                break
            }
        }

        return (0..<count).map { node in
            let blockRoot = root[node]
            let top = y[blockRoot] + classShift[sink[blockRoot]]! + innerShift[node]
            return topDown ? top : -(top + graph.nodes[node].height)
        }
    }
}
