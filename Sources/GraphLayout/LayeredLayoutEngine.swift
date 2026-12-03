/// Works in abstract axes: "rank" runs along edge direction, "order" runs across it.
struct LayeredLayoutEngine {
    struct Node {
        var rankExtent: Double
        var orderExtent: Double
        var isDummy: Bool
    }

    struct Edge {
        var source: Int
        var target: Int
        var sourcePort: Int?
        var targetPort: Int?
    }

    /// An edge between adjacent layers. `upper` is in layer k, `lower` in layer k + 1.
    /// Ports are fractions (0...1) along the node's order extent.
    struct Segment {
        var upper: Int
        var lower: Int
        var upperPort: Double
        var lowerPort: Double
    }

    struct Neighbor {
        var node: Int
        var neighborPort: Double
        var selfPort: Double
    }

    let configuration: LayeredLayout
    let inputEdges: [Edge?]
    let realNodeCount: Int
    var nodes: [Node]
    var layer: [Int] = []
    var layers: [[Int]] = []
    var segments: [Segment] = []
    var upNeighbors: [[Neighbor]] = []
    var downNeighbors: [[Neighbor]] = []
    var edgeDummies: [[Int]] = []
    var rankCenter: [Double] = []
    var orderCenter: [Double] = []
    var totalRankExtent: Double = 0
    var totalOrderExtent: Double = 0

    init(nodes: [Node], edges: [Edge?], configuration: LayeredLayout) {
        self.nodes = nodes
        self.inputEdges = edges
        self.realNodeCount = nodes.count
        self.configuration = configuration
    }

    mutating func run() {
        let acyclic = makeAcyclic()
        assignLayers(acyclic)
        insertDummies(acyclic)
        buildNeighbors()
        orderLayers(acyclic)
        assignRankCoordinates()
        assignOrderCoordinates()
    }

    // MARK: - Cycle removal

    struct DirectedEdge {
        var inputIndex: Int
        var from: Int
        var to: Int
        var fromPort: Int?
        var toPort: Int?
        var isReversed: Bool
    }

    /// Reverses DFS back edges. Self-loops and dangling edges are dropped.
    func makeAcyclic() -> [DirectedEdge] {
        let count = realNodeCount
        var outgoing = Array(repeating: [Int](), count: count)
        for (index, edge) in inputEdges.enumerated() {
            guard let edge, edge.source != edge.target else {
                continue
            }
            outgoing[edge.source].append(index)
        }
        enum Mark { case unvisited, active, done }
        var marks = Array(repeating: Mark.unvisited, count: count)
        var reversed = Set<Int>()
        for root in 0..<count where marks[root] == .unvisited {
            var stack: [(node: Int, next: Int)] = [(root, 0)]
            marks[root] = .active
            while let top = stack.last {
                if top.next < outgoing[top.node].count {
                    stack[stack.count - 1].next += 1
                    let edgeIndex = outgoing[top.node][top.next]
                    let target = inputEdges[edgeIndex]!.target
                    switch marks[target] {
                    case .unvisited:
                        marks[target] = .active
                        stack.append((target, 0))
                    case .active:
                        reversed.insert(edgeIndex)
                    case .done:
                        break
                    }
                } else {
                    marks[top.node] = .done
                    stack.removeLast()
                }
            }
        }
        return inputEdges.enumerated().compactMap { index, edge in
            guard let edge, edge.source != edge.target else {
                return nil
            }
            if reversed.contains(index) {
                return DirectedEdge(inputIndex: index, from: edge.target, to: edge.source, fromPort: edge.targetPort, toPort: edge.sourcePort, isReversed: true)
            }
            return DirectedEdge(inputIndex: index, from: edge.source, to: edge.target, fromPort: edge.sourcePort, toPort: edge.targetPort, isReversed: false)
        }
    }

    // MARK: - Layering

    mutating func assignLayers(_ edges: [DirectedEdge]) {
        let count = realNodeCount
        var successors = Array(repeating: [Int](), count: count)
        var predecessors = Array(repeating: [Int](), count: count)
        var inDegree = Array(repeating: 0, count: count)
        for edge in edges {
            successors[edge.from].append(edge.to)
            predecessors[edge.to].append(edge.from)
            inDegree[edge.to] += 1
        }
        var topological: [Int] = []
        var queue = (0..<count).filter { inDegree[$0] == 0 }
        var head = 0
        while head < queue.count {
            let node = queue[head]
            head += 1
            topological.append(node)
            for successor in successors[node] {
                inDegree[successor] -= 1
                if inDegree[successor] == 0 {
                    queue.append(successor)
                }
            }
        }

        layer = Array(repeating: 0, count: count)
        switch configuration.alignment {
        case .sources:
            for node in topological {
                for predecessor in predecessors[node] {
                    layer[node] = max(layer[node], layer[predecessor] + 1)
                }
            }
        case .sinks:
            var height = Array(repeating: 0, count: count)
            for node in topological.reversed() {
                for successor in successors[node] {
                    height[node] = max(height[node], height[successor] + 1)
                }
            }
            let maxHeight = height.max() ?? 0
            for node in 0..<count {
                layer[node] = maxHeight - height[node]
            }
        }
    }

    // MARK: - Dummy nodes

    mutating func insertDummies(_ edges: [DirectedEdge]) {
        var maxPort = Array(repeating: (out: 0, in: 0), count: realNodeCount)
        for edge in edges {
            maxPort[edge.from].out = max(maxPort[edge.from].out, edge.fromPort ?? 0)
            maxPort[edge.to].in = max(maxPort[edge.to].in, edge.toPort ?? 0)
        }
        func fraction(_ port: Int?, of maximum: Int) -> Double {
            guard let port else {
                return 0.5
            }
            return (Double(port) + 0.5) / Double(maximum + 1)
        }

        edgeDummies = Array(repeating: [], count: inputEdges.count)
        for edge in edges {
            var chain: [Int] = []
            var previous = edge.from
            var previousPort = fraction(edge.fromPort, of: maxPort[edge.from].out)
            for dummyLayer in (layer[edge.from] + 1)..<max(layer[edge.to], layer[edge.from] + 1) {
                let dummy = nodes.count
                nodes.append(Node(rankExtent: 0, orderExtent: 0, isDummy: true))
                layer.append(dummyLayer)
                segments.append(Segment(upper: previous, lower: dummy, upperPort: previousPort, lowerPort: 0.5))
                chain.append(dummy)
                previous = dummy
                previousPort = 0.5
            }
            segments.append(Segment(upper: previous, lower: edge.to, upperPort: previousPort, lowerPort: fraction(edge.toPort, of: maxPort[edge.to].in)))
            edgeDummies[edge.inputIndex] = edge.isReversed ? chain.reversed() : chain
        }
    }

    mutating func buildNeighbors() {
        upNeighbors = Array(repeating: [], count: nodes.count)
        downNeighbors = Array(repeating: [], count: nodes.count)
        for segment in segments {
            downNeighbors[segment.upper].append(Neighbor(node: segment.lower, neighborPort: segment.lowerPort, selfPort: segment.upperPort))
            upNeighbors[segment.lower].append(Neighbor(node: segment.upper, neighborPort: segment.upperPort, selfPort: segment.lowerPort))
        }
    }

    // MARK: - Crossing minimization

    mutating func orderLayers(_ edges: [DirectedEdge]) {
        let layerCount = (layer.max() ?? -1) + 1
        layers = Array(repeating: [], count: layerCount)
        // Initial order: DFS from roots in input order, so related nodes start near each other.
        var visited = Array(repeating: false, count: nodes.count)
        for root in 0..<realNodeCount where !visited[root] && upNeighbors[root].isEmpty {
            var stack = [root]
            while let node = stack.popLast() {
                guard !visited[node] else {
                    continue
                }
                visited[node] = true
                layers[layer[node]].append(node)
                stack.append(contentsOf: downNeighbors[node].map(\.node).reversed())
            }
        }
        for node in 0..<nodes.count where !visited[node] {
            layers[layer[node]].append(node)
        }

        var position = Array(repeating: 0, count: nodes.count)
        func updatePositions() {
            for nodesInLayer in layers {
                for (index, node) in nodesInLayer.enumerated() {
                    position[node] = index
                }
            }
        }
        updatePositions()

        var best = layers
        var bestCrossings = totalCrossings(position: position)
        guard bestCrossings > 0 else {
            return
        }
        for iteration in 0..<configuration.crossingIterations {
            let downward = iteration.isMultiple(of: 2)
            let range: [Int] = downward ? Array(1..<max(layerCount, 1)) : Array((0..<max(layerCount - 1, 0)).reversed())
            for layerIndex in range {
                let barycenter = layers[layerIndex].map { node -> Double in
                    let neighbors = downward ? upNeighbors[node] : downNeighbors[node]
                    guard !neighbors.isEmpty else {
                        return Double(position[node]) + 0.5
                    }
                    return neighbors.reduce(0) { $0 + Double(position[$1.node]) + $1.neighborPort } / Double(neighbors.count)
                }
                let sorted = layers[layerIndex].indices.sorted {
                    barycenter[$0] != barycenter[$1] ? barycenter[$0] < barycenter[$1] : $0 < $1
                }
                layers[layerIndex] = sorted.map { layers[layerIndex][$0] }
                for (index, node) in layers[layerIndex].enumerated() {
                    position[node] = index
                }
            }
            let crossings = totalCrossings(position: position)
            if crossings < bestCrossings {
                bestCrossings = crossings
                best = layers
                if crossings == 0 {
                    break
                }
            }
        }
        layers = best
    }

    func totalCrossings(position: [Int]) -> Int {
        var byLayer = Array(repeating: [(Double, Double)](), count: max(layers.count - 1, 0))
        for segment in segments {
            byLayer[layer[segment.upper]].append((Double(position[segment.upper]) + segment.upperPort, Double(position[segment.lower]) + segment.lowerPort))
        }
        var total = 0
        for pairs in byLayer {
            for first in pairs.indices {
                for second in (first + 1)..<pairs.count {
                    let a = pairs[first]
                    let b = pairs[second]
                    if (a.0 < b.0 && a.1 > b.1) || (a.0 > b.0 && a.1 < b.1) {
                        total += 1
                    }
                }
            }
        }
        return total
    }

    // MARK: - Coordinates

    mutating func assignRankCoordinates() {
        rankCenter = Array(repeating: 0, count: nodes.count)
        var start = 0.0
        for (index, nodesInLayer) in layers.enumerated() {
            let extent = nodesInLayer.map { nodes[$0].rankExtent }.max() ?? 0
            for node in nodesInLayer {
                rankCenter[node] = start + extent / 2
            }
            start += extent
            if index < layers.count - 1 {
                start += configuration.rankSpacing
            }
        }
        totalRankExtent = start
    }

    func gap(_ first: Int, _ second: Int) -> Double {
        let spacing = nodes[first].isDummy || nodes[second].isDummy ? configuration.edgeSpacing : configuration.nodeSpacing
        return nodes[first].orderExtent / 2 + spacing + nodes[second].orderExtent / 2
    }

    mutating func assignOrderCoordinates() {
        orderCenter = Array(repeating: 0, count: nodes.count)
        for nodesInLayer in layers {
            var cursor = 0.0
            for (index, node) in nodesInLayer.enumerated() {
                if index == 0 {
                    cursor = nodes[node].orderExtent / 2
                } else {
                    cursor += gap(nodesInLayer[index - 1], node)
                }
                orderCenter[node] = cursor
            }
        }

        for iteration in 0..<configuration.straighteningIterations {
            let downward = iteration.isMultiple(of: 2)
            let order: [Int] = downward ? Array(layers.indices) : Array(layers.indices.reversed())
            for layerIndex in order {
                let nodesInLayer = layers[layerIndex]
                var desired: [Double] = []
                var weights: [Double] = []
                for node in nodesInLayer {
                    let neighbors = upNeighbors[node] + downNeighbors[node]
                    if neighbors.isEmpty {
                        desired.append(orderCenter[node])
                        weights.append(0.01)
                        continue
                    }
                    let sum = neighbors.reduce(0.0) { partial, neighbor in
                        let neighborExtent = nodes[neighbor.node].orderExtent
                        let selfExtent = nodes[node].orderExtent
                        return partial + orderCenter[neighbor.node] + (neighbor.neighborPort - 0.5) * neighborExtent - (neighbor.selfPort - 0.5) * selfExtent
                    }
                    desired.append(sum / Double(neighbors.count))
                    // Dummies weigh more so long edges stay straight.
                    weights.append(Double(neighbors.count) * (nodes[node].isDummy ? 4 : 1))
                }
                let placed = placeWithMinimumGaps(nodesInLayer: nodesInLayer, desired: desired, weights: weights)
                for (node, value) in zip(nodesInLayer, placed) {
                    orderCenter[node] = value
                }
            }
        }

        var minimum = Double.infinity
        var maximum = -Double.infinity
        for node in 0..<nodes.count {
            minimum = min(minimum, orderCenter[node] - nodes[node].orderExtent / 2)
            maximum = max(maximum, orderCenter[node] + nodes[node].orderExtent / 2)
        }
        guard minimum.isFinite else {
            return
        }
        for node in 0..<nodes.count {
            orderCenter[node] -= minimum
        }
        totalOrderExtent = maximum - minimum
    }

    /// Weighted least-squares fit to `desired` that keeps order and minimum gaps (pool-adjacent-violators).
    func placeWithMinimumGaps(nodesInLayer: [Int], desired: [Double], weights: [Double]) -> [Double] {
        var offsets = Array(repeating: 0.0, count: nodesInLayer.count)
        for index in nodesInLayer.indices.dropFirst() {
            offsets[index] = offsets[index - 1] + gap(nodesInLayer[index - 1], nodesInLayer[index])
        }
        struct Block {
            var weight: Double
            var weightedSum: Double
            var count: Int
            var mean: Double { weightedSum / weight }
        }
        var blocks: [Block] = []
        for index in nodesInLayer.indices {
            blocks.append(Block(weight: weights[index], weightedSum: weights[index] * (desired[index] - offsets[index]), count: 1))
            while blocks.count > 1, blocks[blocks.count - 2].mean > blocks[blocks.count - 1].mean {
                let last = blocks.removeLast()
                blocks[blocks.count - 1].weight += last.weight
                blocks[blocks.count - 1].weightedSum += last.weightedSum
                blocks[blocks.count - 1].count += last.count
            }
        }
        var result: [Double] = []
        for block in blocks {
            for _ in 0..<block.count {
                result.append(block.mean + offsets[result.count])
            }
        }
        return result
    }
}
