import AVFoundation
import CoreImage
import UIKit

final class FrameSource: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "RayoAI.camera")
    private let context = CIContext()
    private var last = -Double.infinity
    private let interval: Double
    private let front: Bool
    private var device: AVCaptureDevice?
    private let receive: (Data) -> Void

    init(interval: Double, front: Bool = false, receive: @escaping (Data) -> Void) {
        self.interval = interval
        self.front = front
        self.receive = receive
    }

    func start() throws {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back) else {
            throw CocoaError(.featureUnsupported)
        }
        self.device = device
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        let preset: AVCaptureSession.Preset = interval < 1 ? .hd1280x720 : .vga640x480
        if session.canSetSessionPreset(preset) { session.sessionPreset = preset }
        guard session.canAddInput(input) else { throw CocoaError(.featureUnsupported) }
        session.addInput(input)
        guard session.canAddOutput(output) else { throw CocoaError(.featureUnsupported) }
        session.addOutput(output)
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
            if front && connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
        }
        queue.async { [session] in session.startRunning() }
    }

    func light(_ mode: AVCaptureDevice.TorchMode) {
        queue.async { [device] in
            guard let device, device.hasTorch, device.isTorchModeSupported(mode) else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.torchMode = mode
            } catch { return }
        }
    }

    func stop() { light(.off); queue.async { [session] in session.stopRunning() } }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - last >= interval, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        last = now
        let image = CIImage(cvPixelBuffer: buffer)
        if let cg = context.createCGImage(image, from: image.extent),
           let bytes = UIImage(cgImage: cg).jpegData(compressionQuality: 0.72) {
            receive(bytes)
        }
    }
}

final class LiveAudio {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let playback = AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1)!
    private var installed = false

    func start(_ receive: @escaping (Data) -> Void) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
        try session.setActive(true)
        let mic = engine.inputNode
        try mic.setVoiceProcessingEnabled(true)
        let source = mic.outputFormat(forBus: 0)
        guard source.sampleRate > 0,
              let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: source, to: target) else { throw CocoaError(.featureUnsupported) }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: playback)
        mic.installTap(onBus: 0, bufferSize: 2048, format: source) { input, _ in
            let size = AVAudioFrameCount(ceil(Double(input.frameLength) * 16000 / source.sampleRate)) + 32
            guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: size) else { return }
            var supplied = false
            let status = converter.convert(to: output, error: nil) { _, flag in
                if supplied { flag.pointee = .noDataNow; return nil }
                supplied = true
                flag.pointee = .haveData
                return input
            }
            if status != .error, let samples = output.int16ChannelData, output.frameLength > 0 {
                receive(Data(bytes: samples[0], count: Int(output.frameLength) * 2))
            }
        }
        installed = true
        try engine.start()
    }

    func play(_ data: Data) {
        let count = AVAudioFrameCount(data.count / 2)
        guard count > 0, engine.isRunning,
              let buffer = AVAudioPCMBuffer(pcmFormat: playback, frameCapacity: count),
              let channel = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = count
        data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            for i in 0..<Int(count) {
                channel[i] = Float(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32768
            }
        }
        player.scheduleBuffer(buffer)
        if !player.isPlaying { player.play() }
    }

    func interrupt() { if installed { player.stop() } }

    func stop() {
        interrupt()
        if installed { engine.inputNode.removeTap(onBus: 0); installed = false }
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
