import SwiftUI
import UIKit
import AudioToolbox
import CoreMotion

// MARK: - Native iOS Device Shake Detection
extension NSNotification.Name {
    static let deviceDidShakeNotification = NSNotification.Name("deviceDidShakeNotification")
}

// MARK: - Precision Hardware Accelerometer Shake Detector
// Filters out gentle tilts, table drops, and pocket movements.
// Requires an intentional, genuine physical shake (2.5G+ vector with rapid reversal).
final class PrecisionShakeDetector: @unchecked Sendable {
    static let shared = PrecisionShakeDetector()
    private let motionManager = CMMotionManager()
    private var lastShakeTime: Date = Date.distantPast
    private var shakeSpikeCounter = 0
    private var lastSpikeTime: Date = Date.distantPast
    
    // Configurable Precision Thresholds
    private let accelerationThreshold: Double = 2.45  // Requires > 2.45G (normal gravity is 1.0G)
    private let shakeCooldownSeconds: TimeInterval = 2.2 // 2.2s debounce between shakes
    private let sampleInterval: TimeInterval = 0.04      // 25 Hz sampling
    
    private init() {
        startMonitoring()
    }
    
    func startMonitoring() {
        guard motionManager.isAccelerometerAvailable else { return }
        motionManager.accelerometerUpdateInterval = sampleInterval
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, error in
            guard let self = self, let data = data else { return }
            self.processAcceleration(data.acceleration)
        }
    }
    
    private func processAcceleration(_ acc: CMAcceleration) {
        let magnitude = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
        let now = Date()
        
        // Cooldown check: ignore if shaken recently
        guard now.timeIntervalSince(lastShakeTime) > shakeCooldownSeconds else { return }
        
        // Check for acceleration spike
        if magnitude > accelerationThreshold {
            if now.timeIntervalSince(lastSpikeTime) < 0.40 {
                shakeSpikeCounter += 1
            } else {
                shakeSpikeCounter = 1
            }
            lastSpikeTime = now
            
            // Require at least 2 distinct spikes within 0.40s (true back-and-forth shake)
            if shakeSpikeCounter >= 2 {
                lastShakeTime = now
                shakeSpikeCounter = 0
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .deviceDidShakeNotification, object: nil)
                }
            }
        }
    }
}

#if targetEnvironment(simulator)
// Simulator fallback for ⌘⌃Z shake menu
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShakeNotification, object: nil)
        }
    }
}
#endif

struct DeviceShakeViewModifier: ViewModifier {
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                _ = PrecisionShakeDetector.shared
            }
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShakeNotification)) { _ in
                let haptic = UIImpactFeedbackGenerator(style: .heavy)
                haptic.impactOccurred()
                action()
            }
    }
}

extension View {
    func onDeviceShake(perform action: @escaping () -> Void) -> some View {
        self.modifier(DeviceShakeViewModifier(action: action))
    }
}

// MARK: - Physical Vibration Trigger
@MainActor
enum HapticFeedbackEngine {
    /// Checks the global haptics setting before firing
    private static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "isHapticsEnabled") as? Bool ?? true
    }
    
    private static var heartbeatTask: Task<Void, Never>?
    
    // MARK: - 1. Single Shake Trigger (Crisp & Solid)
    static func shakeDetected() {
        guard isEnabled else { return }
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.prepare()
        gen.impactOccurred(intensity: 0.85)
    }
    
    // MARK: - 2. Signature Double-Pair "Dhag-Dhag -- Dhag-Dhag" Heartbeat Scanner
    /// Rhythm: [dhag - dhag] -- (short gap 220ms) -- [dhag - dhag] ------------ (rest pause 1.25s) -> Repeat
    static func startHeartbeatScanner() {
        guard isEnabled else { return }
        stopHeartbeatScanner()
        
        let firstThud = UIImpactFeedbackGenerator(style: .medium)
        let secondThud = UIImpactFeedbackGenerator(style: .rigid)
        
        heartbeatTask = Task { @MainActor in
            while !Task.isCancelled {
                // --- Pair 1: dhag - dhag ---
                firstThud.prepare()
                firstThud.impactOccurred(intensity: 0.85)
                
                try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
                if Task.isCancelled { break }
                
                secondThud.prepare()
                secondThud.impactOccurred(intensity: 0.95)
                
                // --- Short Bridge: -- (220ms) ---
                try? await Task.sleep(nanoseconds: 220_000_000)
                if Task.isCancelled { break }
                
                // --- Pair 2: dhag - dhag ---
                firstThud.prepare()
                firstThud.impactOccurred(intensity: 0.85)
                
                try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
                if Task.isCancelled { break }
                
                secondThud.prepare()
                secondThud.impactOccurred(intensity: 0.95)
                
                // --- Long Cycle Rest: ------------ (1.25s) ---
                try? await Task.sleep(nanoseconds: 1_250_000_000)
            }
        }
    }
    
    static func stopHeartbeatScanner() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
    }
    
    // MARK: - 3. Distinct Receiver Notification Pattern
    /// Multi-pulse wave informing the receiver that someone nearby tapped/waved
    static func incomingWavePattern() {
        guard isEnabled else { return }
        Task { @MainActor in
            let mediumGen = UIImpactFeedbackGenerator(style: .medium)
            let lightGen = UIImpactFeedbackGenerator(style: .light)
            let notifGen = UINotificationFeedbackGenerator()
            
            mediumGen.prepare()
            lightGen.prepare()
            notifGen.prepare()
            
            // First wave pulse
            mediumGen.impactOccurred(intensity: 0.75)
            try? await Task.sleep(nanoseconds: 120_000_000)
            
            // Echo wave pulse
            lightGen.impactOccurred(intensity: 0.5)
            try? await Task.sleep(nanoseconds: 160_000_000)
            
            // Confirmatory arrival chime vibration
            notifGen.notificationOccurred(.success)
        }
    }
    
    static func vibratePhone() {
        guard isEnabled else { return }
        let impact = UIImpactFeedbackGenerator(style: .medium)
        impact.prepare()
        impact.impactOccurred()
    }
    
    static func success() {
        guard isEnabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
    
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        guard isEnabled else { return }
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.impactOccurred()
    }
}
