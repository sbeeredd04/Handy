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

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSize

    private var hasResult: Bool { dictation.phase == .idle && !dictation.transcript.isEmpty }
    private var inlineActions: Bool { verticalSize == .compact }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    brandHeader
                    if hasResult {
                        transcriptControls
                    } else {
                        RecorderSurface(phase: dictation.phase, reading: dictation.recorderReading)
                    }
                    if let message = dictation.message {
                        Text(verbatim: message)
                            .font(.callout.weight(.medium))
                            .foregroundStyle(RecorderPalette.ink)
                            .accessibilityIdentifier("dictationMessage")
                    }
                    if hasResult {
                        DisclosureGroup("Recording settings") { sourceControls.padding(.top, 12) }
                            .font(.headline)
                    } else {
                        sourceControls
                    }
                    if inlineActions { actions }
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 18)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(RecorderPalette.paper)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !inlineActions {
                    actions.padding(.horizontal, 22).padding(.vertical, 10)
                        .frame(maxWidth: 640)
                        .frame(maxWidth: .infinity)
                        .background(RecorderPalette.paper)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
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
        .tint(RecorderPalette.accent)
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

    private var brandHeader: some View {
        HStack(spacing: 10) {
            Image("HandyMark").resizable().scaledToFit()
                .frame(width: 38, height: 46)
                .accessibilityHidden(true)
            Text("Handy")
                .font(.system(.largeTitle, design: .rounded, weight: .black))
                .tracking(-1.5)
                .foregroundStyle(RecorderPalette.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button {
                showingKeyboardHelp = true
            } label: {
                Image(systemName: "keyboard")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(RecorderPalette.ink)
                    .frame(width: 46, height: 44)
                    .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(RecorderPalette.rule) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Keyboard setup")
            .accessibilityIdentifier("keyboardHelp")
            .disabled(dictation.phase != .idle)
        }
    }

    private var sourceControls: some View {
        VStack(alignment: .leading, spacing: 0) {
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                   : AnyLayout(HStackLayout(spacing: 8))
            row {
                Label("Transcribe on", systemImage: "cpu")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(RecorderPalette.ink)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                HStack(spacing: 0) {
                    deviceChoice("This iPhone", laptop: false)
                    deviceChoice("My laptop", laptop: true)
                }
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(RecorderPalette.rule) }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("processingMode")
            }
            .padding(.vertical, 5)
            if useLaptop {
                if let pairing {
                    HStack(spacing: 12) {
                        Text(verbatim: pairing.displayAddress)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(RecorderPalette.muted)
                            .accessibilityIdentifier("pairedAddress")
                        Spacer()
                        Button("Forget laptop", role: .destructive) {
                            do {
                                try PairingStore.forget()
                                self.pairing = nil
                                feedback = nil
                            } catch { alert = .storageError }
                        }
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("forgetLaptop")
                    }
                } else {
                    Text("Start the bridge on your laptop, then pair on the same Wi-Fi.")
                        .font(.subheadline)
                        .foregroundStyle(RecorderPalette.muted)
                        .padding(.top, 8)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) { scanButton; pasteButton }
                        VStack(alignment: .leading, spacing: 4) { scanButton; pasteButton }
                    }
                    .padding(.vertical, 6)
                }
            }
            rule
            Toggle(isOn: $cleanUp) {
                Label("Clean up transcript", systemImage: "text.alignleft")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(RecorderPalette.ink)
            }
            .tint(RecorderPalette.accent)
            .padding(.vertical, 10)
            .accessibilityHint("Applies cleanup on the selected device after transcription.")
            .accessibilityIdentifier("cleanupToggle")
            rule
            if !useLaptop || pairing != nil {
                Label {
                    Text(useLaptop ? "Audio goes to your paired laptop." : "Audio stays on this iPhone.")
                } icon: {
                    Image(systemName: useLaptop ? "laptopcomputer" : "lock")
                }
                .font(.footnote)
                .foregroundStyle(RecorderPalette.muted)
                .padding(.top, 12)
            }
        }
        .disabled(dictation.phase != .idle)
    }

    private var rule: some View {
        Rectangle().fill(RecorderPalette.rule).frame(height: 1).accessibilityHidden(true)
    }

    private func deviceChoice(_ title: LocalizedStringKey, laptop: Bool) -> some View {
        let selected = useLaptop == laptop
        return Button {
            useLaptop = laptop
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .frame(minHeight: 44)
                .padding(.horizontal, 10)
                .foregroundStyle(selected ? RecorderPalette.paper : RecorderPalette.ink)
                .background(selected ? RecorderPalette.ink : Color.clear, in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var scanButton: some View {
        Button { showingScanner = true } label: {
            Label("Scan laptop QR code", systemImage: "qrcode.viewfinder")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("scanPairing")
    }

    private var pasteButton: some View {
        PasteButton(payloadType: String.self) { values in
            if let link = values.first { offerPairing(link) }
        }
        .accessibilityLabel("Paste pairing link")
        .accessibilityIdentifier("pastePairing")
    }

    @ViewBuilder
    private var actions: some View {
        if hasResult {
            Button(action: sendTranscript) {
                Label("Send to Keyboard", systemImage: "keyboard")
            }
            .buttonStyle(RecorderKeyStyle(prominent: true))
            .accessibilityIdentifier("sendToKeyboard")
        } else if dictation.phase == .idle {
            recordButton
        } else {
            HStack(spacing: 12) {
                Button("Cancel", role: .cancel) { dictation.cancel() }
                    .buttonStyle(RecorderKeyStyle(prominent: false))
                    .accessibilityIdentifier("cancelRecording")
                if dictation.phase == .recording {
                    Button { dictation.finish() } label: {
                        Label("Finish recording", systemImage: "stop.fill")
                    }
                    .buttonStyle(RecorderKeyStyle(prominent: true))
                    .accessibilityIdentifier("finishRecording")
                }
            }
        }
    }

    private var recordButton: some View {
        Button {
            feedback = nil
            dictation.start(useLaptop: useLaptop, pairing: pairing, cleanUp: cleanUp)
        } label: {
            Label("Record", systemImage: "record.circle")
        }
        .buttonStyle(RecorderKeyStyle(prominent: true))
        .disabled(useLaptop && pairing == nil)
        .accessibilityIdentifier("startRecording")
    }

    private var transcriptControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            let header = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                      : AnyLayout(HStackLayout(spacing: 10))
            header {
                Text("Transcript")
                    .font(.system(.largeTitle, design: .serif, weight: .medium))
                    .foregroundStyle(RecorderPalette.ink)
                    .accessibilityLabel("Last completed transcript")
                    .accessibilityAddTraits(.isHeader)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Button {
                    feedback = nil
                    dictation.start(useLaptop: useLaptop, pairing: pairing, cleanUp: cleanUp)
                } label: {
                    Label("Record again", systemImage: "record.circle")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("startRecording")
                .disabled(useLaptop && pairing == nil)
            }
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
            rule
            Text(verbatim: dictation.transcript)
                .font(.system(.title3, design: .serif))
                .lineSpacing(5)
                .foregroundStyle(RecorderPalette.ink)
                .textSelection(.enabled)
                .privacySensitive()
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("transcript")
            rule
            HStack(spacing: 22) {
                Button {
                    UIPasteboard.general.setItems(
                        [[UTType.utf8PlainText.identifier: dictation.transcript]],
                        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)]
                    )
                    feedback = String(localized: "Copied on this iPhone for 10 minutes.")
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                        .fixedSize(horizontal: true, vertical: true)
                        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("copyTranscript")
                Button(role: .destructive) {
                    do {
                        try TranscriptHandoff.clear()
                        feedback = nil
                    } catch { alert = .clearHandoffError }
                    dictation.clearTranscript()
                } label: {
                    Text("Clear").fixedSize().frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("clearTranscript")
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.plain)
            .foregroundStyle(RecorderPalette.accent)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            if let feedback {
                Text(verbatim: feedback)
                    .font(.callout)
                    .foregroundStyle(RecorderPalette.muted)
                    .accessibilityIdentifier("transcriptFeedback")
            }
        }
    }

    private func sendTranscript() {
        do {
            try TranscriptHandoff.save(dictation.transcript)
            feedback = String(localized: "Ready in Handy Keyboard for 10 minutes. Return to your text field and tap Insert transcript.")
        } catch {
            feedback = String(localized: "Couldn’t send the transcript to Handy Keyboard. Use Copy to paste it yourself.")
        }
    }

    private var keyboardHelp: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Enable Handy Keyboard")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text("In Settings, open General → Keyboard → Keyboards → Add New Keyboard and choose Handy Keyboard.")
                    rule.padding(.vertical, 6)
                    Text("Insert a transcript")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text("Record in Handy, then tap Send to Keyboard. Return to the app you’re writing in, hold the globe key, select Handy Keyboard and tap Insert transcript.")
                    Text("You can also tap Copy in Handy and use the text field’s Paste action.")
                        .foregroundStyle(RecorderPalette.muted)
                }
                .foregroundStyle(RecorderPalette.ink)
                .padding(22)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(RecorderPalette.paper)
            .toolbarBackground(RecorderPalette.paper, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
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
