import Foundation

/// Splits a routed layered graph into chunks of consecutive layers and stacks the chunks along the order axis.
/// Segments that cross a cut leave their chunk on the right, run through the gap below it, and enter the next chunk on the left.
struct Wrapper {
    let edgeSpacing: Double
    let chunkSpacing: Double

    /// Picks the chunk count whose result is closest to `aspectRatio` (rank extent / order extent) and applies it.
    func wrap(_ graph: inout LayeredGraph, aspectRatio: Double) {
        let layerCount = graph.layers.count
        guard layerCount > 1, aspectRatio > 0, aspectRatio.isFinite else {
            return
        }
        var best: (score: Double, graph: LayeredGraph)?
        for chunkCount in 1...layerCount {
            let cuts = cutLayers(graph, chunkCount: chunkCount)
            if chunkCount > 1, cuts.count != chunkCount - 1 {
                continue
            }
            var candidate = graph
            apply(&candidate, cuts: cuts)
            let bounds = candidate.bounds
            guard bounds.order > 0, bounds.rank > 0 else {
                continue
            }
            let score = abs(log((bounds.rank / bounds.order) / aspectRatio))
            if score < (best?.score ?? .infinity) - 1e-9 {
                best = (score, candidate)
            }
        }
        if let best {
            graph = best.graph
        }
    }

    /// Layer indices after which to cut, spread roughly evenly along the rank axis.
    /// Near each even split point, prefers the gap with the fewest crossing segments.
    func cutLayers(_ graph: LayeredGraph, chunkCount: Int) -> [Int] {
        guard chunkCount > 1 else {
            return []
        }
        let cutXs = (0..<graph.layers.count - 1).map { cutX(graph, after: $0) }
        var crossingCounts = Array(repeating: 0, count: cutXs.count)
        for segment in graph.segments.indices {
            crossingCounts[graph.nodes[graph.sourceNode(segment)].layer] += 1
        }
        let total = graph.layerExtent(graph.layers.count - 1).end
        let window = total / Double(chunkCount) / 3
        var cuts: [Int] = []
        for index in 1..<chunkCount {
            let target = total * Double(index) / Double(chunkCount)
            let candidates = cutXs.indices.filter { $0 > (cuts.last ?? -1) }
            guard let nearest = candidates.min(by: { abs(cutXs[$0] - target) < abs(cutXs[$1] - target) }) else {
                break
            }
            let nearby = candidates.filter { abs(cutXs[$0] - target) <= max(window, abs(cutXs[nearest] - target)) }
            let best = nearby.min { first, second in
                crossingCounts[first] != crossingCounts[second]
                    ? crossingCounts[first] < crossingCounts[second]
                    : abs(cutXs[first] - target) < abs(cutXs[second] - target)
            }
            cuts.append(best ?? nearest)
        }
        return cuts
    }

    /// Cut line in the gap after `layer`, left of any vertical run.
    func cutX(_ graph: LayeredGraph, after layer: Int) -> Double {
        let end = graph.layerExtent(layer).end
        let gap = graph.layerExtent(layer + 1).start - end
        return end + min(edgeSpacing, gap) / 2
    }

    func apply(_ graph: inout LayeredGraph, cuts: [Int]) {
        guard !cuts.isEmpty else {
            return
        }
        let chunkOfLayer = (0..<graph.layers.count).map { layer in cuts.filter { $0 < layer }.count }
        let chunkCount = cuts.count + 1
        let chunkStart = [0.0] + cuts.map { cutX(graph, after: $0) }

        // Split crossing segments at the cut; the left part stays in the source chunk.
        struct Crossing {
            var segment: Int
            var left: [LayoutPoint]
            var right: [LayoutPoint]
            var y: Double
        }
        var crossings = Array(repeating: [Crossing](), count: cuts.count)
        var pointsByChunk = Array(repeating: [LayoutPoint](), count: chunkCount)
        for segment in graph.segments.indices {
            let layer = graph.nodes[graph.sourceNode(segment)].layer
            let chunk = chunkOfLayer[layer]
            let points = graph.segments[segment].points
            guard let cut = cuts.firstIndex(of: layer) else {
                pointsByChunk[chunk].append(contentsOf: points)
                continue
            }
            let (left, right, y) = split(points, at: chunkStart[cut + 1])
            crossings[cut].append(Crossing(segment: segment, left: left, right: right, y: y))
            pointsByChunk[chunk].append(contentsOf: left)
            pointsByChunk[chunk + 1].append(contentsOf: right)
        }
        for node in graph.nodes {
            let chunk = chunkOfLayer[node.layer]
            pointsByChunk[chunk].append(LayoutPoint(x: node.x, y: node.y))
            pointsByChunk[chunk].append(LayoutPoint(x: node.x + node.width, y: node.y + node.height))
        }

        // Stack chunks; gaps make room for one lane per crossing segment.
        let ranges = pointsByChunk.map { points in
            (min: points.map(\.y).min() ?? 0, max: points.map(\.y).max() ?? 0)
        }
        var chunkTop: [Double] = []
        var cursor = 0.0
        for chunk in 0..<chunkCount {
            chunkTop.append(cursor)
            cursor += ranges[chunk].max - ranges[chunk].min
            if chunk < cuts.count {
                cursor += max(chunkSpacing, Double(crossings[chunk].count + 1) * edgeSpacing)
            }
        }
        func shift(_ point: LayoutPoint, chunk: Int) -> LayoutPoint {
            LayoutPoint(x: point.x - chunkStart[chunk], y: point.y - ranges[chunk].min + chunkTop[chunk])
        }

        for node in graph.nodes.indices {
            let chunk = chunkOfLayer[graph.nodes[node].layer]
            let origin = shift(LayoutPoint(x: graph.nodes[node].x, y: graph.nodes[node].y), chunk: chunk)
            graph.nodes[node].x = origin.x
            graph.nodes[node].y = origin.y
        }
        for segment in graph.segments.indices {
            let layer = graph.nodes[graph.sourceNode(segment)].layer
            guard !cuts.contains(layer) else {
                continue
            }
            let chunk = chunkOfLayer[layer]
            graph.segments[segment].points = graph.segments[segment].points.map { shift($0, chunk: chunk) }
        }

        // Topmost crossing takes the outermost right run, the deepest lane, and the innermost left run, so detours nest without crossing.
        for (cut, list) in crossings.enumerated() {
            let sorted = list.sorted { $0.y < $1.y }
            let count = Double(sorted.count)
            let rightX = chunkStart[cut + 1] - chunkStart[cut]
            let gapTop = chunkTop[cut] + ranges[cut].max - ranges[cut].min
            for (index, crossing) in sorted.enumerated() {
                let rank = Double(index)
                let exitX = rightX + edgeSpacing * (count - rank)
                let laneY = gapTop + edgeSpacing * (count - rank)
                let entryX = -edgeSpacing * (rank + 1)
                let left = crossing.left.map { shift($0, chunk: cut) }
                let right = crossing.right.map { shift($0, chunk: cut + 1) }
                let exitY = left.last?.y ?? 0
                let entryY = right.first?.y ?? 0
                graph.segments[crossing.segment].points = left + [
                    LayoutPoint(x: exitX, y: exitY),
                    LayoutPoint(x: exitX, y: laneY),
                    LayoutPoint(x: entryX, y: laneY),
                    LayoutPoint(x: entryX, y: entryY),
                ] + right
            }
        }
    }

    /// Splits a polyline at the first crossing of the vertical line `x`.
    func split(_ points: [LayoutPoint], at x: Double) -> ([LayoutPoint], [LayoutPoint], Double) {
        for index in points.indices.dropFirst() {
            let a = points[index - 1]
            let b = points[index]
            guard (a.x - x) * (b.x - x) <= 0, a.x != b.x else {
                continue
            }
            let t = (x - a.x) / (b.x - a.x)
            let point = LayoutPoint(x: x, y: a.y + t * (b.y - a.y))
            return (Array(points[..<index]) + [point], [point] + Array(points[index...]), point.y)
        }
        let y = points.first?.y ?? 0
        return (points, points, y)
    }
}

extension LayeredGraph {
    func layerExtent(_ layer: Int) -> (start: Double, end: Double) {
        let nodes = layers[layer].map { self.nodes[$0] }
        return (nodes.map(\.x).min() ?? 0, nodes.map { $0.x + $0.width }.max() ?? 0)
    }

    var bounds: (rank: Double, order: Double) {
        var minX = Double.infinity, minY = Double.infinity
        var maxX = -Double.infinity, maxY = -Double.infinity
        func add(_ x: Double, _ y: Double) {
            minX = min(minX, x); maxX = max(maxX, x)
            minY = min(minY, y); maxY = max(maxY, y)
        }
        for node in nodes {
            add(node.x, node.y)
            add(node.x + node.width, node.y + node.height)
        }
        for point in segments.flatMap(\.points) {
            add(point.x, point.y)
        }
        return minX.isFinite ? (maxX - minX, maxY - minY) : (0, 0)
    }
}
