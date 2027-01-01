#if os(macOS)
import Foundation
import Observation
import SwiftUI
import FileeKit

/// Live state of the cursor donut panel.
@MainActor
@Observable
final class DonutSession {
    var isVisible = false
    var files: [URL] = []
    var profile: ToolbarProfile?
    var face: DonutFace = .front
    var slices: [DonutSlice] = []
    var profileName = ""
    var hoveredIndex: Int?
    var phase: DonutPhase = .browsing
    var flipAngle: Double = 0
}
#endif
