import Foundation
@testable import GraphLayout
import Testing

func svg<ID: Hashable>(_ layout: GraphGeometry<ID>, label: (ID) -> String) -> String {
    let margin = 20.0
    var lines = [
        "<svg xmlns='http://www.w3.org/2000/svg' width='\(layout.size.width + 2 * margin)' height='\(layout.size.height + 2 * margin)'>",
        "<rect width='100%' height='100%' fill='white'/>",
        "<g transform='translate(\(margin),\(margin))' font-family='Helvetica' font-size='11'>",
    ]
    for route in layout.edgeRoutes where !route.isEmpty {
        let points = route.map { "\($0.x),\($0.y)" }.joined(separator: " ")
        lines.append("<polyline points='\(points)' fill='none' stroke='#3366cc' stroke-width='1.5'/>")
        if let last = route.last {
            lines.append("<circle cx='\(last.x)' cy='\(last.y)' r='3' fill='#3366cc'/>")
        }
    }
    for (id, frame) in layout.nodeFrames {
        lines.append("<rect x='\(frame.origin.x)' y='\(frame.origin.y)' width='\(frame.size.width)' height='\(frame.size.height)' rx='4' fill='#eeeeee' stroke='#333'/>")
        lines.append("<text x='\(frame.center.x)' y='\(frame.center.y + 4)' text-anchor='middle'>\(label(id))</text>")
    }
    lines.append("</g></svg>")
    return lines.joined(separator: "\n")
}

/// Writes SVGs to /tmp/GraphLayoutSVG for eyeballing. Not an assertion test.
@Test func writeSVGSnapshots() throws {
    let directory = URL(filePath: "/tmp/GraphLayoutSVG")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    // Shaped like a small MaterialX graph: constants and textures feeding a surface shader and material.
    let names = ["uv", "tex_base", "tex_rough", "mult", "constant_color", "mix", "roughness_remap", "normalmap", "tex_normal", "standard_surface", "surfacematerial", "noise", "add"]
    let edges: [LayoutEdge<String>] = [
        .init(source: "uv", target: "tex_base", targetPort: 0),
        .init(source: "uv", target: "tex_rough", targetPort: 0),
        .init(source: "uv", target: "tex_normal", targetPort: 0),
        .init(source: "uv", target: "noise", targetPort: 0),
        .init(source: "tex_base", target: "mult", targetPort: 0),
        .init(source: "constant_color", target: "mult", targetPort: 1),
        .init(source: "mult", target: "mix", targetPort: 0),
        .init(source: "noise", target: "add", targetPort: 0),
        .init(source: "tex_base", target: "add", targetPort: 1),
        .init(source: "add", target: "mix", targetPort: 1),
        .init(source: "tex_rough", target: "roughness_remap", targetPort: 0),
        .init(source: "tex_normal", target: "normalmap", targetPort: 0),
        .init(source: "mix", target: "standard_surface", targetPort: 0),
        .init(source: "roughness_remap", target: "standard_surface", targetPort: 1),
        .init(source: "normalmap", target: "standard_surface", targetPort: 2),
        .init(source: "constant_color", target: "standard_surface", targetPort: 3),
        .init(source: "standard_surface", target: "surfacematerial", targetPort: 0),
    ]
    var sizes: [String: LayoutSize] = [:]
    for name in names {
        sizes[name] = LayoutSize(width: Double(name.count * 7 + 20), height: name == "standard_surface" ? 100 : 40)
    }
    let material = SimpleLayoutGraph(nodes: names, edges: edges, sizes: sizes)

    let cyclic = SimpleLayoutGraph(nodes: Array(0..<12), edges: (0..<12).flatMap { node -> [LayoutEdge<Int>] in
        [.init(source: node, target: (node + 1) % 12), .init(source: node, target: (node * 5 + 2) % 12)]
    })

    let cases: [(String, String)] = [
        ("material-orthogonal", svg(LayeredLayout().layout(material)) { $0 }),
        ("material-polyline", svg(LayeredLayout(edgeRouting: .polyline).layout(material)) { $0 }),
        ("material-top-down", svg(LayeredLayout(direction: .topToBottom).layout(material)) { $0 }),
        ("cyclic-orthogonal", svg(LayeredLayout().layout(cyclic)) { "\($0)" }),
        ("material-wrapped", svg(LayeredLayout(targetAspectRatio: 1).layout(material)) { $0 }),
        ("cyclic-wrapped", svg(LayeredLayout(targetAspectRatio: 1).layout(cyclic)) { "\($0)" }),
        ("cyclic-wrapped-polyline", svg(LayeredLayout(edgeRouting: .polyline, targetAspectRatio: 1).layout(cyclic)) { "\($0)" }),
        ("material-tree", svg(TreeLayout(direction: .leftToRight, edgesPointToParent: true).layout(material)) { $0 }),
        ("material-force", svg(ForceDirectedLayout().layout(material)) { $0 }),
        ("cyclic-circular", svg(CircularLayout().layout(cyclic)) { "\($0)" }),
    ]
    for (name, contents) in cases {
        try contents.write(to: directory.appending(path: "\(name).svg"), atomically: true, encoding: .utf8)
    }
}
