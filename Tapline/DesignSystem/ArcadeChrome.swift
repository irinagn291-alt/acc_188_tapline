import SwiftUI
import UIKit

@MainActor
enum ArcadeChrome {
    static func configure(for themeID: ThemeID) {
        let colors = colors(for: themeID)

        let navigation = UINavigationBarAppearance()
        navigation.configureWithOpaqueBackground()
        navigation.backgroundColor = colors.page
        navigation.shadowColor = .clear
        navigation.titleTextAttributes = [.foregroundColor: colors.ink]
        navigation.largeTitleTextAttributes = [.foregroundColor: colors.ink]

        let nav = UINavigationBar.appearance()
        nav.standardAppearance = navigation
        nav.scrollEdgeAppearance = navigation
        nav.compactAppearance = navigation
        nav.tintColor = colors.brand
        nav.barStyle = themeID == .paper ? .default : .black

        let item = UITabBarItemAppearance()
        let titleFont = UIFont.systemFont(ofSize: 10, weight: .semibold)
        item.normal.iconColor = colors.quiet
        item.normal.titleTextAttributes = [.foregroundColor: colors.quiet, .font: titleFont]
        item.selected.iconColor = colors.brand
        item.selected.titleTextAttributes = [.foregroundColor: colors.brand, .font: titleFont]

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = colors.page
        tab.shadowColor = .clear
        tab.stackedLayoutAppearance = item
        tab.inlineLayoutAppearance = item
        tab.compactInlineLayoutAppearance = item

        let bar = UITabBar.appearance()
        bar.standardAppearance = tab
        bar.scrollEdgeAppearance = tab
        bar.tintColor = colors.brand
        bar.unselectedItemTintColor = colors.quiet
        bar.barStyle = themeID == .paper ? .default : .black
    }

    private struct Colors {
        let ink: UIColor
        let quiet: UIColor
        let page: UIColor
        let brand: UIColor
    }

    private static func colors(for themeID: ThemeID) -> Colors {
        switch themeID {
        case .midnight:
            return Colors(
                ink: UIColor(hex: 0xFFFFFF),
                quiet: UIColor(hex: 0xD0D0D0),
                page: UIColor(hex: 0x121212),
                brand: UIColor(hex: 0x3A86FF)
            )
        case .neon:
            return Colors(
                ink: UIColor(hex: 0xF5F0FF),
                quiet: UIColor(hex: 0xC4B5E0),
                page: UIColor(hex: 0x08060F),
                brand: UIColor(hex: 0xFF2E97)
            )
        case .paper:
            return Colors(
                ink: UIColor(hex: 0x101720),
                quiet: UIColor(hex: 0x5A6472),
                page: UIColor(hex: 0xFAF9F6),
                brand: UIColor(hex: 0x0B7285)
            )
        }
    }
}

struct ArcadeMasthead: View {
    @Environment(\.themePalette) private var palette
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.titleFont())
                .foregroundStyle(palette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
            }
        }
        .padding(.horizontal, Theme.spaceS)
        .padding(.top, Theme.spaceXS)
        .padding(.bottom, Theme.spaceXS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
    }
}

private struct ArcadeRootChromeModifier<Accessory: View>: ViewModifier {
    let title: String
    var subtitle: String?
    @ViewBuilder var accessory: () -> Accessory

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    ArcadeMasthead(title: title, subtitle: subtitle)
                    accessory()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Color.clear.frame(width: 1, height: 1)
                }
            }
    }
}

extension View {
    func arcadeRootChrome(title: String, subtitle: String? = nil) -> some View {
        modifier(ArcadeRootChromeModifier(title: title, subtitle: subtitle, accessory: { EmptyView() }))
    }

    func arcadeRootChrome<Accessory: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) -> some View {
        modifier(ArcadeRootChromeModifier(title: title, subtitle: subtitle, accessory: accessory))
    }
}

private extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
