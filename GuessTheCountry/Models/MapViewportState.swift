import CoreGraphics

struct MapViewportState: Equatable {
    var settledScale: CGFloat = Self.defaultScale
    var settledOffset: CGSize = Self.defaultOffset

    static let minimumScale: CGFloat = 1
    static let maximumScale: CGFloat = 16
    private static let offsetPadding: CGFloat = 24
    static let defaultScale: CGFloat = 1
    static let defaultOffset = CGSize.zero

    var currentScale: CGFloat {
        settledScale
    }

    var currentOffset: CGSize {
        settledOffset
    }

    mutating func resetTransient() {
    }

    mutating func commit(clampedOffset: CGSize, clampedScale: CGFloat) {
        settledScale = clampedScale
        settledOffset = clampedOffset
        resetTransient()
    }

    mutating func resetToDefaultView() {
        commit(clampedOffset: Self.defaultOffset, clampedScale: Self.defaultScale)
    }

    var isShowingAdjustedView: Bool {
        abs(settledScale - Self.defaultScale) > 0.01
            || abs(settledOffset.width - Self.defaultOffset.width) > 0.5
            || abs(settledOffset.height - Self.defaultOffset.height) > 0.5
    }

    static func clampScale(_ scale: CGFloat) -> CGFloat {
        min(max(scale, minimumScale), maximumScale)
    }

    static func clampOffset(_ offset: CGSize, in size: CGSize, mapRect: CGRect, scale: CGFloat) -> CGSize {
        let scaledWidth = mapRect.width * scale
        let scaledHeight = mapRect.height * scale
        let horizontalLimit = max(0, (scaledWidth - size.width) / 2 + offsetPadding)
        let verticalLimit = max(0, (scaledHeight - size.height) / 2 + offsetPadding)

        return CGSize(
            width: min(max(offset.width, -horizontalLimit), horizontalLimit),
            height: min(max(offset.height, -verticalLimit), verticalLimit)
        )
    }

    static func focusedViewport(
        for boundingBox: CGRect,
        in size: CGSize,
        mapRect: CGRect,
        anchorYRatio: CGFloat = 0.4
    ) -> (scale: CGFloat, offset: CGSize) {
        let projectedWidth = max(1, boundingBox.width * mapRect.width)
        let projectedHeight = max(1, boundingBox.height * mapRect.height)
        let availableWidth = max(size.width - 56, size.width * 0.72)
        let availableHeight = max(size.height - 250, size.height * 0.42)
        let fitScale = clampScale(min(availableWidth / projectedWidth, availableHeight / projectedHeight))

        let screenShare = max(projectedWidth / size.width, projectedHeight / size.height)
        let preferredMinimumScale: CGFloat
        if screenShare < 0.07 {
            preferredMinimumScale = 4.8
        } else if screenShare < 0.14 {
            preferredMinimumScale = 3.0
        } else if screenShare < 0.24 {
            preferredMinimumScale = 1.8
        } else {
            preferredMinimumScale = minimumScale
        }

        let targetScale = clampScale(max(fitScale * 0.92, preferredMinimumScale))
        let anchor = CGPoint(x: size.width / 2, y: size.height * anchorYRatio)
        let targetOffset = offset(
            centering: CGPoint(x: boundingBox.midX, y: boundingBox.midY),
            at: anchor,
            in: size,
            mapRect: mapRect,
            scale: targetScale
        )

        return (targetScale, targetOffset)
    }

    static func zoomedViewport(
        from currentOffset: CGSize,
        currentScale: CGFloat,
        around normalizedPoint: CGPoint,
        factor: CGFloat,
        in size: CGSize,
        mapRect: CGRect
    ) -> (scale: CGFloat, offset: CGSize) {
        let targetScale = clampScale(currentScale * factor)
        guard abs(targetScale - currentScale) > 0.001 else {
            let clampedOffset = clampOffset(currentOffset, in: size, mapRect: mapRect, scale: currentScale)
            return (currentScale, clampedOffset)
        }

        let center = CGPoint(x: mapRect.midX, y: mapRect.midY)
        let basePoint = CGPoint(
            x: mapRect.minX + normalizedPoint.x * mapRect.width,
            y: mapRect.minY + normalizedPoint.y * mapRect.height
        )
        let centeredPoint = CGPoint(x: basePoint.x - center.x, y: basePoint.y - center.y)
        let anchor = CGPoint(
            x: center.x + centeredPoint.x * currentScale + currentOffset.width,
            y: center.y + centeredPoint.y * currentScale + currentOffset.height
        )

        let targetOffset = offset(
            centering: normalizedPoint,
            at: anchor,
            in: size,
            mapRect: mapRect,
            scale: targetScale
        )

        return (targetScale, targetOffset)
    }

    static func centeredViewport(
        around normalizedPoint: CGPoint,
        scale: CGFloat,
        in size: CGSize,
        mapRect: CGRect,
        anchor: CGPoint? = nil
    ) -> (scale: CGFloat, offset: CGSize) {
        let targetScale = clampScale(scale)
        let targetAnchor = anchor ?? CGPoint(x: size.width / 2, y: size.height / 2)
        let targetOffset = offset(
            centering: normalizedPoint,
            at: targetAnchor,
            in: size,
            mapRect: mapRect,
            scale: targetScale
        )
        return (targetScale, targetOffset)
    }

    private static func offset(
        centering normalizedPoint: CGPoint,
        at anchor: CGPoint,
        in size: CGSize,
        mapRect: CGRect,
        scale: CGFloat
    ) -> CGSize {
        let center = CGPoint(x: mapRect.midX, y: mapRect.midY)
        let basePoint = CGPoint(
            x: mapRect.minX + normalizedPoint.x * mapRect.width,
            y: mapRect.minY + normalizedPoint.y * mapRect.height
        )
        let centeredPoint = CGPoint(x: basePoint.x - center.x, y: basePoint.y - center.y)
        let renderedPoint = CGPoint(
            x: center.x + centeredPoint.x * scale,
            y: center.y + centeredPoint.y * scale
        )
        let proposedOffset = CGSize(
            width: anchor.x - renderedPoint.x,
            height: anchor.y - renderedPoint.y
        )

        return clampOffset(proposedOffset, in: size, mapRect: mapRect, scale: scale)
    }
}
