import SwiftUI

extension TagColor {
    var color: Color {
        switch self {
        case .red: ProjectAccentColor.rose
        case .amber: ProjectAccentColor.amber
        case .green: ProjectAccentColor.green
        case .blue: ProjectAccentColor.blue
        case .violet: ProjectAccentColor.violet
        }
    }
}
