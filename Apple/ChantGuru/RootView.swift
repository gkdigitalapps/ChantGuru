import SwiftUI
import UIKit
import UniformTypeIdentifiers
import AVFoundation
import ChantGuruCore
import Combine

private enum Palette {
    static let speaker = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(red: 0.88, green: 0.72, blue: 0.43, alpha: 1)
            : UIColor(red: 0.545, green: 0.396, blue: 0.188, alpha: 1)
    })

    static let paper = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.075, green: 0.11, blue: 0.09, alpha: 1) : UIColor(red: 0.973, green: 0.961, blue: 0.929, alpha: 1)
    })
    static let outline = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? UIColor(red: 0.65, green: 0.52, blue: 0.30, alpha: 0.88) : UIColor(red: 0.78, green: 0.65, blue: 0.40, alpha: 0.85)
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
    #if DEBUG
    @AppStorage("chantguru.developer.showWordIDs") private var showWordIDs = false
    #else
    @State private var showWordIDs = false
    #endif
    private let clock = Timer.publish(every: 0.025, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $session.page) {
            ForEach(LearningSession.Page.allCases) { page in
                NavigationStack {
                    screen(page)
                        .toolbar(.hidden, for: .navigationBar)
                }
                .tabItem { Label(page == .catalogue ? "Library" : page.rawValue, systemImage: page.icon) }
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
                case .catalogue: CatalogueScreen(session: session, showWordIDs: $showWordIDs)
                case .learn: LearnScreen(session: session, importAudio: { importing = true }, showWordIDs: showWordIDs).id(session.current?.id)
                case .chant: ChantScreen(session: session, importAudio: { importing = true }, showWordIDs: showWordIDs).id(session.current?.id)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.paper.ignoresSafeArea())
    }
}

private struct Surface<Content: View>: View {
    let content: Content
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    init(horizontalPadding: CGFloat = 16, verticalPadding: CGFloat = 16,
         @ViewBuilder content: () -> Content) {
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.content = content()
    }
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.outline, lineWidth: 1.1) }
    }
}

/// An original, scalable lamp-and-book mark. The warm flame represents
/// learning; the open book is the text being practised.
private struct ChantGuruMark: View {
    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                Circle().fill(Color(red: 0.125, green: 0.30, blue: 0.24))
                Circle().strokeBorder(Color(red: 0.82, green: 0.68, blue: 0.40).opacity(0.65), lineWidth: 1)
                Path { p in
                    p.move(to: CGPoint(x: size * 0.50, y: size * 0.76))
                    p.addQuadCurve(to: CGPoint(x: size * 0.22, y: size * 0.60),
                                   control: CGPoint(x: size * 0.38, y: size * 0.60))
                    p.addLine(to: CGPoint(x: size * 0.22, y: size * 0.70))
                    p.addQuadCurve(to: CGPoint(x: size * 0.50, y: size * 0.84),
                                   control: CGPoint(x: size * 0.38, y: size * 0.70))
                    p.addQuadCurve(to: CGPoint(x: size * 0.78, y: size * 0.70),
                                   control: CGPoint(x: size * 0.62, y: size * 0.70))
                    p.addLine(to: CGPoint(x: size * 0.78, y: size * 0.60))
                    p.addQuadCurve(to: CGPoint(x: size * 0.50, y: size * 0.76),
                                   control: CGPoint(x: size * 0.62, y: size * 0.60))
                    p.closeSubpath()
                }
                .fill(Color(red: 0.98, green: 0.94, blue: 0.84))
                Path { p in
                    p.move(to: CGPoint(x: size * 0.51, y: size * 0.15))
                    p.addQuadCurve(to: CGPoint(x: size * 0.36, y: size * 0.44),
                                   control: CGPoint(x: size * 0.36, y: size * 0.32))
                    p.addQuadCurve(to: CGPoint(x: size * 0.50, y: size * 0.58),
                                   control: CGPoint(x: size * 0.35, y: size * 0.58))
                    p.addQuadCurve(to: CGPoint(x: size * 0.64, y: size * 0.44),
                                   control: CGPoint(x: size * 0.65, y: size * 0.58))
                    p.addQuadCurve(to: CGPoint(x: size * 0.51, y: size * 0.15),
                                   control: CGPoint(x: size * 0.65, y: size * 0.32))
                    p.closeSubpath()
                }
                .fill(Color(red: 0.95, green: 0.75, blue: 0.37))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct Brand: View {
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 25
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12
    var body: some View {
        HStack(spacing: 10) {
            ChantGuruMark().frame(width: 46, height: 46)
            VStack(alignment: .center, spacing: 1) {
                Text("స్తోత్ర సాధన")
                    .font(TeluguTypography.font(size: titleSize, bold: true))
                    .foregroundStyle(Palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Chant Guru")
                    .font(.system(size: subtitleSize, weight: .medium, design: .serif))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .overlay {
            RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.outline, lineWidth: 1.1)
        }
        .accessibilityElement(children: .combine)
    }
}

private func isReadingHeading(_ text: String) -> Bool {
    let trim = CharacterSet.whitespacesAndNewlines
        .union(.punctuationCharacters)
        .union(CharacterSet(charactersIn: "।॥"))
    let clean = text.trimmingCharacters(in: trim)
    return clean == "ధ్యానమ్" || clean.hasSuffix("వాచ")
}

/// Use the native Telugu font where available, and the system's fallback
/// otherwise. Use the same underlying font for fitting and display.
private enum TeluguTypography {
    static func native(size: CGFloat, bold: Bool = false) -> UIFont? {
        UIFont(name: bold ? "TeluguSangamMN-Bold" : "TeluguSangamMN", size: size)
    }
    static func font(size: CGFloat, bold: Bool = false) -> Font {
        if let typeface = native(size: size, bold: bold) {
            return .custom(typeface.fontName, fixedSize: size)
        }
        return .system(size: size, weight: bold ? .semibold : .medium)
    }
    static func measurementFont(size: CGFloat) -> UIFont {
        native(size: size) ?? UIFont.systemFont(ofSize: size, weight: .medium)
    }
}

/// An original devotional portrait of Vishnu in Abhaya Mudra.
private struct StotraPortrait: View {
    var size: CGFloat = 52
    private static let vishnuImage: UIImage? = {
        let encoded = """
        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
        """
        guard let bytes = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters) else { return nil }
        return UIImage(data: bytes)
    }()

    var body: some View {
        Group {
            if let portrait = Self.vishnuImage {
                Image(uiImage: portrait).resizable().scaledToFit()
            } else {
                Image(systemName: "book.fill")
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Palette.soft)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.outline, lineWidth: 0.9) }
        .accessibilityHidden(true)
    }
}

/// The catalogue contains stotras, not the recording sections inside them.
@MainActor
private struct CatalogueScreen: View {
    @ObservedObject var session: LearningSession
    @Binding var showWordIDs: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Brand()

                ForEach(session.libraryChants) { chant in
                    Surface {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                StotraPortrait(size: 46)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(chant.teluguTitle)
                                        .font(TeluguTypography.font(
                                            size: 19, bold: true))
                                        .foregroundStyle(Palette.accent)

                                    Text(chant.title)
                                        .font(.headline)
                                        .foregroundStyle(Palette.accent)

                                    Text(chant.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .fixedSize(horizontal: false, vertical: true)

                                Spacer(minLength: 0)
                            }

                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 10) {
                                    learnButton(chant.id)
                                    chantButton(chant.id)
                                }

                                VStack(spacing: 10) {
                                    learnButton(chant.id)
                                    chantButton(chant.id)
                                }
                            }
                        }
                    }
                }

                #if DEBUG
                Surface {
                    VStack(alignment: .leading, spacing: 7) {
                        Toggle("Developer review", isOn: $showWordIDs)
                            .font(.headline)
                            .tint(Palette.accent)

                        Text("Show stable word IDs in Learn and Chant Along.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                #endif
            }
            .padding(16)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
    }

    private func learnButton(_ id: String) -> some View {
        PrimaryAction(title: "Learn", icon: "book") {
            session.openStotra(id, page: .learn)
        }
    }

    private func chantButton(_ id: String) -> some View {
        Button {
            session.openStotra(id, page: .chant)
        } label: {
            Label("Chant Along", systemImage: "headphones")
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Palette.accent)
                .overlay {
                    RoundedRectangle(cornerRadius: 13)
                        .strokeBorder(Palette.outline, lineWidth: 1.1)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct StotraHeading: View {
    let title: String
    var isLibrary = false
    var body: some View {
        HStack(spacing: 8) {
            Group {
                if isLibrary {
                    Image(systemName: "books.vertical")
                        .font(.system(size: 23))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 46, height: 46)
                } else {
                    StotraPortrait(size: 46)
                }
            }
            .accessibilityHidden(true)
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(Palette.accent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityAddTraits(.isHeader)
            // Mirror the portrait's width to centre the title on the screen.
            Color.clear.frame(width: 46, height: 1).accessibilityHidden(true)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.outline, lineWidth: 1.1) }
    }
}

/// One calendar covers the whole stotra. Section identifiers disambiguate
/// equal printed numbers in preliminary, main and concluding verses.
@MainActor
private struct StotraCalendar: View {
    @ObservedObject var session: LearningSession
    var chanting = false
    let choose: (CourseSection, Int?) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    ForEach(session.course) { entry in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(entry.heading)
                                .font(.headline).foregroundStyle(Palette.accent)
                                .accessibilityAddTraits(.isHeader)
                            if chanting {
                                let selected = session.current?.id == entry.id && session.chantStartNumber == nil
                                Button { choose(entry, nil) } label: {
                                    HStack {
                                        Image(systemName: "play.circle")
                                        Text("Beginning of section")
                                        Spacer()
                                        if selected { Image(systemName: "checkmark") }
                                    }
                                    .font(.subheadline.weight(.medium))
                                    .padding(10).frame(minHeight: 44)
                                    .foregroundStyle(selected ? Palette.buttonText : Palette.accent)
                                    .background(selected ? Palette.button : Palette.soft,
                                                in: RoundedRectangle(cornerRadius: 9))
                                }.buttonStyle(.plain)
                                 .accessibilityAddTraits(selected ? .isSelected : [])
                            }
                            if !chanting {
                                unnumberedLessons(entry)
                            }
                            grid(entry)
                            if !entry.text.omittedPrintedVerses.isEmpty {
                                Text("Not in this recording: " + entry.text.omittedPrintedVerses.map(String.init).joined(separator: ", "))
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }.id(entry.id)
                    }
                }.padding(16)
            }
            .onAppear {
                if let id = session.current?.id { proxy.scrollTo(id, anchor: .top) }
            }
        }
    }

    @ViewBuilder
    private func unnumberedLessons(_ entry: CourseSection) -> some View {
        let extras = entry.text.lessonNumbers.filter { $0 < 0 }
        if !extras.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Invocations and introductions")
                    .font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                ForEach(extras, id: \.self) { number in
                    let selected = session.current?.id == entry.id && session.selectedSlokaNumber == number
                    Button { choose(entry, number) } label: {
                        HStack {
                            Text(entry.text.label(number))
                                .multilineTextAlignment(.leading)
                            Spacer()
                            if selected { Image(systemName: "checkmark") }
                        }
                        .font(.subheadline.weight(.medium))
                        .padding(10).frame(minHeight: 44)
                        .foregroundStyle(selected ? Palette.buttonText : Palette.accent)
                        .background(selected ? Palette.button : Palette.soft,
                                    in: RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private func grid(_ entry: CourseSection) -> some View {
        let numbers = entry.text.lessonNumbers.filter { $0 >= 0 }
        let first = numbers.min() ?? 1
        let last = numbers.max() ?? first
        return LazyVGrid(columns: [
            GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 66 : 44, maximum: 80), spacing: 8)
        ], spacing: 8) {
            ForEach(first...last, id: \.self) { number in
                let available = numbers.contains(number)
                let selected = available && session.current?.id == entry.id &&
                    (chanting ? session.chantStartNumber == number : session.selectedSlokaNumber == number)
                Button { choose(entry, number) } label: {
                    Text(number == 0 ? "Om" : (entry.id == "section-20" && number >= 34 ? "K\(number - 33)" : String(number)))
                        .font(.headline.monospacedDigit())
                        .strikethrough(!available)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Palette.buttonText : (available ? Palette.accent : Color.secondary))
                        .background(selected ? Palette.button : (available ? Palette.soft : Color.secondary.opacity(0.10)),
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel("Section " + entry.number + ", " + entry.text.label(number) + (available ? "" : ", unavailable"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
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
    let showWordIDs: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ScaledMetric(relativeTo: .title2) private var accessibleVerseFont: CGFloat = 26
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
                        readingArea()
                        compactPlayback
                        compactControls
                        DevelopmentNote()
                    }
                    .padding(16).padding(.bottom, 12).frame(maxWidth: 670).frame(maxWidth: .infinity)
                }
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    compactHeader
                    scrollReading
                    compactPlayback
                    compactControls.padding(.top, 5)
                }
                .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 38)
                .frame(maxWidth: 670).frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $showSlokas) { slokaSheet }
    }

    private var compactHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 12) {
                Brand()
                StotraHeading(title: session.stotraTitle)
            }
            navigation
            if showWordIDs { LearnReviewHeading(session: session) }
        }
    }

    // The wide workspace retains its useful selection sidebar; the selector
    // is a calendar grid instead of a long list, and the reading area is clear.
    private func wideLayout(width: CGFloat) -> some View {
        VStack(spacing: 13) {
            Brand()
            StotraHeading(title: session.stotraTitle)
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Select sloka").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                    Divider()
                    StotraCalendar(session: session) { entry, number in
                        chooseLesson(entry, number)
                    }
                    .frame(maxHeight: .infinity)
                    Divider()
                    sidebarControls
                }
                .padding(14)
                .frame(width: min(300, max(232, width * 0.285)))
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.outline, lineWidth: 1.1) }
                VStack(alignment: .leading, spacing: 12) {
                    navigation
                    if showWordIDs { LearnReviewHeading(session: session) }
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
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView {
                    readingArea(minimumHeight: max(0, viewport.size.height - 8))
                        .padding(.vertical, 2)
                        .frame(minHeight: viewport.size.height, alignment: .center)
                }
                .onChange(of: session.selectedSlokaNumber) { _, _ in
                    // The complete verse fits when possible; keep the active
                    // line reachable for a longer passage.
                    if let index = session.selectedSloka?.phrases.first?.segmentIndex {
                        proxy.scrollTo(WordScrollAnchor(segmentIndex: index, wordIndex: 0))
                    }
                }
                .onChange(of: session.activeSegmentIndex) { _, index in
                    guard session.page == .learn, session.selectedWord == nil, let index else { return }
                    if let phrase = session.selectedSloka?.phrases.first(where: { $0.segmentIndex == index }),
                       let word = BookWord.visualRows(in: [phrase]).last?.last {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            proxy.scrollTo(WordScrollAnchor(segmentIndex: index, wordIndex: word.wordIndex,
                                                            fragmentIndex: word.fragmentIndex))
                        }
                    }
                }
                .onChange(of: session.selectedWord?.segmentIndex) { _, index in
                    guard let index,
                          let phrase = session.selectedSloka?.phrases.first(where: { $0.segmentIndex == index }),
                          let word = BookWord.visualRows(in: [phrase]).last?.last else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                        proxy.scrollTo(WordScrollAnchor(segmentIndex: index, wordIndex: word.wordIndex,
                                                            fragmentIndex: word.fragmentIndex))
                    }
                }
            }
        }
    }

    private func readingArea(minimumHeight: CGFloat = 0) -> some View {
        VStack(spacing: 8) {
            if let sloka = session.selectedSloka {
                Surface(horizontalPadding: 10, verticalPadding: 8) {
                    VStack(spacing: 2) {
                        let rowHeight = compactRowHeight(for: sloka)
                        VStack(spacing: rowHeight < 44 ? 2 : 3) {
                            let bodySize = fittedLessonFont(for: sloka, rowHeight: rowHeight)
                            ForEach(Array(sloka.learnDisplayLines.enumerated()), id: \.offset) { entry in
                                let line = entry.element
                                let size = fittedVerseFont(for: line, bodySize: bodySize, compact: rowHeight < 44)
                                if line.count == 1, let phrase = line.first, phrase.text == nil {
                                    Button { session.playPhrase(phrase) } label: {
                                        VStack(spacing: 6) {
                                            Text("Opening invocation")
                                                .font(.headline).foregroundStyle(Palette.accent)
                                            Text("Text pending")
                                                .font(.subheadline).foregroundStyle(.secondary)
                                            if showWordIDs, let catalogue = session.catalogue,
                                               catalogue.segments.indices.contains(phrase.segmentIndex) {
                                                Text(catalogue.segments[phrase.segmentIndex].segmentId.uppercased())
                                                    .font(.caption.monospaced())
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!session.hasAudio)
                                    .accessibilityHint("Plays the opening audio")
                                    .id(WordScrollAnchor(segmentIndex: phrase.segmentIndex, wordIndex: 0))
                                } else {
                                    bookLine(line, fontSize: size, rowHeight: rowHeight)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        // Reclaim the idle footer space; a selected pada or repeat
                        // still shows its existing controls, with their full tap targets.
                        if session.selectedWord != nil || session.repeatCount > 1 {
                            verseFooter
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: max(0, minimumHeight - 16), alignment: .top)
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
        }
    }

    // Keep the standard 44-point tap row on ordinary lessons and for
    // accessibility text. Dense passages may use a compact row instead of
    // hiding the final padas below the playback controls. Scrolling remains.
    private func compactRowHeight(for sloka: LearningSection.Item) -> CGFloat {
        guard !dynamicTypeSize.isAccessibilitySize, horizontalSizeClass != .regular else { return 44 }
        if session.section?.sectionId == "section-03", sloka.phrases.count > 4 { return 32 }
        if sloka.learnDisplayLines.count >= 6 { return 38 }
        return 44
    }

    // Fit the longest printed line; retain a readable fallback with wrapping.
    private func isIntroLine(_ line: [LearningSection.Phrase]) -> Bool {
        guard line.count == 1, let text = line.first?.text else { return false }
        return isReadingHeading(text) || text == "ఓం నమో భగవతే వాసుదేవాయ" || text == "ఓం"
    }

    private func fittedLessonFont(for sloka: LearningSection.Item, rowHeight: CGFloat) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize { return accessibleVerseFont }
        // Use the calmer, readable phone size from the approved reference.
        // Keep iPad and accessibility typography, and retain width fitting.
        let normalBase: CGFloat = horizontalSizeClass == .regular ? 40 : 26
        let automaticBase: CGFloat = rowHeight <= 32 ? 24 : (rowHeight < 44 ? 26 : normalBase)
        // Page-specific developer choices are a maximum, not forced clipping.
        // Width fitting, accessibility sizes and iPad remain available.
        let base: CGFloat
        if horizontalSizeClass != .regular, let points = session.effectiveLearnReviewFont(for: sloka) {
            base = points == 0 ? automaticBase : CGFloat(points)
        } else {
            base = automaticBase
        }
        let bodyLines = sloka.learnDisplayLines.filter { !isIntroLine($0) }
        let fitted = fittedBookFont(lines: bodyLines, base: base, width: verseAvailableWidth,
                                    allowShrink: true, minimumWordWidth: showWordIDs ? 26 : 0)
        // For an unusually long line, allow a local reduction rather than
        // forcing every other line in the lesson to be unnecessarily small.
        let minimumBody: CGFloat = rowHeight < 44 ? 20 : (horizontalSizeClass == .regular ? 30 : 24)
        return max(fitted, min(base, minimumBody))
    }

    private func fittedVerseFont(for line: [LearningSection.Phrase], bodySize: CGFloat, compact: Bool) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize { return bodySize }
        let preferred: CGFloat = isIntroLine(line) ? min(bodySize, 25) : bodySize
        let fitted = fittedBookFont(lines: [line], base: preferred, width: verseAvailableWidth,
                                    allowShrink: true, minimumWordWidth: showWordIDs ? 26 : 0)
        // The explicitly split Mantra Viniyoga compound may use the normal
        // fitter's 17-point floor to keep Asya with the first half on a phone.
        let minimum: CGFloat = BookWord.visualRows(in: line).count > 1 ? 17 : (compact ? 18 : 20)
        return max(fitted, min(preferred, minimum))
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
            compactPracticeTime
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
                    .disabled(session.selectedWord != nil)
            }
        }
    }

    // Keep the primary transport together; repeat remains next to the timeline.
    private var compactPlayback: some View {
        Group {
            if session.hasAudio {
                VStack(spacing: 5) {
                    HStack(spacing: 8) {
                        HStack(spacing: 7) {
                            Text(formatTime(session.relativePositionMs)).monospacedDigit()
                            ProgressView(value: Double(session.relativePositionMs),
                                         total: Double(max(1, session.currentClip?.durationMs ?? 1)))
                                .tint(Palette.accent)
                            Text(formatTime(session.currentClip?.durationMs ?? 0)).monospacedDigit()
                        }
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                        compactRepeatMenu
                    }
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(spacing: 6) {
                            compactPlayButton
                            speedMenu(stacked: true)
                            compactPracticeTime
                        }
                    } else {
                        HStack(spacing: 8) {
                            speedMenu(stacked: true)
                                .frame(maxWidth: .infinity)
                            compactPlayButton
                                .fixedSize()
                            compactPracticeTime
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            } else {
                AudioImportNotice(action: importAudio)
            }
        }
    }

    private var compactPlayButton: some View {
        Button(action: session.toggleLearnPlayback) {
            Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.buttonText)
                .frame(width: 50, height: 50)
                .background(Palette.button, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(session.isPlaying ? "Pause" : "Play")
    }

    @ViewBuilder
    private var compactPracticeTime: some View {
        if session.usesLearnerPause {
            LearnerPauseControl(session: session)
        } else {
            LearningControlTile(title: "Practice time", value: "Off")
                .opacity(0.65)
                .accessibilityLabel("Practice time off for this mode")
        }
    }

    private var compactRepeatMenu: some View {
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
                Image(systemName: "repeat").font(.subheadline.weight(.medium))
                Text(session.repeatCount == 1 ? "Off" : "\(session.repeatCount)×")
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            .padding(.horizontal, 8)
            .frame(minWidth: 58, minHeight: 44)
            .foregroundStyle(session.repeatCount == 1 ? Palette.accent : Palette.buttonText)
            .background(session.repeatCount == 1 ? Palette.soft : Palette.button,
                        in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Repeat")
        .accessibilityValue(session.repeatCount == 1 ? "Off, play once" : "\(session.repeatCount) times")
    }

    private var compactControls: some View {
        Picker("Learning mode", selection: Binding(get: { session.learnMode }, set: { session.setLearnMode($0) })) {
            ForEach(LearningSession.LearnMode.allCases) { mode in Text(session.modeTitle(mode)).tag(mode) }
        }
        .pickerStyle(.segmented)
        .disabled(session.selectedWord != nil)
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
            navigationPicker
            Spacer(minLength: 0)
            navButton("chevron.right", "Next lesson", disabled: !session.canGoForward) { session.moveSloka(1) }
        }
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.outline, lineWidth: 1.1) }
    }
    // Keep the picker in its own expression to avoid Swift's type-check
    // timeout in the containing navigation HStack (CG10.9).
    private var navigationPicker: some View {
        Button(action: openLessonPicker) {
            navigationPickerLabel
        }
        .buttonStyle(.plain)
        .accessibilityLabel(session.learnNavigationAccessibilityLabel)
    }

    private func openLessonPicker() {
        session.pause()
        showSlokas = true
    }

    private var navigationPickerLabel: some View {
        VStack(spacing: 2) {
            HStack(spacing: 5) {
                Text(session.learnNavigationTitle)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "square.grid.3x3")
                    .font(.subheadline.weight(.medium))
            }
            Text(session.learnNavigationSubtitle)
                .font(.caption2.weight(.medium))
        }
        .frame(minHeight: 44)
        .foregroundStyle(Palette.accent)
    }

    private func navButton(_ icon: String, _ label: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.title3.weight(.medium))
                .frame(width: 44, height: 44).foregroundStyle(Palette.accent)
                .background(Palette.soft.opacity(disabled ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.3 : 1).accessibilityLabel(label)
    }
    private func chooseLesson(_ entry: CourseSection, _ number: Int?) {
        guard let number else { return }
        showSlokas = false
        if session.current?.id != entry.id { session.chooseSection(entry) }
        session.selectSloka(number)
    }

    private var slokaSheet: some View {
        NavigationStack {
            VStack(spacing: 0) {
                StotraHeading(title: session.stotraTitle)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                StotraCalendar(session: session) { entry, number in
                    chooseLesson(entry, number)
                }
            }
            .background(Palette.paper)
            .navigationTitle(session.learnSelectionTitle).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showSlokas = false } } }
        }
    }

    private func bookWord(_ word: BookWord, fontSize: CGFloat, rowHeight: CGFloat) -> some View {
        // Manual pada selection owns the highlight, even after one-shot
        // playback ends. Never show an unrelated transport highlight while
        // a word is selected. The containing pada remains the audio unit.
        let selection = session.selectedWord
        let selected = selection?.segmentIndex == word.segmentIndex
        let speaking = selection == nil && session.isPlaying && !session.isLearnerTurn &&
            session.activeSegmentIndex == word.segmentIndex
        // The audio unit is the complete pada. Every word in it gets one
        // identical, simultaneous highlight; the tapped ID is only for review.
        let fill: Color = selected ? Palette.selection : (speaking ? Palette.soft : Color.clear)
        let headingText = session.selectedSloka?.phrases.first(where: {
            $0.segmentIndex == word.segmentIndex
        })?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let speakerHeading = isReadingHeading(headingText ?? "")
        return Button {
            session.selectPracticePhrase(phraseIndex: word.segmentIndex, wordIndex: word.wordIndex)
        } label: {
            labeledBookWord(word, size: fontSize, reviewID: showWordIDs ? word.reviewID(in: session.catalogue) : nil,
                            minimumReviewWidth: 26)
                .foregroundStyle(speakerHeading ? Palette.speaker : Palette.accent)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2).padding(.vertical, 1).frame(minHeight: rowHeight)
                .background(fill, in: RoundedRectangle(cornerRadius: 6))
                .animation(nil, value: selected)
        }.buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityHint("Plays the entire highlighted phrase")
    }

    @ViewBuilder
    private func bookLine(_ phrases: [LearningSection.Phrase], fontSize: CGFloat, rowHeight: CGFloat) -> some View {
        let rows = BookWord.visualRows(in: phrases)
        if rows.count == 2 {
            VStack(alignment: .leading, spacing: 1) {
                bookWordRow(rows[0], fontSize: fontSize, rowHeight: rowHeight)
                bookWordRow(rows[1], fontSize: fontSize, rowHeight: rowHeight)
            }
            .frame(maxWidth: .infinity)
        } else {
            bookWordRow(rows[0], fontSize: fontSize, rowHeight: rowHeight)
        }
    }

    private func bookWordRow(_ words: [BookWord], fontSize: CGFloat, rowHeight: CGFloat) -> some View {
        WordFlowLayout(spacing: 3, rowSpacing: 1) {
            ForEach(words) { word in
                bookWord(word, fontSize: fontSize, rowHeight: rowHeight)
                    .id(WordScrollAnchor(segmentIndex: word.segmentIndex, wordIndex: word.wordIndex,
                                         fragmentIndex: word.fragmentIndex))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func selectedReviewID(segmentIndex: Int, wordIndex: Int) -> String? {
        guard let catalogue = session.catalogue, catalogue.segments.indices.contains(segmentIndex),
              wordIndex >= 0 else { return nil }
        return catalogue.segments[segmentIndex].segmentId.uppercased()
            + "-W" + String(format: "%02d", wordIndex + 1)
    }

    private var verseFooter: some View {
        HStack(spacing: 6) {
            if let word = session.selectedWord {
                let reviewID = showWordIDs && word.wordIndex >= 0 ?
                    selectedReviewID(segmentIndex: word.segmentIndex, wordIndex: word.wordIndex) : nil
                Button { session.clearPractice() } label: {
                    Label(reviewID ?? session.modeTitle(.whole), systemImage: "xmark.circle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.accent)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear pada selection")
                .accessibilityHint("Returns to the complete lesson")
            }
            Spacer(minLength: 0)
            if session.repeatCount > 1 {
                Text("Repeat \(session.repeatCount)×")
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 6)
        .frame(minHeight: 44)
    }

}

private struct VerseWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// A typed scroll anchor cannot collide with numeric printed-line IDs.
private struct WordScrollAnchor: Hashable {
    let segmentIndex: Int
    let wordIndex: Int
    var fragmentIndex: Int = 0
}

/// One visual word keeps its original pada and local word index.
private struct BookWord: Identifiable {
    let text: String
    let segmentIndex: Int
    let wordIndex: Int
    let hasSourceText: Bool
    // Visual fragments retain the same source word and audio identity,
    // but need distinct SwiftUI identities and scroll anchors.
    var fragmentIndex: Int = 0
    var id: String {
        "\(segmentIndex)-\(wordIndex)" + (fragmentIndex == 0 ? "" : "-fragment-\(fragmentIndex)")
    }

    func reviewID(in catalogue: CandidateSection?) -> String? {
        guard hasSourceText, let catalogue,
              catalogue.segments.indices.contains(segmentIndex) else { return nil }
        return catalogue.segments[segmentIndex].segmentId.uppercased()
            + "-W" + String(format: "%02d", wordIndex + 1)
    }

    // Deliberate printed break within the opening Mantra Viniyoga compound.
    // This is NOT a new source word, phrase, segment, or timestamp.
    static func visualRows(in phrases: [LearningSection.Phrase]) -> [[BookWord]] {
        let source = words(in: phrases)
        let firstHalf = "శ్రీవిష్ణోర్దివ్యసహస్రనామస్తోత్ర"
        let secondHalf = "మహామంత్రస్య"
        guard phrases.count == 1, let phrase = phrases.first,
              phrase.segmentIndex == 0, source.count == 2,
              source[0].text == "అస్య",
              source[1].text == firstHalf + secondHalf else { return [source] }
        let original = source[1]
        let first = BookWord(text: firstHalf, segmentIndex: original.segmentIndex,
                             wordIndex: original.wordIndex, hasSourceText: original.hasSourceText)
        let continuation = BookWord(text: secondHalf, segmentIndex: original.segmentIndex,
                                     wordIndex: original.wordIndex, hasSourceText: original.hasSourceText,
                                     fragmentIndex: 1)
        return [[source[0], first], [continuation]]
    }

    static func words(in phrases: [LearningSection.Phrase]) -> [BookWord] {
        phrases.flatMap { phrase in
            (phrase.text ?? "Opening invocation (audio only)")
                .split(whereSeparator: \.isWhitespace).enumerated().map {
                    BookWord(text: String($0.element), segmentIndex: phrase.segmentIndex, wordIndex: $0.offset,
                             hasSourceText: phrase.text != nil)
                }
        }
    }
}

/// The caption is purely a review identifier, never a word timestamp.
@ViewBuilder
private func labeledBookWord(_ word: BookWord, size: CGFloat, reviewID: String?,
                             minimumReviewWidth: CGFloat? = nil) -> some View {
    let wordText = Text(word.text).font(TeluguTypography.font(size: size))
    if let reviewID {
        // The word determines its own horizontal size. The review caption
        // uses the reserved space below it rather than expanding the layout.
        wordText
            .frame(minWidth: minimumReviewWidth)
            .padding(.bottom, 13)
            .overlay(alignment: .bottom) {
                ViewThatFits(in: .horizontal) {
                    Text(reviewID).fixedSize(horizontal: true, vertical: false)
                    Text(reviewID.split(separator: "-").dropFirst().joined(separator: "-"))
                        .fixedSize(horizontal: true, vertical: false)
                    Text(String(reviewID.split(separator: "-").last ?? ""))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(Palette.accent)
                .lineLimit(1)
                .allowsHitTesting(false)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(word.text + ", " + reviewID)
    } else {
        wordText
    }
}

// The font menu is available only when Developer Review is enabled.
// Saved choices are also applied in the normal Debug preview without IDs.
@MainActor
private struct LearnReviewHeading: View {
    @ObservedObject var session: LearningSession

    var body: some View {
        HStack(spacing: 6) {
            Text("Developer review · Section " + (session.current?.number ?? ""))
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 4)
            fontMenu
        }
        .foregroundStyle(Palette.accent)
        .frame(maxWidth: .infinity)
    }

    private var fontMenu: some View {
        Menu {
            Button { session.setLearnReviewFont(nil) } label: {
                choiceLabel("Recommended default", selected: session.currentLearnReviewFont == nil)
            }
            Button { session.setLearnReviewFont(0) } label: {
                choiceLabel("Automatic", selected: session.currentLearnReviewFont == 0)
            }
            ForEach(LearningSession.reviewFontChoices, id: \.self) { size in
                Button { session.setLearnReviewFont(size) } label: {
                    choiceLabel("\(size) pt maximum", selected: session.currentLearnReviewFont == size)
                }
            }
            Divider()
            Button("Copy saved font choices") {
                UIPasteboard.general.string = session.learnReviewFontReport
            }
        } label: {
            HStack(spacing: 4) {
                Text(session.learnReviewFontLabel)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.medium))
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .background(Palette.soft, in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review font size")
        .accessibilityValue(session.learnReviewFontLabel)
        .accessibilityHint("Choose the maximum font size for this page")
    }

    @ViewBuilder
    private func choiceLabel(_ title: String, selected: Bool) -> some View {
        if selected {
            Label(title, systemImage: "checkmark")
        } else {
            Text(title)
        }
    }
}

private struct ReviewModeHeading: View {
    let section: String
    var body: some View {
        Text("Developer review · Section " + section)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.accent)
            .frame(maxWidth: .infinity)
    }
}

private func fittedBookFont(lines: [[LearningSection.Phrase]], base: CGFloat, width: CGFloat,
                            allowShrink: Bool, minimumWordWidth: CGFloat = 0,
                            wordPadding: CGFloat = 4, wordSpacing: CGFloat = 3) -> CGFloat {
    guard allowShrink, width > 0 else { return base }
    let minimum = min(base, 17)
    let words: [[BookWord]] = lines.flatMap { BookWord.visualRows(in: $0) }
    func fits(_ size: CGFloat) -> Bool {
        let font = TeluguTypography.measurementFont(size: size)
        // Explicit types and simple loops avoid an expensive generic
        // map/reduce expression in the Swift compiler.
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        var widest: CGFloat = 0
        for line in words {
            var lineWidth: CGFloat = 0
            for word in line {
                let measured: CGFloat = (word.text as NSString).size(withAttributes: attributes).width
                let wordWidth: CGFloat = Swift.max(minimumWordWidth, measured)
                lineWidth += wordWidth
                lineWidth += wordPadding
            }
            let gaps: Int = Swift.max(0, line.count - 1)
            lineWidth += CGFloat(gaps) * wordSpacing
            widest = Swift.max(widest, lineWidth)
        }
        return widest + 5 <= width
    }
    if fits(base) { return base }
    guard fits(minimum) else { return minimum } // WordFlowLayout wraps very long lines.
    var low = minimum, high = base
    while high - low > 0.25 {
        let mid = (low + high) / 2
        if fits(mid) { low = mid } else { high = mid }
    }
    return low
}

/// Keeps the words of a pada on one centered line if they fit. When wrapping
/// is genuinely necessary, retain as many words as fit rather than stacking
/// every word vertically, and preserve each word's individual tap action.
private struct WordFlowLayout: Layout {
    var spacing: CGFloat = 3
    var rowSpacing: CGFloat = 3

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
                      + CGFloat(max(0, lines.count - 1)) * rowSpacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: max(1, bounds.width), subviews: subviews) {
            var x = bounds.minX
            for (index, size) in row.entries {
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      anchor: .topLeading,
                                      proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
            }
            y += row.height + rowSpacing
        }
    }
}

/// Fixed-size timer tile; a ring and colour distinguish the active turn.
private struct LearningControlTile: View {
    let title: String
    let value: String
    var showsChevron = false
    var turnFraction: Double? = nil
    @ScaledMetric(relativeTo: .subheadline) private var dialSize: CGFloat = 26
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var valueView: some View {
        HStack(spacing: 3) {
            ZStack {
                if let fraction = turnFraction {
                    Circle().stroke(Palette.accent.opacity(0.18), lineWidth: 2)
                        .frame(width: dialSize, height: dialSize)
                    Circle().trim(from: 0, to: CGFloat(fraction))
                        .stroke(Palette.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: dialSize, height: dialSize)
                }
                Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
                    .padding(.horizontal, turnFraction == nil ? 0 : 3)
            }
            .frame(minWidth: dialSize, minHeight: dialSize)
            if showsChevron { Image(systemName: "chevron.down").font(.caption2.weight(.medium)) }
        }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
                Text(title).font(.caption.weight(.medium))
                valueView
            }.fixedSize(horizontal: true, vertical: false)
            VStack(spacing: 2) {
                Text(title).font(.caption.weight(.medium))
                valueView
            }
        }
        .foregroundStyle(Palette.accent)
        .padding(.horizontal, 6).padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: max(50, dialSize + 23))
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
            }.font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
            HStack(spacing: 16) {
                if session.page == .chant {
                    Button { session.restart() } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.title2).frame(width: 44, height: 44)
                    }.accessibilityLabel("Restart selection")
                }
                Button(action: action) {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Palette.buttonText)
                        .frame(width: session.page == .learn ? 56 : 50, height: session.page == .learn ? 56 : 50)
                        .background(Palette.button, in: Circle())
                }
                .accessibilityLabel(session.isPlaying ? "Pause" : "Play")
                if session.page == .chant {
                    Color.clear
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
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


private struct ChantStartFrame: Equatable, Sendable {
    let revision: Int
    let rect: CGRect
}

private struct ChantStartFrameKey: PreferenceKey {
    static let defaultValue: ChantStartFrame? = nil

    static func reduce(
        value: inout ChantStartFrame?,
        nextValue: () -> ChantStartFrame?
    ) {
        if let next = nextValue() { value = next }
    }
}

@MainActor
private struct ChantScreen: View {
    @ObservedObject var session: LearningSession
    let importAudio: () -> Void
    let showWordIDs: Bool
    @State private var showStart = false
    @State private var queuedStart: (entry: CourseSection, number: Int?)?
    @State private var pendingStartRevision: Int?
    @State private var visibleStartRevision: Int?
    @ScaledMetric(relativeTo: .title2) private var chantVerseFont: CGFloat = 22
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            Brand()
            StotraHeading(title: session.stotraTitle)
            if showWordIDs { ReviewModeHeading(section: session.current?.number ?? "") }
            Button {
                pendingStartRevision = nil
                visibleStartRevision = nil
                queuedStart = nil
                session.pause()
                showStart = true
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Start at: \(chantStartDisplay)")
                            .font(.subheadline.weight(.semibold))
                        Text(chantSectionCaption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Image(systemName: "square.grid.3x3").font(.title3.weight(.medium))
                }
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, 12).padding(.vertical, 5).frame(minHeight: 44)
                .background(Palette.soft, in: RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose starting point, current \(session.chantStartLabel)")


            GeometryReader { viewport in
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(session.chantItems) { item in
                                selectableItem(item, verseWidth: max(1, viewport.size.width - 12))
                                    .background {
                                        if let revision = pendingStartRevision,
                                           item.id == session.chantStartItemID {
                                            GeometryReader { geometry in
                                                Color.clear.preference(
                                                    key: ChantStartFrameKey.self,
                                                    value: ChantStartFrame(
                                                        revision: revision,
                                                        rect: geometry.frame(
                                                            in: .named("chantViewport")
                                                        )
                                                    )
                                                )
                                            }
                                        }
                                    }
                                    .id(item.id)
                            }
                        }
                        .padding(.horizontal, 6).padding(.vertical, 10)
                    }
                    .coordinateSpace(name: "chantViewport")
                    .onPreferenceChange(ChantStartFrameKey.self) { frame in
                        confirmStartVisibility(frame, height: viewport.size.height)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                    .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.outline, lineWidth: 1.1) }
                    .onAppear {
                        if let id = session.chantStartItemID { proxy.scrollTo(id, anchor: .top) }
                    }
                    .onChange(of: session.page) { _, page in
                        if page == .chant, let id = session.chantStartItemID {
                            proxy.scrollTo(id, anchor: .top)
                        }
                    }
                    .onChange(of: session.chantStartRevision) { _, revision in
                        if session.page == .chant, let id = session.chantStartItemID {
                            if pendingStartRevision == revision {
                                proxy.scrollTo(id, anchor: .top)
                            } else {
                                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                                    proxy.scrollTo(id, anchor: .top)
                                }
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
            }
            if session.hasAudio { PlaybackControls(session: session) {
                pendingStartRevision = nil
                visibleStartRevision = nil
                session.toggleChantPlayback()
            } }
            else { AudioImportNotice(action: importAudio) }
        }
        .padding(16).padding(.bottom, 14).frame(maxWidth: 740).frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showStart, onDismiss: finishStartSelection) { startSheet }
    }

    @ViewBuilder
    private func selectableItem(_ item: LearningSection.Item, verseWidth: CGFloat) -> some View {
        if let number = session.section?.key(for: item) {
            Button {
                session.startChant(from: number)
            } label: {
                chantItem(item, verseWidth: verseWidth).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Start chanting from " + session.label(number))
        } else if item.kind == "opening" {
            Button {
                session.startChant(from: nil)
            } label: { chantItem(item, verseWidth: verseWidth).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityHint("Start from the beginning")
        } else {
            chantItem(item, verseWidth: verseWidth)
        }
    }

    private func chantItem(_ item: LearningSection.Item, verseWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let number = session.section?.key(for: item) {
                HStack {
                    Text(item.isSloka ? "శ్లోకం \(number)" : session.label(number))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                    Spacer(minLength: 4)
                    if let page = session.pageNumber(for: item) {
                        Text("Page \(page)")
                            .font(.caption)
                            .foregroundStyle(Palette.accent)
                    }
                    if number == session.chantStartNumber {
                        Label("Start", systemImage: "play.circle")
                            .font(.caption.weight(.medium)).foregroundStyle(Palette.accent)
                    }
                }
            }
            if item.usesBookLines || session.isPassage {
                let lines = item.usesBookLines ? item.displayLines : item.learnDisplayLines
                let size = chantFittedFont(for: item, lines: lines, width: verseWidth)
                // Keep logical printed lines and exact phrase IDs. Wrap only
                // those that genuinely do not fit at the readable font floor.
                chantBookRows(lines, size: size, wrap: true)
            } else {
                ForEach(item.phrases) { phrase in
                    Group {
                        if showWordIDs, phrase.text != nil {
                            WordFlowLayout(spacing: 3) {
                                ForEach(BookWord.words(in: [phrase])) { word in
                                    labeledBookWord(word, size: dynamicTypeSize.isAccessibilitySize ? chantVerseFont : 22,
                                                    reviewID: word.reviewID(in: session.catalogue))
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.horizontal, 2).padding(.vertical, 3)
                                }
                            }
                        } else {
                            Text(phrase.text ?? "Opening invocation (audio only)")
                                .font(session.isPassage ? .title2 : .body)
                        }
                    }
                    .foregroundStyle(isSpeakerLine(phrase.text ?? "")
                        ? Palette.speaker
                        : (session.isPassage ? Palette.accent : .secondary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(5)
                    .background(session.isPlaying && !session.isLearnerTurn &&
                                session.activeSegmentIndex == phrase.segmentIndex ? Palette.soft : Color.clear,
                                in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Palette.outline.opacity(0.65))
                .frame(height: 0.8)
        }
    }

    private func chantFittedFont(for item: LearningSection.Item,
                                 lines: [[LearningSection.Phrase]],
                                 width: CGFloat) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize { return chantVerseFont }
        if showWordIDs && item.id != "s02-item-01" { return 22 }
        let base: CGFloat = showWordIDs ? 22 : (item.usesBookLines ? 34 : 26)
        return fittedBookFont(lines: lines, base: base, width: width,
                              allowShrink: true, wordPadding: 2, wordSpacing: 2)
    }

    private func isSpeakerLine(_ text: String) -> Bool {
        isReadingHeading(text)
    }

    private func chantBookRows(
        _ lines: [[LearningSection.Phrase]],
        size: CGFloat,
        wrap: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(lines.enumerated()), id: \.offset) { entry in
                chantLogicalRow(entry.element, size: size, wrap: wrap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func chantLogicalRow(_ phrases: [LearningSection.Phrase], size: CGFloat, wrap: Bool) -> some View {
        let heading = isSpeakerLine(phrases.compactMap(\.text).joined(separator: " "))
        let rows = BookWord.visualRows(in: phrases)
        if rows.count == 2 {
            VStack(alignment: .leading, spacing: 2) {
                chantVisualRow(rows[0], size: size, heading: heading, wrap: wrap)
                chantVisualRow(rows[1], size: size, heading: heading, wrap: wrap)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            chantVisualRow(rows[0], size: size, heading: heading, wrap: wrap)
        }
    }

    private func chantVisualRow(_ words: [BookWord], size: CGFloat, heading: Bool, wrap: Bool) -> some View {
        Group {
            if wrap {
                WordFlowLayout(spacing: 2) {
                    chantBookWords(words, size: size, heading: heading, wrap: true)
                }
            } else {
                HStack(spacing: 2) {
                    chantBookWords(words, size: size, heading: heading, wrap: false)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func chantBookWords(
        _ words: [BookWord],
        size: CGFloat,
        heading: Bool,
        wrap: Bool
    ) -> some View {
        ForEach(words) { word in
            labeledBookWord(
                word,
                size: size,
                reviewID: showWordIDs
                    ? word.reviewID(in: session.catalogue) : nil
            )
            .foregroundStyle(heading ? Palette.speaker : Palette.accent)
            .fixedSize(horizontal: !wrap, vertical: true)
            .padding(.horizontal, 1)
            .padding(.vertical, 2)
            .background(
                session.isPlaying && !session.isLearnerTurn &&
                session.activeSegmentIndex == word.segmentIndex
                    ? Palette.soft : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
        }
    }

    private var chantStartDisplay: String {
        if session.chantStartNumber == nil,
           let first = session.chantItems.first,
           let number = session.section?.key(for: first) {
            return session.label(number)
        }
        return session.chantStartLabel
    }

    private var chantSectionCaption: String {
        let title = session.sectionTitle.replacingOccurrences(
            of: #"^Section\s+\d+\s*[·:–-]\s*"#,
            with: "",
            options: .regularExpression
        )
        return title
    }

    private func startSheetChoice(_ entry: CourseSection, _ number: Int?) {
        queuedStart = (entry, number)
        showStart = false
    }

    private func finishStartSelection() {
        guard let selection = queuedStart else { return }
        queuedStart = nil
        guard session.page == .chant else { return }

        if session.current?.id != selection.entry.id {
            session.chooseSection(selection.entry, page: .chant)
        }

        session.startChant(from: selection.number, autoplay: false)
        visibleStartRevision = nil
        pendingStartRevision = session.hasAudio
            ? session.chantStartRevision : nil
    }

    private func confirmStartVisibility(_ frame: ChantStartFrame?, height: CGFloat) {
        guard let frame,
              pendingStartRevision == frame.revision,
              session.chantStartRevision == frame.revision,
              frame.rect.minY >= -1,
              frame.rect.minY + min(40, frame.rect.height) <= height,
              height > 0 else {
            visibleStartRevision = nil
            return
        }

        guard visibleStartRevision != frame.revision else { return }
        visibleStartRevision = frame.revision

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)

            guard pendingStartRevision == frame.revision,
                  visibleStartRevision == frame.revision,
                  session.chantStartRevision == frame.revision,
                  session.page == .chant,
                  !showStart else { return }

            pendingStartRevision = nil
            visibleStartRevision = nil

            if session.hasAudio && !session.isPlaying {
                session.toggleChantPlayback()
            }
        }
    }

    private var startSheet: some View {
        NavigationStack {
            VStack(spacing: 0) {
                StotraHeading(title: session.stotraTitle)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                StotraCalendar(session: session, chanting: true) { entry, number in
                    startSheetChoice(entry, number)
                }
            }
            .background(Palette.paper)
            .navigationTitle("Start chanting from")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { showStart = false } }
            }
        }
    }
}
