# GraphLayout

Graph layout algorithms in pure Swift. You give it nodes, edges, and node sizes. It gives back node frames and edge routes.

## Features

- `LayeredLayout`: Sugiyama-style layered layout for directed graphs, with ports. It does cycle breaking, layering (network simplex or longest path), crossing minimization, Brandes–Köpf placement, and orthogonal or polyline edge routing.
- `TreeLayout`: tidy tree layout, with each parent centered over its children.
- `ForceDirectedLayout`: Fruchterman–Reingold, with overlap removal.
- `CircularLayout` and `GridLayout`.
- Four directions: left to right, right to left, top to bottom, bottom to top.
- Deterministic: the same input gives the same output.
- No dependencies. Use your own graph type through the `LayoutGraph` protocol, or use `SimpleLayoutGraph`.

## Requirements

- Swift 6.0 or later
- macOS 15 or later

## Installation

```swift
.package(url: "https://github.com/schwa/GraphLayout", from: "0.1.0")
```

## Usage

```swift
import GraphLayout

let graph = SimpleLayoutGraph(
    nodes: ["a", "b", "c"],
    edges: [
        LayoutEdge(source: "a", target: "b"),
        LayoutEdge(source: "a", target: "c"),
    ],
    defaultSize: LayoutSize(width: 120, height: 40)
)

let geometry = LayeredLayout(direction: .leftToRight).layout(graph)

for (node, frame) in geometry.nodeFrames {
    print(node, frame)
}
// One route for each edge, in the same order as `graph.layoutEdges`.
print(geometry.edgeRoutes)
print(geometry.size)
```

## Example App

`Examples/GraphLayoutDemo` is a SwiftUI app that shows every algorithm on sample graphs, with live settings.

## License

MIT. See [LICENSE](LICENSE).
