import SwiftUI

// MARK: - Reusable hover tint button style (dark base -> bright on hover)
public struct HoverTintButtonStyle: ButtonStyle {
    public let baseColor: Color
    public let hoverColor: Color

    public init(baseColor: Color, hoverColor: Color) {
        self.baseColor = baseColor
        self.hoverColor = hoverColor
    }

    public func makeBody(configuration: Configuration) -> some View {
        HoverButton(configuration: configuration, baseColor: baseColor, hoverColor: hoverColor)
    }

    private struct HoverButton: View {
        let configuration: Configuration
        let baseColor: Color
        let hoverColor: Color
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background((hovering ? hoverColor : baseColor)
                    .opacity(configuration.isPressed ? 0.65 : 1.0))
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .onHover { hovering = $0 }
        }
    }
}

// MARK: - Generic hover/flash row for list-like UIs (e.g., StartupView)
public struct HoverFlashRow<RowContent: View, TrailingContent: View>: View {
    let onDoubleClick: () -> Void
    @ViewBuilder let content: RowContent
    @ViewBuilder let trailing: TrailingContent

    @State private var hovering = false
    @State private var flashing = false

    // Config
    private let flashDuration: Double

    public init(onDoubleClick: @escaping () -> Void,
                flashDuration: Double = 0.15,
                @ViewBuilder content: () -> RowContent,
                @ViewBuilder trailing: () -> TrailingContent) {
        self.onDoubleClick = onDoubleClick
        self.flashDuration = flashDuration
        self.content = content()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack {
            content
            Spacer()
            trailing
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) {
            withAnimation(.easeInOut(duration: flashDuration)) { flashing = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + flashDuration) {
                withAnimation(.easeOut(duration: 0.1)) { flashing = false }
                // Run the action after the flash so the user can see it
                onDoubleClick()
            }
        }
    }

    private var backgroundColor: Color {
        if flashing {
            return Color.accentColor.opacity(0.22)
        } else if hovering {
            return Color.primary.opacity(0.06)
        } else {
            return Color.clear
        }
    }
}

// MARK: - Table row hover/flash + double-click modifier
// Apply this to EACH TableColumn content so the whole row behaves consistently.
// We stretch the cell to fill the column, and draw a slightly "bleeding" overlay
// so the highlight visually spans across tiny inter-column gaps.
public struct HoverableTableRowModifier<RowID: Hashable>: ViewModifier {
    public let id: RowID
    @Binding public var hoveredID: RowID?
    @Binding public var flashID: RowID?
    public let onDoubleClick: () -> Void

    // Config
    private let flashDuration: Double
    private let bleed: CGFloat

    public init(id: RowID,
                hoveredID: Binding<RowID?>,
                flashID: Binding<RowID?>,
                flashDuration: Double = 0.15,
                bleed: CGFloat = 1.0,
                onDoubleClick: @escaping () -> Void) {
        self.id = id
        self._hoveredID = hoveredID
        self._flashID = flashID
        self.flashDuration = flashDuration
        self.bleed = bleed
        self.onDoubleClick = onDoubleClick
    }

    public func body(content: Content) -> some View {
        content
            // Fill the available column width so overlay/background cover the full cell
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            // Transparent full-cell overlay for hover/double-click hit testing
            .overlay(
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        hoveredID = hovering ? id : (hoveredID == id ? nil : hoveredID)
                    }
                    .onTapGesture(count: 2) {
                        flashID = id
                        withAnimation(.easeInOut(duration: flashDuration)) {}
                        // Delay the action until the flash is visible
                        DispatchQueue.main.asyncAfter(deadline: .now() + flashDuration) {
                            onDoubleClick()
                            // Clear the flash shortly after to fade it out
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                if flashID == id { flashID = nil }
                            }
                        }
                    }
            )
            // Draw the highlight as a bleeding overlay so it looks continuous across columns
            .overlay(
                Rectangle()
                    .inset(by: -bleed)
                    .fill(backgroundColor)
                    .allowsHitTesting(false)
            )
    }

    private var backgroundColor: Color {
        if flashID == id {
            return Color.accentColor.opacity(0.2)
        } else if hoveredID == id {
            return Color.primary.opacity(0.1)
        } else {
            return Color.clear
        }
    }
}

public extension View {
    func hoverableTableRow<RowID: Hashable>(
        id: RowID,
        hoveredID: Binding<RowID?>,
        flashID: Binding<RowID?>,
        flashDuration: Double = 0.15,
        bleed: CGFloat = 1.0,
        onDoubleClick: @escaping () -> Void
    ) -> some View {
        modifier(HoverableTableRowModifier(id: id,
                                           hoveredID: hoveredID,
                                           flashID: flashID,
                                           flashDuration: flashDuration,
                                           bleed: bleed,
                                           onDoubleClick: onDoubleClick))
    }
}
