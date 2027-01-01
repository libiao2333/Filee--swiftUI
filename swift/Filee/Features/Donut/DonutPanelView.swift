#if os(macOS)
import SwiftUI
import FileeKit

/// Root SwiftUI view hosted inside the transparent radial panel.
struct DonutPanelView: View {
    let model: AppModel
    let session: DonutSession
    var onFlip: () -> Void

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        ZStack {
            DonutView(
                slices: session.slices,
                profileName: session.profileName,
                face: session.face,
                palette: palette,
                outerRadius: CGFloat(model.settings.donutRadius),
                holeRatio: CGFloat(model.settings.holeRatio),
                opacity: model.settings.donutOpacity,
                showCaptions: model.settings.showCaptions,
                filesCount: session.files.count,
                hoveredIndex: session.hoveredIndex,
                phase: session.phase,
                interactive: false,
                onFlip: onFlip
            )
            .rotation3DEffect(
                .degrees(session.flipAngle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.45
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
#endif
