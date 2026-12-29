import SwiftUI
import UIKit
import UniformTypeIdentifiers
import AVFoundation
import ChantGuruCore
import Combine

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
                case .learn: LearnScreen(session: session, importAudio: { importing = true }).id(session.current?.id)
                case .chant: ChantScreen(session: session, importAudio: { importing = true }).id(session.current?.id)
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
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Brand()
                Text(session.stotraTitle).font(.title2.bold()).foregroundStyle(Palette.accent)
                Text("9 sections · Main slokas 1–50").font(.subheadline).foregroundStyle(.secondary)
                ForEach(session.course) { entry in
                    let selected = session.current?.id == entry.id
                    Button { session.chooseSection(entry) } label: {
                        Surface {
                            HStack(spacing: 12) {
                                Text(entry.number).font(.headline.monospacedDigit())
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(selected ? Palette.buttonText : Palette.accent)
                                    .background(selected ? Palette.button : Palette.soft, in: Circle())
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(entry.text.title).font(.headline).foregroundStyle(Palette.accent)
                                    Text("\(entry.audio.segmentCount) phrases · \(formatTime(entry.audio.audio.decodedEditDurationMs))")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                    if selected {
                                        Text("Continue · " + entry.text.label(session.savedNumber(entry)))
                                            .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                                    }
                                }
                                Spacer(minLength: 2)
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
                DevelopmentNote()
            }.padding(16).frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
    }
}

@MainActor
private struct SectionMenu: View {
    @ObservedObject var session: LearningSession
    var body: some View {
        Menu {
            ForEach(session.course) { entry in
                Button { session.chooseSection(entry, page: session.page) } label: {
                    if entry.id == session.current?.id { Label(entry.heading, systemImage: "checkmark") }
                    else { Text(entry.heading) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(session.stotraTitle).font(.caption).foregroundStyle(.secondary)
                    StotraHeading(title: session.sectionTitle)
                }
                Image(systemName: "chevron.down").font(.caption.bold())
            }.foregroundStyle(Palette.accent).frame(minHeight: 36)
        }
        .accessibilityLabel("Choose section, " + session.sectionTitle)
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
        Text("Private development · Phrase playback only. Individual word timings and audio release rights pending.")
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
            SectionMenu(session: session)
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
                    SectionMenu(session: session)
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
                            HStack(alignment: .center, spacing: 3) {
                                if session.current?.number != "01" && session.hasAudio {
                                    Button { session.playPhrase(phrase) } label: {
                                        Image(systemName: "play.circle").font(.title3)
                                            .foregroundStyle(Palette.accent).frame(width: 44, height: 44)
                                    }.buttonStyle(.plain)
                                    .accessibilityLabel("Play phrase " + String(phrase.segmentIndex + 1))
                                }
                                phraseLine(phrase, fontSize: size)
                            }.id(phrase.segmentIndex)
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
            let control: CGFloat = session.current?.number != "01" && session.hasAudio ? 47 : 0
            if widest + control + 5 <= verseAvailableWidth { return size }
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
                            Text(session.modeTitle(mode)).font(.subheadline.weight(active ? .semibold : .regular))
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
                    ForEach(LearningSession.LearnMode.allCases) { mode in Text(session.modeTitle(mode)).tag(mode) }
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
            navButton("chevron.left", "Previous lesson", disabled: !session.canGoBack) { session.moveSloka(-1) }
            Spacer(minLength: 0)
            Button {
                session.pause(); showSlokas = true
            } label: {
                VStack(spacing: 2) {
                    HStack(spacing: 5) {
                        Text(session.label(session.selectedSlokaNumber)).font(.title2.weight(.semibold))
                        Image(systemName: "square.grid.3x3").font(.subheadline.weight(.medium))
                    }
                }
                .frame(minHeight: 44)
                .foregroundStyle(Palette.accent)
            }.buttonStyle(.plain).accessibilityLabel("Choose lesson, " + session.label(session.selectedSlokaNumber))
            Spacer(minLength: 0)
            navButton("chevron.right", "Next lesson", disabled: !session.canGoForward) { session.moveSloka(1) }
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
        let first = session.printedNumbers.first ?? 1
        let last = session.printedNumbers.last ?? first
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 66 : 44, maximum: 80), spacing: 8)],
                         spacing: 8) {
            ForEach(first...last, id: \.self) { number in
                let available = session.printedNumbers.contains(number)
                let selected = available && number == session.selectedSlokaNumber
                Button {
                    session.selectSloka(number)
                    if dismiss { showSlokas = false }
                } label: {
                    Text(number == 0 ? "Om" : String(number)).font(.headline.monospacedDigit())
                        .strikethrough(!available)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Palette.buttonText : (available ? Palette.accent : Color.secondary))
                        .background(selected ? Palette.button : (available ? Palette.soft : Color.secondary.opacity(0.10)),
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel(available ? session.label(number) : session.label(number) + ", unavailable")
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
            .navigationTitle(session.isPassage ? "Choose a part" : "Choose a sloka").navigationBarTitleDisplayMode(.inline)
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
                Text(session.selectedWord?.wordIndex == -1 ? "Practise phrase" : "Practise selected word").font(.headline).foregroundStyle(Palette.accent)
                Spacer()
                Button { session.clearPractice() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Clear selection")
            }
            if session.selectedWord?.wordIndex != -1 {
                Text(session.selectedWord?.text ?? "").font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.accent).frame(maxWidth: .infinity)
                Text(session.practicePhrase ?? "").font(.body).frame(maxWidth: .infinity, alignment: .center)
                Text("Plays the containing phrase. Individual word timings are unavailable.")
                    .font(.caption).foregroundStyle(.secondary)
            }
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
            SectionMenu(session: session)
            Button {
                session.pause()
                showStart = true
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Start at").font(.caption.weight(.medium))
                        Text(session.chantStartLabel).font(.headline)
                        if session.continueChant { Text("Through Section 09").font(.caption) }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "square.grid.3x3").font(.title2.weight(.medium))
                }
                .foregroundStyle(Palette.accent)
                .padding(12).frame(minHeight: 44)
                .background(Palette.soft, in: RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose starting point, current \(session.chantStartLabel)")

            Text("Tap a passage to start there.")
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
        if let number = session.section?.key(for: item) {
            Button {
                session.startChant(from: number)
            } label: {
                chantItem(item).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Start chanting from " + session.label(number))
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
            if let number = session.section?.key(for: item) {
                HStack {
                    Text(item.isSloka ? "శ్లోకం \(number)" : session.label(number)).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Spacer()
                    if number == session.chantStartNumber {
                        Label("Start", systemImage: "play.circle")
                            .font(.caption.weight(.medium)).foregroundStyle(Palette.accent)
                    }
                }
            }
            ForEach(item.phrases) { phrase in
                Text(phrase.text ?? "Opening invocation (audio only)")
                    .font((item.isSloka || session.isPassage) ? .title2 : .body)
                    .foregroundStyle((item.isSloka || session.isPassage) ? Palette.accent : .secondary)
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
                    Toggle("Continue through Section 09", isOn: $session.continueChant)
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
        let first = session.printedNumbers.first ?? 1
        let last = session.printedNumbers.last ?? first
        return LazyVGrid(columns: [
            GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 66 : 44, maximum: 80), spacing: 8)
        ], spacing: 8) {
            ForEach(first...last, id: \.self) { number in
                let available = session.printedNumbers.contains(number)
                let selected = available && number == session.chantStartNumber
                Button { chooseStart(number) } label: {
                    Text(number == 0 ? "Om" : String(number)).font(.headline.monospacedDigit())
                        .strikethrough(!available)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Palette.buttonText : (available ? Palette.accent : Color.secondary))
                        .background(selected ? Palette.button : (available ? Palette.soft : Color.secondary.opacity(0.10)),
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel(available ? "Start from " + session.label(number) : session.label(number) + ", unavailable")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
