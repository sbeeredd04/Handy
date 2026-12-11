import SwiftUI
import UIKit

enum RecorderPalette {
    private static func color(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let paper = color(0xF8F4EF, 0x1B171B)
    static let ink = color(0x251D24, 0xF8F4EF)
    static let muted = color(0x695D62, 0xC4B6BF)
    static let rule = color(0xC9BDC0, 0x53464E)
    static let accent = color(0x85355B, 0xFFA7C5)
    static let instrument = Color(red: 43 / 255, green: 30 / 255, blue: 41 / 255)
    static let rose = Color(red: 1, green: 167 / 255, blue: 197 / 255)
    static let displayInk = Color(red: 253 / 255, green: 242 / 255, blue: 237 / 255)
    static let displayMuted = Color(red: 207 / 255, green: 184 / 255, blue: 198 / 255)
}

struct RecorderSurface: View {
    let phase: DictationModel.Phase
    let reading: DictationModel.RecorderReading
    @ScaledMetric(relativeTo: .largeTitle) private var timerSize: CGFloat = 71
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var status: LocalizedStringKey {
        switch phase {
        case .idle: return "Standby"
        case .requesting: return "Preparing microphone…"
        case .recording: return "Recording"
        case .transcribing: return "Transcribing…"
        case .cleaning: return "Cleaning up transcript…"
        }
    }

    private var statusID: String {
        switch phase {
        case .idle, .recording: return "recorderStatus"
        case .requesting: return "preparing"
        case .transcribing: return "transcribing"
        case .cleaning: return "cleaningTranscript"
        }
    }

    private var busy: Bool { phase == .requesting || phase == .transcribing || phase == .cleaning }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack { statusLabel; Spacer(minLength: 12); limitLabel }
                VStack(alignment: .leading, spacing: 6) { statusLabel; limitLabel }
            }
            let tenths = max(0, Int(reading.elapsed * 10))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: String(format: "%02d:%02d", tenths / 600, (tenths / 10) % 60))
                    .font(.system(size: min(timerSize, 96), weight: .regular, design: .monospaced))
                    .tracking(-4)
                    .foregroundStyle(RecorderPalette.displayInk)
                Text(verbatim: String(format: ".%d", tenths % 10))
                    .font(.system(size: min(timerSize * 0.47, 43), weight: .regular, design: .monospaced))
                    .foregroundStyle(RecorderPalette.displayMuted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.top, 17)
            .padding(.bottom, 23)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Elapsed time")
            .accessibilityValue(Text(Duration.seconds(Int(reading.elapsed)).formatted(.units(allowed: [.minutes, .seconds]))))
            .accessibilityIdentifier("elapsedTime")
            Rectangle().fill(RecorderPalette.displayMuted.opacity(0.29)).frame(height: 1)
            HStack {
                Text("Input level")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(verbatim: "dBFS")
                    .font(.system(.caption, design: .monospaced))
            }
            .foregroundStyle(RecorderPalette.displayMuted)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Microphone input level")
            .accessibilityValue(phase == .recording
                ? Text("\(Int(reading.power.rounded())) decibels")
                : Text("Inactive"))
            .padding(.top, 15)
            .padding(.bottom, 8)
            Canvas { context, size in
                let count = 45
                let pitch = size.width / CGFloat(count)
                let active = phase == .recording
                let level = CGFloat(max(-60, min(0, reading.power)) + 60) / 60
                let peak = CGFloat(max(-60, min(0, reading.peak)) + 60) / 60
                for index in 0..<count {
                    let value = CGFloat(index + 1) / CGFloat(count)
                    let lit = active && value <= level
                    let isPeak = active && reading.peak > -60 && Int(ceil(peak * CGFloat(count))) - 1 == index
                    let color = isPeak ? RecorderPalette.displayInk : lit ? RecorderPalette.rose : RecorderPalette.displayMuted.opacity(0.27)
                    let bar = CGRect(x: CGFloat(index) * pitch, y: 0, width: max(1, pitch - 3), height: size.height)
                    context.fill(Path(roundedRect: bar, cornerRadius: 1), with: .color(color))
                }
            }
            .frame(height: 21)
            .accessibilityHidden(true)
            HStack {
                Text(verbatim: "−60")
                Spacer()
                if !typeSize.isAccessibilitySize {
                    Text(verbatim: "−45")
                    Spacer()
                }
                Text(verbatim: "−30")
                Spacer()
                if !typeSize.isAccessibilitySize {
                    Text(verbatim: "−15")
                    Spacer()
                }
                Text(verbatim: "0")
            }
            .font(.system(.caption2, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(RecorderPalette.displayMuted)
            .padding(.top, 7)
            .accessibilityHidden(true)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RecorderPalette.instrument, in: RoundedRectangle(cornerRadius: 19))
        .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(RecorderPalette.displayMuted.opacity(0.28)) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recorderSurface")
    }

    private var statusLabel: some View {
        HStack(spacing: 9) {
            if busy && !reduceMotion {
                ProgressView().controlSize(.small).tint(RecorderPalette.rose)
            } else if phase == .recording {
                Circle().fill(RecorderPalette.rose).frame(width: 9, height: 9)
            } else {
                Circle().strokeBorder(RecorderPalette.rose, lineWidth: 1.5).frame(width: 9, height: 9)
            }
            Text(status)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
                .foregroundStyle(RecorderPalette.displayInk)
                .accessibilityIdentifier(statusID)
        }
    }

    private var limitLabel: some View {
        Text("60 s max")
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(RecorderPalette.displayMuted)
    }
}

struct RecorderKeyStyle: ButtonStyle {
    let prominent: Bool
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(prominent ? RecorderPalette.instrument : RecorderPalette.ink)
            .padding(.horizontal, 6)
            .background(prominent ? RecorderPalette.rose : RecorderPalette.paper,
                        in: RoundedRectangle(cornerRadius: 13))
            .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(RecorderPalette.ink, lineWidth: 1.2) }
            .background {
                RoundedRectangle(cornerRadius: 13).fill(RecorderPalette.ink)
                    .offset(y: configuration.isPressed ? 0 : 3)
            }
            .offset(y: configuration.isPressed ? 2 : 0)
            .opacity(enabled ? 1 : 0.42)
    }
}
