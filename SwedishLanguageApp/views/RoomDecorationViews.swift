import SwiftUI
import UIKit
import SwiftData

struct DecorRoom: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let accent: Color

    static let all: [DecorRoom] = [
        DecorRoom(id: "living-room", title: "Living Room", subtitle: "A little space to unwind", symbol: "sofa.fill", accent: CozyTheme.forestMoss),
        DecorRoom(id: "bedroom", title: "Bedroom", subtitle: "Make it a softer landing", symbol: "bed.double.fill", accent: CozyTheme.mutedClay),
        DecorRoom(id: "bathroom", title: "Bathroom", subtitle: "A calm corner for yourself", symbol: "shower.fill", accent: CozyTheme.softOlive)
    ]
}

struct CollectedSticker: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let color: Color
    let artworkCrop: CGRect

    static let designs: [(String, String, Color, CGRect)] = [
        ("Croissant", "birthday.cake.fill", CozyTheme.warmTerracotta, CGRect(x: 0.03, y: 0.04, width: 0.35, height: 0.31)),
        ("Fika", "cup.and.saucer.fill", CozyTheme.honeyAmber, CGRect(x: 0.37, y: 0.02, width: 0.29, height: 0.33)),
        ("Monstera", "leaf.fill", CozyTheme.forestMoss, CGRect(x: 0.68, y: 0.04, width: 0.31, height: 0.35)),
        ("Kaffekvarn", "cup.and.saucer.fill", CozyTheme.warmTerracotta, CGRect(x: 0.03, y: 0.38, width: 0.29, height: 0.30)),
        ("Lässtund", "book.fill", CozyTheme.mutedCocoa, CGRect(x: 0.27, y: 0.36, width: 0.42, height: 0.31)),
        ("Böcker", "books.vertical.fill", CozyTheme.warmTerracotta, CGRect(x: 0.68, y: 0.41, width: 0.30, height: 0.27)),
        ("Morgonsol", "sun.max.fill", CozyTheme.honeyAmber, CGRect(x: 0.02, y: 0.69, width: 0.30, height: 0.29)),
        ("Hörlurar", "headphones", CozyTheme.mutedClay, CGRect(x: 0.48, y: 0.64, width: 0.31, height: 0.20)),
        ("Tofflor", "shoe.fill", CozyTheme.mutedClay, CGRect(x: 0.29, y: 0.71, width: 0.25, height: 0.28)),
        ("Miniräknare", "number.square.fill", CozyTheme.softOlive, CGRect(x: 0.51, y: 0.78, width: 0.19, height: 0.20)),
        ("Tvål", "soap.fill", CozyTheme.mutedClay, CGRect(x: 0.68, y: 0.69, width: 0.30, height: 0.29))
    ]

    static func make(id: String) -> CollectedSticker? {
        guard id.hasPrefix("sticker-"), let number = Int(id.dropFirst("sticker-".count)), number > 0 else {
            return nil
        }
        let design = designs[(number - 1) % designs.count]
        return CollectedSticker(id: id, title: design.0, symbol: design.1, color: design.2, artworkCrop: design.3)
    }

    static func orderedIDs(from stored: [String]) -> [String] {
        stored.compactMap { id -> (Int, String)? in
            guard id.hasPrefix("sticker-"),
                  let number = Int(id.dropFirst("sticker-".count)),
                  number > 0 else { return nil }
            return (number, id)
        }
        .sorted { $0.0 < $1.0 }
        .map(\.1)
    }
}

private enum StickerSheetArtwork {
    private static let crops = NSCache<NSString, UIImage>()

    static let image: UIImage? = {
        let name = "pngtree-cute-cozy-morning-routine-planner-sticker-set-png-image_20227920"
        let url = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "recources")
            ?? Bundle.main.url(forResource: name, withExtension: "webp")
        guard let url else { return nil }
        return UIImage(contentsOfFile: url.path)
    }()

    static func crop(_ normalizedRect: CGRect) -> UIImage? {
        let cacheKey = NSString(string: String(format: "%.3f-%.3f-%.3f-%.3f", normalizedRect.minX, normalizedRect.minY, normalizedRect.width, normalizedRect.height))
        if let cached = crops.object(forKey: cacheKey) { return cached }
        guard let image, let cgImage = image.cgImage else { return nil }
        let pixelBounds = CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height)
        let pixelRect = CGRect(
            x: normalizedRect.minX * CGFloat(cgImage.width),
            y: normalizedRect.minY * CGFloat(cgImage.height),
            width: normalizedRect.width * CGFloat(cgImage.width),
            height: normalizedRect.height * CGFloat(cgImage.height)
        ).integral.intersection(pixelBounds)
        guard pixelRect.width > 0, pixelRect.height > 0,
              let cropped = cgImage.cropping(to: pixelRect) else { return nil }
        let result = UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
        crops.setObject(result, forKey: cacheKey)
        return result
    }
}

private struct DieCutStickerImage: View {
    let image: UIImage

    private let borderOffsets: [CGSize] = [
        CGSize(width: -2.5, height: 0), CGSize(width: 2.5, height: 0),
        CGSize(width: 0, height: -2.5), CGSize(width: 0, height: 2.5),
        CGSize(width: -1.8, height: -1.8), CGSize(width: 1.8, height: -1.8),
        CGSize(width: -1.8, height: 1.8), CGSize(width: 1.8, height: 1.8)
    ]

    var body: some View {
        ZStack {
            ForEach(Array(borderOffsets.enumerated()), id: \.offset) { _, offset in
                Image(uiImage: image)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .offset(offset)
            }
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
        .accessibilityHidden(true)
    }
}

struct StickerBadge: View {
    let sticker: CollectedSticker
    var compact: Bool
    var scale: CGFloat
    var isFlipped = false
    var showsLabel = true
    var connectCaptionToArtwork = false

    var body: some View {
        VStack(spacing: connectCaptionToArtwork ? -3 : compact ? 4 : 7) {
            Group {
                if let artwork = StickerSheetArtwork.crop(sticker.artworkCrop) {
                    DieCutStickerImage(image: artwork)
                } else {
                    Image(systemName: sticker.symbol)
                        .font(.system(size: compact ? 30 : 38, weight: .semibold, design: .default))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(sticker.color)
                }
            }
            .scaleEffect(x: isFlipped ? -1 : 1, y: 1)
            .frame(width: compact ? 60 : 76, height: compact ? 60 : 76)
            if showsLabel {
                DieCutStickerCaption(
                    text: sticker.title,
                    font: compact ? .caption2.weight(.medium) : .caption.weight(.medium),
                    color: CozyTheme.espressoBrown
                )
                .lineLimit(compact ? 2 : 1)
                .multilineTextAlignment(.center)
                .frame(maxWidth: compact ? 66 : 82)
            }
        }
        .padding(connectCaptionToArtwork ? 2 : 0)
        .background {
            if connectCaptionToArtwork {
                ZStack {
                    StickerCutline().fill(Color.white)
                    StickerCutline().stroke(
                        Color.white,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                    )
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(sticker.title)
        .scaleEffect(scale)
    }
}

private struct DieCutStickerCaption: View {
    let text: String
    let font: Font
    let color: Color

    private let outlineOffsets: [CGSize] = [
        CGSize(width: -3.2, height: 0), CGSize(width: 3.2, height: 0),
        CGSize(width: 0, height: -3.2), CGSize(width: 0, height: 3.2),
        CGSize(width: -2.4, height: -2.4), CGSize(width: 2.4, height: -2.4),
        CGSize(width: -2.4, height: 2.4), CGSize(width: 2.4, height: 2.4)
    ]

    var body: some View {
        ZStack {
            ForEach(Array(outlineOffsets.enumerated()), id: \.offset) { _, offset in
                Text(text)
                    .font(font)
                    .foregroundStyle(.white)
                    .offset(offset)
            }
            Text(text)
                .font(font)
                .foregroundStyle(color)
        }
        .fixedSize(horizontal: false, vertical: true)
        .shadow(color: Color.black.opacity(0.12), radius: 1.5, x: 0, y: 1)
    }
}

private struct StickerCutline: Shape {
    func path(in rect: CGRect) -> Path {
        let point: (CGFloat, CGFloat) -> CGPoint = { x, y in
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }

        var path = Path()
        path.move(to: point(0.50, 0.04))
        path.addCurve(to: point(0.81, 0.12), control1: point(0.62, 0.00), control2: point(0.74, 0.04))
        path.addCurve(to: point(0.95, 0.39), control1: point(0.92, 0.18), control2: point(0.98, 0.29))
        path.addCurve(to: point(0.86, 0.63), control1: point(0.96, 0.51), control2: point(0.92, 0.58))
        path.addCurve(to: point(0.96, 0.77), control1: point(0.82, 0.68), control2: point(0.95, 0.68))
        path.addCurve(to: point(0.94, 0.91), control1: point(0.99, 0.83), control2: point(0.99, 0.88))
        path.addCurve(to: point(0.82, 0.97), control1: point(0.91, 0.97), control2: point(0.88, 0.98))
        path.addLine(to: point(0.18, 0.97))
        path.addCurve(to: point(0.06, 0.91), control1: point(0.12, 0.98), control2: point(0.09, 0.97))
        path.addCurve(to: point(0.04, 0.77), control1: point(0.01, 0.88), control2: point(0.01, 0.83))
        path.addCurve(to: point(0.14, 0.63), control1: point(0.05, 0.68), control2: point(0.18, 0.68))
        path.addCurve(to: point(0.05, 0.39), control1: point(0.08, 0.58), control2: point(0.04, 0.51))
        path.addCurve(to: point(0.19, 0.12), control1: point(0.02, 0.29), control2: point(0.08, 0.18))
        path.addCurve(to: point(0.50, 0.04), control1: point(0.26, 0.04), control2: point(0.38, 0.00))
        path.closeSubpath()
        return path
    }
}

struct StickerShelf: View {
    let stickerIDs: [String]
    @Binding var isExpanded: Bool

    private var stickers: [CollectedSticker] {
        stickerIDs.compactMap { id in
            MainActor.assumeIsolated { CollectedSticker.make(id: id) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.headline)
                        .foregroundStyle(CozyTheme.forestMoss)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sticker shelf")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text("\(stickers.count) collected")
                            .font(.caption)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                    }
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.up")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                .padding(.horizontal, 18)
                .frame(height: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                if stickers.isEmpty {
                    VStack(spacing: 5) {
                        Text("Your first sticker is waiting")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text("Finish a lesson to collect a room decoration.")
                            .font(.caption)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                    }
                    .frame(maxWidth: .infinity, minHeight: 92)
                    .padding(.horizontal, 18)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(stickers) { sticker in
                                StickerBadge(sticker: sticker, compact: true, scale: 1)
                                    .frame(width: 72)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 14)
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(CozyTheme.linenCream)
                .shadow(color: CozyTheme.espressoBrown.opacity(0.13), radius: 15, x: 0, y: -4)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

struct RoomStickerShelf: View {
    let stickerIDs: [String]
    let coordinateSpace: String
    let onDragChanged: (String, CGPoint) -> Void
    let onDragEnded: (String, CGPoint) -> Void
    @Binding var isExpanded: Bool

    private var stickers: [CollectedSticker] {
        stickerIDs.compactMap { id in
            MainActor.assumeIsolated { CollectedSticker.make(id: id) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack {
                    Label("Sticker shelf", systemImage: "square.grid.2x2.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                    Text("\(stickers.count)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CozyTheme.forestMoss)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(CozyTheme.forestMoss.opacity(0.12), in: Capsule())
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.up")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                .padding(.horizontal, 18)
                .frame(height: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                if stickers.isEmpty {
                    Text("Complete a lesson to collect your first sticker.")
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .frame(maxWidth: .infinity, minHeight: 68)
                        .padding(.horizontal, 18)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(stickers) { sticker in
                                StickerBadge(sticker: sticker, compact: true, scale: 1)
                                    .frame(width: 72)
                                    .contentShape(Rectangle())
                                    .gesture(
                                        DragGesture(minimumDistance: 8, coordinateSpace: .named(coordinateSpace))
                                            .onChanged { value in onDragChanged(sticker.id, value.location) }
                                            .onEnded { value in onDragEnded(sticker.id, value.location) }
                                    )
                            }
                        }
                        .padding(.horizontal, 15)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                    }
                }
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(CozyTheme.linenCream)
                .shadow(color: CozyTheme.espressoBrown.opacity(0.14), radius: 15, x: 0, y: -4)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
    }
}

struct DecoratedRoomView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allPlacements: [RoomStickerPlacement]
    let room: DecorRoom
    let stickerIDs: [String]
    @State private var shelfExpanded = false
    @State private var selectedPlacementID: UUID?
    @State private var draggingStickerID: String?
    @State private var dragLocation: CGPoint?
    @State private var movingPlacementID: UUID?
    @State private var transformingPlacementID: UUID?
    @State private var suppressRepositionForPlacementID: UUID?
    @State private var startingScale = 1.0
    @State private var startingRotation = 0.0

    private let coordinateSpace = "decor-room-canvas"
    private let headerHeight: CGFloat = 58
    private let collapsedShelfHeight: CGFloat = 56

    private var placements: [RoomStickerPlacement] {
        allPlacements.filter { $0.roomID == room.id }
    }

    var body: some View {
        GeometryReader { geometry in
            let shelfHeight = shelfExpanded ? min(178, geometry.size.height * 0.28) : collapsedShelfHeight
            let canvasHeight = max(120, geometry.size.height - headerHeight - shelfHeight)
            VStack(spacing: 0) {
                header
                    .frame(height: headerHeight)

                ZStack {
                    roomBackdrop
                        .onTapGesture { selectedPlacementID = nil }
                    ForEach(placements.filter { $0.roomID == room.id }) { placement in
                        if let sticker = MainActor.assumeIsolated({ CollectedSticker.make(id: placement.stickerID) }) {
                            placedSticker(placement, sticker: sticker, width: geometry.size.width, height: canvasHeight)
                        }
                    }

                    if let draggingStickerID,
                       let sticker = MainActor.assumeIsolated({ CollectedSticker.make(id: draggingStickerID) }),
                       let dragLocation {
                        StickerBadge(sticker: sticker, compact: true, scale: 1.08)
                            .opacity(0.78)
                            .position(x: dragLocation.x, y: dragLocation.y - headerHeight)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                RoomStickerShelf(
                    stickerIDs: stickerIDs,
                    coordinateSpace: coordinateSpace,
                    onDragChanged: { id, point in
                        selectedPlacementID = nil
                        draggingStickerID = id
                        dragLocation = point
                    },
                    onDragEnded: { id, point in
                        addSticker(id, at: point, canvasWidth: geometry.size.width, canvasHeight: canvasHeight)
                        draggingStickerID = nil
                        dragLocation = nil
                    },
                    isExpanded: $shelfExpanded
                )
                .frame(height: shelfHeight, alignment: .top)
            }
            .background(CozyTheme.warmOat)
            .coordinateSpace(name: coordinateSpace)
            .background(AppBackground().ignoresSafeArea())
        }
        .statusBarHidden()
    }

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .frame(width: 40, height: 40)
                    .background(CozyTheme.linenCream, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close room")

            VStack(alignment: .leading, spacing: 2) {
                Text(room.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text("Tap a sticker for controls. Drag the center button to resize and rotate.")
                    .font(.caption2)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
            .padding(.leading, 5)
            Spacer()
        }
        .padding(.horizontal, 16)
        .background(CozyTheme.warmOat)
    }

    private var roomBackdrop: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                ZStack(alignment: .center) {
                    CozyTheme.linenCream
                    Circle()
                        .fill(room.accent.opacity(0.12))
                        .frame(width: geometry.size.width * 0.8)
                        .offset(x: geometry.size.width * 0.4, y: -geometry.size.height * 0.2)
                    RoundedRectangle(cornerRadius: 20)
                        .fill(CozyTheme.warmOat.opacity(0.65))
                        .frame(width: geometry.size.width * 0.25, height: geometry.size.height * 0.22)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(room.accent.opacity(0.28), lineWidth: 3)
                        )
                        .overlay {
                            Rectangle().fill(room.accent.opacity(0.2)).frame(width: 3)
                            Rectangle().fill(room.accent.opacity(0.2)).frame(height: 3)
                        }
                        .position(x: geometry.size.width * 0.78, y: geometry.size.height * 0.2)
                    Image(systemName: room.symbol)
                        .font(.system(size: min(geometry.size.width * 0.48, 190), weight: .light))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(room.accent.opacity(0.12))
                        .position(x: geometry.size.width * 0.28, y: geometry.size.height * 0.72)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Rectangle()
                    .fill(CozyTheme.toastedAlmond.opacity(0.68))
                    .frame(height: geometry.size.height * 0.12)
            }
        }
    }

    private func displayPosition(for placement: RoomStickerPlacement, width: CGFloat, height: CGFloat) -> CGPoint {
        if movingPlacementID == placement.id, let dragLocation {
            return CGPoint(x: dragLocation.x, y: dragLocation.y - headerHeight)
        }
        return CGPoint(x: CGFloat(placement.x) * width, y: CGFloat(placement.y) * height)
    }

    private func placedSticker(
        _ placement: RoomStickerPlacement,
        sticker: CollectedSticker,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let isMoving = movingPlacementID == placement.id
        let isSelected = selectedPlacementID == placement.id
        let scale = CGFloat(placement.scale) * (isMoving ? 1.12 : 1)
        let badge = StickerBadge(
            sticker: sticker,
            compact: true,
            scale: scale,
            isFlipped: placement.isFlipped,
            showsLabel: isSelected,
            connectCaptionToArtwork: isSelected
        )
            .rotationEffect(.degrees(placement.rotation))
            .shadow(color: CozyTheme.espressoBrown.opacity(0.12), radius: 7, x: 0, y: 4)

        return badge
            .simultaneousGesture(
                TapGesture().onEnded {
                    selectedPlacementID = selectedPlacementID == placement.id ? nil : placement.id
                }
            )
            .gesture(repositionGesture(for: placement, width: width, height: height))
            .overlay(alignment: .topTrailing) {
                if isSelected && !isMoving {
                    stickerActionMenu(for: placement)
                        .offset(x: CGFloat(placement.x) > 0.58 ? -92 : 116, y: -30)
                        .zIndex(2)
                }
            }
            .position(displayPosition(for: placement, width: width, height: height))
            .zIndex(isSelected ? 1 : 0)
    }

    private func addSticker(_ stickerID: String, at point: CGPoint, canvasWidth: CGFloat, canvasHeight: CGFloat) {
        let localY = point.y - headerHeight
        guard localY >= 0, localY <= canvasHeight, point.x >= 0, point.x <= canvasWidth else { return }
        modelContext.insert(
            RoomStickerPlacement(
                roomID: room.id,
                stickerID: stickerID,
                x: min(max(Double(point.x / canvasWidth), 0.08), 0.92),
                y: min(max(Double(localY / canvasHeight), 0.10), 0.88)
            )
        )
        try? modelContext.save()
    }

    private func stickerActionMenu(for placement: RoomStickerPlacement) -> some View {
        HStack(spacing: 5) {
            Button {
                placement.isFlipped.toggle()
                try? modelContext.save()
            } label: {
                Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                    .font(.system(size: 13, weight: .bold, design: .default))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .frame(width: 32, height: 32)
                    .background(CozyTheme.warmOat, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(placement.isFlipped ? "Unflip sticker" : "Flip sticker")

            Button {} label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .bold, design: .default))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .frame(width: 32, height: 32)
                    .background(CozyTheme.warmOat, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .simultaneousGesture(transformGesture(for: placement))
            .accessibilityLabel("Hold and drag diagonally to resize and rotate sticker")

            Button(role: .destructive) {
                removeSticker(placement)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .semibold, design: .default))
                    .foregroundStyle(CozyTheme.warmTerracotta)
                    .frame(width: 32, height: 32)
                    .background(CozyTheme.warmTerracotta.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove sticker")
        }
        .padding(5)
        .background(CozyTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.16), radius: 8, x: 0, y: 4)
    }

    private func removeSticker(_ placement: RoomStickerPlacement) {
        selectedPlacementID = nil
        modelContext.delete(placement)
        try? modelContext.save()
    }

    private func transformGesture(for placement: RoomStickerPlacement) -> some Gesture {
        LongPressGesture(minimumDuration: 0.15)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag?) = value else { return }
                if transformingPlacementID != placement.id {
                    transformingPlacementID = placement.id
                    suppressRepositionForPlacementID = placement.id
                    startingScale = placement.scale
                    startingRotation = placement.rotation
                }

                let sizeChange = -Double(drag.translation.height) / 180
                placement.scale = min(max(startingScale + sizeChange, 0.65), 1.9)
                placement.rotation = startingRotation + Double(drag.translation.width) * 0.8
            }
            .onEnded { _ in
                guard transformingPlacementID == placement.id else { return }
                try? modelContext.save()
                transformingPlacementID = nil
            }
    }

    private func repositionGesture(
        for placement: RoomStickerPlacement,
        width: CGFloat,
        height: CGFloat
    ) -> some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(coordinateSpace)))
            .onChanged { value in
                guard suppressRepositionForPlacementID != placement.id else { return }
                switch value {
                case .second(true, let drag?):
                    selectedPlacementID = nil
                    movingPlacementID = placement.id
                    dragLocation = drag.location
                case .second(true, nil):
                    selectedPlacementID = nil
                    movingPlacementID = placement.id
                default:
                    break
                }
            }
            .onEnded { value in
                if suppressRepositionForPlacementID == placement.id {
                    suppressRepositionForPlacementID = nil
                    movingPlacementID = nil
                    dragLocation = nil
                    return
                }
                guard case .second(true, let drag?) = value else {
                    movingPlacementID = nil
                    dragLocation = nil
                    return
                }
                let localY = drag.location.y - headerHeight
                guard localY >= 0, localY <= height, drag.location.x >= 0, drag.location.x <= width else {
                    movingPlacementID = nil
                    dragLocation = nil
                    return
                }
                placement.x = min(max(Double(drag.location.x / width), 0.08), 0.92)
                placement.y = min(max(Double(localY / height), 0.10), 0.88)
                try? modelContext.save()
                movingPlacementID = nil
                dragLocation = nil
            }
    }

}
