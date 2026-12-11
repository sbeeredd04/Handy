import SwiftUI
import UIKit
import UniformTypeIdentifiers

@MainActor
struct ContentView: View {
    @StateObject private var dictation = DictationModel()
    @AppStorage("handy.useLaptop") private var useLaptop = false
    @AppStorage("handy.cleanUpTranscript") private var cleanUp = false
    @State private var pairing = PairingStore.load()
    @State private var alert: AppAlert?
    @State private var showingKeyboardHelp = false
    @State private var showingScanner = false
    @State private var scannedLink: String?
    @State private var feedback: String?
    @Environment(\.scenePhase) private var scenePhase

    private enum AppAlert: Identifiable {
        case confirm(LaptopPairing)
        case invalid
        case storageError
        case busy
        case clearHandoffError

        var id: String {
            switch self {
            case .confirm(let pairing): return "confirm-" + pairing.displayAddress
            case .invalid: return "invalid"
            case .storageError: return "storage"
            case .busy: return "busy"
            case .clearHandoffError: return "clear-handoff"
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    sourceControls
                    recordingControls
                    if dictation.phase == .idle && !dictation.transcript.isEmpty {
                        transcriptControls
                    }
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Handy Keyboard")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingKeyboardHelp = true
                    } label: {
                        Image(systemName: "keyboard")
                    }
                    .accessibilityLabel("Keyboard setup")
                    .accessibilityIdentifier("keyboardHelp")
                    .disabled(dictation.phase != .idle)
                }
            }
            .sheet(isPresented: $showingKeyboardHelp) {
                keyboardHelp
            }
            .sheet(isPresented: $showingScanner, onDismiss: {
                if let link = scannedLink {
                    scannedLink = nil
                    offerPairing(link)
                }
            }) {
                PairingScanner { link in
                    scannedLink = link
                    showingScanner = false
                }
            }
            .alert(item: $alert, content: pairingAlert)
        }
        .tint(Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.68, blue: 0.82, alpha: 1)
                : UIColor(red: 0.61, green: 0.23, blue: 0.44, alpha: 1)
        }))
        .onOpenURL { url in
            guard url.scheme?.lowercased() == "handy" else { return }
            showingKeyboardHelp = false
            if showingScanner {
                scannedLink = url.absoluteString
                showingScanner = false
            } else {
                offerPairing(url.absoluteString)
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { TranscriptHandoff.purgeExpired() }
            if phase == .background { showingScanner = false }
        }
        .onChange(of: dictation.transcript) { _, _ in feedback = nil }
        .onChange(of: feedback) { _, value in
            if let value { UIAccessibility.post(notification: .announcement, argument: value) }
        }
        .onChange(of: dictation.message) { _, value in
            if let value { UIAccessibility.post(notification: .announcement, argument: value) }
        }
        .overlay {
            if scenePhase != .active {
                Color(uiColor: .systemBackground)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }
        }
    }

    private var sourceControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Transcribe on")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Picker("Transcribe on", selection: $useLaptop) {
                Text("This iPhone").tag(false)
                Text("My laptop").tag(true)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("processingMode")
            if useLaptop {
                if let pairing {
                    Label {
                        Text(verbatim: pairing.displayAddress)
                    } icon: {
                        Image(systemName: "laptopcomputer")
                    }
                    .font(.headline)
                    .accessibilityIdentifier("pairedAddress")
                    Text("Audio goes to this laptop over an encrypted connection.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Forget laptop", role: .destructive) {
                        do {
                            try PairingStore.forget()
                            self.pairing = nil
                            feedback = nil
                        } catch {
                            alert = .storageError
                        }
                    }
                    .accessibilityIdentifier("forgetLaptop")
                } else {
                    Text("Start the Handy bridge on your laptop. On the same Wi-Fi, scan its QR code or paste its private pairing link here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button {
                        showingScanner = true
                    } label: {
                        Label("Scan laptop QR code", systemImage: "qrcode.viewfinder")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("scanPairing")
                    PasteButton(payloadType: String.self) { values in
                        if let link = values.first { offerPairing(link) }
                    }
                    .accessibilityLabel("Paste pairing link")
                    .accessibilityIdentifier("pastePairing")
                }
            } else {
                Text("Speech stays on this iPhone. Availability depends on its offline speech service and language.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Toggle("Clean up transcript", isOn: $cleanUp)
                .accessibilityHint("Applies cleanup on the selected device after transcription.")
                .accessibilityIdentifier("cleanupToggle")
        }
        .disabled(dictation.phase != .idle)
    }

    private var recordingControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch dictation.phase {
            case .idle:
                Button {
                    feedback = nil
                    dictation.start(useLaptop: useLaptop, pairing: pairing, cleanUp: cleanUp)
                } label: {
                    Label("Record", systemImage: "mic.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(useLaptop && pairing == nil)
                .accessibilityIdentifier("startRecording")
            case .recording:
                Button {
                    dictation.finish()
                } label: {
                    Label("Finish recording", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("finishRecording")
            case .requesting:
                ProgressView("Preparing microphone…")
                    .accessibilityIdentifier("preparing")
            case .transcribing:
                ProgressView("Transcribing…")
                    .accessibilityIdentifier("transcribing")
            case .cleaning:
                ProgressView("Cleaning up transcript…")
                    .accessibilityIdentifier("cleaningTranscript")
            }
            if dictation.phase != .idle {
                Button("Cancel", role: .cancel) { dictation.cancel() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("cancelRecording")
            }
            if let message = dictation.message, !message.isEmpty {
                Text(verbatim: message)
                    .font(.subheadline)
                    .accessibilityIdentifier("dictationMessage")
            }
        }
    }

    private var transcriptControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Last completed transcript")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if dictation.cleanedTranscript != nil {
                Picker("Transcript version", selection: Binding(
                    get: { dictation.selectedVersion }, set: { dictation.selectVersion($0) }
                )) {
                    Text("Original").tag(DictationModel.TranscriptVersion.original)
                        .accessibilityIdentifier("originalVersion")
                    Text("Cleaned").tag(DictationModel.TranscriptVersion.cleaned)
                        .accessibilityIdentifier("cleanedVersion")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("transcriptVersion")
            }
            Text(verbatim: dictation.transcript)
                .textSelection(.enabled)
                .privacySensitive()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier("transcript")
            Button {
                do {
                    try TranscriptHandoff.save(dictation.transcript)
                    feedback = String(localized: "Ready in Handy Keyboard for 10 minutes. Return to your text field and tap Insert transcript.")
                } catch {
                    feedback = String(localized: "Couldn’t send the transcript to Handy Keyboard. Use Copy to paste it yourself.")
                }
            } label: {
                Label("Send to Keyboard", systemImage: "keyboard")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("sendToKeyboard")
            HStack(spacing: 16) {
                Button {
                    UIPasteboard.general.setItems(
                        [[UTType.utf8PlainText.identifier: dictation.transcript]],
                        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)]
                    )
                    feedback = String(localized: "Copied on this iPhone for 10 minutes.")
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("copyTranscript")
                Button("Clear", role: .destructive) {
                    do {
                        try TranscriptHandoff.clear()
                        feedback = nil
                    } catch {
                        alert = .clearHandoffError
                    }
                    dictation.clearTranscript()
                }
                .accessibilityIdentifier("clearTranscript")
            }
            .buttonStyle(.bordered)
            if let feedback {
                Text(verbatim: feedback)
                    .font(.subheadline)
                    .accessibilityIdentifier("transcriptFeedback")
            }
        }
    }

    private var keyboardHelp: some View {
        NavigationStack {
            List {
                Section("Enable Handy Keyboard") {
                    Text("In Settings, open General → Keyboard → Keyboards → Add New Keyboard and choose Handy Keyboard.")
                }
                Section("Insert a transcript") {
                    Text("Record in Handy, then tap Send to Keyboard. Return to the app you’re writing in, hold the globe key, select Handy Keyboard and tap Insert transcript.")
                    Text("You can also tap Copy in Handy and use the text field’s Paste action.")
                }
            }
            .navigationTitle("Keyboard setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingKeyboardHelp = false }
                }
            }
        }
    }

    private func offerPairing(_ raw: String) {
        guard dictation.phase == .idle else {
            alert = .busy
            return
        }
        do {
            alert = .confirm(try LaptopPairing(raw.trimmingCharacters(in: .whitespacesAndNewlines)))
        } catch {
            alert = .invalid
        }
    }

    private func pairingAlert(_ alert: AppAlert) -> Alert {
        switch alert {
        case .confirm(let candidate):
            return Alert(
                title: Text("Pair with laptop?"),
                message: Text("Send laptop-mode recordings to \(candidate.displayAddress)?"),
                primaryButton: .default(Text("Pair")) {
                    do {
                        try PairingStore.save(candidate)
                        pairing = candidate
                        useLaptop = true
                        feedback = nil
                    } catch {
                        self.alert = .storageError
                    }
                },
                secondaryButton: .cancel()
            )
        case .invalid:
            return Alert(title: Text("Invalid pairing link"),
                         message: Text("Use the full private link shown by the running Handy bridge."))
        case .storageError:
            return Alert(title: Text("Couldn’t update pairing"),
                         message: Text("Unlock the iPhone and try again."))
        case .clearHandoffError:
            return Alert(title: Text("Couldn’t clear the keyboard copy"),
                         message: Text("The copy sent to Handy Keyboard expires after 10 minutes."))
        case .busy:
            return Alert(title: Text("Dictation in progress"),
                         message: Text("Finish or cancel this dictation, then open the pairing link again."))
        }
    }
}
