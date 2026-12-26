import SwiftUI

struct Dashboard: View {
    @ObservedObject var monitor: Monitor
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        GeometryReader { geometry in
            if monitor.profiles.isEmpty && monitor.scanning {
                ProgressView("Поиск профилей…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if monitor.profiles.isEmpty {
                ContentUnavailableView {
                    Label(monitor.hasClient ? "Профили не найдены" : "Нужен совместимый клиент", systemImage: "person.crop.circle.badge.questionmark")
                } description: {
                    Text(monitor.hasClient
                        ? "Войдите в ChatGPT и повторите поиск или выберите папку профиля Codex."
                        : "Установите или обновите ChatGPT или Codex со встроенным клиентом Codex CLI, затем повторите поиск.")
                } actions: {
                    Button("Повторить поиск") { monitor.rescan() }
                        .buttonStyle(.glassProminent)
                    Button("Выбрать папку…") { monitor.addFolder() }
                        .disabled(!monitor.hasClient)
                        .buttonStyle(.glass)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let capacity = max(1, Int((geometry.size.width - 28) / 340))
                let count = min(monitor.profiles.count, capacity)
                let columns = Array(repeating: GridItem(.flexible(), spacing: 20), count: count)
                let height = monitor.profiles.count == count ? max(320, geometry.size.height - 48) : 320
                ScrollView {
                    GlassEffectContainer(spacing: 12) {
                        LazyVGrid(columns: columns, spacing: 20) {
                            ForEach(monitor.profiles, id: \.self) { profile in
                                account(profile)
                                    .frame(maxWidth: .infinity, minHeight: height)
                                    .glassEffect(.regular, in: .rect(cornerRadius: 26))
                            }
                        }
                    }
                    .padding(24)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .background {
            LinearGradient(colors: [.blue.opacity(0.16), .clear, .purple.opacity(0.14)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
        .frame(minWidth: 460, minHeight: 370)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    monitor.addFolder()
                } label: {
                    Label("Добавить папку профиля…", systemImage: "folder.badge.plus")
                }
                .disabled(!monitor.hasClient)
                .help("Выбрать папку профиля Codex")
                Button {
                    monitor.rescan()
                } label: {
                    Label("Найти профили", systemImage: "magnifyingglass")
                }
                .help("Повторить поиск профилей")
                Button {
                    for profile in monitor.profiles { monitor.refresh(profile) }
                } label: {
                    Label("Обновить лимиты", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, isActive: !monitor.busy.isEmpty)
                }
                .keyboardShortcut("r")
                .disabled(monitor.profiles.isEmpty || !monitor.busy.isEmpty)
                .help("Обновить лимиты")
                Button {
                    openSettings()
                } label: {
                    Label("Настройки", systemImage: "gearshape")
                }
                .help("Настройки")
            }
        }
    }

    private func account(_ profile: Profile) -> some View {
        let snapshot = monitor.data[profile]
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label(profile.title, systemImage: profile.symbol)
                    .font(.title.bold())
                    .foregroundStyle(profile.tint)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(profile.title)
                Spacer()
                if monitor.busy.contains(profile) {
                    ProgressView().controlSize(.small)
                }
                if monitor.isCustom(profile) {
                    Menu {
                        Button("Убрать из мониторинга") { monitor.remove(profile) }
                    } label: {
                        Label("Управление профилем", systemImage: "ellipsis.circle")
                    }
                    .labelStyle(.iconOnly)
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
            Divider()
            if let error = monitor.errors[profile] {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let snapshot {
                ForEach(snapshot.windows.indices, id: \.self) { index in
                    LimitRow(limit: snapshot.windows[index])
                }
            } else if monitor.errors[profile] == nil {
                Text("Загрузка лимитов…").foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let snapshot {
                Text("Обновлено \(snapshot.updated.formatted(date: .abbreviated, time: .standard))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
    }
}
