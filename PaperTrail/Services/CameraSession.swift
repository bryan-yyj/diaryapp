import AVFoundation
import UIKit

/// One lens button: what the writer sees ("0.5", "1", "3") and the device zoom factor behind it.
struct CameraLens: Equatable {
    let display: CGFloat
    let factor: CGFloat
}

/// Lens and zoom maths, kept apart from the hardware so it can be tested.
enum CameraLenses {
    /// The zoom factor that means 1×. With an ultra-wide, factor 1 is the 0.5× lens
    /// and the main camera starts at the first switch-over.
    static func wideFactor(switchOvers: [CGFloat], hasUltraWide: Bool) -> CGFloat {
        hasUltraWide ? (switchOvers.first ?? 1) : 1
    }

    /// The lens buttons for a camera, from its switch-over zoom factors.
    static func stops(switchOvers: [CGFloat], hasUltraWide: Bool) -> [CameraLens] {
        let wide = wideFactor(switchOvers: switchOvers, hasUltraWide: hasUltraWide)
        var lenses: [CameraLens] = []
        if hasUltraWide { lenses.append(CameraLens(display: 1 / wide, factor: 1)) }
        lenses.append(CameraLens(display: 1, factor: wide))
        let tele = hasUltraWide ? Array(switchOvers.dropFirst()) : switchOvers
        lenses += tele.map { CameraLens(display: $0 / wide, factor: $0) }
        // No zoom lens: offer a 2× crop, like the system camera does.
        if tele.isEmpty { lenses.append(CameraLens(display: 2, factor: wide * 2)) }
        return lenses
    }

    /// How far pinching may go: five times past the longest lens, or 10× (5× on the front).
    static func maxDisplay(stops: [CameraLens], hasTele: Bool, front: Bool) -> CGFloat {
        if hasTele, let longest = stops.last?.display { return longest * 5 }
        return front ? 5 : 10
    }

    /// "1×", "0.5", "1.4×", "13×": the shown zoom, one decimal below 10, no trailing ".0".
    static func label(_ display: CGFloat, times: Bool = true) -> String {
        let tenths = display >= 9.95 ? display.rounded() : (display * 10).rounded() / 10
        let number = tenths == tenths.rounded() ? "\(Int(tenths))" : String(format: "%.1f", tenths)
        return times ? number + "×" : number
    }
}

/// The live camera: one capture session, lens zoom, focus, exposure, flash and photos.
/// Session work runs on its own queue; published values change on the main queue.
final class CameraModel: NSObject, ObservableObject {
    enum State { case starting, running, unavailable }

    @Published private(set) var state: State = .starting
    @Published private(set) var position: AVCaptureDevice.Position = .back
    @Published private(set) var lenses: [CameraLens] = []
    @Published private(set) var zoomFactor: CGFloat = 1
    @Published private(set) var flashModes: [AVCaptureDevice.FlashMode] = []
    @Published var flash: AVCaptureDevice.FlashMode = .auto
    @Published private(set) var capturing = false
    @Published private(set) var exposureBias: Float = 0
    /// Goes up each time the shutter fires, to blink the preview.
    @Published private(set) var shutterCount = 0
    /// Goes up when the scene changes and a tapped focus point lets go.
    @Published private(set) var focusReleaseCount = 0

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "papertrail.camera")
    private let output = AVCapturePhotoOutput()
    private var input: AVCaptureDeviceInput?
    private var wideFactor: CGFloat = 1
    private var maxFactor: CGFloat = 1
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var rotationWatch: NSKeyValueObservation?
    private var subjectWatch: NSObjectProtocol?
    private var pending: ((UIImage) -> Void)?

    weak var previewLayer: AVCaptureVideoPreviewLayer? {
        didSet { followRotation() }
    }

    /// There is a camera and the writer has not turned it off in Settings.
    static var isUsable: Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        guard status != .denied && status != .restricted else { return false }
        // The same simple check the earlier camera used, which worked on real phones;
        // the device search is only a second chance.
        return UIImagePickerController.isSourceTypeAvailable(.camera)
            || bestDevice(.back) != nil || bestDevice(.front) != nil
    }

    /// The richest camera on that side: on the back, one that switches lenses by itself.
    static func bestDevice(_ position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = position == .front
            ? [.builtInTrueDepthCamera, .builtInWideAngleCamera]
            : [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
        let found = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: position).devices
        for type in types { if let device = found.first(where: { $0.deviceType == type }) { return device } }
        // Anything the search missed: the plain camera on that side, then any camera at all.
        return found.first
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? (position == .back ? AVCaptureDevice.default(for: .video) : nil)
    }

    // MARK: Running

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted { self?.run() } else { self?.publish { $0.state = .unavailable } }
            }
        default:
            publish { $0.state = .unavailable }
        }
    }

    func stop() {
        queue.async { [session] in if session.isRunning { session.stopRunning() } }
    }

    private func run() {
        queue.async { [weak self] in
            guard let self else { return }
            let ok = self.use(.back) || self.use(.front)
            if ok { self.session.startRunning() }
            self.publish { $0.state = ok ? .running : .unavailable }
        }
    }

    func flip() {
        guard state == .running else { return }
        let other: AVCaptureDevice.Position = position == .back ? .front : .back
        queue.async { [weak self] in _ = self?.use(other) }
    }

    /// Swaps in the best camera on one side and starts it at 1×. Runs on the session queue.
    private func use(_ side: AVCaptureDevice.Position) -> Bool {
        guard let device = Self.bestDevice(side),
              let newInput = try? AVCaptureDeviceInput(device: device) else { return false }

        session.beginConfiguration()
        if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
        if let input { session.removeInput(input) }
        guard session.canAddInput(newInput) else {
            if let input { session.addInput(input) }
            session.commitConfiguration()
            return false
        }
        session.addInput(newInput)
        if !session.outputs.contains(output), session.canAddOutput(output) {
            session.addOutput(output)
        }
        output.maxPhotoQualityPrioritization = .quality
        if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
            // Selfies come out the way the preview showed them.
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = side == .front
        }
        session.commitConfiguration()
        input = newInput

        let hasUltraWide = device.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera }
        let switchOvers = device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat($0.doubleValue) }
        let stops = CameraLenses.stops(switchOvers: switchOvers, hasUltraWide: hasUltraWide)
        let wide = CameraLenses.wideFactor(switchOvers: switchOvers, hasUltraWide: hasUltraWide)
        let hasTele = switchOvers.count > (hasUltraWide ? 1 : 0)
        let maxDisplay = CameraLenses.maxDisplay(stops: stops, hasTele: hasTele, front: side == .front)
        let top = min(device.maxAvailableVideoZoomFactor, wide * maxDisplay)
        let start = min(max(wide, device.minAvailableVideoZoomFactor), top)

        if (try? device.lockForConfiguration()) != nil {
            device.videoZoomFactor = start
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
            device.setExposureTargetBias(0, completionHandler: nil)
            device.isSubjectAreaChangeMonitoringEnabled = true
            device.unlockForConfiguration()
        }
        let modes = output.supportedFlashModes

        publish { model in
            model.wideFactor = wide
            model.maxFactor = top
            model.position = side
            model.lenses = stops.filter { $0.factor <= top + 0.01 }
            model.zoomFactor = start
            model.exposureBias = 0
            model.flashModes = modes
            model.focusReleaseCount += 1
            model.watchSubject(device)
            model.followRotation()
        }
        return true
    }

    // MARK: Zoom

    /// The zoom as the writer sees it: 1 is the main lens, 0.5 the ultra-wide.
    var displayZoom: CGFloat { zoomFactor / wideFactor }
    var minDisplayZoom: CGFloat { (input?.device.minAvailableVideoZoomFactor ?? 1) / wideFactor }
    var maxDisplayZoom: CGFloat { maxFactor / wideFactor }

    /// Sets the zoom; `smooth` glides there like tapping a lens on the system camera.
    func zoom(toDisplay display: CGFloat, smooth: Bool = false) {
        guard let device = input?.device else { return }
        let factor = min(max(display * wideFactor, device.minAvailableVideoZoomFactor), maxFactor)
        guard (try? device.lockForConfiguration()) != nil else { return }
        if smooth {
            device.ramp(toVideoZoomFactor: factor, withRate: 6)
        } else {
            device.cancelVideoZoomRamp()
            device.videoZoomFactor = factor
        }
        device.unlockForConfiguration()
        zoomFactor = factor
    }

    // MARK: Focus and brightness

    /// Focuses and meters on a point of the preview, and resets the brightness.
    func focus(at point: CGPoint) {
        guard let device = input?.device, let layer = previewLayer else { return }
        let target = layer.captureDevicePointConverted(fromLayerPoint: point)
        guard (try? device.lockForConfiguration()) != nil else { return }
        if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
            device.focusPointOfInterest = target
            device.focusMode = .autoFocus
        }
        if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.autoExpose) {
            device.exposurePointOfInterest = target
            device.exposureMode = .autoExpose
        }
        device.setExposureTargetBias(0, completionHandler: nil)
        device.unlockForConfiguration()
        exposureBias = 0
    }

    /// Brightness in stops, kept to ±2 and to what the camera allows.
    func setBrightness(_ bias: Float) {
        guard let device = input?.device else { return }
        let value = min(max(bias, max(-2, device.minExposureTargetBias)), min(2, device.maxExposureTargetBias))
        guard (try? device.lockForConfiguration()) != nil else { return }
        device.setExposureTargetBias(value, completionHandler: nil)
        device.unlockForConfiguration()
        exposureBias = value
    }

    /// When the scene changes after a tap, go back to following the whole picture.
    private func watchSubject(_ device: AVCaptureDevice) {
        if let subjectWatch { NotificationCenter.default.removeObserver(subjectWatch) }
        subjectWatch = NotificationCenter.default.addObserver(
            forName: AVCaptureDevice.subjectAreaDidChangeNotification, object: device, queue: .main
        ) { [weak self, weak device] _ in
            guard let self, let device, (try? device.lockForConfiguration()) != nil else { return }
            let middle = CGPoint(x: 0.5, y: 0.5)
            if device.isFocusPointOfInterestSupported { device.focusPointOfInterest = middle }
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            if device.isExposurePointOfInterestSupported { device.exposurePointOfInterest = middle }
            if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
            device.setExposureTargetBias(0, completionHandler: nil)
            device.unlockForConfiguration()
            self.exposureBias = 0
            self.focusReleaseCount += 1
        }
    }

    // MARK: Flash

    /// Auto, on, off, in that order, skipping what this camera can't do.
    func nextFlash() {
        let order: [AVCaptureDevice.FlashMode] = [.auto, .on, .off]
        let usable = order.filter(flashModes.contains)
        guard !usable.isEmpty else { return }
        let index = usable.firstIndex(of: flash) ?? -1
        flash = usable[(index + 1) % usable.count]
    }

    // MARK: Photos

    /// Takes one photo; `done` gets it on the main queue.
    func capture(_ done: @escaping (UIImage) -> Void) {
        guard state == .running, !capturing else { return }
        capturing = true
        pending = done
        let flashMode = flashModes.contains(flash) ? flash : .off
        let angle = rotation?.videoRotationAngleForHorizonLevelCapture
        queue.async { [weak self] in
            guard let self else { return }
            let settings = AVCapturePhotoSettings()
            settings.flashMode = flashMode
            settings.photoQualityPrioritization = .balanced
            if let angle, let connection = self.output.connection(with: .video),
               connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: Helpers

    /// Keeps the preview level with the screen; the capture angle is read at the shutter.
    private func followRotation() {
        guard let layer = previewLayer, let device = input?.device else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: layer)
        rotation = coordinator
        apply(coordinator.videoRotationAngleForHorizonLevelPreview, to: layer)
        rotationWatch = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.new]) { [weak layer] coordinator, _ in
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            DispatchQueue.main.async { if let layer { CameraModel.apply(angle, to: layer) } }
        }
    }

    private func apply(_ angle: CGFloat, to layer: AVCaptureVideoPreviewLayer) { Self.apply(angle, to: layer) }

    private static func apply(_ angle: CGFloat, to layer: AVCaptureVideoPreviewLayer) {
        guard let connection = layer.connection, connection.isVideoRotationAngleSupported(angle) else { return }
        connection.videoRotationAngle = angle
    }

    private func publish(_ change: @escaping (CameraModel) -> Void) {
        DispatchQueue.main.async { [weak self] in if let self { change(self) } }
    }

    deinit {
        if let subjectWatch { NotificationCenter.default.removeObserver(subjectWatch) }
    }
}

extension CameraModel: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        publish { $0.shutterCount += 1 }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let image = photo.fileDataRepresentation().flatMap(UIImage.init(data:))
        publish { model in
            model.capturing = false
            if let image { model.pending?(image) }
            model.pending = nil
        }
    }
}
