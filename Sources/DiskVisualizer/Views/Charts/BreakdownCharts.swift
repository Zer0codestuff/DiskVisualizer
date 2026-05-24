import SwiftUI

struct CategoryBreakdownChart: View {
    var segments: [UsageBreakdownSegment]
    var totalBytes: Int64
    @Binding var selection: DiskVisualizationSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Categories", systemImage: "chart.pie")
                .font(.headline)

            HStack(spacing: 16) {
                ZStack {
                    ForEach(ringSegments) { segment in
                        RingSegmentShape(startAngle: segment.startAngle, endAngle: segment.endAngle)
                            .stroke(segment.category.tint, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    }

                    VStack(spacing: 2) {
                        Text(DiskSizeFormatter.string(from: totalBytes))
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                        Text("indexed")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 108, height: 108)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(segments.prefix(6)) { segment in
                        Button {
                            selection = .category(segment.category)
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(segment.category.tint)
                                    .frame(width: 8, height: 8)
                                Text(segment.category.title)
                                    .lineLimit(1)
                                Spacer()
                                Text(DiskSizeFormatter.string(from: segment.sizeBytes))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .font(.caption)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }

    private var ringSegments: [CategoryRingSegment] {
        var cursor = Angle.degrees(-90)
        return segments.map { segment in
            let fraction = max(Double(segment.sizeBytes) / Double(max(totalBytes, 1)), 0.004)
            let next = cursor + .degrees(360 * fraction)
            defer { cursor = next }
            return CategoryRingSegment(category: segment.category, startAngle: cursor, endAngle: next)
        }
    }
}

struct ExtensionBreakdownChart: View {
    var segments: [ExtensionBreakdownSegment]
    @Binding var selection: DiskVisualizationSelection

    private var maxBytes: Int64 {
        max(segments.map(\.sizeBytes).max() ?? 1, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Extensions", systemImage: "chart.bar.xaxis")
                .font(.headline)

            VStack(spacing: 9) {
                ForEach(segments.prefix(8)) { segment in
                    Button {
                        selection = .fileExtension(segment.fileExtension)
                    } label: {
                        HStack(spacing: 10) {
                            Text(".\(segment.fileExtension)")
                                .font(.caption.weight(.semibold))
                                .frame(width: 52, alignment: .leading)
                                .lineLimit(1)

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(.quaternary)

                                    Capsule()
                                        .fill(segment.category.tint.opacity(0.65))
                                        .frame(width: max(4, proxy.size.width * CGFloat(Double(segment.sizeBytes) / Double(maxBytes))))
                                }
                            }
                            .frame(height: 8)

                            Text(DiskSizeFormatter.string(from: segment.sizeBytes))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 72, alignment: .trailing)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }
}

private struct CategoryRingSegment: Identifiable {
    var id: VisualizationFileCategory { category }
    var category: VisualizationFileCategory
    var startAngle: Angle
    var endAngle: Angle
}

private struct RingSegmentShape: Shape {
    var startAngle: Angle
    var endAngle: Angle

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(rect.width, rect.height) / 2 - 7
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        return path
    }
}
