struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

/// Layer-sweep barycenter heuristic with port positions, random restarts, and a greedy-switch pass.
struct CrossingMinimizer {
    var graph: LayeredGraph
    var position: [Int]
    let segmentsByLayer: [[Int]]

    init(graph: LayeredGraph) {
        self.graph = graph
        position = Array(repeating: 0, count: graph.nodes.count)
        var segmentsByLayer = Array(repeating: [Int](), count: max(graph.layers.count - 1, 0))
        for segment in graph.segments.indices {
            segmentsByLayer[graph.nodes[graph.sourceNode(segment)].layer].append(segment)
        }
        self.segmentsByLayer = segmentsByLayer
        updatePositions()
    }

    mutating func updatePositions() {
        for nodes in graph.layers {
            for (index, node) in nodes.enumerated() {
                position[node] = index
            }
        }
    }

    func key(_ port: Int) -> Double {
        Double(position[graph.ports[port].node]) + 0.05 + 0.9 * graph.portFraction(port)
    }

    func crossings(betweenLayer layer: Int) -> Int {
        guard layer >= 0, layer < segmentsByLayer.count else {
            return 0
        }
        let pairs = segmentsByLayer[layer].map { (key(graph.segments[$0].source), key(graph.segments[$0].target)) }
            .sorted { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
        var values = pairs.map(\.1)
        return Self.countInversions(&values)
    }

    var totalCrossings: Int {
        segmentsByLayer.indices.reduce(0) { $0 + crossings(betweenLayer: $1) }
    }

    /// Counts pairs i < j with values[i] > values[j] (strict) via merge sort.
    static func countInversions(_ values: inout [Double]) -> Int {
        guard values.count > 1 else {
            return 0
        }
        var left = Array(values[..<(values.count / 2)])
        var right = Array(values[(values.count / 2)...])
        var count = countInversions(&left) + countInversions(&right)
        var leftIndex = 0
        var rightIndex = 0
        var output = 0
        while leftIndex < left.count || rightIndex < right.count {
            if rightIndex == right.count || (leftIndex < left.count && left[leftIndex] <= right[rightIndex]) {
                values[output] = left[leftIndex]
                leftIndex += 1
            } else {
                values[output] = right[rightIndex]
                count += left.count - leftIndex
                rightIndex += 1
            }
            output += 1
        }
        return count
    }

    /// Reorders one layer by the barycenters of its neighbors in the adjacent fixed layer.
    mutating func reorder(layer: Int, usingPrevious: Bool) {
        var lastBarycenter = -1.0
        let barycenters = graph.layers[layer].map { node -> Double in
            let neighborPorts = usingPrevious
                ? graph.incoming[node].map { graph.segments[$0].source }
                : graph.outgoing[node].map { graph.segments[$0].target }
            guard !neighborPorts.isEmpty else {
                return lastBarycenter
            }
            lastBarycenter = neighborPorts.reduce(0) { $0 + key($1) } / Double(neighborPorts.count)
            return lastBarycenter
        }
        let nodes = graph.layers[layer]
        let sorted = nodes.indices.sorted { barycenters[$0] != barycenters[$1] ? barycenters[$0] < barycenters[$1] : $0 < $1 }
        graph.layers[layer] = sorted.map { nodes[$0] }
        for (index, node) in graph.layers[layer].enumerated() {
            position[node] = index
        }
    }

    mutating func sweepUntilStable() -> Int {
        var best = totalCrossings
        var bestLayers = graph.layers
        var forward = true
        var stale = 0
        for _ in 0..<64 where best > 0 && stale < 2 {
            if forward {
                for layer in graph.layers.indices.dropFirst() {
                    reorder(layer: layer, usingPrevious: true)
                }
            } else {
                for layer in graph.layers.indices.dropLast().reversed() {
                    reorder(layer: layer, usingPrevious: false)
                }
            }
            forward.toggle()
            let crossings = totalCrossings
            if crossings < best {
                best = crossings
                bestLayers = graph.layers
                stale = 0
            } else {
                stale += 1
            }
        }
        graph.layers = bestLayers
        updatePositions()
        return best
    }

    /// Initial order: depth-first from real nodes in input order, so related nodes start near each other.
    mutating func depthFirstOrder() {
        var visited = Array(repeating: false, count: graph.nodes.count)
        var layers = Array(repeating: [Int](), count: graph.layers.count)
        func visit(_ root: Int) {
            var stack = [root]
            while let node = stack.popLast() {
                guard !visited[node] else {
                    continue
                }
                visited[node] = true
                layers[graph.nodes[node].layer].append(node)
                let next = graph.outgoing[node].map { graph.targetNode($0) } + graph.incoming[node].map { graph.sourceNode($0) }
                stack.append(contentsOf: next.reversed())
            }
        }
        for node in 0..<graph.realNodeCount where graph.incoming[node].isEmpty {
            visit(node)
        }
        for node in graph.nodes.indices {
            visit(node)
        }
        graph.layers = layers
        updatePositions()
    }

    mutating func run(restarts: Int, seed: UInt64, greedySwitch: Bool) -> LayeredGraph {
        var generator = SplitMix64(state: seed)
        depthFirstOrder()
        let initial = graph.layers
        var bestLayers = initial
        var bestCrossings = Int.max
        for restart in 0..<max(restarts, 1) {
            graph.layers = restart == 0 ? initial : initial.map { $0.shuffled(using: &generator) }
            updatePositions()
            let crossings = sweepUntilStable()
            if crossings < bestCrossings {
                bestCrossings = crossings
                bestLayers = graph.layers
            }
            if bestCrossings == 0 {
                break
            }
        }
        graph.layers = bestLayers
        updatePositions()
        if greedySwitch && bestCrossings > 0 {
            runGreedySwitch()
        }
        return graph
    }

    /// Crossings between the edges of `upper` and `lower` (adjacent in a layer), as ordered and if swapped.
    /// Swapping two neighbors changes only these.
    func pairCrossings(upper: Int, lower: Int) -> (current: Int, swapped: Int) {
        var current = 0
        var swapped = 0
        let sides: [([Int], [Int], (Int) -> Int)] = [
            (graph.incoming[upper], graph.incoming[lower], { graph.segments[$0].source }),
            (graph.outgoing[upper], graph.outgoing[lower], { graph.segments[$0].target }),
        ]
        for (upperSegments, lowerSegments, farPort) in sides {
            for upperSegment in upperSegments {
                let upperKey = key(farPort(upperSegment))
                for lowerSegment in lowerSegments {
                    let lowerKey = key(farPort(lowerSegment))
                    if upperKey > lowerKey {
                        current += 1
                    } else if upperKey < lowerKey {
                        swapped += 1
                    }
                }
            }
        }
        return (current, swapped)
    }

    /// Swaps neighbors in a layer while that lowers crossings with both adjacent layers.
    mutating func runGreedySwitch() {
        for _ in 0..<32 {
            var improved = false
            for layer in graph.layers.indices {
                var index = 0
                while index + 1 < graph.layers[layer].count {
                    let upper = graph.layers[layer][index]
                    let lower = graph.layers[layer][index + 1]
                    let counts = pairCrossings(upper: upper, lower: lower)
                    if counts.swapped < counts.current {
                        graph.layers[layer].swapAt(index, index + 1)
                        position[lower] = index
                        position[upper] = index + 1
                        improved = true
                    }
                    index += 1
                }
            }
            if !improved {
                return
            }
        }
    }
}
