import Testing
@testable import GraphLayout

private func overlaps(_ a: LayoutRect, _ b: LayoutRect) -> Bool {
    a.origin.x < b.origin.x + b.size.width && b.origin.x < a.origin.x + a.size.width
        && a.origin.y < b.origin.y + b.size.height && b.origin.y < a.origin.y + a.size.height
}

private func assertNoOverlaps<ID: Hashable>(_ layout: GraphGeometry<ID>) {
    let frames = Array(layout.nodeFrames.values)
    for first in frames.indices {
        for second in (first + 1)..<frames.count {
            #expect(!overlaps(frames[first], frames[second]))
        }
    }
}

private func near(_ a: Double, _ b: Double) -> Bool {
    abs(a - b) < 1e-6
}

/// True if the axis-aligned segment passes through the interior of the rect.
private func segment(_ a: LayoutPoint, _ b: LayoutPoint, crossesInteriorOf rect: LayoutRect) -> Bool {
    let inset = 0.5
    let minX = rect.origin.x + inset, maxX = rect.origin.x + rect.size.width - inset
    let minY = rect.origin.y + inset, maxY = rect.origin.y + rect.size.height - inset
    if near(a.x, b.x) {
        return a.x > minX && a.x < maxX && max(a.y, b.y) > minY && min(a.y, b.y) < maxY
    }
    return a.y > minY && a.y < maxY && max(a.x, b.x) > minX && min(a.x, b.x) < maxX
}

private func randomGraph(nodeCount: Int) -> SimpleLayoutGraph<Int> {
    var edges: [LayoutEdge<Int>] = []
    for node in 0..<nodeCount {
        edges.append(.init(source: node, target: (node * 7 + 3) % nodeCount, sourcePort: 0, targetPort: node % 2))
        edges.append(.init(source: node, target: (node * 11 + 5) % nodeCount, sourcePort: node % 3, targetPort: 2))
    }
    var sizes: [Int: LayoutSize] = [:]
    for node in 0..<nodeCount {
        let width = Double(40 + node * 3)
        let height = Double(30 + (node % 5) * 10)
        sizes[node] = LayoutSize(width: width, height: height)
    }
    return SimpleLayoutGraph(nodes: Array(0..<nodeCount), edges: edges, sizes: sizes)
}

@Test func chainIsStraight() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c"], edges: [.init(source: "a", target: "b"), .init(source: "b", target: "c")])
    let layout = LayeredLayout().layout(graph)
    #expect(layout.layers == ["a": 0, "b": 1, "c": 2])
    #expect(layout.nodeFrames["a"]!.origin.x < layout.nodeFrames["b"]!.origin.x)
    #expect(near(layout.nodeFrames["a"]!.center.y, layout.nodeFrames["c"]!.center.y))
    #expect(layout.edgeRoutes[0].count == 2)
}

@Test func parentIsBalancedOverChildren() {
    let graph = SimpleLayoutGraph(nodes: ["p", "a", "b"], edges: [.init(source: "p", target: "a"), .init(source: "p", target: "b")])
    let layout = LayeredLayout().layout(graph)
    let middle = (layout.nodeFrames["a"]!.center.y + layout.nodeFrames["b"]!.center.y) / 2
    #expect(near(layout.nodeFrames["p"]!.center.y, middle))
}

@Test func longEdgeIsStraight() {
    // a -> b -> c -> d plus a long edge a -> d through dummy nodes.
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c", "d"], edges: [
        .init(source: "a", target: "b"), .init(source: "b", target: "c"), .init(source: "c", target: "d"), .init(source: "a", target: "d"),
    ])
    let route = LayeredLayout(edgeRouting: .polyline).layout(graph).edgeRoutes[3]
    let inner = route.dropFirst().dropLast()
    #expect(inner.allSatisfy { near($0.y, inner.first!.y) })
}

@Test func layeringStrategies() {
    // a -> b -> d, c -> d.
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c", "d"], edges: [
        .init(source: "a", target: "b"), .init(source: "b", target: "d"), .init(source: "c", target: "d"),
    ])
    #expect(LayeredLayout(layering: .networkSimplex).layout(graph).layers["c"] == 1)
    #expect(LayeredLayout(layering: .longestPathToSinks).layout(graph).layers["c"] == 1)
    #expect(LayeredLayout(layering: .longestPath).layout(graph).layers["c"] == 0)
}

@Test func routesStartAndEndAtPorts() {
    let graph = SimpleLayoutGraph(nodes: [1, 2, 3, 4], edges: [
        .init(source: 1, target: 2), .init(source: 2, target: 3), .init(source: 3, target: 4), .init(source: 1, target: 4),
    ])
    for routing in [LayeredLayout.EdgeRoutingStrategy.orthogonal, .polyline] {
        let layout = LayeredLayout(edgeRouting: routing).layout(graph)
        let route = layout.edgeRoutes[3]
        let source = layout.nodeFrames[1]!
        let target = layout.nodeFrames[4]!
        #expect(near(route.first!.x, source.origin.x + source.size.width))
        #expect(near(route.last!.x, target.origin.x))
    }
}

@Test func backEdgesLeaveEastAndEnterWest() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c"], edges: [
        .init(source: "a", target: "b"), .init(source: "b", target: "c"), .init(source: "c", target: "a"),
    ])
    let layout = LayeredLayout().layout(graph)
    let back = layout.edgeRoutes.first { route in
        let start = route.first!
        return layout.nodeFrames.values.contains { near($0.origin.x + $0.size.width, start.x) } && route.count > 2
            && layout.nodeFrames.values.allSatisfy { $0.origin.x <= start.x }
    }
    #expect(back != nil)
    assertNoOverlaps(layout)
}

@Test func junkIsTolerated() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "a"], edges: [
        .init(source: "a", target: "a"), .init(source: "a", target: "missing"), .init(source: "a", target: "b"),
    ])
    let layout = LayeredLayout().layout(graph)
    #expect(layout.nodeFrames.count == 2)
    #expect(layout.edgeRoutes.map(\.isEmpty) == [true, true, false])
}

@Test func portsOrderInputs() {
    // x feeds port 1, y feeds port 0 of z: y should end up above x.
    let graph = SimpleLayoutGraph(nodes: ["x", "y", "z"], edges: [
        .init(source: "x", target: "z", targetPort: 1), .init(source: "y", target: "z", targetPort: 0),
    ])
    let layout = LayeredLayout().layout(graph)
    #expect(layout.nodeFrames["y"]!.origin.y < layout.nodeFrames["x"]!.origin.y)
}

private struct OffsetGraph: LayoutGraph {
    var layoutNodes: [String] { ["a", "b"] }
    var layoutEdges: [LayoutEdge<String>] { [.init(source: "a", target: "b", sourcePort: 0, targetPort: 3)] }
    func layoutSize(of node: String) -> LayoutSize { LayoutSize(width: 100, height: 120) }
    func layoutPortOffset(of node: String, port: Int, role: LayoutPortRole) -> Double? {
        role == .input ? 90 : 15
    }
}

@Test func customPortOffsets() {
    let layout = LayeredLayout().layout(OffsetGraph())
    let route = layout.edgeRoutes[0]
    #expect(near(route.first!.y, layout.nodeFrames["a"]!.origin.y + 15))
    #expect(near(route.last!.y, layout.nodeFrames["b"]!.origin.y + 90))
    // Brandes–Köpf lines up the two ports, so the edge is straight.
    #expect(route.count == 2)
}

@Test(arguments: [LayeredLayout.Direction.leftToRight, .rightToLeft, .topToBottom, .bottomToTop])
func directionsAndNoOverlaps(direction: LayeredLayout.Direction) {
    let layout = LayeredLayout(direction: direction).layout(randomGraph(nodeCount: 30))
    assertNoOverlaps(layout)
    for frame in layout.nodeFrames.values {
        #expect(frame.origin.x >= -1e-9 && frame.origin.y >= -1e-9)
        #expect(frame.origin.x + frame.size.width <= layout.size.width + 1e-9)
        #expect(frame.origin.y + frame.size.height <= layout.size.height + 1e-9)
    }
}

@Test func orthogonalRoutesAreAxisAlignedAndAvoidNodes() {
    let graph = randomGraph(nodeCount: 30)
    let layout = LayeredLayout().layout(graph)
    for (index, route) in layout.edgeRoutes.enumerated() where !route.isEmpty {
        let edge = graph.layoutEdges[index]
        for (a, b) in zip(route, route.dropFirst()) {
            #expect(near(a.x, b.x) || near(a.y, b.y))
            for (node, frame) in layout.nodeFrames where node != edge.source && node != edge.target {
                #expect(!segment(a, b, crossesInteriorOf: frame), "edge \(index) crosses node \(node)")
            }
        }
    }
}

@Test func deterministic() {
    let graph = randomGraph(nodeCount: 20)
    #expect(LayeredLayout().layout(graph).nodeFrames == LayeredLayout().layout(graph).nodeFrames)
}

@Test func emptyGraph() {
    let layout = LayeredLayout().layout(SimpleLayoutGraph<Int>(nodes: [], edges: []))
    #expect(layout.nodeFrames.isEmpty)
    #expect(layout.size == LayoutSize(width: 0, height: 0))
}
