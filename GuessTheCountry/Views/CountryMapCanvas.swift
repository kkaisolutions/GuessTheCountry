import SwiftUI

struct CountryMapCanvas: View {
    let features: [CountryFeature]
    let mapAspect: CGFloat
    @Binding var viewport: MapViewportState
    let selectedCountryCode: String?
    let targetCountryCode: String?
    let hintedCountryCode: String?
    let wrongCountryCode: String?
    let showCapitalDots: Bool
    let interactionsEnabled: Bool
    let onCountryTap: (CountryFeature?) -> Void
    let onBackgroundTap: () -> Void

    @GestureState private var dragTranslation: CGSize = .zero
    @GestureState private var pinchAmount: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let mapRect = mapFrame(in: size)
            let effectiveScale = MapViewportState.clampScale(viewport.settledScale * pinchAmount)
            let dragDamping = dragDamping(for: effectiveScale)
            let rawOffset = CGSize(
                width: viewport.settledOffset.width + dragTranslation.width * dragDamping,
                height: viewport.settledOffset.height + dragTranslation.height * dragDamping
            )
            let effectiveOffset = MapViewportState.clampOffset(rawOffset, in: size, mapRect: mapRect, scale: effectiveScale)
            let renderState = RenderState(
                mapRect: mapRect,
                center: CGPoint(x: mapRect.midX, y: mapRect.midY),
                scale: effectiveScale,
                offset: effectiveOffset
            )

            ZStack {
                Canvas { context, canvasSize in
                    drawMap(in: &context, renderState: renderState, canvasSize: canvasSize)
                }
                .drawingGroup()

                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(interactionsEnabled)
                    .gesture(mapGestures(size: size, mapRect: mapRect))
                    .simultaneousGesture(
                        tapGestures(size: size, mapRect: mapRect)
                    )
                    .accessibilityLabel("Pasaules karte")
                    .accessibilityHint("Pārvieto karti vai pieskaries valstij, lai redzētu tās nosaukumu un karogu.")
            }
        }
    }

    private func mapGestures(size: CGSize, mapRect: CGRect) -> some Gesture {
        let drag = DragGesture(minimumDistance: 0)
            .updating($dragTranslation) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                let scale = MapViewportState.clampScale(viewport.settledScale * pinchAmount)
                let damping = dragDamping(for: scale)
                let candidate = CGSize(
                    width: viewport.settledOffset.width + value.translation.width * damping,
                    height: viewport.settledOffset.height + value.translation.height * damping
                )
                let clamped = MapViewportState.clampOffset(candidate, in: size, mapRect: mapRect, scale: scale)
                viewport.commit(clampedOffset: clamped, clampedScale: scale)
            }

        let magnify = MagnifyGesture()
            .updating($pinchAmount) { value, state, _ in
                state = value.magnification
            }
            .onEnded { value in
                let scale = MapViewportState.clampScale(viewport.settledScale * value.magnification)
                let damping = dragDamping(for: scale)
                let candidate = CGSize(
                    width: viewport.settledOffset.width + dragTranslation.width * damping,
                    height: viewport.settledOffset.height + dragTranslation.height * damping
                )
                let clamped = MapViewportState.clampOffset(candidate, in: size, mapRect: mapRect, scale: scale)
                viewport.commit(clampedOffset: clamped, clampedScale: scale)
            }

        return drag.simultaneously(with: magnify)
    }

    private func tapGestures(size: CGSize, mapRect: CGRect) -> some Gesture {
        SpatialTapGesture(count: 2)
            .onEnded { value in
                handleDoubleTap(at: value.location, in: size, mapRect: mapRect)
            }
            .exclusively(
                before: SpatialTapGesture()
                    .onEnded { value in
                        handleTap(at: value.location, in: size, mapRect: mapRect)
                    }
            )
    }

    private func drawMap(in context: inout GraphicsContext, renderState: RenderState, canvasSize: CGSize) {
        let oceanShape = Path(roundedRect: CGRect(origin: .zero, size: canvasSize), cornerRadius: 0)
        context.fill(
            oceanShape,
            with: .linearGradient(
                Gradient(colors: [AppTheme.oceanTop, AppTheme.oceanBottom]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: canvasSize.height)
            )
        )

        for feature in features {
            let path = featurePath(feature, renderState: renderState)
            let isSelected = feature.id == selectedCountryCode
            let isHinted = feature.id == hintedCountryCode
            let isWrong = feature.id == wrongCountryCode

            context.fill(path, with: .color(feature.displayColor.opacity(isSelected ? 0.92 : 0.98)))
            context.stroke(path, with: .color(AppTheme.border), lineWidth: isSelected ? 1.4 : 0.7)

            if isHinted {
                let halo = path.cgPath.copy(strokingWithWidth: 12, lineCap: .round, lineJoin: .round, miterLimit: 10)
                context.fill(Path(halo), with: .color(AppTheme.targetGlow.opacity(0.20)))
                context.stroke(path, with: .color(AppTheme.targetGlow), lineWidth: 2.8)
            }

            if isWrong {
                let halo = path.cgPath.copy(strokingWithWidth: 9, lineCap: .round, lineJoin: .round, miterLimit: 10)
                context.fill(Path(halo), with: .color(AppTheme.wrongGlow.opacity(0.16)))
                context.stroke(path, with: .color(AppTheme.wrongGlow), lineWidth: 2.4)
            }

            if isSelected {
                let glow = path.cgPath.copy(strokingWithWidth: 9, lineCap: .round, lineJoin: .round, miterLimit: 10)
                context.fill(Path(glow), with: .color(AppTheme.highlightGlow.opacity(0.14)))
                context.stroke(path, with: .color(AppTheme.borderStrong), lineWidth: 2.4)
            }
        }

        if showCapitalDots {
            drawCapitals(in: &context, renderState: renderState)
        }
    }

    private func drawCapitals(in context: inout GraphicsContext, renderState: RenderState) {
        for feature in features {
            guard let capitalPoint = feature.capitalPoint else { continue }
            let point = render(capitalPoint, in: renderState)
            let isSelected = feature.id == selectedCountryCode
            let isHinted = feature.id == hintedCountryCode
            let radius: CGFloat = isSelected || isHinted ? 4.8 : 2.8
            let dotRect = CGRect(
                x: point.x - radius,
                y: point.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            context.fill(
                Path(ellipseIn: dotRect),
                with: .color(isSelected || isHinted ? AppTheme.capitalSelected : AppTheme.capitalDot)
            )
            context.stroke(
                Path(ellipseIn: dotRect),
                with: .color(AppTheme.capitalStroke),
                lineWidth: isSelected || isHinted ? 1.4 : 1
            )
        }
    }

    private func handleTap(at location: CGPoint, in size: CGSize, mapRect: CGRect) {
        let renderState = currentRenderState(size: size, mapRect: mapRect)
        let sorted = features.sorted { $0.area < $1.area }

        for feature in sorted {
            let path = featurePath(feature, renderState: renderState)
            let bounds = path.cgPath.boundingBoxOfPath
            let hitWidth = max(10, min(22, 18 / renderState.scale + 6))
            let hitOutline = path.cgPath.copy(strokingWithWidth: hitWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)
            let haloBounds = bounds.insetBy(dx: -hitWidth * 0.35, dy: -hitWidth * 0.35)
            let shouldUseHalo = min(bounds.width, bounds.height) < 26 || bounds.width * bounds.height < 800

            if path.cgPath.contains(location, using: .evenOdd, transform: .identity)
                || (shouldUseHalo && haloBounds.contains(location) && hitOutline.contains(location)) {
                onCountryTap(feature)
                return
            }
        }

        onBackgroundTap()
    }

    private func handleDoubleTap(at location: CGPoint, in size: CGSize, mapRect: CGRect) {
        let normalizedPoint = normalize(location, size: size, mapRect: mapRect)
        let zoomedViewport = MapViewportState.zoomedViewport(
            from: viewport.currentOffset,
            currentScale: MapViewportState.clampScale(viewport.currentScale),
            around: normalizedPoint,
            factor: 1.7,
            in: size,
            mapRect: mapRect
        )
        withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
            viewport.commit(clampedOffset: zoomedViewport.offset, clampedScale: zoomedViewport.scale)
        }
    }

    private func currentRenderState(size: CGSize, mapRect: CGRect) -> RenderState {
        let scale = MapViewportState.clampScale(viewport.currentScale)
        let offset = MapViewportState.clampOffset(viewport.currentOffset, in: size, mapRect: mapRect, scale: scale)
        return RenderState(
            mapRect: mapRect,
            center: CGPoint(x: mapRect.midX, y: mapRect.midY),
            scale: scale,
            offset: offset
        )
    }

    private func normalize(_ location: CGPoint, size: CGSize, mapRect: CGRect) -> CGPoint {
        let renderState = currentRenderState(size: size, mapRect: mapRect)
        let translatedX = location.x - renderState.offset.width - renderState.center.x
        let translatedY = location.y - renderState.offset.height - renderState.center.y
        let baseX = renderState.center.x + translatedX / renderState.scale
        let baseY = renderState.center.y + translatedY / renderState.scale

        return CGPoint(
            x: min(max((baseX - mapRect.minX) / mapRect.width, 0), 1),
            y: min(max((baseY - mapRect.minY) / mapRect.height, 0), 1)
        )
    }

    private func featurePath(_ feature: CountryFeature, renderState: RenderState) -> Path {
        var path = Path()

        for polygon in feature.polygons {
            for ring in polygon.rings {
                guard let first = ring.points.first else { continue }
                path.move(to: render(first, in: renderState))

                for point in ring.points.dropFirst() {
                    path.addLine(to: render(point, in: renderState))
                }

                path.closeSubpath()
            }
        }

        return path
    }

    private func render(_ point: CGPoint, in state: RenderState) -> CGPoint {
        let basePoint = CGPoint(
            x: state.mapRect.minX + (point.x * state.mapRect.width),
            y: state.mapRect.minY + (point.y * state.mapRect.height)
        )

        let centered = CGPoint(x: basePoint.x - state.center.x, y: basePoint.y - state.center.y)
        return CGPoint(
            x: state.center.x + (centered.x * state.scale) + state.offset.width,
            y: state.center.y + (centered.y * state.scale) + state.offset.height
        )
    }

    private func mapFrame(in size: CGSize) -> CGRect {
        let padding: CGFloat = 18
        let insetBounds = CGRect(origin: .zero, size: size).insetBy(dx: padding, dy: padding)

        let width: CGFloat
        let height: CGFloat

        if insetBounds.width / insetBounds.height > mapAspect {
            height = insetBounds.height
            width = height * mapAspect
        } else {
            width = insetBounds.width
            height = width / mapAspect
        }

        return CGRect(
            x: insetBounds.midX - (width / 2),
            y: insetBounds.midY - (height / 2),
            width: width,
            height: height
        )
    }

    private func dragDamping(for scale: CGFloat) -> CGFloat {
        1 / pow(max(scale, 1), 0.22)
    }
}

private struct RenderState {
    let mapRect: CGRect
    let center: CGPoint
    let scale: CGFloat
    let offset: CGSize
}
