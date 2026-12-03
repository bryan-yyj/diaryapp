import SwiftUI
import UIKit
import AVFoundation

/// UIKit camera bridge for taking a photo inside the app.
/// The system controls are hidden so the screen can carry our own paper-and-pencil ones:
/// a close word on top, a shutter in the middle and a gallery button at the bottom left.
struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    /// The writer wants to pick from their photo library instead.
    let onGallery: () -> Void
    /// The writer wants to skip the camera and just write.
    let onClose: () -> Void

    /// Camera exists and the writer has not turned it off in Settings.
    static var isUsable: Bool {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { return false }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        return status != .denied && status != .restricted
    }

    func makeUIViewController(context: Context) -> CameraController {
        let picker = CameraController()
        picker.sourceType = .camera
        picker.showsCameraControls = false
        picker.delegate = context.coordinator

        let overlay = UIHostingController(rootView: CameraOverlay(
            onShutter: { [weak picker] in picker?.takePicture() },
            onGallery: onGallery,
            onClose: onClose
        ))
        overlay.view.backgroundColor = .clear
        context.coordinator.overlay = overlay
        picker.cameraOverlayView = overlay.view
        return picker
    }

    func updateUIViewController(_ controller: CameraController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        var overlay: UIViewController?
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { parent.onPick(image) }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onClose()
        }
    }
}

/// Keeps our overlay the size of the screen.
final class CameraController: UIImagePickerController {
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        cameraOverlayView?.frame = view.bounds

        // The live preview is 4:3 and sits at the top with black below it.
        // Stretch it to fill the screen; our paper bands cover the cropped edges.
        let w = view.bounds.width, h = view.bounds.height
        guard w > 0, h > 0 else { return }
        let previewHeight = w * 4 / 3
        let scale = max(1, h / previewHeight)
        cameraViewTransform = CGAffineTransform(translationX: 0, y: (h - previewHeight) / 2)
            .scaledBy(x: scale, y: scale)
    }
}

private struct CameraOverlay: View {
    let onShutter: () -> Void
    let onGallery: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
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
            }
            .padding(.horizontal, 16)
            .padding(.top, 54)
            .padding(.bottom, 6)
            .background(Ink.paper)

            Spacer()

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

                Button(action: onShutter) {
                    ZStack {
                        Circle().fill(Ink.graphite.opacity(0.14)).offset(x: 2, y: 3)
                        Circle().fill(Ink.marigold.opacity(0.9))
                        SketchCircle(seed: 90, wobble: 0.8).stroke(Ink.graphite.opacity(0.8), lineWidth: 1.6)
                        SketchCircle(seed: 91, wobble: 0.8).stroke(Ink.graphite.opacity(0.55), lineWidth: 1.2).padding(9)
                    }
                    .frame(width: 74, height: 74)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Take photo")

                Spacer()

                // Keeps the shutter centered against the gallery button.
                Color.clear.frame(width: 76, height: 64)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 34)
            .background(Ink.paper)
        }
        .ignoresSafeArea()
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
