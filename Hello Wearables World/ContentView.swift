import SwiftUI
import MWDATCore

struct ContentView: View {
    
    @State private var registrationState: RegistrationState = .available
    @State private var cameraPermission: PermissionStatus = .denied
    @State private var errorMessage: String?
    
    let wearables = Wearables.shared
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                
                // ── Icon ──
                Image(systemName: "eyeglasses")
                    .font(.system(size: 72, weight: .ultraLight))
                    .foregroundColor(.primary)
                
                // ── Title ──
                Text("Meta Ray-Ban Viewer")
                    .font(.title2.weight(.semibold))
                
                // ── Step 1: Registration ──
                stepRow(
                    number: "1",
                    title: "Connect with Meta AI",
                    isDone: registrationState == .registered
                ) {
                    if registrationState == .registered {
                        Button("Unregister", role: .destructive) { unregister() }
                            .buttonStyle(.bordered)
                    } else {
                        Button("Connect") { register() }
                            .buttonStyle(.borderedProminent)
                            .disabled(registrationState == .registering || registrationState == .unavailable)
                    }
                }
                
                // ── Step 2: Camera Permission (only shown after registration) ──
                if registrationState == .registered {
                    stepRow(
                        number: "2",
                        title: "Grant Camera Access",
                        isDone: cameraPermission == .granted
                    ) {
                        if cameraPermission == .granted {
                            Text("Granted ✓")
                                .foregroundColor(.secondary)
                                .font(.subheadline)
                        } else {
                            Button("Grant Access") { requestCameraPermission() }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                }
                
                // ── Navigate to stream when both done ──
                if registrationState == .registered && cameraPermission == .granted {
                    NavigationLink(destination: StreamView()) {
                        Label("Open Live Stream", systemImage: "video.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.green)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding(.horizontal)
                    }
                }
                
                // ── Error ──
                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            }
            .padding()
            .task {
                await observeRegistrationState()
            }
        }
    }
    
    // ── Step row UI component ──
    @ViewBuilder
    func stepRow(number: String, title: String, isDone: Bool, @ViewBuilder action: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 16) {
            
            // Circle with number or checkmark
            ZStack {
                Circle()
                    .fill(isDone ? Color.green : Color.secondary.opacity(0.2))
                    .frame(width: 36, height: 36)
                Text(isDone ? "✓" : number)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(isDone ? .white : .primary)
            }
            
            // Title
            Text(title)
                .font(.subheadline.weight(.medium))
            
            Spacer()
            
            // Action button or status
            action()
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }
    
    // ── Observe registration state ──
    func observeRegistrationState() async {
        
        for await state in wearables.registrationStateStream() {
            registrationState = state
            // Check camera permission whenever registration state changes
            if state == .registered {
                await checkCameraPermission()
            }
        }
    }
    
    // ── Check current camera permission ──
    func checkCameraPermission() async {
        do {
            cameraPermission = try await wearables.checkPermissionStatus(.camera)
            if cameraPermission == .granted { errorMessage = nil }
        } catch {
            let nsError = error as NSError
                    if nsError.domain == "MWDATCore.PermissionError" && nsError.code == 1 {
                        return  // silently ignore
                    }
                    if registrationState == .registered {
                        errorMessage = "Permission check failed: \(error.localizedDescription)"
                    }
        }
    }
    
    // ── Request camera permission ──
    func requestCameraPermission() {
        Task {
            do {
                cameraPermission = try await wearables.requestPermission(.camera)
            } catch {
                errorMessage = "Camera permission failed: \(error.localizedDescription)"
            }
        }
    }
    
    // ── Registration actions ──
    func register() {
        Task {
            do {
                try await wearables.startRegistration()
            } catch {
                errorMessage = "Registration failed: \(error.localizedDescription)"
            }
        }
    }
    
    func unregister() {
        Task {
            do {
                try await wearables.startUnregistration()
            } catch {
                errorMessage = "Unregistration failed: \(error.localizedDescription)"
            }
        }
    }
}
