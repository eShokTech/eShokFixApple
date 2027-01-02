import Flutter
import UIKit
import CryptoKit
import AVFoundation
import Security

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var soundPlayer: AVAudioPlayer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()

    let identity = FlutterMethodChannel(name: "com.eshokfix.mobile/device_identity", binaryMessenger: messenger)
    identity.setMethodCallHandler { [weak self] call, result in
      do {
        switch call.method {
        case "getOrCreateIdentity":
          result(try self?.identitySnapshot() ?? FlutterError(code: "IDENTITY", message: "No se pudo crear la identidad.", details: nil))
        case "sign":
          guard let args = call.arguments as? [String: Any], let encoded = args["data"] as? String,
                let data = Data(base64Encoded: encoded) else {
            result(FlutterError(code: "IDENTITY_INPUT", message: "Documento inválido.", details: nil)); return
          }
          let key = try self?.loadOrCreateKey()
          let signature = try key?.signature(for: data)
          result(signature?.derRepresentation.base64EncodedString())
        default: result(FlutterMethodNotImplemented)
        }
      } catch {
        result(FlutterError(code: "DEVICE_IDENTITY_FAILED", message: error.localizedDescription, details: nil))
      }
    }

    let sounds = FlutterMethodChannel(name: "com.eshokfix.mobile/app_sounds", binaryMessenger: messenger)
    sounds.setMethodCallHandler { [weak self] call, result in
      guard call.method == "play",
            let args = call.arguments as? [String: Any],
            let name = args["sound"] as? String,
            ["scan_success", "scan_error", "sale_complete", "order_delivered", "item_created", "notification"].contains(name),
            let path = Bundle.main.path(forResource: name, ofType: "wav", inDirectory: "flutter_assets/assets/sounds") else {
        result(FlutterError(code: "SOUND_UNKNOWN", message: "Sonido no disponible.", details: nil)); return
      }
      do {
        try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        self?.soundPlayer = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
        self?.soundPlayer?.volume = 0.85
        self?.soundPlayer?.play()
        result(true)
      } catch {
        result(FlutterError(code: "SOUND_PLAYBACK_FAILED", message: error.localizedDescription, details: nil))
      }
    }

    let lifecycle = FlutterMethodChannel(name: "com.eshokfix.mobile/session_lifecycle", binaryMessenger: messenger)
    lifecycle.setMethodCallHandler { call, result in
      switch call.method {
      case "consumeExitMarker": result(false)
      case "setExternalActivityActive": result(true)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func loadOrCreateKey() throws -> P256.Signing.PrivateKey {
    let service = "com.eshokfix.mobile.device.identity.v1"
    let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service, kSecAttrAccount as String: "p256-private-key",
      kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecSuccess, let data = item as? Data {
      return try P256.Signing.PrivateKey(rawRepresentation: data)
    }
    guard status == errSecItemNotFound else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    let key = P256.Signing.PrivateKey()
    let add: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service, kSecAttrAccount as String: "p256-private-key",
      kSecValueData as String: key.rawRepresentation,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
    let addStatus = SecItemAdd(add as CFDictionary, nil)
    guard addStatus == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(addStatus)) }
    return key
  }

  private func identitySnapshot() throws -> [String: String] {
    let key = try loadOrCreateKey()
    let publicDER = key.publicKey.derRepresentation
    let fingerprint = SHA256.hash(data: publicDER).map { String(format: "%02x", $0) }.joined()
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    return ["device_public_key": publicDER.base64EncodedString(),
      "device_fingerprint": fingerprint, "manufacturer": "Apple",
      "model": UIDevice.current.model, "device": UIDevice.current.model,
      "os_version": UIDevice.current.systemVersion, "sdk_int": "iOS",
      "app_version": version]
  }
}
