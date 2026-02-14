import SwiftUI

struct Board {
    struct Position: Hashable, Identifiable {
        let row: Int
        let col: Int
        var id: Int { row * 20 + col }
    }

    static let rowCounts = [1, 2, 3, 4, 13, 12, 11, 10, 9, 10, 11, 12, 13, 4, 3, 2, 1]

    static let positions: [Position] = {
        var result: [Position] = []
        for (row, count) in rowCounts.enumerated() {
            for col in 0..<count {
                result.append(Position(row: row, col: col))
            }
        }
        return result
    }()

    static func screenPoint(for position: Position, spacing: CGFloat) -> CGPoint {
        let count = CGFloat(rowCounts[position.row])
        let x = (CGFloat(position.col) - (count - 1) / 2) * spacing
        let y = (CGFloat(position.row) - 8) * spacing * 0.866 // √3/2 for hex vertical spacing
        return CGPoint(x: x, y: y)
    }
}
