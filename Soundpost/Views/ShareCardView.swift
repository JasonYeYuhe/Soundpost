import SwiftUI

/// A dedicated, self-contained **share card** for export (M11 §4G) — composed
/// from the same waveform + mood / place / note pieces as `CapsuleCard`, but not a
/// pixel-copy: it's a standalone keepsake image meant to read well anywhere it's
/// shared.
///
/// Colors are **deterministic** (explicit, not semantic) so the rasterized image
/// is legible regardless of the device's light/dark setting at render time. It
/// shows only what the user already sees on the capsule — no hidden fields
/// (M11 §7 export-leak mitigation) — and **not the place** (M28, Jason's D7): that can be
/// a street address, next to the date and time. It also keeps the App Store's answer
/// about shared location true.
struct ShareCardView: View {
    let capsule: Capsule

    /// The static image share keeps its decorative waveform. The **video** card
    /// hides it (`false`) because the video draws one *animated* waveform in its
    /// own region — otherwise the frame would show two waveforms (M13 §4C).
    var showsWaveform: Bool = true

    /// Cap the note's height so a long or heavily-localized line can't grow the
    /// card past the fixed video canvas (M13 §4C), or past what a picture can hold.
    var noteLineLimit: Int? = nil


    /// The user's custom mood colours (M14). Observed so a change in Settings
    /// repaints immediately, exactly like `cardTheme`. Resolving never reads
    /// `isPro` — that is what keeps a chosen colour rendering after a lapse.
    @AppStorage(MoodPalette.storageKey) private var moodPaletteRaw = ""
    private var palette: MoodPalette { MoodPalette(stored: moodPaletteRaw) }
    private var tint: Color { palette.tint(for: capsule.mood) }
    // Fixed inks (scheme-independent) over a near-white card.
    private let ink = Color(white: 0.12)
    private let inkSecondary = Color(white: 0.42)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(tint.opacity(0.20)).frame(width: 44, height: 44)
                    Image(systemName: capsule.mood?.symbolName ?? "waveform")
                        .font(.title3)
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(capsule.mood?.label ?? String(localized: "Sound"))
                        .font(.headline).foregroundStyle(ink)
                    Text(capsule.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(inkSecondary)
                }
                Spacer(minLength: 0)
            }

            if showsWaveform {
                WaveformView(samples: capsule.waveformSamples, color: tint, isDecorative: true)
                    .frame(height: 72)
            }

            if let note = capsule.note, !note.isEmpty {
                Text(note)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(ink)
                    .lineLimit(noteLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 14) {
                Label(durationString, systemImage: "play.circle")
                Spacer(minLength: 0)
            }
            .font(.caption)
            .foregroundStyle(inkSecondary)

            Divider().overlay(tint.opacity(0.25))

            HStack(spacing: 6) {
                Image(systemName: "waveform").foregroundStyle(tint)
                Text("Made with Soundpost")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(inkSecondary)
                Spacer(minLength: 0)
            }
        }
        .padding(24)
        .frame(width: 360, alignment: .leading)
        .background {
            // The gradient's lower stop is a *translucent* tint, so it needs an
            // opaque base beneath it. Without one, `ImageRenderer`'s opaque backing
            // (black) shows through and the bottom of this "near-white card" renders
            // near-black — which makes `inkSecondary` (the duration, the
            // "Made with Soundpost" mark) unreadable. Found by inspecting real
            // exported video frames in M13 S2; it affected M11's image share too.
            ZStack {
                Color.white
                LinearGradient(colors: [Color.white, tint.opacity(0.12)],
                               startPoint: .top, endPoint: .bottom)
            }
            // The card is rarely a whole number of pixels tall, and the rendered image is:
            // its last row stayed that same black, a line under every shared picture.
            .padding(.bottom, -1)
        }
    }

    private var durationString: String {
        let total = Int(capsule.durationSeconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
