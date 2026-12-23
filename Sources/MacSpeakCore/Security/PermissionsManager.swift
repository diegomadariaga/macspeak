import AppKit
import ApplicationServices
import AVFoundation
import Foundation
import Speech

public enum PermissionState: String, Sendable, Equatable {
    case authorized
    case notDetermined
    case denied
    case restricted
}

public enum PermissionKind: Sendable {
    case microphone
    case speechRecognition
    case accessibility

    public var systemSettingsURL: URL? {
        switch self {
        case .microphone:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
        case .speechRecognition:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition")
        case .accessibility:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        }
    }
}

public struct PermissionsSnapshot: Sendable, Equatable {
    public let microphone: PermissionState
    public let speechRecognition: PermissionState
    public let accessibilityTrusted: Bool

    public init(
        microphone: PermissionState,
        speechRecognition: PermissionState,
        accessibilityTrusted: Bool
    ) {
        self.microphone = microphone
        self.speechRecognition = speechRecognition
        self.accessibilityTrusted = accessibilityTrusted
    }
}

@MainActor
public final class PermissionsManager {
    public init() {}

    public func snapshot() -> PermissionsSnapshot {
        PermissionsSnapshot(
            microphone: microphoneState(),
            speechRecognition: speechRecognitionState(),
            accessibilityTrusted: AXIsProcessTrusted()
        )
    }

    public func microphoneState() -> PermissionState {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .denied
        }
    }

    public func requestMicrophoneAccess() async -> Bool {
        let current = microphoneState()
        if current == .authorized { return true }
        if current == .denied || current == .restricted { return false }
        return await AVCaptureDevice.requestAccess(for: .audio)
    }

    public func speechRecognitionState() -> PermissionState {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .denied
        }
    }

    public func requestSpeechRecognitionAccess() async -> Bool {
        let current = speechRecognitionState()
        if current == .authorized { return true }
        if current == .denied || current == .restricted { return false }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    /// Only invoked when the user explicitly opts into auto-paste in Settings.
    @discardableResult
    public func requestAccessibilityPrompt() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public func openSystemSettings(for kind: PermissionKind) {
        guard let url = kind.systemSettingsURL else { return }
        NSWorkspace.shared.open(url)
    }
}
