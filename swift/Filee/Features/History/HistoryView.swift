#if os(iOS)
import SwiftUI
import QuickLook
import FileeKit

/// iOS History tab: every conversion with QuickLook preview and share.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @State private var previewURL: URL?

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        NavigationStack {
            Group {
                if model.history.entries.isEmpty {
                    ContentUnavailableView {
                        Label(String(localized: "history.empty_title"), systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text(String(localized: "history.empty_body"))
                    }
                } else {
                    List {
                        ForEach(model.history.entries) { entry in
                            let outputs = model.history.resolvedOutputs(for: entry)
                            RecentRow(
                                entry: entry,
                                outputs: outputs,
                                palette: palette,
                                onOpen: { previewURL = $0 },
                                onReveal: { _ in },
                                onRemove: { model.history.remove(id: entry.id) }
                            )
                            .cardSurface(cornerRadius: 16, padding: 0)
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    model.history.remove(id: entry.id)
                                } label: {
                                    Label(String(localized: "history.remove"), systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(PlatformColors.windowBackground)
            .navigationTitle(String(localized: "history.title"))
            .toolbar {
                if !model.history.entries.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(String(localized: "history.clear")) {
                            withAnimation {
                                model.history.clear()
                            }
                        }
                        .foregroundStyle(Color(hex: "#D9534F"))
                    }
                }
            }
            .quickLookPreview($previewURL)
        }
    }
}
#endif
