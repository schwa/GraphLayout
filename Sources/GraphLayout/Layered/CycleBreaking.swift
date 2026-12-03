/// A simple directed edge between real nodes, used before dummies exist.
struct SimpleEdge {
    var from: Int
    var to: Int
}

enum CycleBreaking {
    /// Eades–Lin–Smyth greedy heuristic: peel sinks and sources, otherwise take the node with the largest
    /// out-degree minus in-degree. Returns the indices of edges to reverse.
    static func greedy(nodeCount: Int, edges: [SimpleEdge]) -> Set<Int> {
        var inDegree = Array(repeating: 0, count: nodeCount)
        var outDegree = Array(repeating: 0, count: nodeCount)
        var incoming = Array(repeating: [Int](), count: nodeCount)
        var outgoing = Array(repeating: [Int](), count: nodeCount)
        for (index, edge) in edges.enumerated() {
            outDegree[edge.from] += 1
            inDegree[edge.to] += 1
            outgoing[edge.from].append(index)
            incoming[edge.to].append(index)
        }
        var removed = Array(repeating: false, count: nodeCount)
        var left: [Int] = []
        var right: [Int] = []
        var remaining = nodeCount

        func remove(_ node: Int) {
            removed[node] = true
            remaining -= 1
            for edge in outgoing[node] {
                inDegree[edges[edge].to] -= 1
            }
            for edge in incoming[node] {
                outDegree[edges[edge].from] -= 1
            }
        }

        while remaining > 0 {
            var changed = true
            while changed {
                changed = false
                for node in 0..<nodeCount where !removed[node] && outDegree[node] == 0 {
                    right.append(node)
                    remove(node)
                    changed = true
                }
                for node in 0..<nodeCount where !removed[node] && inDegree[node] == 0 {
                    left.append(node)
                    remove(node)
                    changed = true
                }
            }
            if remaining > 0 {
                var best = -1
                var bestScore = Int.min
                for node in 0..<nodeCount where !removed[node] && outDegree[node] - inDegree[node] > bestScore {
                    best = node
                    bestScore = outDegree[node] - inDegree[node]
                }
                left.append(best)
                remove(best)
            }
        }

        var rank = Array(repeating: 0, count: nodeCount)
        for (index, node) in (left + right.reversed()).enumerated() {
            rank[node] = index
        }
        return Set(edges.indices.filter { rank[edges[$0].from] > rank[edges[$0].to] })
    }

    /// Reverses DFS back edges, visiting nodes in input order.
    static func depthFirst(nodeCount: Int, edges: [SimpleEdge]) -> Set<Int> {
        var outgoing = Array(repeating: [Int](), count: nodeCount)
        for (index, edge) in edges.enumerated() {
            outgoing[edge.from].append(index)
        }
        enum Mark { case unvisited, active, done }
        var marks = Array(repeating: Mark.unvisited, count: nodeCount)
        var reversed = Set<Int>()
        for root in 0..<nodeCount where marks[root] == .unvisited {
            var stack: [(node: Int, next: Int)] = [(root, 0)]
            marks[root] = .active
            while let top = stack.last {
                if top.next < outgoing[top.node].count {
                    stack[stack.count - 1].next += 1
                    let edge = outgoing[top.node][top.next]
                    let target = edges[edge].to
                    switch marks[target] {
                    case .unvisited:
                        marks[target] = .active
                        stack.append((target, 0))
                    case .active:
                        reversed.insert(edge)
                    case .done:
                        break
                    }
                } else {
                    marks[top.node] = .done
                    stack.removeLast()
                }
            }
        }
        return reversed
    }
}
