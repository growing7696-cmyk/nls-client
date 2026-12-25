import SwiftUI

extension Color {
    static let line = Color.white.opacity(0.28)
    static let dim = Color.white.opacity(0.62)
}

/// The wireframe room from the KORSCRIPTERDEV skybox: an inner frame joined to the four corners.
struct Room: Shape {
    func path(in rect: CGRect) -> Path {
        let inner = rect.insetBy(dx: rect.width * 0.3, dy: rect.height * 0.3)
        var path = Path()
        for gap in [0, 5] as [CGFloat] { path.addRect(inner.insetBy(dx: -gap, dy: -gap)) }
        for (from, to) in [
            (CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: inner.minX, y: inner.minY)),
            (CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: inner.maxX, y: inner.minY)),
            (CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: inner.minX, y: inner.maxY)),
            (CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: inner.maxX, y: inner.maxY)),
        ] {
            path.move(to: from)
            path.addLine(to: to)
        }
        return path
    }
}

struct LineButton: ButtonStyle {
    var filled = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: filled ? 15 : 12, weight: filled ? .bold : .medium))
            .foregroundStyle(filled ? .black : .white)
            .padding(.horizontal, filled ? 28 : 12)
            .padding(.vertical, filled ? 12 : 6)
            .background(filled ? Color.white : .black)
            .overlay(Rectangle().stroke(filled ? .white : Color.line))
            .contentShape(Rectangle())
            .opacity(!isEnabled ? 0.35 : configuration.isPressed ? 0.65 : 1)
    }
}

struct LineToggle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Rectangle().fill(configuration.isOn ? .white : .black)
                .overlay(Rectangle().stroke(configuration.isOn ? .white : Color.dim))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Rectangle().fill(configuration.isOn ? .black : .white).frame(width: 14).padding(3)
                }
                .frame(width: 38, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

extension View {
    func lineField() -> some View {
        textFieldStyle(.plain).padding(.horizontal, 8).padding(.vertical, 6).background(.black).overlay(Rectangle().stroke(Color.line))
    }
}

struct Page<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(title).font(.system(size: 26, weight: .bold)).accessibilityAddTraits(.isHeader)
                content
            }
            .padding(32)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

struct Panel<Content: View>: View {
    var title: String?
    var note: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader) }
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(Rectangle().stroke(Color.line))
            if let note { Text(note).font(.system(size: 11)).foregroundStyle(Color.dim) }
        }
    }
}

struct Row<Control: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13))
                if let detail { Text(detail).font(.system(size: 11)).foregroundStyle(Color.dim).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
            control.labelsHidden()
        }
        .frame(minHeight: 24)
    }
}
