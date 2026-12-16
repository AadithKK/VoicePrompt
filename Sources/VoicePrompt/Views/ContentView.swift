import SwiftUI

enum VP {
    static let accentA = Color(red: 0.3, green: 0.7, blue: 1.0)
    static let accentB = Color(red: 0.4, green: 0.5, blue: 1.0)
    static let accent = LinearGradient(colors: [accentA, accentB], startPoint: .leading, endPoint: .trailing)
    static let card = Color(white: 0.06)
    static let border = Color(white: 0.1)
    static let secondary = Color(white: 0.45)
}

extension View {
    func vpCard(radius: CGFloat = 14) -> some View {
        background(VP.card)
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(VP.border, lineWidth: 1))
    }
}

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab: Tab = .dashboard
    @State private var hovered: Tab?

    enum Tab: String, CaseIterable, Identifiable {
        case dashboard, history, vocabulary, settings
        var id: String { rawValue }

        var label: String {
            switch self {
            case .dashboard: return "Dashboard"
            case .history: return "History"
            case .vocabulary: return "Vocabulary"
            case .settings: return "Settings"
            }
        }

        var icon: String {
            switch self {
            case .dashboard: return "house.fill"
            case .history: return "clock.fill"
            case .vocabulary: return "textformat.abc"
            case .settings: return "gearshape.fill"
            }
        }
    }

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(VP.accent)
                    Text("VoicePrompt")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 14)

                ForEach(Tab.allCases) { tab in
                    sidebarRow(tab)
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.top, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(white: 0.04))
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            Group {
                switch selectedTab {
                case .dashboard: DashboardView()
                case .history: HistoryView()
                case .vocabulary: VocabularyView()
                case .settings: SettingsView()
                }
            }
            .background(Color.black)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
    }

    private func sidebarRow(_ tab: Tab) -> some View {
        let selected = selectedTab == tab
        return Button { selectedTab = tab } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(selected ? AnyShapeStyle(VP.accent) : AnyShapeStyle(VP.secondary))
                    .frame(width: 18)
                Text(tab.label)
                    .font(.system(size: 13, weight: selected ? .semibold : .medium, design: .rounded))
                    .foregroundColor(selected ? .white : Color(white: 0.7))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected ? VP.accentA.opacity(0.12) : (hovered == tab ? Color(white: 0.08) : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? tab : (hovered == tab ? nil : hovered) }
    }
}
