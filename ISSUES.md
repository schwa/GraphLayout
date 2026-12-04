# ISSUES.md

File format: <https://github.com/schwa/issues-format>

---

## 1: Layered layout: coordinate assignment is ad hoc, not Brandes–Köpf

+++
status: closed
priority: high
kind: feature
labels: effort:m, area:layered
created: 2026-12-03T00:39:03Z
updated: 2026-12-03T17:36:50Z
closed: 2026-12-03T17:36:50Z
+++

LayeredLayout places nodes along the order axis with an iterative weighted least-squares pass. The standard Sugiyama step is Brandes–Köpf (four alignments, balanced), which gives straighter edges and more predictable results. Investigate whether it improves layouts of MaterialX-sized graphs (tens to a few hundred nodes).

- `2026-12-03T17:34:29Z`: Related: #12 (ELK Layered port) would cover this.
- `2026-12-03T17:36:50Z`: Brandes–Köpf placement implemented in Layered/BrandesKoepf.swift with tests.

---

## 2: Layered layout: ports affect ordering only, not geometry

+++
status: open
priority: high
kind: feature
labels: effort:l, area:layered, breaking
created: 2026-12-03T00:39:03Z
updated: 2026-12-03T17:34:29Z
+++

Port indices on LayoutEdge only influence crossing reduction. There is no notion of port position on a node side, fixed port order constraints (as in ELK portConstraints=FIXED_ORDER), or port-aware edge endpoints. Node editors such as MaterialX need edges to land on specific sockets.

- `2026-12-03T17:34:29Z`: Related: #12 (ELK Layered port) would cover this.

---

## 3: No layout stability across edits

+++
status: open
priority: high
kind: feature
labels: effort:l, area:layered
created: 2026-12-03T00:39:03Z
updated: 2026-12-03T17:34:29Z
+++

Every layout call starts from scratch. In an editor, a small change (add/remove one node or edge) can move unrelated nodes, which is jarring. Investigate interactive strategies: using existing positions as hints for layering and ordering (like ELK INTERACTIVE), or laying out only new nodes.

- `2026-12-03T17:34:29Z`: Related: #12 (ELK Layered port) would cover this.
- `2026-12-03T17:34:29Z`: Related: #4 (pinned nodes).

---

## 4: No support for pinned or pre-positioned nodes

+++
status: open
priority: medium
kind: feature
labels: effort:m, area:core
created: 2026-12-03T00:39:03Z
updated: 2026-12-03T17:34:29Z
+++

Callers cannot fix some nodes in place (user-dragged nodes, MaterialX xpos/ypos) and have the algorithm work around them. Applies to layered and force-directed layouts.

- `2026-12-03T17:34:29Z`: Related: #3 (layout stability); pinned nodes are one route to it.

---

## 5: No compound / nested node support

+++
status: open
priority: medium
kind: feature
labels: effort:xl, area:core, breaking
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

Graphs with nested subgraphs (MaterialX <nodegraph>, clusters) cannot be expressed. LayoutGraph has no parent/child containment, and no algorithm lays out children inside a parent's bounds (like ELK hierarchyHandling=INCLUDE_CHILDREN or fCoSE compound layouts).

- `2026-12-03T17:34:29Z`: Related: #12 (ELK Layered port) would cover this.

---

## 6: No orthogonal edge routing

+++
status: open
priority: low
kind: feature
labels: effort:l, area:layered
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

Edge routes are polylines through dummy nodes only. There is no orthogonal (right-angle) routing for schematic-style diagrams, as offered by ELK Layered and OGDF.

- `2026-12-03T17:34:29Z`: Related: #12 (ELK Layered port) would cover this.

---

## 7: Force-directed layout uses Fruchterman–Reingold; investigate stress (SGD) layout

+++
status: open
priority: medium
kind: enhancement
labels: effort:m, area:force
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

ForceDirectedLayout is classic FR with an O(n²) step and a post-pass to remove overlaps. Stress majorization via SGD (Zheng et al. 2018) reportedly reaches better minima faster and preserves graph distances. Graphviz neato is stress-based.

---

## 8: No radial layout

+++
status: open
priority: low
kind: feature
labels: effort:s, area:radial
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

There is no radial layout (Graphviz twopi): nodes on concentric circles around a root by graph distance.

---

## 9: Disconnected components are not packed

+++
status: open
priority: medium
kind: feature
labels: effort:m, area:core
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

Layered and force-directed layouts treat disconnected components as one graph. Components interleave in layers or drift apart. Investigate laying out components separately and packing them (Graphviz osage-style packing).

---

## 10: No constraint-based layout

+++
status: open
priority: low
kind: feature
labels: effort:xl, area:constraints
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

Callers cannot express alignment, separation, or grouping constraints (as in WebCoLa / libcola IPSep-CoLa).

---

## 11: Layouts do not scale to large graphs

+++
status: open
priority: low
kind: enhancement
labels: effort:l, area:force, area:layered
created: 2026-12-03T00:39:04Z
updated: 2026-12-03T17:34:29Z
+++

ForceDirectedLayout is O(n²) per iteration and crossing counting in LayeredLayout is O(E²) per layer pair. Multilevel approaches (sfdp, ForceAtlas2 with Barnes–Hut) would be needed for thousands of nodes. Low priority: target graphs are small.

- `2026-12-03T17:34:29Z`: Related: #7 (stress/SGD layout).

---

## 12: Port ELK Layered (elkjs / Eclipse Layout Kernel) to Swift

+++
status: open
priority: high
kind: feature
labels: effort:xl, area:layered
created: 2026-12-03T02:21:39Z
updated: 2026-12-03T17:34:29Z
+++

Port the ELK Layered algorithm from the Eclipse Layout Kernel (Java source; elkjs is its GWT-transpiled JS build) to Swift, as a pure-Swift algorithm conforming to GraphLayoutAlgorithm. No JavaScript dependency.

ELK Layered covers several open issues: Brandes–Köpf coordinates (#1), port constraints and port geometry (#2), interactive/stable layout (#3), compound nodes via hierarchyHandling (#5), and orthogonal/spline edge routing (#6).

Notes:
- ELK is EPL-2.0 licensed; check license implications of a port.
- ELK Layered is large; scope which phases and options are needed for MaterialX-sized graphs.
- elkjs can serve as a reference to compare output against.

---

## 13: .gitignore does not ignore .swiftpm and .xcb-cache.json

+++
status: closed
priority: low
kind: task
labels: effort:xs, publish-readiness
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:55:50Z
closed: 2026-12-03T17:55:50Z
+++

Both show up as untracked files.

- `2026-12-03T17:55:50Z`: Added .swiftpm/ and .xcb-cache.json to .gitignore.

---

## 14: README is only a title

+++
status: closed
priority: medium
kind: documentation
labels: effort:s, publish-readiness
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:54:25Z
closed: 2026-12-03T17:54:25Z
+++

README.md has no pitch, features, requirements (macOS 15, Swift 6), installation snippet, usage example, documentation link, or license section.

- `2026-12-03T17:48:14Z`: Related: #20 (release tag) — installation snippet needs a real from: version.
- `2026-12-03T17:54:25Z`: README now has features, requirements, installation, usage (mirrored by readmeUsageSample test), and license. No Documentation section yet: no hosted docs (#19). Installation from: 0.1.0 assumes #20.

---

## 15: Most public symbols lack doc comments

+++
status: closed
priority: medium
kind: documentation
labels: effort:m, publish-readiness
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:55:45Z
closed: 2026-12-03T17:55:45Z
+++

Roughly 64 public declarations have no /// summary. Main types (LayeredLayout, LayoutGraph, GraphGeometry, GraphLayoutAlgorithm) have no overview or example.

- `2026-12-03T17:55:45Z`: Documented all public symbols; overviews and examples on LayoutGraph, LayeredLayout, GraphGeometry, GraphLayoutAlgorithm. missing_docs is now enabled for Sources.

---

## 16: DocC build cannot be checked

+++
status: open
priority: low
kind: task
labels: effort:xs, publish-readiness, deferred
depends: 15
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:57:08Z
+++

swift package generate-documentation fails: the swift-docc-plugin dependency is missing, so DocC warnings cannot be checked.

---

## 17: No SwiftLint config; 219 violations with default rules

+++
status: closed
priority: medium
kind: task
labels: effort:m, publish-readiness
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:53:47Z
closed: 2026-12-03T17:53:47Z
+++

There is no .swiftlint.yml. swiftlint lint --strict reports 219 violations with default rules (identifier_name for x/y, line_length, etc.).

- `2026-12-03T17:53:47Z`: Added .swiftlint.yml (only_rules from SwiftECS, disabled rules commented with counts; missing_docs deferred to #15) and Tests/.swiftlint.yml; fixed remaining violations.

---

## 18: No CI workflow

+++
status: closed
priority: medium
kind: task
labels: effort:xs, publish-readiness
depends: 17
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:54:02Z
closed: 2026-12-03T17:54:02Z
+++

There is no .github/workflows/swift.yml; project ci check reports it missing.

- `2026-12-03T17:54:02Z`: Added .github/workflows/swift.yml via project ci setup --warnings-as-errors.

---

## 19: No DocC hosting or Swift Package Index config

+++
status: open
priority: low
kind: task
labels: effort:s, publish-readiness, deferred
depends: 16
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T17:48:28Z
+++

There is no docc.yml, docc-check.yml, or .spi.yml.

---

## 20: No release tag

+++
status: closed
priority: low
kind: task
labels: effort:xs, publish-readiness
created: 2026-12-03T17:47:29Z
updated: 2026-12-03T18:03:23Z
closed: 2026-12-03T18:03:23Z
+++

The repo has no version tag, so a from: version in a Package.swift dependency cannot resolve.

- `2026-12-03T17:48:14Z`: Related: #14 (README installation snippet).
- `2026-12-03T18:03:23Z`: Tagged 0.1.0.

---

## 21: LayeredLayout cannot target an aspect ratio; long chains make very wide layouts

+++
status: closed
priority: medium
kind: feature
labels: area:layered, effort:m
created: 2026-12-03T21:57:27Z
updated: 2026-12-04T01:45:36Z
closed: 2026-12-04T01:45:36Z
+++

LayeredLayout places every rank in its own column (for leftToRight). A graph with a long dependency chain therefore becomes a very wide, shallow strip regardless of the space it will be shown in. There is no option to prefer a target aspect ratio or a maximum width (for example by wrapping long chains, or by trading rank spacing against node spacing).

Seen in MetalSprocketsMaterialX's MaterialXEditor (its issue #105): a ~20-node MaterialX graph with a ~12-rank chain lays out about 6:1 and is unreadable at zoom-to-fit.

Expected: a way to ask LayeredLayout for layouts closer to a given aspect ratio.

---
