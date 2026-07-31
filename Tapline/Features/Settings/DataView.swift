import SwiftUI

struct DataView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var exportURL: URL?
    @State private var confirmText = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section("Storage") {
                Text(ByteCountFormatter.string(fromByteCount: environment.databaseFileSize(), countStyle: .file))
                    .foregroundStyle(palette.secondaryText)
                Button("Export sessions CSV") {
                    Task {
                        let sessions = (try? await environment.sessions.fetchRecent(limit: 10_000)) ?? []
                        exportURL = try? DataExportService.exportSessionsCSV(sessions)
                        message = exportURL.map { "Exported to \($0.lastPathComponent)" } ?? "Export failed"
                    }
                }
                Button("Regenerate library") {
                    Task {
                        try? await environment.regenerateLibrary()
                        message = "Library regenerated (168 drills)."
                    }
                }
            }

            Section("Reset progress") {
                Text("Type RESET to confirm. This erases sessions, challenges, programs and XP.")
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
                TextField("Confirmation", text: $confirmText)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Button("Erase all progress", role: .destructive) {
                    Task {
                        try? await environment.resetProgress()
                        confirmText = ""
                        message = "Progress erased."
                    }
                }
                .disabled(confirmText != "RESET")
            }

            if let message {
                Section {
                    Text(message)
                        .foregroundStyle(palette.secondaryText)
                }
            }
        }
        .navigationTitle("Data")
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
    }
}
