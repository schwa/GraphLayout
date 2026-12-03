import Testing
@testable import GraphLayout

private func overlaps(_ a: LayoutRect, _ b: LayoutRect) -> Bool {
    a.origin.x < b.origin.x + b.size.width && b.origin.x < a.origin.x + a.size.width
        && a.origin.y < b.origin.y + b.size.height && b.origin.y < a.origin.y + a.size.height
}

private func assertNoOverlaps<ID: Hashable>(_ result: GraphGeometry<ID>) {
    let frames = Array(result.nodeFrames.values)
    for first in frames.indices {
        for second in (first + 1)..<frames.count {
            #expect(!overlaps(frames[first], frames[second]))
        }
    }
}

@Test func chainIsLeftToRight() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c"], edges: [.init(source: "a", target: "b"), .init(source: "b", target: "c")])
    let result = LayeredLayout().layout(graph)
    #expect(result.layers == ["a": 0, "b": 1, "c": 2])
    #expect(result.nodeFrames["a"]!.origin.x < result.nodeFrames["b"]!.origin.x)
    #expect(result.nodeFrames["b"]!.origin.x < result.nodeFrames["c"]!.origin.x)
    #expect(result.nodeFrames["a"]!.center.y == result.nodeFrames["c"]!.center.y)
}

@Test func sinkAlignmentPullsConstantsToConsumers() {
    // a -> b -> d, c -> d. With sink alignment c sits next to d.
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c", "d"], edges: [
        .init(source: "a", target: "b"), .init(source: "b", target: "d"), .init(source: "c", target: "d"),
    ])
    #expect(LayeredLayout(alignment: .sinks).layout(graph).layers["c"] == 1)
    #expect(LayeredLayout(alignment: .sources).layout(graph).layers["c"] == 0)
}

@Test func longEdgeGetsRoute() {
    let graph = SimpleLayoutGraph(nodes: [1, 2, 3, 4], edges: [
        .init(source: 1, target: 2), .init(source: 2, target: 3), .init(source: 3, target: 4), .init(source: 1, target: 4),
    ])
    let result = LayeredLayout(alignment: .sources).layout(graph)
    #expect(result.edgeRoutes[3].count == 2)
    #expect(result.edgeRoutes[0].isEmpty)
    #expect(result.edgeRoutes[3][0].x < result.edgeRoutes[3][1].x)
}

@Test func cyclesAndJunkAreTolerated() {
    let graph = SimpleLayoutGraph(nodes: ["a", "b", "c", "a"], edges: [
        .init(source: "a", target: "b"), .init(source: "b", target: "c"), .init(source: "c", target: "a"),
        .init(source: "a", target: "a"), .init(source: "a", target: "missing"),
    ])
    let result = LayeredLayout().layout(graph)
    #expect(result.nodeFrames.count == 3)
    #expect(result.edgeRoutes.count == 5)
    assertNoOverlaps(result)
}

@Test func portsOrderInputs() {
    // x feeds port 1, y feeds port 0 of z: y should end up above x.
    let graph = SimpleLayoutGraph(nodes: ["x", "y", "z"], edges: [
        .init(source: "x", target: "z", targetPort: 1), .init(source: "y", target: "z", targetPort: 0),
    ])
    let result = LayeredLayout().layout(graph)
    #expect(result.nodeFrames["y"]!.origin.y < result.nodeFrames["x"]!.origin.y)
}

@Test(arguments: [LayeredLayout.Direction.leftToRight, .rightToLeft, .topToBottom, .bottomToTop])
func directionsAndNoOverlaps(direction: LayeredLayout.Direction) {
    var edges: [LayoutEdge<Int>] = []
    for node in 0..<30 {
        edges.append(.init(source: node, target: (node * 7 + 3) % 30))
        edges.append(.init(source: node, target: (node * 11 + 5) % 30, sourcePort: node % 3))
    }
    var sizes: [Int: LayoutSize] = [:]
    for node in 0..<30 {
        let width = Double(40 + node * 3)
        let height = Double(20 + (node % 5) * 10)
        sizes[node] = LayoutSize(width: width, height: height)
    }
    let graph = SimpleLayoutGraph(nodes: Array(0..<30), edges: edges, sizes: sizes)
    let result = LayeredLayout(direction: direction).layout(graph)
    assertNoOverlaps(result)
    for frame in result.nodeFrames.values {
        #expect(frame.origin.x >= -1e-9 && frame.origin.y >= -1e-9)
        #expect(frame.origin.x + frame.size.width <= result.size.width + 1e-9)
        #expect(frame.origin.y + frame.size.height <= result.size.height + 1e-9)
    }
}

@Test func emptyGraph() {
    let result = LayeredLayout().layout(SimpleLayoutGraph<Int>(nodes: [], edges: []))
    #expect(result.nodeFrames.isEmpty)
    #expect(result.size == LayoutSize(width: 0, height: 0))
}
