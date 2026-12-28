import SwiftUI

struct SettingsView: View {
  @ObservedObject var controller: Controller
  @State private var confirmingReset = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text("Window shortcuts").font(.title2.bold())
        Spacer()
        Picker("Display", selection: $controller.editing) {
          ForEach(Orientation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .frame(width: 218)
        .disabled(controller.recording != nil)
      }
      status
      HStack(alignment: .top, spacing: 16) {
        VStack(spacing: 12) {
          group("Halves", 0)
          group("Corners", 1)
          group("Displays", 4)
        }
        VStack(spacing: 12) {
          group("Thirds", 2)
          group("Two thirds", 3)
          group("Window", 5)
        }
      }
      Text(
        controller.message
          ?? (controller.recording == nil
            ? "Click a shortcut to change it. Tiler switches profiles with the focused window."
            : "Press a shortcut. Delete clears it and Escape cancels.")
      )
      .foregroundStyle(controller.message == nil ? Color.secondary : Color.orange)
      .font(.callout).lineLimit(2).frame(height: 28, alignment: .leading)
      Divider()
      HStack(spacing: 18) {
        Toggle(
          "Open at login",
          isOn: Binding(get: { controller.login }, set: { controller.setLogin($0) }))
        Stepper("Gap  \(controller.gap) pt", value: $controller.gap, in: 0...32)
          .monospacedDigit().fixedSize()
        Spacer()
        Button("Reset \(controller.editing.rawValue.lowercased())…") { confirmingReset = true }
          .confirmationDialog(
            "Restore default shortcuts for this profile?", isPresented: $confirmingReset
          ) {
            Button("Reset shortcuts", role: .destructive) { controller.reset() }
          }
      }
    }
    .padding(22)
    .frame(width: 636)
    .background(.background)
  }

  private var status: some View {
    HStack {
      if !controller.trusted {
        Label("Tiler needs Accessibility access.", systemImage: "lock")
        Spacer()
        Button("Repair…", action: controller.repairAccess)
        Button("Open Accessibility…", action: controller.requestAccess)
      } else if controller.magnetRunning {
        Label(
          "Quit Magnet to free your shortcuts. Turn off its login item too.",
          systemImage: "pause.circle")
        Spacer()
        Button("Quit Magnet", action: controller.quitMagnet)
      } else if controller.paused {
        Label("Shortcuts paused", systemImage: "pause.circle")
        Spacer()
        Button("Resume") { controller.paused = false }
      } else if controller.recording != nil {
        Label("Listening for a shortcut…", systemImage: "keyboard")
        Spacer()
        Button("Cancel", action: controller.cancelRecording)
      } else if !controller.conflicts.isEmpty {
        Label(
          "Some \(controller.active.rawValue.lowercased()) shortcuts are in use.",
          systemImage: "exclamationmark.triangle")
        Spacer()
        Button("Retry") { controller.refresh(force: true) }
      } else {
        Label(
          "\(controller.active.rawValue) shortcuts active", systemImage: "checkmark.circle.fill"
        )
        .foregroundStyle(.green)
        Spacer()
        Button("Pause") { controller.paused = true }
      }
    }
    .font(.callout)
    .frame(minHeight: 26)
    .padding(10)
    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
  }

  private func group(_ title: String, _ index: Int) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(title).font(.headline).foregroundStyle(.secondary)
      ForEach(Action.groups[index], id: \.self) { action in
        let name = action.title(controller.editing)
        let selected = controller.recording == action
        let shortcut = controller.bindings[controller.editing][action]?.label ?? "Set…"
        HStack {
          LayoutIcon(action: action, profile: controller.editing)
            .frame(width: 22, height: 20)
          Text(name)
          Spacer()
          if controller.active == controller.editing && controller.conflicts.contains(action) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
              .help("Another app or macOS has reserved this shortcut.")
          }
          Button {
            controller.record(action)
          } label: {
            Text(selected ? "Type…" : shortcut)
              .frame(minWidth: 64).lineLimit(1)
              .foregroundStyle(selected ? Color.accentColor : Color.primary)
          }
          .accessibilityLabel("\(name), \(shortcut)")
        }.frame(height: 27)
      }
    }
    .padding(10)
    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
  }
}

private struct LayoutIcon: View {
  let action: Action
  let profile: Orientation

  var body: some View {
    switch action {
    case .restore: Image(systemName: "arrow.uturn.backward")
    case .center: Image(systemName: "rectangle.center.inset.filled")
    case .nextDisplay: Image(systemName: "arrow.right.square")
    case .previousDisplay: Image(systemName: "arrow.left.square")
    default:
      let size =
        profile == .landscape ? CGSize(width: 20, height: 14) : CGSize(width: 14, height: 20)
      let frame = CGRect(origin: .zero, size: size)
      let tile = Display(frame: frame, area: frame).target(action, window: frame, gap: 0)
      ZStack(alignment: .topLeading) {
        RoundedRectangle(cornerRadius: 2).stroke(.secondary)
        Rectangle().fill(Color.accentColor).frame(width: tile.width, height: tile.height)
          .offset(x: tile.minX, y: tile.minY)
      }
      .frame(width: size.width, height: size.height)
      .clipShape(RoundedRectangle(cornerRadius: 2))
    }
  }
}
