import Testing
@testable import GraphLayout

private func overlaps(_ a: LayoutRect, _ b: LayoutRect) -> Bool {
    a.origin.x < b.origin.x + b.size.width - 1e-6 && b.origin.x < a.origin.x + a.size.width - 1e-6
        && a.origin.y < b.origin.y + b.size.height - 1e-6 && b.origin.y < a.origin.y + a.size.height - 1e-6
}

private func sampleGraph() -> SimpleLayoutGraph<Int> {
    var edges: [LayoutEdge<Int>] = []
    for node in 1..<25 {
        edges.append(.init(source: (node - 1) / 3, target: node))
    }
    edges.append(.init(source: 20, target: 3))
    var sizes: [Int: LayoutSize] = [:]
    for node in 0..<25 {
        sizes[node] = LayoutSize(width: Double(30 + node * 2), height: Double(20 + (node % 4) * 8))
    }
    return SimpleLayoutGraph(nodes: Array(0..<25), edges: edges, sizes: sizes)
}

private func check(_ layout: GraphGeometry<Int>, nodeCount: Int) {
    #expect(layout.nodeFrames.count == nodeCount)
    let frames = Array(layout.nodeFrames.values)
    for first in frames.indices {
        #expect(frames[first].origin.x >= -1e-6 && frames[first].origin.y >= -1e-6)
        #expect(frames[first].origin.x + frames[first].size.width <= layout.size.width + 1e-6)
        #expect(frames[first].origin.y + frames[first].size.height <= layout.size.height + 1e-6)
        for second in (first + 1)..<frames.count {
            #expect(!overlaps(frames[first], frames[second]))
        }
    }
}

@Test func allAlgorithmsProduceValidLayouts() {
    let graph = sampleGraph()
    let algorithms: [any GraphLayoutAlgorithm] = [
        LayeredLayout(), TreeLayout(), TreeLayout(direction: .leftToRight), GridLayout(), CircularLayout(), ForceDirectedLayout(),
    ]
    for algorithm in algorithms {
        check(algorithm.layout(graph), nodeCount: 25)
    }
}

@Test func allAlgorithmsHandleEmptyAndSingle() {
    let algorithms: [any GraphLayoutAlgorithm] = [LayeredLayout(), TreeLayout(), GridLayout(), CircularLayout(), ForceDirectedLayout()]
    for algorithm in algorithms {
        #expect(algorithm.layout(SimpleLayoutGraph<Int>(nodes: [], edges: [])).nodeFrames.isEmpty)
        check(algorithm.layout(SimpleLayoutGraph(nodes: [1], edges: [])), nodeCount: 1)
    }
}

@Test func treeCentersParentOverChildren() {
    let graph = SimpleLayoutGraph(nodes: ["root", "a", "b"], edges: [.init(source: "root", target: "a"), .init(source: "root", target: "b")])
    let layout = TreeLayout().layout(graph)
    let root = layout.nodeFrames["root"]!.center
    let a = layout.nodeFrames["a"]!.center
    let b = layout.nodeFrames["b"]!.center
    #expect(abs(root.x - (a.x + b.x) / 2) < 1e-9)
    #expect(root.y < a.y)
    #expect(layout.layers == ["root": 0, "a": 1, "b": 1])
}

@Test func treeEdgesPointToParent() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "out"], edges: [.init(source: "a", target: "out"), .init(source: "b", target: "out")])
    #expect(TreeLayout(edgesPointToParent: true).layout(graph).layers["out"] == 0)
}

@Test func gridHonorsColumns() {
    let layout = GridLayout(columns: 2).layout(SimpleLayoutGraph(nodes: [0, 1, 2], edges: []))
    #expect(layout.nodeFrames[0]!.origin.y == layout.nodeFrames[1]!.origin.y)
    #expect(layout.nodeFrames[2]!.origin.y > layout.nodeFrames[0]!.origin.y)
}

@Test func forceDirectedIsDeterministic() {
    let graph = sampleGraph()
    #expect(ForceDirectedLayout().layout(graph).nodeFrames == ForceDirectedLayout().layout(graph).nodeFrames)
}
