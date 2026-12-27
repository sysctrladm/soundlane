import AppKit
import SwiftUI
import SoundlaneCore

@MainActor final class ShortcutStore: ObservableObject {
    @Published private(set) var configuration: ShortcutConfiguration
    private let defaults: UserDefaults
    private let storageKey = "customShortcutsV1"
    var onChange: (() -> Void)?
    var onOpenEditor: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(ShortcutConfiguration.self, from: data), saved.isValid {
            configuration = saved
        } else { configuration = ShortcutConfiguration() }
    }
    func binding(_ action: PlayerShortcut) -> ShortcutBinding { configuration.binding(for: action) }
    func display(_ action: PlayerShortcut) -> String { binding(action).display }
    func hint(_ action: PlayerShortcut, _ title: String) -> String { binding(action).hint(title) }
    func assign(_ binding: ShortcutBinding, to action: PlayerShortcut) -> String? {
        if let error = configuration.validationError(binding, for: action) { return error }
        var updated = configuration
        guard updated.assign(binding, to: action) else { return "Shortcut could not be assigned." }
        configuration = updated
        save()
        return nil
    }
    func reset() {
        configuration = ShortcutConfiguration()
        defaults.removeObject(forKey: storageKey)
        onChange?()
    }
    private func save() {
        if let data = try? JSONEncoder().encode(configuration) { defaults.set(data, forKey: storageKey) }
        onChange?()
    }
}

extension ShortcutBinding {
    var appKitModifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers.contains(.command) { flags.insert(.command) }
        if modifiers.contains(.shift) { flags.insert(.shift) }
        if modifiers.contains(.option) { flags.insert(.option) }
        if modifiers.contains(.control) { flags.insert(.control) }
        return flags
    }
    init(event: NSEvent) {
        var flags: PlayerShortcut.Modifiers = []
        if event.modifierFlags.contains(.command) { flags.insert(.command) }
        if event.modifierFlags.contains(.shift) { flags.insert(.shift) }
        if event.modifierFlags.contains(.option) { flags.insert(.option) }
        if event.modifierFlags.contains(.control) { flags.insert(.control) }
        self.init(key: event.characters(byApplyingModifiers: []) ?? event.charactersIgnoringModifiers ?? "", modifiers: flags)
    }
}

/// Capture only during an explicit recording session in the shortcut window.
/// No global event monitor, accessibility permissions or background key logging.
private struct ShortcutCapture: NSViewRepresentable {
    let recording: Bool
    let receive: (NSEvent) -> Void
    final class Coordinator {
        weak var view: NSView?
        var recording = false
        var receive: ((NSEvent) -> Void)?
        var monitor: Any?
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        let coordinator = context.coordinator
        coordinator.view = view
        coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak coordinator] event in
            guard let coordinator, coordinator.recording,
                  let window = coordinator.view?.window, window.isKeyWindow,
                  event.window === window || (event.window == nil && NSApp.keyWindow === window) else { return event }
            if !event.isARepeat { coordinator.receive?(event) }
            return nil
        }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.recording = recording
        context.coordinator.receive = receive
    }
    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        if let monitor = coordinator.monitor { NSEvent.removeMonitor(monitor) }
        coordinator.monitor = nil
        coordinator.receive = nil
    }
}

struct ShortcutSettings: View {
    @EnvironmentObject private var shortcuts: ShortcutStore
    @State private var recording: PlayerShortcut?
    @State private var error: String?
    @State private var confirmReset = false
    @ObservedObject var player: Player
    @Environment(\.colorScheme) private var scheme
    private var colors: Palette { Palette(scheme: scheme) }
    private var accent: Color { player.theme.color }
    let onDone: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Keyboard Shortcuts", systemImage: "keyboard").font(.system(size: 18, weight: .semibold))
            Text("Click a shortcut, then press your new key combination. Press Esc to cancel.")
                .font(.system(size: 12)).foregroundStyle(colors.secondary)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(PlayerShortcut.allCases) { action in
                        HStack(spacing: 8) {
                            Text(action.title).font(.system(size: 12))
                            Spacer()
                            Button {
                                error = nil
                                recording = recording == action ? nil : action
                            } label: {
                                Text(recording == action ? "Press keys…" : shortcuts.display(action))
                                    .font(.system(size: 12, weight: .medium)).frame(minWidth: 102)
                                    .padding(.horizontal, 8).padding(.vertical, 5)
                                    .foregroundStyle(recording == action ? accent : colors.foreground)
                                    .background(accent.opacity(recording == action ? 0.20 : 0.10), in: RoundedRectangle(cornerRadius: 6))
                                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(accent.opacity(recording == action ? 1 : 0.35)).allowsHitTesting(false) }
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                                .accessibilityLabel("Change \(action.title) shortcut")
                                .help("Click to change \(action.title)")
                        }.padding(.vertical, 5).padding(.horizontal, 8)
                        if action != PlayerShortcut.allCases.last { Rectangle().fill(colors.divider).frame(height: 1).padding(.horizontal, 8) }
                    }
                }.padding(.vertical, 4)
            }.frame(height: 320)
                .background(colors.panel, in: RoundedRectangle(cornerRadius: 8))
            Text(error ?? " ").font(.system(size: 11)).foregroundStyle(.red).frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading).lineLimit(2)
            HStack {
                Button("Reset to Defaults") { recording = nil; error = nil; confirmReset = true }
                Spacer()
                if recording != nil { Button("Cancel Recording") { recording = nil; error = nil } }
                Button("Done") { recording = nil; onDone() }.buttonStyle(.borderedProminent).tint(accent)
            }
        }.padding(PlayerLayout.panelInset).frame(width: 380, alignment: .leading)
            .foregroundStyle(colors.foreground)
            .tint(accent)
            .background(colors.background)
            .background(ShortcutCapture(recording: recording != nil, receive: handle))
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                recording = nil; error = nil
            }
            .confirmationDialog("Restore all default shortcuts?", isPresented: $confirmReset) {
                Button("Reset All Shortcuts", role: .destructive) { shortcuts.reset() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Your custom key combinations will be removed.") }
    }
    private func handle(_ event: NSEvent) {
        guard let action = recording else { return }
        if event.keyCode == 53 { recording = nil; error = nil; return }
        let binding = ShortcutBinding(event: event)
        if let failure = shortcuts.assign(binding, to: action) { error = failure }
        else { error = nil; recording = nil }
    }
}
