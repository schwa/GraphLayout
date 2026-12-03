import GraphLayout
import SwiftUI

/// Draws a laid-out graph, with zoom and node selection.
public struct GraphCanvasView: View {
    let graph: DemoGraph
    let geometry: GraphGeometry<Int>
    let showsPortLabels: Bool
    let inputsOnRight: Bool

    /// Nil means zoom to fit.
    @State private var zoom: CGFloat?
    @GestureState private var magnification: CGFloat = 1
    @State private var selection: Int?

    static let zoomRange: ClosedRange<CGFloat> = 0.05...4
    static let margin: CGFloat = 24

    public init(graph: DemoGraph, geometry: GraphGeometry<Int>, showsPortLabels: Bool, inputsOnRight: Bool = false) {
        self.graph = graph
        self.geometry = geometry
        self.showsPortLabels = showsPortLabels
        self.inputsOnRight = inputsOnRight
    }

    var contentSize: CGSize {
        CGSize(width: geometry.size.width + Self.margin * 2, height: geometry.size.height + Self.margin * 2)
    }

    public var body: some View {
        GeometryReader { proxy in
            let fit = min(proxy.size.width / max(contentSize.width, 1), proxy.size.height / max(contentSize.height, 1), 1)
            let base = zoom ?? fit
            let scale = (base * magnification).clamped(to: Self.zoomRange)
            ScrollView([.horizontal, .vertical]) {
                content
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: contentSize.width * scale, height: contentSize.height * scale, alignment: .topLeading)
            }
            .gesture(
                MagnifyGesture()
                    .updating($magnification) { value, state, _ in state = value.magnification }
                    .onEnded { value in zoom = (base * value.magnification).clamped(to: Self.zoomRange) }
            )
            .toolbar {
                ToolbarItemGroup {
                    Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom = (base / 1.25).clamped(to: Self.zoomRange) }
                        .keyboardShortcut("-")
                    Button("Zoom to Fit", systemImage: "arrow.up.left.and.down.right.magnifyingglass") { zoom = nil }
                        .keyboardShortcut("9")
                    Button("Actual Size", systemImage: "1.magnifyingglass") { zoom = 1 }
                        .keyboardShortcut("0")
                    Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom = (base * 1.25).clamped(to: Self.zoomRange) }
                        .keyboardShortcut("=")
                }
            }
        }
    }

    private var content: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(.rect)
                .onTapGesture { selection = nil }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Deselect")
            Canvas { context, _ in
                context.translateBy(x: Self.margin, y: Self.margin)
                for (edge, route) in zip(graph.edges, geometry.edgeRoutes) {
                    let isSelected = selection == edge.source || selection == edge.target
                    drawEdge(route, from: edge.source, to: edge.target, isSelected: isSelected, in: &context)
                }
            }
            ForEach(graph.nodes) { node in
                if let frame = geometry.nodeFrames[node.id]?.cgRect {
                    NodeView(node: node, showsPorts: showsPortLabels, inputsOnRight: inputsOnRight, isSelected: selection == node.id)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX + Self.margin, y: frame.minY + Self.margin)
                        .onTapGesture { selection = selection == node.id ? nil : node.id }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAddTraits(selection == node.id ? .isSelected : [])
                }
            }
        }
        .frame(width: contentSize.width, height: contentSize.height, alignment: .topLeading)
    }

    private func drawEdge(_ route: [LayoutPoint], from source: Int, to target: Int, isSelected: Bool, in context: inout GraphicsContext) {
        var points = route.map(\.cgPoint)
        guard points.count >= 2,
              let sourceFrame = geometry.nodeFrames[source]?.cgRect,
              let targetFrame = geometry.nodeFrames[target]?.cgRect else {
            return
        }
        // Routes between node centers start and end inside the nodes; trim them to the borders.
        if sourceFrame.insetBy(dx: 1, dy: 1).contains(points[0]) {
            points[0] = Self.border(of: sourceFrame, from: points[0], toward: points[1])
        }
        if targetFrame.insetBy(dx: 1, dy: 1).contains(points[points.count - 1]) {
            points[points.count - 1] = Self.border(of: targetFrame, from: points[points.count - 1], toward: points[points.count - 2])
        }
        var path = Path()
        path.addLines(points)
        let color: Color = isSelected ? .accentColor : .secondary
        context.stroke(path, with: .color(color), lineWidth: isSelected ? 2.5 : 1.5)
        context.fill(Self.arrowhead(at: points[points.count - 1], from: points[points.count - 2]), with: .color(color))
        context.fill(Path(ellipseIn: CGRect(x: points[0].x - 3, y: points[0].y - 3, width: 6, height: 6)), with: .color(color))
    }

    /// Where the line from `inside` toward `outside` leaves `rect`.
    static func border(of rect: CGRect, from inside: CGPoint, toward outside: CGPoint) -> CGPoint {
        let deltaX = outside.x - inside.x
        let deltaY = outside.y - inside.y
        var fraction: CGFloat = 1
        if deltaX != 0 {
            fraction = min(fraction, ((deltaX > 0 ? rect.maxX : rect.minX) - inside.x) / deltaX)
        }
        if deltaY != 0 {
            fraction = min(fraction, ((deltaY > 0 ? rect.maxY : rect.minY) - inside.y) / deltaY)
        }
        return CGPoint(x: inside.x + deltaX * fraction, y: inside.y + deltaY * fraction)
    }

    static func arrowhead(at tip: CGPoint, from previous: CGPoint) -> Path {
        let angle = atan2(tip.y - previous.y, tip.x - previous.x)
        let length: CGFloat = 9
        let spread: CGFloat = .pi / 7
        var path = Path()
        path.move(to: tip)
        path.addLine(to: CGPoint(x: tip.x - length * cos(angle - spread), y: tip.y - length * sin(angle - spread)))
        path.addLine(to: CGPoint(x: tip.x - length * cos(angle + spread), y: tip.y - length * sin(angle + spread)))
        path.closeSubpath()
        return path
    }
}

struct NodeView: View {
    let node: DemoGraph.Node
    let showsPorts: Bool
    let inputsOnRight: Bool
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(node.title)
                .font(.callout.bold())
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: DemoGraph.headerHeight)
                .background(.tint.opacity(0.2))
            if showsPorts {
                ForEach(0..<max(node.inputs.count, node.outputs.count), id: \.self) { row in
                    let input = Text(row < node.inputs.count ? node.inputs[row] : "")
                    let output = Text(row < node.outputs.count ? node.outputs[row] : "")
                    HStack {
                        if inputsOnRight {
                            output
                            Spacer()
                            input
                        } else {
                            input
                            Spacer()
                            output
                        }
                    }
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .frame(height: DemoGraph.rowHeight)
                }
            }
            Spacer(minLength: 0)
        }
        .background(.background, in: .rect(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? Color.accentColor : .secondary, lineWidth: isSelected ? 2 : 1)
        }
        .clipShape(.rect(cornerRadius: 6))
        .contentShape(.rect)
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
