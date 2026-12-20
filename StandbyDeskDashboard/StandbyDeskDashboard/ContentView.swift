import SwiftUI
import SwiftData

struct HorizonSurface {
    let scheme: ColorScheme

    var background: Color { scheme == .dark ? HorizonPalette.shell : Color(uiColor: .systemGroupedBackground) }
    var panel: Color { scheme == .dark ? HorizonPalette.raised : Color(uiColor: .secondarySystemGroupedBackground) }
    var line: Color { scheme == .dark ? HorizonPalette.line : Color.primary.opacity(0.12) }
    var text: Color { scheme == .dark ? HorizonPalette.text : .primary }
    var secondary: Color { scheme == .dark ? HorizonPalette.secondary : Color(white: 0.33) }
    // Peach on white has insufficient contrast for small labels and outlines.
    var accent: Color { scheme == .dark ? HorizonPalette.amber : Color(red: 0.57, green: 0.24, blue: 0.04) }
}

struct ScreenNotice: View {
    @Binding var message: String?
    var body: some View {
        if let message {
            Text(message).font(.subheadline.weight(.medium))
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(.regularMaterial, in: Capsule())
                .padding()
                .allowsHitTesting(false)
                .task(id: message) {
                    UIAccessibility.post(notification: .announcement, argument: message)
                    try? await Task.sleep(for: .seconds(4))
                    guard !Task.isCancelled else { return }
                    self.message = nil
                }
        }
    }
}

struct DeskScreenLibraryView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.modelContext) private var context
    @Query(sort: \Dashboard.createdAt) private var screens: [Dashboard]
    @State private var editor: Dashboard?
    @State private var launched: Dashboard?
    @State private var removing: Dashboard?
    @State private var pinnedID: PersistentIdentifier?
    @State private var message: String?
    @State private var errorMessage = ""
    @State private var isShowingError = false
    private var surface: HorizonSurface { HorizonSurface(scheme: scheme) }
    private let pendingDeletionStore = PendingClockSnapshotDeletionStore()
    private let pendingPublicationStore = PendingClockSnapshotPublicationStore()
    let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing
    let quick: DeskScreenConfiguration
    private var writer: ScreenWriter { ScreenWriter(context: context, publisher: widgetSnapshotPublisher) }

    var body: some View {
        NavigationStack {
            Group {
                if screens.isEmpty {
                    ScrollView {
                        VStack(spacing: 20) {
                            Text("Save your first screen").font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                            TimelineView(.everyMinute) { sample in
                                DeskScreenPreviewCard(configuration: quick, sampleDate: sample.date, cornerRadius: 24)
                                    .frame(maxWidth: 410)
                            }
                            Button("Save current clock") { createCurrent() }
                                .buttonStyle(HorizonPrimaryButtonStyle())
                                .accessibilityIdentifier("save-current")
                            Text("Try other designs without losing this one.")
                                .font(.subheadline).foregroundStyle(surface.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(24).multilineTextAlignment(.center)
                        .frame(maxWidth: 500)
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    ScrollViewReader { reader in
                        TimelineView(.everyMinute) { sample in
                            List(DashboardOrdering.pinnedFirst(screens)) { screen in
                                row(screen, at: sample.date)
                                    .id(screen.persistentModelID)
                                    .listRowSeparator(.hidden)
                                    .listRowInsets(EdgeInsets(top: 8, leading: 18, bottom: 12, trailing: 18))
                                    .listRowBackground(Color.clear)
                                    .swipeActions(edge: .leading) {
                                        Button(screen.pinned ? "Unpin" : "Pin") { pin(screen) }.tint(surface.accent)
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button("Delete", role: .destructive) { removing = screen }
                                    }
                            }
                            .listStyle(.plain)
                            .scrollContentBackground(.hidden)
                        }
                        .onChange(of: pinnedID) { _, id in
                            if let id { reader.scrollTo(id, anchor: .top) }
                            pinnedID = nil
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(surface.background)
            .navigationTitle("Screens")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { ReleaseGuideButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("New screen", systemImage: "plus") {
                        Button("Current clock") { createCurrent() }
                        ForEach(DeskScreenStyle.allCases) { style in
                            Button(style.title) {
                                editor = DashboardFactory().makeScreen(style: style, existingScreens: screens)
                            }.accessibilityIdentifier("screen-preset-\(style.rawValue)")
                        }
                    }.accessibilityIdentifier("new-screen")
                }
            }
            .sheet(item: $editor) { screen in
                DashboardDetailView(initial: DeskScreenConfiguration(dashboard: screen),
                                    editing: screen.modelContext == nil ? nil : screen,
                                    widgetSnapshotPublisher: widgetSnapshotPublisher) { message = $0.message }
            }
            .fullScreenCover(item: $launched) { WidehourClock(saved: DeskScreenConfiguration(dashboard: $0), publisher: widgetSnapshotPublisher) }
            .alert("Delete screen?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                   presenting: removing) { screen in
                Button("Delete", role: .destructive) {
                    do { if try !writer.delete(screen) { message = "Deleted. Widget cleanup pending." } }
                    catch { presentScreenError("The screen could not be deleted.") }
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Delete \($0.name) from your saved screens?") }
            .alert("Couldn’t update screen", isPresented: $isShowingError) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorMessage) }
            .overlay(alignment: .top) { ScreenNotice(message: $message) }
            .task {
                seedScreenshotLibraryIfNeeded()
                guard repairScreenIdentifiers() else { return }
                retryPendingSnapshotDeletions()
                retryPendingSnapshotPublications()
            }
        }
    }

    private func row(_ screen: Dashboard, at date: Date) -> some View {
        VStack(spacing: 4) {
            Button { launched = screen } label: {
                DeskScreenPreviewCard(configuration: DeskScreenConfiguration(dashboard: screen),
                                      sampleDate: date, cornerRadius: 22)
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "play.fill").font(.footnote).foregroundStyle(.white)
                            .frame(width: 36, height: 36).background(.black.opacity(0.5), in: Circle()).padding(10)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(screen.name)")
            .accessibilityValue(screen.pinned ? "Pinned" : "")
            .accessibilityIdentifier("launch-desk-screen")
            HStack {
                Button { launched = screen } label: {
                    HStack {
                        if screen.pinned { Image(systemName: "pin.fill").foregroundStyle(surface.accent).accessibilityLabel("Pinned") }
                        Text(screen.name).font(.headline).foregroundStyle(surface.text)
                        Spacer()
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Open saved screen")
                Button { editor = screen } label: {
                    Text("Edit").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Edit \(screen.name)")
                .accessibilityIdentifier("screen-row")
                Menu {
                    Button(screen.pinned ? "Unpin" : "Pin") { pin(screen) }
                    Button("Duplicate") { duplicate(screen) }
                    Button("Delete", role: .destructive) { removing = screen }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
                }.accessibilityLabel("Options for \(screen.name)").accessibilityIdentifier("screen-options")
            }
        }
    }

    private func createCurrent() {
        editor = quick.makeDashboard()
    }

    private func pin(_ screen: Dashboard) {
        screen.isPinned = !screen.pinned
        do {
            try writer.persist()
            if screen.pinned { pinnedID = screen.persistentModelID }
        }
        catch { presentScreenError("Couldn’t update the pin.") }
    }

    private func duplicate(_ screen: Dashboard) {
        let copy = DashboardFactory().duplicate(screen)
        context.insert(copy)
        do {
            try writer.persist()
            message = writer.publish(copy) ? "Created \(copy.name)" : "Copy saved. Widget sync pending."
        } catch { presentScreenError("Couldn’t duplicate the screen.") }
    }

    private func seedScreenshotLibraryIfNeeded() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-UITestAppStoreScreenshots"),
              arguments.contains("-UITestInMemoryLibrary"),
              arguments.contains("-UITestSession"),
              screens.isEmpty else { return }
        // Fictional data in the UI test's in-memory library; never publish to widgets.
        context.insert(Dashboard(
            name: "Quiet Desk",
            screenStyle: .minimal,
            screenShowsSeconds: false,
            screenCaption: nil, screenShowsCaption: false
        ))
        do {
            try context.save()
        } catch {
            context.rollback()
            presentScreenError("The screenshot demo couldn’t be prepared.")
        }
        #endif
    }

    private func presentScreenError(_ message: String) {
        errorMessage = message
        isShowingError = true
    }

    private func retryPendingSnapshotDeletions() {
        for identifier in pendingDeletionStore.pendingIdentifiers() {
            do {
                try widgetSnapshotPublisher.remove(
                    dashboard: Dashboard(id: identifier, name: "Pending Widget Cleanup")
                )
                pendingDeletionStore.clear(identifier)
            } catch {
                // Keep the tombstone for the next Screens-tab activation or app launch.
            }
        }
    }

    private func retryPendingSnapshotPublications() {
        for identifier in pendingPublicationStore.pendingIdentifiers() {
            guard let screen = screens.first(where: { $0.id == identifier }) else {
                pendingPublicationStore.clear(identifier)
                continue
            }
            do {
                try widgetSnapshotPublisher.publish(dashboard: screen)
                pendingPublicationStore.clear(identifier)
            } catch {
                // Keep the outbox entry until the App Group becomes available.
            }
        }
    }

    @discardableResult
    private func repairScreenIdentifiers() -> Bool {
        do {
            try DashboardIdentityRepairer().repairDuplicateIdentifiers(in: context)
            return true
        } catch {
            presentScreenError("Existing screens couldn’t be prepared for this update.")
            return false
        }
    }
}

struct DeskScreenPreviewCard: View {
    let configuration: DeskScreenConfiguration
    let sampleDate: Date
    var cornerRadius: CGFloat = 14

    @Environment(\.displayScale) private var scale

    var body: some View {
        // The sample is a single illustration, never a second running clock.
        let face = DeskScreenCanvas(configuration: configuration, isPreview: true, sampleDate: sampleDate)
            .frame(width: 380, height: 210)
        let renderer = ImageRenderer(content: face)
        renderer.scale = scale
        return Group {
            if let image = renderer.uiImage {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                face
            }
        }
        .clipShape(.rect(cornerRadius: cornerRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(configuration.suggestedName)
    }
}
