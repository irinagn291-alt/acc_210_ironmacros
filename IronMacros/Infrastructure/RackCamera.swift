import AVFoundation
import SwiftUI
import UIKit
import Vision

@MainActor
enum RackOptics {
    static var live: Bool { AVCaptureDevice.default(for: .video) != nil }
}

enum RackChips {
    static let plates: [(code: String, name: String)] = [
        ("3017620425035", "HAZEL"),
        ("5449000000439", "COLA"),
        ("4000417025005", "RITTER")
    ]
}

struct RackLens: UIViewControllerRepresentable {
    @Binding var snapTick: Int
    var hit: (String) -> Void
    var miss: (String) -> Void

    func makeUIViewController(context: Context) -> RackSnapBox {
        let box = RackSnapBox()
        box.hit = hit
        box.miss = miss
        return box
    }

    func updateUIViewController(_ vc: RackSnapBox, context: Context) {
        vc.hit = hit
        vc.miss = miss
        if snapTick != context.coordinator.seen {
            context.coordinator.seen = snapTick
            vc.fire()
        }
    }

    func makeCoordinator() -> Tick { Tick() }
    final class Tick { var seen = 0 }
}

final class RackSnapBox: UIViewController {
    var hit: ((String) -> Void)?
    var miss: ((String) -> Void)?
    private let session = AVCaptureSession()
    private let photo = AVCapturePhotoOutput()
    private var preview: AVCaptureVideoPreviewLayer?
    private var armed = false
    private let flash = RackFlashSink()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        boot()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard armed, !session.isRunning else { return }
        DispatchQueue.global(qos: .userInitiated).async { [session] in session.startRunning() }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if session.isRunning { session.stopRunning() }
    }

    private func boot() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: mount()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] ok in
                DispatchQueue.main.async { if ok { self?.mount() } }
            }
        default:
            break
        }
    }

    private func mount() {
        guard !armed else { return }
        session.beginConfiguration()
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input),
              session.canAddOutput(photo) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        session.addOutput(photo)
        session.commitConfiguration()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.insertSublayer(layer, at: 0)
        preview = layer
        armed = true
        DispatchQueue.global(qos: .userInitiated).async { [session] in session.startRunning() }
    }

    func fire() {
        flash.hit = hit
        flash.miss = miss
        photo.capturePhoto(with: AVCapturePhotoSettings(), delegate: flash)
    }
}

final class RackFlashSink: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    var hit: ((String) -> Void)?
    var miss: ((String) -> Void)?

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data), let cg = image.cgImage else {
            DispatchQueue.main.async { [weak self] in self?.miss?("SNAP FAILED") }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let req = VNDetectBarcodesRequest { request, _ in
                let marks = (request.results as? [VNBarcodeObservation]) ?? []
                let payload = marks.compactMap(\.payloadStringValue).first
                DispatchQueue.main.async {
                    if let payload { self?.hit?(payload) } else { self?.miss?("NO CODE IN FRAME") }
                }
            }
            req.symbologies = [.ean13, .ean8, .upce, .code128, .qr]
            try? VNImageRequestHandler(cgImage: cg, orientation: .up).perform([req])
        }
    }
}
