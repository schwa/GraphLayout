/// Built-in example graphs.
public enum Sample: String, CaseIterable, Identifiable, Sendable {
    case shaderNetwork = "Shader Network"
    case buildPipeline = "Build Pipeline"
    case orgChart = "Org Chart"
    case stateMachine = "State Machine"
    case islands = "Islands"
    case random = "Random"

    public var id: Self { self }

    public var systemImage: String {
        switch self {
        case .shaderNetwork: "paintpalette"
        case .buildPipeline: "hammer"
        case .orgChart: "person.3"
        case .stateMachine: "arrow.triangle.2.circlepath"
        case .islands: "circle.grid.2x2"
        case .random: "dice"
        }
    }

    public func graph(randomNodeCount: Int = 30, randomSeed: UInt64 = 1) -> DemoGraph {
        switch self {
        case .shaderNetwork: Self.shaderNetwork()
        case .buildPipeline: Self.buildPipeline()
        case .orgChart: Self.orgChart()
        case .stateMachine: Self.stateMachine()
        case .islands: Self.islands()
        case .random: Self.random(nodeCount: randomNodeCount, seed: randomSeed)
        }
    }

    static func shaderNetwork() -> DemoGraph {
        var graph = DemoGraph()
        let uv = graph.add("texcoord", outputs: ["uv"])
        let scale = graph.add("constant", outputs: ["value"])
        let tiled = graph.add("multiply", inputs: ["a", "b"])
        let albedo = graph.add("image", inputs: ["file", "uv"], outputs: ["color", "alpha"])
        let rough = graph.add("image", inputs: ["file", "uv"], outputs: ["color"])
        let noise = graph.add("noise3d", inputs: ["position", "amplitude"])
        let position = graph.add("position", outputs: ["value"])
        let tint = graph.add("constant", outputs: ["value"])
        let mix = graph.add("mix", inputs: ["fg", "bg", "mix"])
        let shade = graph.add("multiply", inputs: ["a", "b"])
        let surface = graph.add(
            "standard_surface",
            inputs: ["base_color", "roughness", "metalness", "opacity", "normal"],
            outputs: ["surface"]
        )
        let normal = graph.add("normalmap", inputs: ["in", "scale"])
        let material = graph.add("surfacematerial", inputs: ["surfaceshader"], outputs: [])
        graph.connect(uv, "uv", to: tiled, "a")
        graph.connect(scale, "value", to: tiled, "b")
        graph.connect(tiled, to: albedo, "uv")
        graph.connect(tiled, to: rough, "uv")
        graph.connect(position, "value", to: noise, "position")
        graph.connect(scale, "value", to: noise, "amplitude")
        graph.connect(albedo, "color", to: mix, "fg")
        graph.connect(tint, "value", to: mix, "bg")
        graph.connect(noise, to: mix, "mix")
        graph.connect(mix, to: shade, "a")
        graph.connect(noise, to: shade, "b")
        graph.connect(shade, to: surface, "base_color")
        graph.connect(rough, "color", to: surface, "roughness")
        graph.connect(albedo, "alpha", to: surface, "opacity")
        graph.connect(noise, to: normal, "in")
        graph.connect(normal, to: surface, "normal")
        graph.connect(surface, "surface", to: material, "surfaceshader")
        return graph
    }

    static func buildPipeline() -> DemoGraph {
        var graph = DemoGraph()
        let names = ["Core", "Geometry", "Layout", "Rendering", "Networking", "Storage", "Model", "UI", "Tests", "App", "Docs"]
        let ids = names.map { graph.add($0, inputs: ["deps"], outputs: ["out"]) }
        let dependencies: [(Int, Int)] = [
            (0, 1), (1, 2), (0, 3), (1, 3), (0, 4), (0, 5), (4, 6), (5, 6), (2, 7), (3, 7), (6, 7),
            (7, 8), (6, 8), (7, 9), (6, 9), (2, 10), (6, 10),
        ]
        for (source, target) in dependencies {
            graph.connect(ids[source], to: ids[target], "deps")
        }
        return graph
    }

    static func orgChart() -> DemoGraph {
        var graph = DemoGraph()
        graph.portRows = false
        let ceo = graph.add("CEO", inputs: ["in"])
        for department in ["Engineering", "Design", "Sales"] {
            let head = graph.add(department, inputs: ["in"])
            graph.connect(ceo, to: head, "in")
            for index in 1...(department == "Engineering" ? 4 : 2) {
                let team = graph.add("\(department) \(index)", inputs: ["in"])
                graph.connect(head, to: team, "in")
            }
        }
        return graph
    }

    static func stateMachine() -> DemoGraph {
        var graph = DemoGraph()
        graph.portRows = false
        let states = ["Idle", "Loading", "Ready", "Playing", "Paused", "Error", "Done"].map { graph.add($0, inputs: ["in"]) }
        let transitions: [(Int, Int)] = [(0, 1), (1, 2), (1, 5), (2, 3), (3, 4), (4, 3), (3, 6), (5, 0), (6, 0), (4, 0)]
        for (source, target) in transitions {
            graph.connect(states[source], to: states[target], "in")
        }
        return graph
    }

    static func islands() -> DemoGraph {
        var graph = DemoGraph()
        graph.portRows = false
        for island in 0..<4 {
            let ids = (0..<(3 + island)).map { graph.add("\(island).\($0)", inputs: ["in"]) }
            for (source, target) in zip(ids, ids.dropFirst()) {
                graph.connect(source, to: target, "in")
            }
        }
        return graph
    }

    static func random(nodeCount: Int, seed: UInt64) -> DemoGraph {
        var generator = SeededGenerator(seed: seed)
        var graph = DemoGraph()
        for index in 0..<nodeCount {
            let inputCount = Int.random(in: 0...3, using: &generator)
            let outputCount = Int.random(in: 1...2, using: &generator)
            graph.add("node \(index)", inputs: (0..<inputCount).map { "in\($0)" }, outputs: (0..<outputCount).map { "out\($0)" })
        }
        for target in graph.nodes where target.id > 0 {
            for input in target.inputs {
                let source = graph.nodes[Int.random(in: 0..<target.id, using: &generator)]
                graph.connect(source.id, source.outputs.randomElement(using: &generator) ?? "out", to: target.id, input)
            }
        }
        return graph
    }
}

/// SplitMix64, so random samples repeat for the same seed.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
