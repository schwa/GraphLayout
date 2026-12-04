import GraphLayout
import SwiftUI

/// The demo's main window: samples in the sidebar, the graph in the detail, settings in the inspector.
public struct DemoView: View {
    @State private var sample: Sample? = .shaderNetwork
    @State private var settings = LayoutSettings()
    @State private var randomNodeCount = 30
    @State private var randomSeed: UInt64 = 1
    @State private var showsInspector = true

    public init() {}

    var graph: DemoGraph {
        (sample ?? .shaderNetwork).graph(randomNodeCount: randomNodeCount, randomSeed: randomSeed)
    }

    public var body: some View {
        NavigationSplitView {
            List(Sample.allCases, selection: $sample) { sample in
                Label(sample.rawValue, systemImage: sample.systemImage)
            }
            .navigationTitle("Samples")
        } detail: {
            let graph = graph
            let clock = ContinuousClock()
            var geometry: GraphGeometry<Int>?
            let duration = clock.measure { geometry = settings.layout(graph) }
            if let geometry {
                GraphCanvasView(
                    graph: graph,
                    geometry: geometry,
                    showsPortLabels: graph.portRows && settings.usesPortRows,
                    inputsOnRight: settings.direction == .rightToLeft
                )
                .navigationTitle(sample?.rawValue ?? "")
                .navigationSubtitle(Self.subtitle(graph: graph, duration: duration))
                .inspector(isPresented: $showsInspector) {
                    SettingsForm(settings: $settings, sample: sample, randomNodeCount: $randomNodeCount, randomSeed: $randomSeed)
                        .inspectorColumnWidth(min: 240, ideal: 280)
                }
                .toolbar {
                    Button("Settings", systemImage: "sidebar.trailing") { showsInspector.toggle() }
                }
            }
        }
    }

    static func subtitle(graph: DemoGraph, duration: Duration) -> String {
        let milliseconds = duration.formatted(.units(allowed: [.milliseconds], fractionalPart: .show(length: 1)))
        return "\(graph.nodes.count) nodes, \(graph.edges.count) edges, \(milliseconds)"
    }
}

struct SettingsForm: View {
    @Binding var settings: LayoutSettings
    let sample: Sample?
    @Binding var randomNodeCount: Int
    @Binding var randomSeed: UInt64

    var body: some View {
        Form {
            algorithmSection
            if settings.algorithm == .layered {
                layeredSection
            }
            spacingSection
            if sample == .random {
                randomSection
            }
            Section {
                Button("Reset Settings") { settings = LayoutSettings() }
            }
        }
        .formStyle(.grouped)
    }

    private var algorithmSection: some View {
        Section("Algorithm") {
            Picker("Algorithm", selection: $settings.algorithm) {
                ForEach(LayoutSettings.Algorithm.allCases) { Text($0.rawValue).tag($0) }
            }
            if settings.algorithm == .layered || settings.algorithm == .tree {
                Picker("Direction", selection: $settings.direction) {
                    ForEach(GraphLayout.LayoutDirection.allCases, id: \.self) { Text(Self.name(of: $0)).tag($0) }
                }
            }
        }
    }

    private var layeredSection: some View {
        Section("Layered") {
            Picker("Edges", selection: $settings.edgeRouting) {
                Text("Orthogonal").tag(LayeredLayout.EdgeRoutingStrategy.orthogonal)
                Text("Polyline").tag(LayeredLayout.EdgeRoutingStrategy.polyline)
            }
            Picker("Layering", selection: $settings.layering) {
                Text("Network Simplex").tag(LayeredLayout.LayeringStrategy.networkSimplex)
                Text("Longest Path").tag(LayeredLayout.LayeringStrategy.longestPath)
                Text("Longest Path to Sinks").tag(LayeredLayout.LayeringStrategy.longestPathToSinks)
            }
            Picker("Cycle Breaking", selection: $settings.cycleBreaking) {
                Text("Greedy").tag(LayeredLayout.CycleBreakingStrategy.greedy)
                Text("Depth First").tag(LayeredLayout.CycleBreakingStrategy.depthFirst)
            }
            Toggle("Wrap to Aspect Ratio", isOn: $settings.wraps)
            if settings.wraps {
                LabeledSlider(title: "Aspect Ratio", value: $settings.targetAspectRatio, range: 0.25...4, fractionLength: 2)
            }
        }
    }

    private var spacingSection: some View {
        Section("Spacing") {
            if settings.algorithm != .circular, settings.algorithm != .grid {
                LabeledSlider(title: settings.algorithm == .forceDirected ? "Edge Length" : "Rank", value: $settings.rankSpacing, range: 10...200)
            }
            LabeledSlider(title: "Node", value: $settings.nodeSpacing, range: 0...100)
            if settings.algorithm == .layered {
                LabeledSlider(title: "Edge", value: $settings.edgeSpacing, range: 0...40)
            }
        }
    }

    private var randomSection: some View {
        Section("Random Graph") {
            Stepper("\(randomNodeCount) nodes", value: $randomNodeCount, in: 2...200, step: 5)
            LabeledContent("Seed") {
                HStack {
                    Text(randomSeed, format: .number)
                    Button("New Seed", systemImage: "dice") { randomSeed = UInt64.random(in: 1...9_999) }
                        .labelStyle(.iconOnly)
                }
            }
        }
    }

    static func name(of direction: GraphLayout.LayoutDirection) -> String {
        switch direction {
        case .leftToRight: "Left to Right"
        case .rightToLeft: "Right to Left"
        case .topToBottom: "Top to Bottom"
        case .bottomToTop: "Bottom to Top"
        }
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var fractionLength = 0

    var body: some View {
        LabeledContent {
            Slider(value: $value, in: range)
        } label: {
            Text(title)
            Text(value, format: .number.precision(.fractionLength(fractionLength)))
        }
    }
}
