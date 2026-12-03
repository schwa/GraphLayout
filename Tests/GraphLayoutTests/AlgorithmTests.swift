@testable import GraphLayout
import Testing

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

@Test func depthFirstCycleBreaking() {
    // Cycle 0 -> 1 -> 2 -> 0 plus a cross edge and a self loop.
    let graph = SimpleLayoutGraph(nodes: [0, 1, 2, 3], edges: [
        .init(source: 0, target: 1), .init(source: 1, target: 2), .init(source: 2, target: 0),
        .init(source: 0, target: 2), .init(source: 3, target: 3), .init(source: 3, target: 1),
    ])
    let layout = LayeredLayout(cycleBreaking: .depthFirst).layout(graph)
    check(layout, nodeCount: 4)
    #expect(layout.layers[0]! < layout.layers[1]!)
    #expect(layout.layers[1]! < layout.layers[2]!)
}

@Test func forceDirectedRemovesOverlaps() {
    // One huge node among tiny ones: the starting spiral overlaps, and no iterations run to fix it.
    var sizes: [Int: LayoutSize] = [0: LayoutSize(width: 1_000, height: 1_000)]
    for node in 1..<10 {
        sizes[node] = LayoutSize(width: 10, height: 10)
    }
    let edges: [LayoutEdge<Int>] = (0..<10).map { .init(source: $0, target: ($0 + 1) % 10) } + [.init(source: 0, target: 0)]
    let graph = SimpleLayoutGraph(nodes: Array(0..<10), edges: edges, sizes: sizes)
    check(ForceDirectedLayout(edgeLength: 1, iterations: 0).layout(graph), nodeCount: 10)
}

@Test func circularGrowsRadiusForLargeNodes() {
    let sizes: [Int: LayoutSize] = [0: LayoutSize(width: 600, height: 600), 1: LayoutSize(width: 10, height: 10), 2: LayoutSize(width: 10, height: 10)]
    check(CircularLayout().layout(SimpleLayoutGraph(nodes: [0, 1, 2], edges: [], sizes: sizes)), nodeCount: 3)
}

@Test func treeIgnoresSelfLoops() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b"], edges: [.init(source: "a", target: "a"), .init(source: "a", target: "b")])
    #expect(TreeLayout().layout(graph).layers == ["a": 0, "b": 1])
}

#if canImport(CoreGraphics)
import CoreGraphics

@Test func coreGraphicsRoundTrip() {
    let rect = CGRect(x: 1, y: 2, width: 3, height: 4)
    let layoutRect = LayoutRect(rect)
    #expect(layoutRect.origin == LayoutPoint(x: 1, y: 2))
    #expect(layoutRect.size == LayoutSize(width: 3, height: 4))
    #expect(layoutRect.cgRect == rect)
}
#endif

@Test func readmeUsageSample() {
    let graph = SimpleLayoutGraph(
        nodes: ["a", "b", "c"],
        edges: [
            LayoutEdge(source: "a", target: "b"),
            LayoutEdge(source: "a", target: "c"),
        ],
        defaultSize: LayoutSize(width: 120, height: 40)
    )
    let geometry = LayeredLayout(direction: .leftToRight).layout(graph)
    #expect(geometry.nodeFrames.count == 3)
    #expect(geometry.edgeRoutes.count == 2)
    #expect(geometry.size.width > 0)
}
