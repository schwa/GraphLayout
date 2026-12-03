/// Places nodes in input order on a grid. Edges are ignored.
public struct GridLayout: GraphLayoutAlgorithm, Sendable {
    /// Number of columns. Nil picks a roughly square grid.
    public var columns: Int?
    /// The gap between rows and between columns.
    public var spacing: Double

    /// Creates a grid layout.
    public init(columns: Int? = nil, spacing: Double = 20) {
        self.columns = columns
        self.spacing = spacing
    }

    public func layout<Graph: LayoutGraph>(_ graph: Graph) -> GraphGeometry<Graph.NodeID> {
        let indexed = IndexedGraph(graph)
        let count = indexed.count
        guard count > 0 else {
            return indexed.makeGeometry(centers: [])
        }
        let columnCount = max(1, columns ?? Int(Double(count).squareRoot().rounded(.up)))
        let rowCount = (count + columnCount - 1) / columnCount
        var columnWidths = Array(repeating: 0.0, count: columnCount)
        var rowHeights = Array(repeating: 0.0, count: rowCount)
        for (index, size) in indexed.sizes.enumerated() {
            columnWidths[index % columnCount] = max(columnWidths[index % columnCount], size.width)
            rowHeights[index / columnCount] = max(rowHeights[index / columnCount], size.height)
        }
        var columnStarts = [0.0]
        for width in columnWidths.dropLast() {
            columnStarts.append(columnStarts[columnStarts.count - 1] + width + spacing)
        }
        var rowStarts = [0.0]
        for height in rowHeights.dropLast() {
            rowStarts.append(rowStarts[rowStarts.count - 1] + height + spacing)
        }
        let centers = (0..<count).map { index in
            let column = index % columnCount
            let row = index / columnCount
            return LayoutPoint(x: columnStarts[column] + columnWidths[column] / 2, y: rowStarts[row] + rowHeights[row] / 2)
        }
        return indexed.makeGeometry(centers: centers)
    }
}
