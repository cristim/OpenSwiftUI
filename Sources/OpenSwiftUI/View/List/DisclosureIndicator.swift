// Copyright (C) 2026 Lubos Dolezel

import OpenCoreGraphicsShims
public import OpenSwiftUICore

/// The chevron a list row shows when it leads to more content.
@available(OpenSwiftUI_v1_0, *)
public struct _DisclosureIndicator: View {
    public init() {}

    @MainActor
    public var body: some View {
        Chevron()
            .stroke(.tertiary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .frame(width: 6, height: 10)
    }

    private struct Chevron: Shape {
        nonisolated func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            return path
        }
    }
}

@available(*, unavailable)
extension _DisclosureIndicator: Sendable {}
