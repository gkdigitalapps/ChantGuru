import SwiftUI
import UIKit
import UniformTypeIdentifiers
import AVFoundation
import ChantGuruCore
import Combine
import CryptoKit

private enum Palette {
    static let paper = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.075, green: 0.11, blue: 0.09, alpha: 1) : UIColor(red: 0.973, green: 0.961, blue: 0.929, alpha: 1)
    })
    static let card = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.12, green: 0.17, blue: 0.14, alpha: 1) : UIColor(red: 1, green: 0.994, blue: 0.98, alpha: 1)
    })
    static let accent = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.66, green: 0.85, blue: 0.72, alpha: 1) : UIColor(red: 0.125, green: 0.30, blue: 0.24, alpha: 1)
    })
    static let soft = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.18, green: 0.29, blue: 0.22, alpha: 1) : UIColor(red: 0.87, green: 0.92, blue: 0.85, alpha: 1)
    })
    static let selection = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.35, green: 0.27, blue: 0.12, alpha: 1) : UIColor(red: 0.98, green: 0.88, blue: 0.66, alpha: 1)
    })
    static let button = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.63, green: 0.83, blue: 0.70, alpha: 1) : UIColor(red: 0.125, green: 0.30, blue: 0.24, alpha: 1)
    })
    static let buttonText = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.08, green: 0.15, blue: 0.11, alpha: 1) : UIColor.white
    })
}

@MainActor
struct RootView: View {
    @ObservedObject var session: LearningSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var importing = false
    private let clock = Timer.publish(every: 0.025, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $session.page) {
            ForEach(LearningSession.Page.allCases) { page in
                NavigationStack {
                    screen(page)
                        .toolbar(.hidden, for: .navigationBar)
                }
                .tabItem { Label(page.rawValue, systemImage: page.icon) }
                .tag(page)
            }
        }
        .tint(Palette.accent)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): session.importTeacherAudio(url)
            case .failure(let error): session.report(error)
            }
        }
        .alert("Chant Guru", isPresented: Binding(
            get: { session.message != nil },
            set: { if !$0 { session.clearMessage() } }
        )) {
            Button("OK") { session.clearMessage() }
        } message: {
            Text(session.message ?? "")
        }
        .onReceive(clock) { _ in session.tick() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
            session.pause()
        }
        .onChange(of: session.page) { _, _ in session.didChangePage() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pause() }
        }
    }

    @ViewBuilder
    private func screen(_ page: LearningSession.Page) -> some View {
        Group {
            if session.section == nil {
                ContentUnavailableView("Section unavailable", systemImage: "book.closed",
                                       description: Text("The private text or recording catalogue could not be loaded."))
            } else {
                switch page {
                case .catalogue: CatalogueScreen(session: session)
                case .learn: LearnScreen(session: session, importAudio: { importing = true })
                case .chant: ChantScreen(session: session, importAudio: { importing = true })
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.paper.ignoresSafeArea())
    }
}

private struct Surface<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct Brand: View {
    var body: some View {
        VStack(spacing: 2) {
            Text("స్తోత్ర సాధన")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.accent)
            Text("Chant Guru").font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Only real, loaded stotras appear here. Learn remains the first-launch
/// destination; selecting an entry opens the existing learning position.
@MainActor
private struct CatalogueScreen: View {
    @ObservedObject var session: LearningSession
    @State private var additional: [CandidateSection] = []
    @State private var additionalError: String?
    @State private var review: AudioReviewSelection?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Brand()
                Text("Catalogue").font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                ForEach(session.availableStotras) { entry in
                    let selected = session.selectedStotraID == entry.id
                    Button { session.chooseStotra(entry.id) } label: {
                        Surface {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: "book.closed")
                                        .font(.title2).foregroundStyle(Palette.accent)
                                        .frame(width: 46, height: 46)
                                        .background(Palette.soft, in: RoundedRectangle(cornerRadius: 11))
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(entry.title)
                                            .font(.headline.weight(.semibold))
                                            .foregroundStyle(Palette.accent)
                                        Text("\(entry.sectionTitle) · \(entry.recordedSlokas) recorded slokas")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3).foregroundStyle(Palette.accent)
                                    }
                                }
                                HStack {
                                    Text(selected ? "Continue learning · Sloka \(session.selectedSlokaNumber)" : "Start learning")
                                        .font(.subheadline.weight(.medium))
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(Palette.accent)
                                .padding(12).frame(minHeight: 44)
                                .background(Palette.soft, in: RoundedRectangle(cornerRadius: 10))
                            }
                        }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
                if !additional.isEmpty {
                    Text("Additional sections").font(.headline)
                        .foregroundStyle(Palette.accent)
                    Text("Private audio review. Text alignment pending.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(additional, id: \.sectionId) { entry in
                        Button {
                            session.pause()
                            review = AudioReviewSelection(section: entry)
                        } label: {
                            Surface {
                                HStack(spacing: 12) {
                                    Image(systemName: "waveform").foregroundStyle(Palette.accent)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(sectionLabel(entry)).font(.headline).foregroundStyle(Palette.accent)
                                        Text("\(entry.segmentCount) candidate blocks · \(formatTime(entry.audio.decodedEditDurationMs))")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let additionalError {
                    Text(additionalError).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(16).frame(maxWidth: 670).frame(maxWidth: .infinity)
        }
        .task {
            do {
                guard let url = Bundle.main.url(forResource: "additional-audio-catalogue", withExtension: "json") else {
                    throw CandidateError.invalid("Additional audio catalogue missing.")
                }
                additional = try AdditionalCandidateCatalogue.decode(Data(contentsOf: url))
                additionalError = nil
            } catch { additionalError = "Additional sections unavailable: \(error.localizedDescription)" }
        }
        .sheet(item: $review) { entry in
            AdditionalAudioReviewScreen(section: entry.section)
        }
    }
}

private struct StotraHeading: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.headline.weight(.semibold))
            .foregroundStyle(Palette.accent)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct PrimaryAction: View {
    let title: String
    let icon: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Palette.buttonText)
                .background(Palette.button, in: RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(.plain)
    }
}
private struct AudioImportNotice: View {
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Development audio · not imported")
                .font(.caption).foregroundStyle(.secondary)
            PrimaryAction(title: "Import teacher audio", icon: "square.and.arrow.down", action: action)
        }
        .padding(14).background(Palette.soft, in: RoundedRectangle(cornerRadius: 14))
    }
}
private struct DevelopmentNote: View {
    var body: some View {
        Text("Private development preview · Pada timings accepted for review; individual word timings and audio release rights pending.")
            .font(.caption2).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
private struct LearnScreen: View {
    @ObservedObject var session: LearningSession
    let importAudio: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ScaledMetric(relativeTo: .title2) private var verseFontSize: CGFloat = 26
    @State private var showSlokas = false
    @State private var verseAvailableWidth: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            if geometry.size.width >= 720 && geometry.size.height >= 440 && !dynamicTypeSize.isAccessibilitySize {
                wideLayout(width: geometry.size.width)
            } else if dynamicTypeSize.isAccessibilitySize || geometry.size.height < 540 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        compactHeader
                        readingArea
                        playback
                        compactControls
                        DevelopmentNote()
                    }
                    .padding(16).frame(maxWidth: 670).frame(maxWidth: .infinity)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    compactHeader
                    scrollReading
                    playback
                    compactControls
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .frame(maxWidth: 670).frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $showSlokas) { slokaSheet }
    }

    private var compactHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Brand()
            StotraHeading(title: session.stotraTitle)
            navigation
        }
    }

    // The wide workspace retains its useful selection sidebar; the selector
    // is a calendar grid instead of a long list, and the reading area is clear.
    private func wideLayout(width: CGFloat) -> some View {
        VStack(spacing: 13) {
            Brand()
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    StotraHeading(title: session.stotraTitle)
                    Divider()
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(session.groups) { group in
                                if session.groups.count > 1 {
                                    Text(group.title).font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Palette.accent)
                                }
                                slokaGrid(group, dismiss: false)
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                    Divider()
                    sidebarControls
                }
                .padding(14)
                .frame(width: min(300, max(232, width * 0.285)))
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 12) {
                    navigation
                    scrollReading.frame(maxHeight: .infinity)
                    playback
                    DevelopmentNote()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(20).frame(maxWidth: 1260).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scrollReading: some View {
        ScrollViewReader { proxy in
            ScrollView {
                readingArea.padding(.bottom, 4)
            }
            .onChange(of: session.selectedSlokaNumber) { _, _ in
                if let index = session.selectedSloka?.phrases.first?.segmentIndex {
                    proxy.scrollTo(index, anchor: .top)
                }
            }
            .onChange(of: session.activeSegmentIndex) { _, index in
                guard session.page == .learn, let index else { return }
                // Nil anchor only moves the scroll viewport if required.
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    proxy.scrollTo(index)
                }
            }
        }
    }

    private var readingArea: some View {
        VStack(spacing: 12) {
            if let sloka = session.selectedSloka {
                Surface {
                    VStack(spacing: 8) {
                        let size = fittedVerseFont(for: sloka)
                        ForEach(sloka.phrases) { phrase in
                            phraseLine(phrase, fontSize: size).id(phrase.segmentIndex)
                        }
                        Text("Tap a word to practice it")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .background {
                        GeometryReader { geometry in
                            Color.clear.preference(key: VerseWidthKey.self, value: geometry.size.width)
                        }
                    }
                    .onPreferenceChange(VerseWidthKey.self) { width in
                        if width > 0, abs(verseAvailableWidth - width) > 0.5 {
                            verseAvailableWidth = width
                        }
                    }
                }
            }
            if session.selectedWord != nil { practicePanel }
        }
    }

    // Fit the longest pada, then apply the same size to the whole verse.
    // Large accessibility text is never reduced; narrow widths wrap by word.
    private func fittedVerseFont(for sloka: LearningSection.Item) -> CGFloat {
        let base = verseFontSize * (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize ? 1.24 : 1)
        guard !dynamicTypeSize.isAccessibilitySize, verseAvailableWidth > 0 else { return base }
        let minimum = base * 0.82
        let sizes: [CGFloat] = [base, base * 0.96, base * 0.92, base * 0.88, minimum]
        for size in sizes {
            let font = UIFont.systemFont(ofSize: size, weight: .medium)
            let widest = sloka.phrases.map { phrase -> CGFloat in
                let words = (phrase.text ?? "").split(whereSeparator: \.isWhitespace)
                return words.reduce(CGFloat(0)) { sum, word in
                    sum + (String(word) as NSString).size(withAttributes: [.font: font]).width + 4
                } + CGFloat(max(0, words.count - 1)) * 3
            }.max() ?? 0
            if widest + 5 <= verseAvailableWidth { return size }
        }
        return minimum
    }

    private var playback: some View {
        Group {
            if session.hasAudio {
                PlaybackControls(session: session, action: session.toggleLearnPlayback)
            } else {
                AudioImportNotice(action: importAudio)
            }
        }
    }

    private var sidebarControls: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Speed").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Picker("Chanting speed", selection: Binding(get: { session.speed }, set: { session.setSpeed($0) })) {
                Text("0.5×").tag(Float(0.5))
                Text("0.75×").tag(Float(0.75))
                Text("1×").tag(Float(1))
            }.pickerStyle(.segmented)
            if session.usesLearnerPause {
                LearnerPauseControl(session: session)
            }
            if session.selectedWord == nil {
                Text("Learning mode").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                ForEach(LearningSession.LearnMode.allCases) { mode in
                    let active = session.learnMode == mode
                    Button { session.setLearnMode(mode) } label: {
                        HStack {
                            Text(mode.rawValue).font(.subheadline.weight(active ? .semibold : .regular))
                            Spacer()
                            if active { Image(systemName: "checkmark") }
                        }
                        .frame(minHeight: 38).padding(.horizontal, 8)
                        .foregroundStyle(Palette.accent)
                        .background(active ? Palette.soft : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
    }

    private var compactControls: some View {
        VStack(spacing: 7) {
            if session.selectedWord == nil {
                Picker("Learning mode", selection: Binding(get: { session.learnMode }, set: { session.setLearnMode($0) })) {
                    ForEach(LearningSession.LearnMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                }.pickerStyle(.segmented)
            }
            if session.usesLearnerPause {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: 8) {
                        speedMenu(stacked: true)
                        LearnerPauseControl(session: session)
                    }
                } else {
                    HStack(spacing: 10) {
                        speedMenu(stacked: true)
                        LearnerPauseControl(session: session)
                    }
                }
            } else {
                speedMenu(stacked: false).frame(maxWidth: 220).frame(maxWidth: .infinity)
            }
        }
    }

    private func speedMenu(stacked: Bool) -> some View {
        Menu {
            ForEach([Float(0.5), Float(0.75), Float(1)], id: \.self) { speed in
                let label = speed == 0.5 ? "0.5×" : speed == 0.75 ? "0.75×" : "1×"
                Button { session.setSpeed(speed) } label: {
                    if speed == session.speed { Label(label, systemImage: "checkmark") }
                    else { Text(label) }
                }
            }
        } label: {
            if stacked {
                LearningControlTile(title: "Speed", value: session.speedLabel, showsChevron: true)
            } else {
                compactSetting("Speed", session.speedLabel, icon: "speedometer")
            }
        }
    }

    private func compactSetting(_ title: String, _ value: String, icon: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(title)
                Text(value).fontWeight(.semibold)
                Image(systemName: "chevron.down").font(.caption2)
            }
            VStack(spacing: 3) {
                Label(title, systemImage: icon)
                Text(value).fontWeight(.semibold)
            }
        }
        .font(.subheadline)
        .foregroundStyle(Palette.accent)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(Palette.soft, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private var navigation: some View {
        HStack(spacing: 5) {
            navButton("chevron.left", "Previous sloka", disabled: session.learningPosition <= 1) { session.moveSloka(-1) }
            Spacer(minLength: 0)
            Button {
                session.pause(); showSlokas = true
            } label: {
                VStack(spacing: 2) {
                    HStack(spacing: 5) {
                        Text("Sloka \(session.selectedSlokaNumber)").font(.title2.weight(.semibold))
                        Image(systemName: "square.grid.3x3").font(.subheadline.weight(.medium))
                    }
                }
                .frame(minHeight: 44)
                .foregroundStyle(Palette.accent)
            }.buttonStyle(.plain).accessibilityLabel("Choose sloka, current \(session.selectedSlokaNumber)")
            Spacer(minLength: 0)
            navButton("chevron.right", "Next sloka", disabled: session.learningPosition >= session.slokas.count) { session.moveSloka(1) }
        }
    }
    private func navButton(_ icon: String, _ label: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.title3.weight(.medium))
                .frame(width: 44, height: 44).foregroundStyle(Palette.accent)
                .background(Palette.soft.opacity(disabled ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.3 : 1).accessibilityLabel(label)
    }
    private func slokaGrid(_ group: LearningSection.LearningGroup, dismiss: Bool) -> some View {
        let first = group.printedVerseNumbers.first ?? 1
        let last = group.printedVerseNumbers.last ?? first
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 66 : 44, maximum: 80), spacing: 8)],
                         spacing: 8) {
            ForEach(first...last, id: \.self) { number in
                let available = group.printedVerseNumbers.contains(number)
                let selected = available && number == session.selectedSlokaNumber
                Button {
                    session.selectSloka(number)
                    if dismiss { showSlokas = false }
                } label: {
                    Text("\(number)").font(.headline.monospacedDigit())
                        .strikethrough(!available)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Palette.buttonText : (available ? Palette.accent : Color.secondary))
                        .background(selected ? Palette.button : (available ? Palette.soft : Color.secondary.opacity(0.10)),
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel(available ? "Sloka \(number)" : "Sloka \(number), unavailable")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var slokaSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(session.groups) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.title).font(.headline).foregroundStyle(Palette.accent)
                            slokaGrid(group, dismiss: true)
                        }
                    }
                    if let omitted = session.section?.omittedPrintedVerses, !omitted.isEmpty {
                        Text("Not in this recording: " + omitted.map(String.init).joined(separator: ", "))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }.padding(20)
            }
            .navigationTitle("Choose a sloka").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showSlokas = false } } }
        }
    }

    private func phraseLine(_ phrase: LearningSection.Phrase, fontSize: CGFloat) -> some View {
        let words = (phrase.text ?? "").split(whereSeparator: \.isWhitespace).map(String.init)
        let playing = session.activeSegmentIndex == phrase.segmentIndex
        return WordFlowLayout(spacing: 3) {
            ForEach(Array(words.enumerated()), id: \.offset) { pair in
                let selected = session.selectedWord?.segmentIndex == phrase.segmentIndex &&
                    session.selectedWord?.wordIndex == pair.offset
                Button {
                    session.selectWord(pair.element, index: pair.offset, phraseIndex: phrase.segmentIndex)
                } label: {
                    Text(pair.element).font(.system(size: fontSize, weight: .medium))
                        .foregroundStyle(Palette.accent).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 2).padding(.vertical, 6).frame(minHeight: 44)
                        .background(selected ? Palette.selection : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 3).frame(maxWidth: .infinity)
        .background(playing ? Palette.soft : Color.clear, in: RoundedRectangle(cornerRadius: 10))
    }
    private var practicePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Practise selected word").font(.headline).foregroundStyle(Palette.accent)
                Spacer()
                Button { session.clearPractice() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Clear word selection")
            }
            Text(session.selectedWord?.text ?? "").font(.title2.weight(.semibold))
                .foregroundStyle(Palette.accent).frame(maxWidth: .infinity)
            Text(session.practicePhrase ?? "").font(.body).frame(maxWidth: .infinity, alignment: .center)
            Text("Plays the containing pada until individual word timings are available.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Pause for me to repeat", isOn: Binding(get: { session.practiceGap }, set: { session.setPracticeGap($0) }))
                .font(.subheadline).tint(Palette.accent)
        }
        .padding(13).background(Palette.selection, in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct VerseWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Keeps the words of a pada on one centered line if they fit. When wrapping
/// is genuinely necessary, retain as many words as fit rather than stacking
/// every word vertically, and preserve each word's individual tap action.
private struct WordFlowLayout: Layout {
    var spacing: CGFloat = 3

    private struct Row {
        var entries: [(Int, CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var result: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let ideal = subviews[index].sizeThatFits(.unspecified)
            let size = ideal.width > width
                ? subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
                : ideal
            let gap = row.entries.isEmpty ? 0 : spacing
            if !row.entries.isEmpty && row.width + gap + size.width > width + 0.25 {
                result.append(row)
                row = Row()
            }
            row.width += (row.entries.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.entries.append((index, size))
        }
        if !row.entries.isEmpty { result.append(row) }
        return result
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let natural = subviews.reduce(CGFloat(0)) { $0 + $1.sizeThatFits(.unspecified).width }
            + CGFloat(max(0, subviews.count - 1)) * spacing
        let suggested = proposal.width ?? natural
        let width = max(1, suggested.isFinite ? suggested : natural)
        let lines = rows(width: width, subviews: subviews)
        return CGSize(width: width, height: lines.reduce(CGFloat(0)) { $0 + $1.height }
                      + CGFloat(max(0, lines.count - 1)) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: max(1, bounds.width), subviews: subviews) {
            var x = bounds.minX + max(0, (bounds.width - row.width) / 2)
            for (index, size) in row.entries {
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      anchor: .topLeading,
                                      proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }
}

/// Fixed-size timer tile; a ring and colour distinguish the active turn.
private struct LearningControlTile: View {
    let title: String
    let value: String
    var showsChevron = false
    var turnFraction: Double? = nil
    @ScaledMetric(relativeTo: .subheadline) private var dialSize: CGFloat = 38
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 2) {
            // Account for both titles even at enlarged type sizes.
            ZStack {
                Text("Practice time").hidden().accessibilityHidden(true)
                Text("Your turn").hidden().accessibilityHidden(true)
                Text(title)
            }.font(.caption.weight(.medium))
            ZStack {
                if let fraction = turnFraction {
                    Circle().stroke(Palette.accent.opacity(0.18), lineWidth: 2.5)
                        .frame(width: dialSize, height: dialSize)
                    Circle().trim(from: 0, to: CGFloat(fraction))
                        .stroke(Palette.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: dialSize, height: dialSize)
                }
                HStack(spacing: 3) {
                    Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
                    if showsChevron {
                        Image(systemName: "chevron.down").font(.caption2.weight(.medium))
                    }
                }
            }.frame(height: dialSize)
        }
        .foregroundStyle(Palette.accent)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(turnFraction != nil ? Palette.selection : Palette.soft,
                    in: RoundedRectangle(cornerRadius: 10))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: turnFraction != nil)
        .accessibilityElement(children: .combine)
    }
}

@MainActor
private struct LearnerPauseControl: View {
    @ObservedObject var session: LearningSession

    private var countdown: LearnerPauseCountdown? {
        session.isLearnerTurn ? session.learnerCountdown : nil
    }

    private var tile: some View {
        LearningControlTile(title: countdown == nil ? "Practice time" : "Your turn",
                            value: countdown == nil && session.learnerPauseSeconds == 0 ? "Off" :
                                "\(countdown?.displayedSeconds ?? session.learnerPauseSeconds)s",
                            showsChevron: !session.isPlaying && countdown == nil,
                            turnFraction: countdown?.fraction)
    }

    var body: some View {
        Group {
            if session.isPlaying {
                tile
            } else {
                Menu {
                    ForEach(LearnerPauseCountdown.supportedSeconds, id: \.self) { seconds in
                        Button { session.setLearnerPauseSeconds(seconds) } label: {
                            let label = seconds == 0 ? "No pause" : "\(seconds) sec"
                            if seconds == session.learnerPauseSeconds {
                                Label(label, systemImage: "checkmark")
                            } else {
                                Text(label)
                            }
                        }
                    }
                } label: { tile }
                .buttonStyle(.plain)
            }
        }
        .accessibilityLabel(countdown == nil ? "Practice time" : "Your turn to chant")
        .accessibilityValue(countdown == nil ? (session.learnerPauseSeconds == 0 ? "No pause" : "\(session.learnerPauseSeconds) seconds") :
            "\(countdown?.displayedSeconds ?? 0) seconds remaining" + (session.isPlaying ? "" : ", paused"))
        .accessibilityHint(session.isPlaying ? "Pause playback to adjust the duration" : "Choose a pause duration")
    }
}

@MainActor
private struct PlaybackControls: View {
    @ObservedObject var session: LearningSession
    let action: () -> Void
    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 9) {
                Text(formatTime(session.relativePositionMs)).monospacedDigit()
                ProgressView(value: Double(session.relativePositionMs),
                             total: Double(max(1, session.currentClip?.durationMs ?? 1)))
                    .tint(Palette.accent)
                Text(formatTime(session.currentClip?.durationMs ?? 0)).monospacedDigit()
            }.font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 20) {
                Button { session.restart() } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.title2).frame(width: session.page == .learn ? 78 : 44, height: 44)
                }.accessibilityLabel("Restart selection")
                Button(action: action) {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Palette.buttonText)
                        .frame(width: 62, height: 62)
                        .background(Palette.button, in: Circle())
                }
                .accessibilityLabel(session.isPlaying ? "Pause" : "Play")
                if session.page == .chant {
                    Button { session.setChantLoop(!session.chantLoop) } label: {
                        Image(systemName: "repeat").font(.title2)
                            .frame(width: 44, height: 44)
                            .background(session.chantLoop ? Palette.soft : Color.clear, in: RoundedRectangle(cornerRadius: 10))
                    }.accessibilityLabel(session.chantLoop ? "Turn off repeat" : "Repeat selection")
                        .accessibilityAddTraits(session.chantLoop ? .isSelected : [])
                } else {
                    Menu {
                        ForEach([1, 3, 5, 10], id: \.self) { count in
                            Button { session.setRepeat(count) } label: {
                                let label = count == 1 ? "Off (play once)" : "\(count) times"
                                if count == session.repeatCount { Label(label, systemImage: "checkmark") }
                                else { Text(label) }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "repeat").font(.title3.weight(.medium))
                            Text(session.repeatCount == 1 ? "Off" : "\(session.repeatCount)×")
                                .font(.subheadline.weight(.semibold)).monospacedDigit()
                        }
                        .frame(width: 78, height: 44)
                        .foregroundStyle(session.repeatCount == 1 ? Palette.accent : Palette.buttonText)
                        .background(session.repeatCount == 1 ? Palette.soft : Palette.button,
                                    in: RoundedRectangle(cornerRadius: 10))
                    }
                    .accessibilityLabel("Repeat")
                    .accessibilityValue(session.repeatCount == 1 ? "Off, play once" : "\(session.repeatCount) times")
                }
            }.buttonStyle(.plain).foregroundStyle(Palette.accent)
        }.padding(.horizontal, 4)
    }
}

@MainActor
private struct ChantScreen: View {
    @ObservedObject var session: LearningSession
    let importAudio: () -> Void
    @State private var showStart = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            Brand()
            StotraHeading(title: session.stotraTitle)
            Button {
                session.pause()
                showStart = true
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Start at").font(.caption.weight(.medium))
                        Text(session.chantStartLabel).font(.headline)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "square.grid.3x3").font(.title2.weight(.medium))
                }
                .foregroundStyle(Palette.accent)
                .padding(12).frame(minHeight: 44)
                .background(Palette.soft, in: RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose starting sloka, current \(session.chantStartLabel)")

            Text("Tap a sloka to start chanting there.")
                .font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 15) {
                        ForEach(session.chantItems) { item in
                            selectableItem(item).id(item.id)
                        }
                    }.padding(14)
                }
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                .onAppear {
                    if let id = session.chantStartItemID { proxy.scrollTo(id, anchor: .top) }
                }
                .onChange(of: session.page) { _, page in
                    if page == .chant, let id = session.chantStartItemID {
                        proxy.scrollTo(id, anchor: .top)
                    }
                }
                .onChange(of: session.chantStartRevision) { _, _ in
                    if session.page == .chant, let id = session.chantStartItemID {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                            proxy.scrollTo(id, anchor: .top)
                        }
                    }
                }
                .onChange(of: session.activeItemID) { _, new in
                    if session.page == .chant, let id = new {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                            proxy.scrollTo(id, anchor: .top)
                        }
                    }
                }
            }
            if session.hasAudio { PlaybackControls(session: session, action: session.toggleChantPlayback) }
            else { AudioImportNotice(action: importAudio) }
        }
        .padding(16).frame(maxWidth: 740).frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showStart) { startSheet }
    }

    @ViewBuilder
    private func selectableItem(_ item: LearningSection.Item) -> some View {
        if let number = item.printedVerseNumber {
            Button {
                session.startChant(from: number)
            } label: {
                chantItem(item).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Start chanting from sloka \(number)")
        } else if item.kind == "opening" {
            Button {
                session.startChant(from: nil)
            } label: { chantItem(item).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityHint("Start from the beginning")
        } else {
            chantItem(item)
        }
    }

    private func chantItem(_ item: LearningSection.Item) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if let number = item.printedVerseNumber {
                HStack {
                    Text("శ్లోకం \(number)").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Spacer()
                    if number == session.chantStartNumber {
                        Label("Start", systemImage: "play.circle")
                            .font(.caption.weight(.medium)).foregroundStyle(Palette.accent)
                    }
                }
            }
            ForEach(item.phrases) { phrase in
                Text(phrase.text ?? "Opening invocation (audio only)")
                    .font(item.isSloka ? .title2 : .body)
                    .foregroundStyle(item.isSloka ? Palette.accent : .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(5)
                    .background(session.activeSegmentIndex == phrase.segmentIndex ? Palette.soft : Color.clear,
                                in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 7)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func chooseStart(_ number: Int?) {
        showStart = false
        session.startChant(from: number)
    }

    private var startSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Button { chooseStart(nil) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "play.circle")
                            Text("Beginning").font(.headline)
                            Spacer()
                            if session.chantStartNumber == nil { Image(systemName: "checkmark") }
                        }
                        .foregroundStyle(session.chantStartNumber == nil ? Palette.buttonText : Palette.accent)
                        .padding(12).frame(minHeight: 44)
                        .background(session.chantStartNumber == nil ? Palette.button : Palette.soft,
                                    in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(session.chantStartNumber == nil ? .isSelected : [])
                    ForEach(session.groups) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.title).font(.headline).foregroundStyle(Palette.accent)
                            startGrid(group)
                        }
                    }
                    if let omitted = session.section?.omittedPrintedVerses, !omitted.isEmpty {
                        Text("Not in this recording: " + omitted.map(String.init).joined(separator: ", "))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }.padding(20)
            }
            .navigationTitle("Start chanting from")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { showStart = false } }
            }
        }
    }

    private func startGrid(_ group: LearningSection.LearningGroup) -> some View {
        let first = group.printedVerseNumbers.first ?? 1
        let last = group.printedVerseNumbers.last ?? first
        return LazyVGrid(columns: [
            GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 66 : 44, maximum: 80), spacing: 8)
        ], spacing: 8) {
            ForEach(first...last, id: \.self) { number in
                let available = group.printedVerseNumbers.contains(number)
                let selected = available && number == session.chantStartNumber
                Button { chooseStart(number) } label: {
                    Text("\(number)").font(.headline.monospacedDigit())
                        .strikethrough(!available)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Palette.buttonText : (available ? Palette.accent : Color.secondary))
                        .background(selected ? Palette.button : (available ? Palette.soft : Color.secondary.opacity(0.10)),
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel(available ? "Start from sloka \(number)" : "Sloka \(number), unavailable")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

private func sectionLabel(_ section: CandidateSection) -> String {
    "Section " + (section.sectionId.split(separator: "-").last.map(String.init) ?? section.sectionId)
}

private struct AudioReviewSelection: Identifiable {
    let section: CandidateSection
    var id: String { section.sectionId }
}

/// Independent private review player, never using or changing Section 01's
/// player, saved sloka, text or learning preferences.
@MainActor
private final class AdditionalAudioReviewSession: ObservableObject {
    enum Scope: String, CaseIterable, Identifiable {
        case block = "Block", section = "Full section"
        var id: String { rawValue }
    }

    let section: CandidateSection
    @Published private(set) var scope: Scope = .block
    @Published private(set) var selectedIndex = 0
    @Published private(set) var positionMs = 0
    @Published private(set) var hasAudio = false
    @Published private(set) var isPlaying = false
    @Published var loopBlock = false
    @Published var message: String?
    private var player: AVAudioPlayer?

    init(section: CandidateSection) {
        self.section = section
        if let url = try? privateURL(), FileManager.default.fileExists(atPath: url.path) {
            do { try load(Data(contentsOf: url, options: .mappedIfSafe), persist: false) }
            catch { message = error.localizedDescription }
        }
    }

    var selected: CandidateSection.Segment { section.segments[selectedIndex] }
    var startMs: Int { scope == .block ? selected.startMs : 0 }
    var endMs: Int { scope == .block ? selected.endMs : section.audio.decodedEditDurationMs }
    var relativeMs: Int { max(0, min(positionMs - startMs, endMs - startMs)) }

    func select(_ index: Int) {
        guard section.segments.indices.contains(index) else { return }
        pause()
        selectedIndex = index
        scope = .block
        seek(to: selected.startMs)
    }
    func changeScope(_ value: Scope) {
        guard scope != value else { return }
        pause()
        scope = value
        if scope == .section { selectedIndex = 0 }
        seek(to: startMs)
    }
    func restart() {
        pause()
        if scope == .section { selectedIndex = 0 }
        seek(to: startMs)
    }
    func pause() {
        player?.pause()
        isPlaying = false
    }
    private func seek(to ms: Int) {
        positionMs = ms
        player?.currentTime = Double(ms) / 1000
    }
    func toggle() {
        if isPlaying { pause(); return }
        guard hasAudio, let player else {
            message = "Import the exact teacher-only recording first."
            return
        }
        if positionMs < startMs || positionMs >= endMs {
            if scope == .section { selectedIndex = 0 }
            seek(to: startMs)
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            isPlaying = player.play()
            if !isPlaying { message = "Playback could not start." }
        } catch { message = error.localizedDescription }
    }
    func tick() {
        guard isPlaying, let player else { return }
        let ms = Int((player.currentTime * 1000).rounded())
        if ms >= endMs || !player.isPlaying {
            pause()
            seek(to: endMs)
            if scope == .block, loopBlock {
                seek(to: startMs)
                toggle()
            }
            return
        }
        if positionMs != ms { positionMs = ms }
        if scope == .section,
           let current = section.segment(atMs: ms), selectedIndex != current.index {
            selectedIndex = current.index
        }
    }
    private func privateURL() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
                                              in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = base.appendingPathComponent("ChantGuru", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let suffix = section.sectionId.replacingOccurrences(of: "-", with: "")
        return directory.appendingPathComponent("teacher-\(suffix).mp3")
    }
    func importAudio(_ url: URL) {
        pause()
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do { try load(Data(contentsOf: url, options: .mappedIfSafe), persist: true) }
        catch { message = error.localizedDescription }
    }
    private func load(_ data: Data, persist: Bool) throws {
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard data.count == section.audio.byteCount, digest == section.audio.sha256 else {
            throw CandidateError.invalid("Select the exact \(section.audio.assetName) file.")
        }
        let replacement = try AVAudioPlayer(data: data)
        let duration = Int((replacement.duration * 1000).rounded())
        guard abs(duration - section.audio.containerDurationMs) < 250 else {
            throw CandidateError.invalid("Audio duration differs from the candidate catalogue.")
        }
        replacement.prepareToPlay()
        if persist { try data.write(to: privateURL(), options: .atomic) }
        player?.stop()
        player = replacement
        hasAudio = true
        seek(to: startMs)
    }
}

@MainActor
private struct AdditionalAudioReviewScreen: View {
    @StateObject private var review: AdditionalAudioReviewSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var importing = false
    private let clock = Timer.publish(every: 0.025, on: .main, in: .common).autoconnect()

    init(section: CandidateSection) {
        _review = StateObject(wrappedValue: AdditionalAudioReviewSession(section: section))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Vishnu Sahasranamam").font(.headline).foregroundStyle(Palette.accent)
                    Text("Audio only · \(review.section.segmentCount) candidate blocks. Text alignment and listening verification pending.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Surface {
                        VStack(alignment: .leading, spacing: 12) {
                            if !review.hasAudio {
                                AudioImportNotice { importing = true }
                            }
                            Picker("Playback", selection: Binding(
                                get: { review.scope }, set: { review.changeScope($0) })) {
                                ForEach(AdditionalAudioReviewSession.Scope.allCases) { scope in
                                    Text(scope.rawValue).tag(scope)
                                }
                            }.pickerStyle(.segmented)
                            ProgressView(value: Double(review.relativeMs),
                                         total: Double(max(1, review.endMs - review.startMs)))
                            HStack {
                                Text(formatTime(review.relativeMs))
                                Spacer()
                                Text(formatTime(review.endMs - review.startMs))
                            }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            HStack(spacing: 12) {
                                Button { review.restart() } label: {
                                    Image(systemName: "backward.end.fill").frame(minWidth: 44, minHeight: 44)
                                }.accessibilityLabel("Restart")
                                PrimaryAction(title: review.isPlaying ? "Pause" : "Play",
                                              icon: review.isPlaying ? "pause.fill" : "play.fill") {
                                    review.toggle()
                                }.disabled(!review.hasAudio)
                            }
                            if review.scope == .block {
                                Toggle("Loop block", isOn: $review.loopBlock)
                                HStack {
                                    Button { review.select(review.selectedIndex - 1) } label: {
                                        Label("Previous", systemImage: "chevron.left")
                                    }.disabled(review.selectedIndex == 0)
                                    Spacer()
                                    Text("Block \(review.selectedIndex + 1) of \(review.section.segmentCount)")
                                        .font(.caption.monospacedDigit())
                                    Spacer()
                                    Button { review.select(review.selectedIndex + 1) } label: {
                                        Label("Next", systemImage: "chevron.right")
                                    }.disabled(review.selectedIndex + 1 == review.section.segmentCount)
                                }.font(.subheadline)
                            }
                        }
                    }
                    Text("Recitation blocks").font(.headline).foregroundStyle(Palette.accent)
                    LazyVStack(spacing: 6) {
                        ForEach(review.section.segments) { segment in
                            Button { review.select(segment.index) } label: {
                                HStack {
                                    Image(systemName: review.selectedIndex == segment.index ? "waveform.circle.fill" : "waveform")
                                        .frame(width: 28)
                                    Text("Block \(segment.index + 1)").font(.subheadline.weight(.medium))
                                    Spacer()
                                    Text(String(format: "%.2f s", Double(segment.durationMs) / 1000))
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }
                                .foregroundStyle(Palette.accent)
                                .padding(12).frame(minHeight: 44)
                                .background(review.selectedIndex == segment.index ? Palette.soft : Palette.card,
                                            in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(review.selectedIndex == segment.index ? .isSelected : [])
                        }
                    }
                    Text("Private development only · recording distribution rights unverified.")
                        .font(.caption2).foregroundStyle(.secondary)
                }.padding(16).frame(maxWidth: 670).frame(maxWidth: .infinity)
            }
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle(sectionLabel(review.section))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { review.pause(); dismiss() }
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): review.importAudio(url)
            case .failure(let error): review.message = error.localizedDescription
            }
        }
        .alert("Chant Guru", isPresented: Binding(get: { review.message != nil },
                                                set: { if !$0 { review.message = nil } })) {
            Button("OK") { review.message = nil }
        } message: { Text(review.message ?? "") }
        .onReceive(clock) { _ in review.tick() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in review.pause() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { review.pause() } }
        .onDisappear { review.pause() }
    }
}
