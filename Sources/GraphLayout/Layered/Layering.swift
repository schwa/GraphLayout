enum Layering {
    static func topologicalOrder(nodeCount: Int, edges: [SimpleEdge]) -> [Int] {
        var inDegree = Array(repeating: 0, count: nodeCount)
        var outgoing = Array(repeating: [Int](), count: nodeCount)
        for edge in edges {
            inDegree[edge.to] += 1
            outgoing[edge.from].append(edge.to)
        }
        var order = (0..<nodeCount).filter { inDegree[$0] == 0 }
        var head = 0
        while head < order.count {
            for next in outgoing[order[head]] {
                inDegree[next] -= 1
                if inDegree[next] == 0 {
                    order.append(next)
                }
            }
            head += 1
        }
        return order
    }

    /// Each node one layer after its furthest predecessor.
    static func longestPathFromSources(nodeCount: Int, edges: [SimpleEdge]) -> [Int] {
        var predecessors = Array(repeating: [Int](), count: nodeCount)
        for edge in edges {
            predecessors[edge.to].append(edge.from)
        }
        var layer = Array(repeating: 0, count: nodeCount)
        for node in topologicalOrder(nodeCount: nodeCount, edges: edges) {
            for predecessor in predecessors[node] {
                layer[node] = max(layer[node], layer[predecessor] + 1)
            }
        }
        return layer
    }

    /// Layer = longest path in the graph minus the node's longest path to a sink. Sinks share the last layer.
    static func longestPathToSinks(nodeCount: Int, edges: [SimpleEdge]) -> [Int] {
        var successors = Array(repeating: [Int](), count: nodeCount)
        for edge in edges {
            successors[edge.from].append(edge.to)
        }
        var height = Array(repeating: 0, count: nodeCount)
        for node in topologicalOrder(nodeCount: nodeCount, edges: edges).reversed() {
            for successor in successors[node] {
                height[node] = max(height[node], height[successor] + 1)
            }
        }
        let maxHeight = height.max() ?? 0
        return height.map { maxHeight - $0 }
    }

    /// Gansner et al. network simplex: minimizes total edge length. Runs per connected component.
    static func networkSimplex(nodeCount: Int, edges: [SimpleEdge]) -> [Int] {
        var layer = longestPathFromSources(nodeCount: nodeCount, edges: edges)
        var parent = Array(0..<nodeCount)
        func find(_ node: Int) -> Int {
            var node = node
            while parent[node] != node {
                parent[node] = parent[parent[node]]
                node = parent[node]
            }
            return node
        }
        for edge in edges {
            parent[find(edge.from)] = find(edge.to)
        }
        var componentNodes: [Int: [Int]] = [:]
        for node in 0..<nodeCount {
            componentNodes[find(node), default: []].append(node)
        }
        var componentEdges: [Int: [SimpleEdge]] = [:]
        for edge in edges {
            componentEdges[find(edge.from), default: []].append(edge)
        }
        for (root, nodes) in componentNodes where nodes.count > 1 {
            var localIndex = Array(repeating: 0, count: nodeCount)
            for (index, node) in nodes.enumerated() {
                localIndex[node] = index
            }
            let localEdges = (componentEdges[root] ?? []).map { SimpleEdge(from: localIndex[$0.from], to: localIndex[$0.to]) }
            var ranks = nodes.map { layer[$0] }
            NetworkSimplex(nodeCount: nodes.count, edges: localEdges).solve(&ranks)
            let minimum = ranks.min() ?? 0
            for (index, node) in nodes.enumerated() {
                layer[node] = ranks[index] - minimum
            }
        }
        return layer
    }
}

private struct NetworkSimplex {
    let nodeCount: Int
    let edges: [SimpleEdge]
    let incident: [[Int]]

    init(nodeCount: Int, edges: [SimpleEdge]) {
        self.nodeCount = nodeCount
        self.edges = edges
        var incident = Array(repeating: [Int](), count: nodeCount)
        for (index, edge) in edges.enumerated() {
            incident[edge.from].append(index)
            incident[edge.to].append(index)
        }
        self.incident = incident
    }

    func slack(_ edge: Int, _ rank: [Int]) -> Int {
        rank[edges[edge].to] - rank[edges[edge].from] - 1
    }

    /// `rank` must be feasible on entry (every edge has slack >= 0).
    func solve(_ rank: inout [Int]) {
        var inTree = Array(repeating: false, count: nodeCount)
        var treeEdges = Set<Int>()
        inTree[0] = true
        var treeSize = 1
        while true {
            var stack = (0..<nodeCount).filter { inTree[$0] }
            while let node = stack.popLast() {
                for edge in incident[node] {
                    let other = edges[edge].from == node ? edges[edge].to : edges[edge].from
                    if !inTree[other], slack(edge, rank) == 0 {
                        inTree[other] = true
                        treeEdges.insert(edge)
                        treeSize += 1
                        stack.append(other)
                    }
                }
            }
            if treeSize == nodeCount {
                break
            }
            var best = -1
            for edge in edges.indices where inTree[edges[edge].from] != inTree[edges[edge].to] {
                if best < 0 || slack(edge, rank) < slack(best, rank) {
                    best = edge
                }
            }
            let delta = inTree[edges[best].to] ? -slack(best, rank) : slack(best, rank)
            for node in 0..<nodeCount where inTree[node] {
                rank[node] += delta
            }
        }

        let maxIterations = 10 * nodeCount + 100
        for _ in 0..<maxIterations {
            guard let (leaving, tailSide) = negativeCutEdge(treeEdges) else {
                return
            }
            var entering = -1
            for edge in edges.indices where !treeEdges.contains(edge) && !tailSide[edges[edge].from] && tailSide[edges[edge].to] {
                if entering < 0 || slack(edge, rank) < slack(entering, rank) {
                    entering = edge
                }
            }
            guard entering >= 0 else {
                return
            }
            treeEdges.remove(leaving)
            treeEdges.insert(entering)
            normalizeRanks(&rank, treeEdges)
        }
    }

    /// Returns a tree edge with negative cut value, and which nodes lie on its tail side.
    func negativeCutEdge(_ treeEdges: Set<Int>) -> (Int, [Bool])? {
        var treeAdjacency = Array(repeating: [Int](), count: nodeCount)
        for edge in treeEdges {
            treeAdjacency[edges[edge].from].append(edge)
            treeAdjacency[edges[edge].to].append(edge)
        }
        for treeEdge in treeEdges.sorted() {
            var tailSide = Array(repeating: false, count: nodeCount)
            tailSide[edges[treeEdge].from] = true
            var stack = [edges[treeEdge].from]
            while let node = stack.popLast() {
                for edge in treeAdjacency[node] where edge != treeEdge {
                    let other = edges[edge].from == node ? edges[edge].to : edges[edge].from
                    if !tailSide[other] {
                        tailSide[other] = true
                        stack.append(other)
                    }
                }
            }
            var cut = 0
            for edge in edges {
                if tailSide[edge.from], !tailSide[edge.to] {
                    cut += 1
                } else if !tailSide[edge.from], tailSide[edge.to] {
                    cut -= 1
                }
            }
            if cut < 0 {
                return (treeEdge, tailSide)
            }
        }
        return nil
    }

    func normalizeRanks(_ rank: inout [Int], _ treeEdges: Set<Int>) {
        var treeAdjacency = Array(repeating: [Int](), count: nodeCount)
        for edge in treeEdges {
            treeAdjacency[edges[edge].from].append(edge)
            treeAdjacency[edges[edge].to].append(edge)
        }
        var visited = Array(repeating: false, count: nodeCount)
        visited[0] = true
        var stack = [0]
        while let node = stack.popLast() {
            for edge in treeAdjacency[node] {
                let (from, to) = (edges[edge].from, edges[edge].to)
                let other = from == node ? to : from
                guard !visited[other] else {
                    continue
                }
                visited[other] = true
                rank[other] = other == to ? rank[node] + 1 : rank[node] - 1
                stack.append(other)
            }
        }
    }
}
