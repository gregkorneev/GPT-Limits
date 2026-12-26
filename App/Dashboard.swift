import SwiftUI

struct Dashboard: View {
    @ObservedObject var monitor: Monitor
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                GlassEffectContainer(spacing: 12) {
                    HStack(alignment: .top, spacing: 20) {
                        ForEach(Profile.allCases, id: \.self) { profile in
                            account(profile)
                                .frame(maxWidth: .infinity, minHeight: max(320, geometry.size.height - 48))
                                .glassEffect(.regular, in: .rect(cornerRadius: 26))
                        }
                    }
                }
                .padding(24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            LinearGradient(colors: [.blue.opacity(0.16), .clear, .purple.opacity(0.14)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
        .frame(minWidth: 700, minHeight: 370)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    for profile in Profile.allCases { monitor.refresh(profile) }
                } label: {
                    Label("Обновить оба профиля", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, isActive: !monitor.busy.isEmpty)
                }
                .keyboardShortcut("r")
                .disabled(!monitor.busy.isEmpty)
                .help("Обновить оба профиля")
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
                Spacer()
                if monitor.busy.contains(profile) {
                    ProgressView().controlSize(.small)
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
