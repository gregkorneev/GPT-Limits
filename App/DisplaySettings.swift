import ServiceManagement
import SwiftUI

private struct LoginItemToggle: View {
    @State private var status = SMAppService.mainApp.status
    @State private var errorMessage: String?

    var body: some View {
        Toggle("Запускать при входе в macOS", isOn: Binding(
            get: { status == .enabled },
            set: setEnabled
        ))
        .toggleStyle(.switch)
        .onAppear { status = SMAppService.mainApp.status }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
        if status == .requiresApproval {
            Button("Разрешить автозапуск в Системных настройках…") {
                SMAppService.openSystemSettingsLoginItems()
            }
            .buttonStyle(.link)
        } else if let errorMessage {
            Text(errorMessage)
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func setEnabled(_ enabled: Bool) {
        let service = SMAppService.mainApp
        errorMessage = nil
        defer { status = service.status }
        do {
            if enabled {
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if service.status != .enabled {
                    try service.register()
                }
            } else if service.status == .enabled {
                try service.unregister()
            }
        } catch {
            errorMessage = "Не удалось изменить автозапуск. " + error.localizedDescription
        }
    }
}

struct DisplaySettings: View {
    let updateDock: () -> Void
    @AppStorage("showDock") private var showDock = false
    @AppStorage("compactLabels") private var compact = false
    @AppStorage("showWeek") private var showWeek = false

    var body: some View {
        Form {
            Section("Приложение") {
                LoginItemToggle()
                Toggle("Оставлять значок в Dock после закрытия окна", isOn: $showDock)
                    .onChange(of: showDock) { updateDock() }
            }
            Section("Строка меню") {
                Toggle("Скрыть названия профилей", isOn: $compact)
                Picker("Показывать остаток", selection: $showWeek) {
                    Text("За 5 часов").tag(false)
                    Text("За неделю").tag(true)
                }
                .pickerStyle(.segmented)
                Text("Если выбранный период недоступен, отображается первый доступный лимит.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 365)
    }
}
