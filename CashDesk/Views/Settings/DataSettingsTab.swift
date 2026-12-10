import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Backups, import, CSV, sample data and clearing clients.
struct DataSettingsTab: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    @State private var pendingExport: PendingExport?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var importURL: URL?
    @State private var confirmsClear = false
    @State private var confirmsClearAgain = false
    @State private var message: String?

    var body: some View {
        Form {
            Section("Kopia zapasowa") {
                LabeledContent("Pełna kopia (JSON)") {
                    HStack {
                        Button("Eksportuj…", action: exportBackup)
                        Button("Importuj…") { isImporting = true }
                    }
                }
                LabeledContent("Automatyczne kopie") {
                    Button("Pokaż w Finderze", action: revealBackups)
                }
                Text("Codziennie przy uruchomieniu CashDesk zapisuje kopię i trzyma \(BackupService.keptBackups) ostatnich. Automatyczne kopie zawierają listę załączników, ale nie same pliki – pełną kopię z plikami zrobisz przyciskiem „Eksportuj…”.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Eksport") {
                LabeledContent("Klienci do Excela / Numbers (CSV)") {
                    Button("Eksportuj…", action: exportCSV)
                        .disabled(clients.isEmpty)
                }
            }

            Section("Dane przykładowe") {
                LabeledContent("Ok. 20 fikcyjnych firm z Podkarpacia") {
                    Button("Wczytaj przykładowe dane", action: loadSampleData)
                }
            }

            Section {
                LabeledContent("Usuń wszystkich klientów (\(clients.count))") {
                    Button("Usuń…", role: .destructive) { confirmsClear = true }
                        .disabled(clients.isEmpty)
                }
            } header: {
                Text("Strefa niebezpieczna")
            } footer: {
                Text("Szablony i pakiety zostaną. Przed usunięciem zapiszę kopię w folderze kopii.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let message {
                Label(message, systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fileExporter(
            isPresented: $isExporting,
            document: pendingExport?.document,
            contentType: pendingExport?.contentType ?? .json,
            defaultFilename: pendingExport?.filename
        ) { result in
            if case .failure(let error) = result { message = "Nie udało się zapisać: \(error.localizedDescription)" }
            if case .success = result { message = "Zapisano plik." }
            pendingExport = nil
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): importURL = url
            case .failure(let error): message = "Nie udało się otworzyć pliku: \(error.localizedDescription)"
            }
        }
        .confirmationDialog("Zastąpić wszystkie dane kopią?", isPresented: importBinding, titleVisibility: .visible) {
            Button("Zastąp dane", role: .destructive, action: performImport)
            Button("Anuluj", role: .cancel) { importURL = nil }
        } message: {
            Text("Obecni klienci, szablony i pakiety zostaną zastąpione zawartością pliku „\(importURL?.lastPathComponent ?? "")”.")
        }
        .confirmationDialog("Usunąć wszystkich klientów?", isPresented: $confirmsClear, titleVisibility: .visible) {
            Button("Usuń klientów", role: .destructive) { confirmsClearAgain = true }
        } message: {
            Text("Zniknie \(PolishPlural.clients(clients.count)) wraz z historią i płatnościami.")
        }
        .alert("Na pewno?", isPresented: $confirmsClearAgain) {
            Button("Tak, usuń wszystko", role: .destructive, action: clearClients)
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("Tej operacji nie można cofnąć w aplikacji. Kopię zapasową znajdziesz w folderze kopii.")
        }
    }

    private var importBinding: Binding<Bool> {
        Binding(get: { importURL != nil }, set: { if !$0 { importURL = nil } })
    }

    private func dateStamp() -> String {
        CSVExporter.isoDay(.now, calendar: .current)
    }

    private func exportBackup() {
        do {
            let data = try BackupService(context: context).exportData()
            pendingExport = PendingExport(document: ExportDocument(data: data), contentType: .json, filename: "CashDesk-kopia-\(dateStamp()).json")
            isExporting = true
        } catch {
            message = "Nie udało się przygotować kopii: \(error.localizedDescription)"
        }
    }

    private func exportCSV() {
        pendingExport = PendingExport(document: ExportDocument(data: CSVExporter.data(for: clients)),
                                      contentType: .commaSeparatedText, filename: "CashDesk-klienci-\(dateStamp()).csv")
        isExporting = true
    }

    private func performImport() {
        guard let url = importURL else { return }
        importURL = nil
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            appState.closeInspector()
            appState.selectedClientID = nil
            let summary = try BackupService(context: context).importData(data)
            var text = "Zaimportowano: \(PolishPlural.clients(summary.clients)), \(summary.attachments) załączników, \(summary.templates) szablonów, \(summary.packages) pakietów."
            if summary.skippedAttachments > 0 {
                text += " Kopia automatyczna nie zawiera plików – pominięto \(summary.skippedAttachments) załączników."
            }
            message = text
        } catch {
            message = error.localizedDescription
        }
    }

    private func revealBackups() {
        let directory = BackupService.defaultDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        SystemActions.revealInFinder(directory)
    }

    private func loadSampleData() {
        withAnimation(Theme.snappy) {
            _ = SampleDataService(context: context).load()
        }
        message = "Wczytano przykładowe dane."
    }

    private func clearClients() {
        let directory = BackupService.defaultDirectory
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try BackupService(context: context).exportData()
            try data.write(to: directory.appendingPathComponent("Przed-usunieciem-\(dateStamp())-\(Int(Date.now.timeIntervalSince1970)).json"))
        } catch {
            message = "Nie udało się zapisać kopii – klienci nie zostali usunięci."
            return
        }
        appState.closeInspector()
        appState.selectedClientID = nil
        ClientService(context: context).deleteAllClients()
        message = "Usunięto wszystkich klientów. Kopia jest w folderze kopii."
    }
}
