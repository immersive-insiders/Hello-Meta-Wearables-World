import Combine
import MWDATCamera
import MWDATCore
import SwiftUI

enum StreamingStatus {
    case streaming
    case waiting
    case stopped
}

@MainActor
final class StreamSessionViewModel: ObservableObject {

    @Published var currentVideoFrame: UIImage?
    @Published var hasReceivedFirstFrame: Bool = false
    @Published var streamingStatus: StreamingStatus = .stopped
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""
    @Published var capturedPhoto: UIImage?
    @Published var showPhotoPreview: Bool = false
    @Published var isCapturingPhoto: Bool = false
    @Published var hasActiveDevice: Bool = false
    @Published var isDeviceSessionReady: Bool = false

    var isStreaming: Bool { streamingStatus != .stopped }

    private let sessionManager: DeviceSessionManager
    private let wearables: WearablesInterface
    private var stream: MWDATCamera.Stream?
    private var cancellables = Set<AnyCancellable>()
    private var stateListenerToken: AnyListenerToken?
    private var videoFrameListenerToken: AnyListenerToken?
    private var errorListenerToken: AnyListenerToken?
    private var photoDataListenerToken: AnyListenerToken?

    init(wearables: WearablesInterface) {
        self.wearables = wearables
        self.sessionManager = DeviceSessionManager(wearables: wearables)

        sessionManager.$hasActiveDevice
            .receive(on: DispatchQueue.main)
            .assign(to: &$hasActiveDevice)
        sessionManager.$isReady
            .receive(on: DispatchQueue.main)
            .assign(to: &$isDeviceSessionReady)
    }

    func handleStartStreaming() async {
        do {
            var status = try await wearables.checkPermissionStatus(.camera)
            if status != .granted {
                status = try await wearables.requestPermission(.camera)
            }
            guard status == .granted else {
                showErrorMessage("Camera permission denied")
                return
            }
            await startSession()
        } catch {
            showErrorMessage("Permission error: \(error.localizedDescription)")
        }
    }

    func stopSession() async {
        guard let s = stream else { return }
        stream = nil
        clearListeners()
        streamingStatus = .stopped
        currentVideoFrame = nil
        hasReceivedFirstFrame = false
        await s.stop()
    }

    func capturePhoto() {
        guard !isCapturingPhoto, streamingStatus == .streaming else { return }
        isCapturingPhoto = true
        let success = stream?.capturePhoto(format: .jpeg) ?? false
        if !success { isCapturingPhoto = false }
    }

    func dismissPhotoPreview() {
        showPhotoPreview = false
        capturedPhoto = nil
    }

    func dismissError() {
        showError = false
        errorMessage = ""
    }

    private func startSession() async {
        guard let deviceSession = await sessionManager.getSession() else { return }
        guard deviceSession.state == .started else { return }

        let config = StreamConfiguration(
            videoCodec: .raw,
            resolution: .high,
            frameRate: 30
        )

        guard let s = try? deviceSession.addStream(config: config) else { return }
        stream = s
        streamingStatus = .waiting
        setupListeners(for: s)
        await s.start()
    }

    private func setupListeners(for s: MWDATCamera.Stream) {
        stateListenerToken = s.statePublisher.listen { [weak self] state in
            let state = state
            Task { @MainActor [weak self] in self?.handleStateChange(state) }
        }
        videoFrameListenerToken = s.videoFramePublisher.listen { [weak self] frame in
            let frame = frame
            Task { @MainActor [weak self] in self?.handleVideoFrame(frame) }
        }
        errorListenerToken = s.errorPublisher.listen { [weak self] error in
            let error = error
            Task { @MainActor [weak self] in self?.handleStreamError(error) }
        }
        photoDataListenerToken = s.photoDataPublisher.listen { [weak self] data in
            let data = data
           Task { @MainActor [weak self] in self?.handlePhotoData(data) }
        }
    }

    private func clearListeners() {
        stateListenerToken = nil
        videoFrameListenerToken = nil
        errorListenerToken = nil
        photoDataListenerToken = nil
    }

    private func handleStateChange(_ state: StreamState) {
        switch state {
        case .stopped:
            currentVideoFrame = nil
            streamingStatus = .stopped
        case .waitingForDevice, .starting, .stopping, .paused:
            streamingStatus = .waiting
        case .streaming:
            streamingStatus = .streaming
        @unknown default:
            break
        }
    }

    private func handleVideoFrame(_ frame: VideoFrame) {
        if let image = frame.makeUIImage() {
            currentVideoFrame = image
            if !hasReceivedFirstFrame { hasReceivedFirstFrame = true }
        }
    }

    private func handleStreamError(_ error: StreamError) {
        showErrorMessage(error.localizedDescription)
    }

    private func handlePhotoData(_ data: PhotoData) {
        isCapturingPhoto = false
        if let image = UIImage(data: data.data) {
            capturedPhoto = image
            showPhotoPreview = true
        }
    }

    private func showErrorMessage(_ message: String) {
        errorMessage = message
        showError = true
    }
}


// ── View ──
struct StreamView: View {

    @StateObject private var viewModel: StreamSessionViewModel

    init() {
        _viewModel = StateObject(
            wrappedValue: StreamSessionViewModel(wearables: Wearables.shared)
        )
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {

                ZStack {
                    if let frame = viewModel.currentVideoFrame {
                        Image(uiImage: frame)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        VStack(spacing: 16) {
                            ProgressView().tint(.white)
                            Text(placeholderText)
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                    }

                    // Live badge
                    VStack {
                        HStack {
                            Spacer()
                            liveBadge.padding(12)
                        }
                        Spacer()
                    }

                    // Capture button
                    VStack {
                        Spacer()
                        if viewModel.streamingStatus == .streaming {
                            Button { viewModel.capturePhoto() } label: {
                                Image(systemName: "camera.circle.fill")
                                    .font(.system(size: 64))
                                    .foregroundColor(.white)
                                    .shadow(radius: 4)
                            }
                            .padding(.bottom, 24)
                        }
                    }
                }
                .frame(maxHeight: .infinity)

                // Status bar
                HStack {
                    Circle()
                        .fill(viewModel.hasActiveDevice ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(viewModel.hasActiveDevice ? "Glasses connected" : "No glasses found")
                    Spacer()
                    Text(statusLabel)
                }
                .font(.caption)
                .foregroundColor(.white.opacity(0.6))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.black)
            }
        }
        .navigationTitle("Live Stream")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.handleStartStreaming()
        }
        .onDisappear {
            Task { await viewModel.stopSession() }
        }
        .sheet(isPresented: $viewModel.showPhotoPreview) {
            if let photo = viewModel.capturedPhoto {
                PhotoPreviewView(image: photo) {
                    viewModel.dismissPhotoPreview()
                }
            }
        }
        .alert("Error", isPresented: $viewModel.showError) {
            Button("OK") { viewModel.dismissError() }
        } message: {
            Text(viewModel.errorMessage)
        }
    }

    @ViewBuilder
    var liveBadge: some View {
        let isLive = viewModel.streamingStatus == .streaming
        HStack(spacing: 5) {
            Circle()
                .fill(isLive ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Text(isLive ? "LIVE" : "Connecting...")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.black.opacity(0.5))
        .clipShape(Capsule())
    }

    var statusLabel: String {
        switch viewModel.streamingStatus {
        case .streaming: return "Live ✓"
        case .waiting:   return "Waiting..."
        case .stopped:   return "Stopped"
        }
    }

    var placeholderText: String {
        if !viewModel.hasActiveDevice {
            return "Waiting for glasses to connect..."
        }
        switch viewModel.streamingStatus {
        case .stopped:  return "Starting session..."
        case .waiting:  return "Stream starting..."
        case .streaming: return ""
        }
    }
}

struct PhotoPreviewView: View {
    let image: UIImage
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding()
                Button("Done") { onDismiss() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
