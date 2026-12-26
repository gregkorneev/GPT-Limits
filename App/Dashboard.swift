import SwiftUI

struct Dashboard: View {
    @State private var editing: Profile?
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
        .sheet(item: $editing) { profile in
            ProfileEditor(profile: profile) { title, symbol in
                monitor.customize(profile, title: title, symbol: symbol)
            }
        }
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
                    monitor.refreshAll()
                } label: {
                    Label("Обновить лимиты всех профилей", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, isActive: monitor.refreshing)
                }
                .keyboardShortcut("r")
                .disabled(monitor.refreshing || monitor.profiles.allSatisfy { $0.requiresApproval() })
                .help("Обновить лимиты всех профилей")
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
        let display = profile.presentation()
        let snapshot = monitor.data[profile]
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Button {
                    editing = profile
                } label: {
                    HStack(spacing: 8) {
                        Label(display.title, systemImage: display.symbol)
                            .font(.title.bold())
                            .foregroundStyle(profile.tint)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: "pencil").foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                .help("Изменить название и значок — \(display.title)")
                Spacer()
                if monitor.isRefreshing(profile) {
                    ProgressView().controlSize(.small)
                }
                if !profile.isPrimary && !profile.requiresApproval() {
                    Menu {
                        if profile.isCustom {
                            Button("Убрать из мониторинга") { monitor.remove(profile) }
                        } else {
                            Button("Отозвать доверие") { monitor.revokeApproval(profile) }
                        }
                    } label: {
                        Label("Управление профилем", systemImage: "ellipsis.circle")
                    }
                    .labelStyle(.iconOnly)
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                if !profile.requiresApproval() {
                    MenuBarToggle(profile: profile, title: display.title)
                }
            }
            Divider()
            if let error = monitor.errors[profile] {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if snapshot != nil && monitor.errors[profile] != nil {
                Text("Показаны последние полученные данные.").font(.caption)
            }
            if profile.requiresApproval() {
                Text("Проверьте приложение и папку профиля перед первым запросом.")
                Text(verbatim: profile.appPath + "\n" + profile.home.path)
                    .font(.caption).textSelection(.enabled)
                Button("Доверять этим путям и обновить") { monitor.approve(profile) }
            } else if let snapshot {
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

private struct ProfileEditor: View {
    let profile: Profile
    let save: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var symbol: String

    private static let symbols = [
        "briefcase.fill", "person.fill", "person.2.fill", "house.fill", "building.2.fill", "graduationcap.fill",
        "laptopcomputer", "terminal.fill", "chevron.left.forwardslash.chevron.right", "cpu.fill", "gearshape.fill", "hammer.fill",
        "brain.head.profile", "bubble.left.fill", "lightbulb.fill", "sparkles", "bolt.fill", "star.fill",
        "heart.fill", "flame.fill", "leaf.fill", "pawprint.fill", "moon.fill", "sun.max.fill"
    ]

    init(profile: Profile, save: @escaping (String, String) -> Void) {
        self.profile = profile
        self.save = save
        let display = profile.presentation()
        _title = State(initialValue: display.title)
        _symbol = State(initialValue: display.symbol)
    }

    var body: some View {
        let name = symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        let valid = NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        VStack(alignment: .leading, spacing: 16) {
            Text("Оформление профиля").font(.title2.bold())
            HStack {
                Image(systemName: valid ? name : "questionmark.circle")
                    .font(.title2).foregroundStyle(profile.tint).frame(width: 36)
                TextField(profile.title, text: $title)
                    .accessibilityLabel("Название профиля")
            }
            Text("SF Symbols").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                ForEach(Self.symbols, id: \.self) { item in
                    Button { symbol = item } label: {
                        Image(systemName: item)
                            .font(.title3)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(name == item ? profile.tint.opacity(0.25) : .clear, in: .rect(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(item)
                    .accessibilityLabel(item)
                    .accessibilityAddTraits(name == item ? .isSelected : [])
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                TextField("Имя символа, например book.fill", text: $symbol)
                    .autocorrectionDisabled()
                Text(valid ? "Можно ввести имя другого символа из SF Symbols." : "Такого символа нет в этой версии macOS.")
                    .font(.caption).foregroundStyle(valid ? Color.secondary : .orange)
            }
            Divider()
            HStack {
                Button("По умолчанию") {
                    title = profile.title
                    symbol = profile.defaultSymbol
                }
                Spacer()
                Button("Отмена") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Сохранить") {
                    save(title, name)
                    dismiss()
                }
                .disabled(!valid)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}

private struct MenuBarToggle: View {
    let title: String
    @AppStorage private var visible: Bool

    init(profile: Profile, title: String) {
        self.title = title
        _visible = AppStorage(wrappedValue: true, profile.menuBarKey)
    }

    var body: some View {
        Toggle("Показывать \(title) в строке меню", isOn: $visible)
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
            .fixedSize()
            .help(visible ? "Скрыть из строки меню" : "Показать в строке меню")
    }
}
