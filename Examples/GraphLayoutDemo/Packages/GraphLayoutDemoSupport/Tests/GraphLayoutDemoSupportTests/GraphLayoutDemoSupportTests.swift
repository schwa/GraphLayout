@testable import GraphLayoutDemoSupport
import Testing

@Test(arguments: Sample.allCases)
func everySampleLaysOutWithEveryAlgorithm(sample: Sample) {
    let graph = sample.graph()
    for algorithm in LayoutSettings.Algorithm.allCases {
        var settings = LayoutSettings()
        settings.algorithm = algorithm
        let geometry = settings.layout(graph)
        #expect(geometry.nodeFrames.count == graph.nodes.count)
        #expect(geometry.edgeRoutes.count == graph.edges.count)
    }
}

@Test func randomSampleIsDeterministic() {
    #expect(Sample.random.graph(randomSeed: 7) == Sample.random.graph(randomSeed: 7))
}

@Test func layeredRoutesLandOnPortRows() {
    let graph = Sample.shaderNetwork.graph()
    let geometry = LayoutSettings().layout(graph)
    for (edge, route) in zip(graph.edges, geometry.edgeRoutes) {
        let target = geometry.nodeFrames[edge.target]!
        let expected = target.origin.y + DemoGraph.headerHeight + DemoGraph.rowHeight * (Double(edge.input) + 0.5)
        #expect(abs(route.last!.y - expected) < 1e-6)
    }
}
