import Foundation
import SwiftData

/// A website package the freelancer sells (e.g. „Strona firmowa – 3 500 zł”).
@Model
final class Package {
    @Attribute(.unique) var id: UUID
    var name: String
    var price: Double
    var sortOrder: Int

    init(id: UUID = UUID(), name: String, price: Double, sortOrder: Int) {
        self.id = id
        self.name = name
        self.price = price
        self.sortOrder = sortOrder
    }
}
