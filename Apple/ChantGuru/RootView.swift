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

private struct StotraHeading: View {
    var showSection = true
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Vishnu Sahasranamam")
                .font(.headline.weight(.semibold)).foregroundStyle(Palette.accent)
            if showSection {
                Text("పూర్వపీఠికా · Purva Pithika")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                    ScrollView {
                        readingArea.padding(.bottom, 4)
                    }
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
            StotraHeading(showSection: false)
            groupBand
            navigation
        }
    }

    // No artificial library or empty decorative panel. A real group controls
    // the sloka list; when there is only one group it is a plain title.
    private func wideLayout(width: CGFloat) -> some View {
        VStack(spacing: 13) {
            Brand()
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    StotraHeading(showSection: false)
                    Divider()
                    HStack {
                        Text("Slokas").font(.headline).foregroundStyle(Palette.accent)
                        Spacer()
                        Text("\(session.groupSlokas.count)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 3) {
                                ForEach(session.groupSlokas) { item in
                                    slokaRow(item, compact: true).id(item.id)
                                }
                            }
                        }
                        .onAppear { if let id = session.selectedSloka?.id { proxy.scrollTo(id, anchor: .center) } }
                        .onChange(of: session.selectedSlokaNumber) { _, _ in
                            if let id = session.selectedSloka?.id { proxy.scrollTo(id, anchor: .center) }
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
                    groupBand
                    navigation
                    ScrollView {
                        readingArea.padding(.bottom, 4)
                    }
                    .frame(maxHeight: .infinity)
                    playback
                    DevelopmentNote()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(20).frame(maxWidth: 1260).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var groupBand: some View {
        if session.groups.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(session.groups) { group in
                        let active = session.selectedGroup?.id == group.id
                        Button { session.selectGroup(group) } label: {
                            Text(group.rangeLabel)
                                .font(.subheadline.weight(active ? .semibold : .regular))
                                .padding(.horizontal, 16).frame(minHeight: 44)
                                .foregroundStyle(active ? Palette.buttonText : Palette.accent)
                                .background(active ? Palette.button : Palette.soft, in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain).accessibilityLabel("\(group.title), slokas \(group.rangeLabel)")
                            .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
            }
        }
        if let group = session.selectedGroup {
            HStack(spacing: 5) {
                Text(group.teluguTitle).font(.subheadline.weight(.medium)).foregroundStyle(Palette.accent)
                Spacer(minLength: 4)
                Text("\(group.rangeLabel) · \(group.printedVerseNumbers.count) slokas")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(10).background(Palette.soft, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var readingArea: some View {
        VStack(spacing: 12) {
            if let sloka = session.selectedSloka {
                Surface {
                    VStack(spacing: 8) {
                        ForEach(sloka.phrases) { phrase in phraseLine(phrase) }
                        Text("Tap a word to practise its pada")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if session.selectedWord != nil { practicePanel }
            else if session.learnMode == .guided {
                Text("The teacher chants each pada, then pauses for you to repeat.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if session.selectedSlokaNumber >= 7 {
                Text("Book numbering retained; sloka 6 is absent from this recording.")
                    .font(.caption2).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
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
            Text("Repeat").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Picker("Repeat", selection: Binding(get: { session.repeatCount }, set: { session.setRepeat($0) })) {
                ForEach([1, 3, 5, 10], id: \.self) { Text("\($0)×").tag($0) }
            }.pickerStyle(.segmented)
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
            HStack(spacing: 10) {
                Menu {
                    ForEach([Float(0.5), Float(0.75), Float(1)], id: \.self) { speed in
                        let label = speed == 0.5 ? "0.5×" : speed == 0.75 ? "0.75×" : "1×"
                        Button { session.setSpeed(speed) } label: {
                            if speed == session.speed { Label(label, systemImage: "checkmark") }
                            else { Text(label) }
                        }
                    }
                } label: {
                    compactSetting("Speed", session.speedLabel, icon: "speedometer")
                }
                Menu {
                    ForEach([1, 3, 5, 10], id: \.self) { count in
                        Button { session.setRepeat(count) } label: {
                            if count == session.repeatCount { Label("\(count)×", systemImage: "checkmark") }
                            else { Text("\(count)×") }
                        }
                    }
                } label: {
                    compactSetting("Repeat", "\(session.repeatCount)×", icon: "repeat")
                }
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
                        Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                    }
                    Text("\(session.learningPosition) of \(session.slokas.count) recorded")
                        .font(.caption).foregroundStyle(.secondary)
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
    private func slokaRow(_ item: LearningSection.Item, compact: Bool) -> some View {
        let selected = item.printedVerseNumber == session.selectedSlokaNumber
        return Button {
            if let number = item.printedVerseNumber { session.selectSloka(number) }
            if !compact { showSlokas = false }
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sloka \(item.printedVerseNumber ?? 0)")
                        .font(.subheadline.weight(selected ? .semibold : .regular))
                    Text(item.phrases.first?.text ?? "").font(.caption)
                        .foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if selected { Image(systemName: "checkmark").font(.caption.weight(.medium)) }
            }
            .padding(8).frame(minHeight: 44)
            .foregroundStyle(Palette.accent)
            .background(selected ? Palette.soft : Color.clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
    private var slokaSheet: some View {
        NavigationStack {
            List {
                ForEach(session.groups) { group in
                    Section(group.title) {
                        ForEach(session.slokas.filter { item in
                            guard let number = item.printedVerseNumber else { return false }
                            return group.printedVerseNumbers.contains(number)
                        }) { item in slokaRow(item, compact: false) }
                    }
                }
            }
            .navigationTitle("Choose a sloka").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showSlokas = false } } }
        }
    }
    private func phraseLine(_ phrase: LearningSection.Phrase) -> some View {
        let words = (phrase.text ?? "").split(whereSeparator: \.isWhitespace).map(String.init)
        let playing = session.activeSegmentIndex == phrase.segmentIndex
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 3) { wordButtons(words, phrase: phrase) }
            VStack(spacing: 3) { wordButtons(words, phrase: phrase) }
        }
        .padding(.vertical, 3).frame(maxWidth: .infinity)
        .background(playing ? Palette.soft : Color.clear, in: RoundedRectangle(cornerRadius: 10))
    }
    @ViewBuilder
    private func wordButtons(_ words: [String], phrase: LearningSection.Phrase) -> some View {
        ForEach(Array(words.enumerated()), id: \.offset) { pair in
            let selected = session.selectedWord?.segmentIndex == phrase.segmentIndex &&
                session.selectedWord?.wordIndex == pair.offset
            Button {
                session.selectWord(pair.element, index: pair.offset, phraseIndex: phrase.segmentIndex)
            } label: {
                Text(pair.element).font(.system(size: verseFontSize * (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize ? 1.24 : 1), weight: .medium))
                    .foregroundStyle(Palette.accent).multilineTextAlignment(.center)
                    .padding(.horizontal, 3).padding(.vertical, 6).frame(minHeight: 44)
                    .background(selected ? Palette.selection : Color.clear, in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        }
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
                        .font(.title2).frame(width: 44, height: 44)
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
                    // The third position stays empty rather than adding a second redundant mode control.
                    Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
                }
            }.buttonStyle(.plain).foregroundStyle(Palette.accent)
            if session.isLearnerTurn {
                Text("Your turn · repeat the pada")
                    .font(.subheadline.weight(.medium)).foregroundStyle(Palette.accent)
                    .accessibilityLabel("Your turn to chant")
            }
        }.padding(.horizontal, 4)
    }
}

@MainActor
private struct ChantScreen: View {
    @ObservedObject var session: LearningSession
    let importAudio: () -> Void
    @State private var showRange = false
    var body: some View {
        VStack(spacing: 12) {
            Brand()
            StotraHeading()
            Button {
                session.pause()
                showRange = true
            } label: {
                HStack {
                    Image(systemName: "list.bullet.rectangle").font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.chantLabel).font(.headline)
                        Text("\(session.chantSlokaCount) slokas selected").font(.caption)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.subheadline)
                }
                .foregroundStyle(Palette.accent)
                .padding(13).background(Palette.soft, in: RoundedRectangle(cornerRadius: 13))
            }.buttonStyle(.plain)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(session.chantItems) { item in
                            chantItem(item).id(item.id)
                        }
                    }.padding(14)
                }
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                .onChange(of: session.activeItemID) { _, new in
                    if let id = new { withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .top) } }
                }
                .onChange(of: session.chantItems.map(\.id)) { _, ids in
                    if let id = ids.first { proxy.scrollTo(id, anchor: .top) }
                }
            }
            if session.hasAudio { PlaybackControls(session: session, action: session.toggleChantPlayback) }
            else { AudioImportNotice(action: importAudio) }
            Text("Pada highlighting · printed sloka 6 omitted")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(16).frame(maxWidth: 740).frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showRange) { rangeSheet }
    }
    private func chantItem(_ item: LearningSection.Item) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if let number = item.printedVerseNumber {
                Text("శ్లోకం \(number)").font(.caption.weight(.medium)).foregroundStyle(.secondary)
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
    private var rangeSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("What to chant", selection: Binding(get: { session.chantMode }, set: { session.setChantMode($0) })) {
                        ForEach(LearningSession.ChantMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                    }.pickerStyle(.inline)
                }
                if session.chantMode == .single {
                    Section("Sloka") {
                        Picker("Number", selection: Binding(get: { session.chantSingle }, set: { session.setChantSingle($0) })) {
                            ForEach(session.printedNumbers, id: \.self) { Text("Sloka \($0)").tag($0) }
                        }
                    }
                } else if session.chantMode == .range {
                    Section("Printed sloka numbers") {
                        Picker("From", selection: Binding(get: { session.chantFrom }, set: { session.setChantFrom($0) })) {
                            ForEach(session.printedNumbers, id: \.self) { Text("\($0)").tag($0) }
                        }
                        Picker("To", selection: Binding(get: { session.chantTo }, set: { session.setChantTo($0) })) {
                            ForEach(session.printedNumbers.filter { $0 >= session.chantFrom }, id: \.self) { Text("\($0)").tag($0) }
                        }
                    }
                }
                Section { Text("\(session.chantSlokaCount) slokas · \(formatTime(session.chantClip?.durationMs ?? 0))") }
                Section { Text("Printed sloka 6 is not in the recording. All slokas includes the opening invocation and speaker introductions.") }
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle("Choose chant range")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRange = false } } }
        }
    }
}
