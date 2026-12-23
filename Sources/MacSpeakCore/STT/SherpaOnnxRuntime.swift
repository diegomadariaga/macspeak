import CSherpaOnnx
import Darwin
import Foundation

/// Dynamically loads `libsherpa-onnx-c-api.dylib` + `libonnxruntime.dylib` at runtime so SwiftPM builds cleanly
/// on any checkout while executing the full native C API of sherpa-onnx when bundled or bootstrapped.
public final class SherpaOnnxRuntime: @unchecked Sendable {
    public static let shared = SherpaOnnxRuntime()

    private let lock = NSLock()
    private var handle: UnsafeMutableRawPointer?
    private var loadedLibraryPath: String?

    private init() {}

    public func isAvailable() -> Bool {
        (try? ensureLoaded()) != nil
    }

    public func supportsTTS() -> Bool {
        guard let lib = try? ensureLoaded() else { return false }
        return dlsym(lib, "SherpaOnnxCreateOfflineTts") != nil
    }

    public func version() -> String? {
        guard let fn: @convention(c) () -> UnsafePointer<CChar>? = try? resolveSymbol("SherpaOnnxGetVersionStr"),
              let cStr = fn() else {
            return nil
        }
        return String(cString: cStr)
    }

    public func ensureLoaded() throws -> UnsafeMutableRawPointer {
        lock.lock()
        defer { lock.unlock() }
        if let handle { return handle }

        let candidates = candidateLibraryPaths()
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            let dir = (path as NSString).deletingLastPathComponent
            let ortPath = (dir as NSString).appendingPathComponent("libonnxruntime.dylib")
            if FileManager.default.fileExists(atPath: ortPath) {
                _ = dlopen(ortPath, RTLD_NOW | RTLD_GLOBAL)
            }
            if let opened = dlopen(path, RTLD_NOW | RTLD_LOCAL) {
                self.handle = opened
                self.loadedLibraryPath = path
                return opened
            }
        }

        throw STTError.engineUnavailable(
            "No se encontró libsherpa-onnx-c-api.dylib. Ejecuta ./scripts/setup_sherpa.sh o usa un paquete oficial de MacSpeak.app."
        )
    }

    func resolveSymbol<T>(_ name: String) throws -> T {
        let lib = try ensureLoaded()
        guard let sym = dlsym(lib, name) else {
            throw STTError.engineUnavailable("Símbolo faltante en sherpa-onnx: \(name)")
        }
        return unsafeBitCast(sym, to: T.self)
    }

    private func candidateLibraryPaths() -> [String] {
        var paths: [String] = []
        if let frameworks = Bundle.main.privateFrameworksPath {
            paths.append((frameworks as NSString).appendingPathComponent("libsherpa-onnx-c-api.dylib"))
        }
        let cwd = FileManager.default.currentDirectoryPath
        paths.append((cwd as NSString).appendingPathComponent(".vendor/sherpa-onnx/lib/libsherpa-onnx-c-api.dylib"))
        if let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            paths.append(
                appSupport
                    .appendingPathComponent("MacSpeak/Runtime/libsherpa-onnx-c-api.dylib")
                    .path
            )
        }
        if let envDir = ProcessInfo.processInfo.environment["SHERPA_ONNX_LIB_DIR"] {
            paths.append((envDir as NSString).appendingPathComponent("libsherpa-onnx-c-api.dylib"))
        }
        return paths
    }
}

/// Manages temporary C string allocations for SherpaOnnx config structs.
final class CStringArena {
    private var pointers: [UnsafeMutablePointer<CChar>] = []

    func allocate(_ value: String) -> UnsafePointer<CChar> {
        let dup = strdup(value)!
        pointers.append(dup)
        return UnsafePointer(dup)
    }

    deinit {
        for ptr in pointers {
            free(ptr)
        }
    }
}
