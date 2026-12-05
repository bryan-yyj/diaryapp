import SwiftUI
import AVFoundation

/// The in-app camera (AVFoundation): a 4:3 live preview between two paper bands.
/// Top: "Just write" and flash. On the preview: tap to focus, drag up or down after a tap
/// for brightness, pinch to zoom, lens buttons. Bottom: gallery, shutter, flip.
struct CameraScreen: View {
    let onPick: (UIImage) -> Void
    /// The writer wants to pick from their photo library instead.
    let onGallery: () -> Void
    /// The writer wants to skip the camera and just write.
    let onClose: () -> Void

    @StateObject private var camera = CameraModel()
    @State private var pinchStart: CGFloat?
    @State private var focusPoint: CGPoint?
    @State private var focusTap = 0
    @State private var biasStart: Float?
    @State private var blink = false
    @State private var flipTurns = 0.0

    /// There is a camera and the writer has not turned it off in Settings.
    static var isUsable: Bool { CameraModel.isUsable }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            preview
                .aspectRatio(3 / 4, contentMode: .fit)
                .frame(maxWidth: .infinity)
                // Full width first; the bottom bar gets what is left.
                .layoutPriority(1)
            bottomBar
        }
        .background(Ink.paper.ignoresSafeArea())
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: camera.shutterCount) { _, _ in
            blink = true
            withAnimation(.easeOut(duration: 0.25)) { blink = false }
        }
        .onChange(of: camera.focusReleaseCount) { _, _ in focusPoint = nil }
    }

    // MARK: Top

    private var topBar: some View {
        HStack {
            Button(action: onClose) {
                Text("Just write")
                    .font(.hand(19))
                    .foregroundStyle(Ink.graphite)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            Spacer()
            if camera.flashModes.count > 1 {
                Button { camera.nextFlash() } label: {
                    HStack(spacing: 4) {
                        FlashDoodle(off: camera.flash == .off).frame(width: 18, height: 24)
                        Text(flashWord)
                            .font(.hand(16, relativeTo: .footnote))
                            .foregroundStyle(Ink.graphite)
                    }
                    .padding(.horizontal, 8)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Flash")
                .accessibilityValue(flashWord)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private var flashWord: String {
        switch camera.flash {
        case .on: return "On"
        case .off: return "Off"
        default: return "Auto"
        }
    }

    // MARK: Preview

    private var preview: some View {
        ZStack {
            CameraPreview(camera: camera)

            if camera.state == .unavailable {
                Text("The camera isn't available right now.")
                    .font(.hand(17))
                    .foregroundStyle(Ink.paper)
                    .multilineTextAlignment(.center)
                    .padding(30)
            }

            Color.clear
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in focus(at: tap.location) })
                .simultaneousGesture(pinch)
                .simultaneousGesture(brightness)
                .accessibilityElement()
                .accessibilityLabel("Camera preview")
                .accessibilityHint("Tap to focus. Pinch to zoom.")

            if let focusPoint {
                FocusMark(bias: camera.exposureBias)
                    .position(focusPoint)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            if blink {
                Ink.paper.opacity(0.8).allowsHitTesting(false)
            }

            VStack {
                Spacer()
                if camera.lenses.count > 1 {
                    LensRow(lenses: camera.lenses, zoom: camera.displayZoom) { lens in
                        camera.zoom(toDisplay: lens.display, smooth: true)
                    }
                    .padding(.bottom, 12)
                }
            }
        }
        .clipped()
    }

    private func focus(at point: CGPoint) {
        guard camera.state == .running else { return }
        camera.focus(at: point)
        withAnimation(.easeOut(duration: 0.15)) { focusPoint = point }
        focusTap += 1
        hideFocusLater()
    }

    /// The square fades after a short while untouched; focus and brightness stay put.
    private func hideFocusLater() {
        let tap = focusTap
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            guard tap == focusTap, biasStart == nil else { return }
            withAnimation(.easeOut(duration: 0.4)) { focusPoint = nil }
        }
    }

    /// Pinch anywhere on the preview to zoom, like the system camera.
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = pinchStart ?? camera.displayZoom
                pinchStart = start
                camera.zoom(toDisplay: start * value.magnification)
            }
            .onEnded { _ in pinchStart = nil }
    }

    /// After tapping to focus, slide a finger up to brighten or down to darken.
    private var brightness: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard focusPoint != nil, pinchStart == nil else { return }
                let start = biasStart ?? camera.exposureBias
                biasStart = start
                camera.setBrightness(start - Float(value.translation.height / 120))
            }
            .onEnded { _ in
                guard biasStart != nil else { return }
                biasStart = nil
                focusTap += 1
                hideFocusLater()
            }
    }

    // MARK: Bottom

    private var bottomBar: some View {
        HStack(alignment: .center) {
            Button(action: onGallery) {
                VStack(spacing: 2) {
                    GalleryDoodle().frame(width: 40, height: 34)
                    Text("Gallery")
                        .font(.hand(15, relativeTo: .footnote))
                        .foregroundStyle(Ink.graphite)
                }
                .frame(width: 76, height: 64)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose from gallery")

            Spacer()

            Button { camera.capture(onPick) } label: {
                ZStack {
                    Circle().fill(Ink.graphite.opacity(0.14)).offset(x: 2, y: 3)
                    Circle().fill(Ink.marigold.opacity(0.9))
                    SketchCircle(seed: 90, wobble: 0.8).stroke(Ink.graphite.opacity(0.8), lineWidth: 1.6)
                    SketchCircle(seed: 91, wobble: 0.8).stroke(Ink.graphite.opacity(0.55), lineWidth: 1.2).padding(9)
                }
                .frame(width: 74, height: 74)
                .scaleEffect(camera.capturing ? 0.92 : 1)
            }
            .buttonStyle(.plain)
            .disabled(camera.state != .running || camera.capturing)
            .opacity(camera.state == .running ? 1 : 0.5)
            .accessibilityLabel("Take photo")

            Spacer()

            Button {
                focusPoint = nil
                withAnimation(.easeInOut(duration: 0.35)) { flipTurns += 180 }
                camera.flip()
            } label: {
                VStack(spacing: 2) {
                    FlipDoodle()
                        .rotationEffect(.degrees(flipTurns))
                        .frame(width: 40, height: 34)
                    Text("Flip")
                        .font(.hand(15, relativeTo: .footnote))
                        .foregroundStyle(Ink.graphite)
                }
                .frame(width: 76, height: 64)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Flip camera")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxHeight: .infinity)
    }
}

/// The live picture, filling its 4:3 frame.
private struct CameraPreview: UIViewRepresentable {
    let camera: CameraModel

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = UIColor(Ink.graphite)
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = camera.session
        camera.previewLayer = view.previewLayer
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}

/// The lens buttons on the preview: 0.5, 1, 3 and so on. The lens in use shows the exact zoom.
private struct LensRow: View {
    let lenses: [CameraLens]
    let zoom: CGFloat
    let onPick: (CameraLens) -> Void

    /// The longest lens at or below the current zoom.
    private var active: Int {
        lenses.lastIndex { $0.display <= zoom + 0.01 } ?? 0
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(lenses.enumerated()), id: \.offset) { index, lens in
                let on = index == active
                Button { onPick(lens) } label: {
                    ZStack {
                        SketchCircle(seed: 96 + index, wobble: 0.5)
                            .fill(on ? Ink.marigold.opacity(0.9) : Ink.paper.opacity(0.85))
                        SketchCircle(seed: 96 + index, wobble: 0.5)
                            .stroke(Ink.graphite.opacity(0.7), lineWidth: 1.2)
                        Text(on ? CameraLenses.label(zoom) : CameraLenses.label(lens.display, times: false))
                            .font(.title(on ? 14 : 13, relativeTo: .footnote))
                            .foregroundStyle(Ink.graphite)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                            .padding(4)
                    }
                    .frame(width: on ? 42 : 34, height: on ? 42 : 34)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Zoom \(CameraLenses.label(lens.display))")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .background(
            SketchRect(seed: 99, wobble: 1).fill(Ink.graphite.opacity(0.25))
        )
        .animation(.easeOut(duration: 0.15), value: active)
    }
}

/// Where the writer tapped: a pencil square with a little sun that rises with the brightness.
private struct FocusMark: View {
    let bias: Float

    var body: some View {
        HStack(spacing: 6) {
            SketchRect(seed: 97, wobble: 1.2)
                .stroke(Ink.marigold, lineWidth: 1.8)
                .frame(width: 72, height: 72)
            ZStack {
                Rectangle().fill(Ink.marigold.opacity(0.7)).frame(width: 1.4, height: 60)
                SketchCircle(seed: 98, wobble: 0.4)
                    .fill(Ink.marigold)
                    .frame(width: 12, height: 12)
                    .offset(y: CGFloat(-bias) * 14)
            }
            .frame(width: 14)
        }
        .offset(x: 10)
        .accessibilityHidden(true)
    }
}

/// A hand-drawn lightning bolt, crossed out when the flash is off.
private struct FlashDoodle: View {
    let off: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            var bolt = Path()
            bolt.move(to: CGPoint(x: w * 0.62, y: h * 0.04))
            bolt.addLine(to: CGPoint(x: w * 0.16, y: h * 0.56))
            bolt.addLine(to: CGPoint(x: w * 0.5, y: h * 0.54))
            bolt.addLine(to: CGPoint(x: w * 0.36, y: h * 0.96))
            bolt.addLine(to: CGPoint(x: w * 0.86, y: h * 0.4))
            bolt.addLine(to: CGPoint(x: w * 0.52, y: h * 0.42))
            bolt.closeSubpath()
            if !off { context.fill(bolt, with: .color(Ink.marigold)) }
            context.stroke(bolt, with: .color(Ink.graphite),
                           style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
            if off {
                var slash = Path()
                slash.move(to: CGPoint(x: w * 0.05, y: h * 0.1))
                slash.addLine(to: CGPoint(x: w * 0.95, y: h * 0.9))
                context.stroke(slash, with: .color(Ink.graphite),
                               style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A tiny hand-drawn picture frame with a hill and a sun.
private struct GalleryDoodle: View {
    var body: some View {
        ZStack {
            SketchRect(seed: 92, wobble: 0.8).fill(Ink.lavender.opacity(0.45))
            SketchRect(seed: 92, wobble: 0.8).stroke(Ink.graphite, lineWidth: 1.6)
            Path { p in
                p.move(to: CGPoint(x: 4, y: 28))
                p.addLine(to: CGPoint(x: 15, y: 15))
                p.addLine(to: CGPoint(x: 22, y: 23))
                p.addLine(to: CGPoint(x: 28, y: 18))
                p.addLine(to: CGPoint(x: 36, y: 28))
            }
            .stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            SketchCircle(seed: 93, wobble: 0.4)
                .fill(Ink.marigold)
                .frame(width: 8, height: 8)
                .offset(x: 9, y: -8)
        }
        .accessibilityHidden(true)
    }
}

/// Two pencil arrows chasing each other round.
private struct FlipDoodle: View {
    var body: some View {
        ZStack {
            SketchCircle(seed: 94, wobble: 0.6).fill(Ink.lavender.opacity(0.45)).frame(width: 34, height: 34)
            Path { p in
                let center = CGPoint(x: 20, y: 17)
                for start in [200.0, 20.0] {
                    p.move(to: CGPoint(x: center.x + 11 * cos(start * .pi / 180),
                                       y: center.y + 11 * sin(start * .pi / 180)))
                    p.addArc(center: center, radius: 11, startAngle: .degrees(start),
                             endAngle: .degrees(start + 130), clockwise: false)
                }
                // Arrow heads at the end of each arc.
                p.move(to: CGPoint(x: 25, y: 7)); p.addLine(to: CGPoint(x: 30.5, y: 11.5)); p.addLine(to: CGPoint(x: 32, y: 4.5))
                p.move(to: CGPoint(x: 15, y: 27)); p.addLine(to: CGPoint(x: 9.5, y: 22.5)); p.addLine(to: CGPoint(x: 8, y: 29.5))
            }
            .stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 40, height: 34)
        .accessibilityHidden(true)
    }
}
