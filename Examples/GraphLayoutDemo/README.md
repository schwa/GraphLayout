# GraphLayoutDemo

A SwiftUI app for trying the GraphLayout algorithms on sample graphs.

- Pick a sample in the sidebar: a shader network with named ports, a build pipeline, an org chart, a state machine with cycles, disconnected islands, or a seeded random graph.
- Pick an algorithm and its options in the inspector. The title bar shows node and edge counts and how long the layout took.
- Click a node to highlight its edges. Zoom with the toolbar buttons, the keyboard (`-`, `=`, `0`, `9`), or a pinch.

Open `GraphLayoutDemo.xcodeproj` and run, or use `xcb run` in this directory. The app uses the GraphLayout package from this repository by local path.
