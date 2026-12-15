import Flutter
import PhotosUI
import UIKit
import UniformTypeIdentifiers
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var channels: SafeLinkChannels?
  private var voice: SafeLinkVoice?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    SafeLinkCrashes.shared.start()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SafeLinkChannels") {
      channels = SafeLinkChannels(messenger: registrar.messenger())
      voice = SafeLinkVoice(messenger: registrar.messenger())
      SafeLinkShares.shared.attach(messenger: registrar.messenger())
    }
  }
}

/// Canaux de SafeLink sur iPhone (ADR 0041), mêmes noms et mêmes réponses
/// que sur Android (`MainActivity.kt`) et sur Mac (`MainFlutterWindow.swift`) :
/// - `com.fasosoft.safelink/outgoing` : partager une image, un texte ou un
///   fichier, ouvrir une page officielle autorisée, l'appli d'e-mail ou le
///   clavier du téléphone ;
/// - `com.fasosoft.safelink/capture` : choisir une image, en lire le texte
///   sur l'iPhone (Vision, français et anglais), effacer la copie ;
/// - `com.fasosoft.safelink/document` : choisir un document et le remettre
///   à Flutter, qui l'examine sans l'ouvrir ;
/// - `com.fasosoft.safelink/shortcuts` : `openAppSettings` (réglages de
///   SafeLink, pour permettre l'appareil photo), `clipHint` (lien copié,
///   sans en lire le texte) et `takeCrash` (rapport du dernier arrêt) ;
/// - `com.fasosoft.safelink/voix` : `SafeLinkVoice` (SafeLinkMedia.swift) ;
/// - `com.fasosoft.safelink/share` : `SafeLinkShares` (extension de partage
///   et widget, SafeLinkMedia.swift).
/// Les autres canaux d'Android n'existent pas ici : l'appli les cache
/// (`PlatformFeatures`). Rien n'est envoyé, rien n'est écrit dans les
/// journaux.
final class SafeLinkChannels: NSObject, PHPickerViewControllerDelegate,
  UIDocumentPickerDelegate
{
  private let outgoing: FlutterMethodChannel
  private let capture: FlutterMethodChannel
  private let document: FlutterMethodChannel
  private let shortcuts: FlutterMethodChannel

  /// Résultat en attente du choix d'une image ou d'un document.
  private var pendingImage: FlutterResult?
  private var pendingDocument: FlutterResult?

  /// Pages officielles que SafeLink peut ouvrir : nom du site → chemin.
  private static let officialPages: [String: String] = [
    "www.google.com": "/safebrowsing/report_phish/",
    "alerte.bclcc.gov.bf": "/",
    "fasosoft.com": "/projets/safelink/confidentialite.html",
  ]

  /// Image ou document plus lourd : refusé (« tooLarge »), comme sur Android.
  private static let maxImageBytes = 30 * 1024 * 1024
  private static let maxDocumentBytes = 30 * 1024 * 1024
  /// Photo de profil (canal `capture`, méthode `bytes`) : comme sur Android.
  private static let maxPhotoBytes = 15 * 1024 * 1024
  /// Fichier partagé (export de la console) : comme sur Android.
  private static let maxSharedFileBytes = 5 * 1024 * 1024

  init(messenger: FlutterBinaryMessenger) {
    outgoing = FlutterMethodChannel(name: "com.fasosoft.safelink/outgoing", binaryMessenger: messenger)
    capture = FlutterMethodChannel(name: "com.fasosoft.safelink/capture", binaryMessenger: messenger)
    document = FlutterMethodChannel(name: "com.fasosoft.safelink/document", binaryMessenger: messenger)
    shortcuts = FlutterMethodChannel(name: "com.fasosoft.safelink/shortcuts", binaryMessenger: messenger)
    super.init()
    outgoing.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      self.handleOutgoing(call, result)
    }
    capture.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      self.handleCapture(call, result)
    }
    document.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      self.handleDocument(call, result)
    }
    shortcuts.setMethodCallHandler { call, result in
      switch call.method {
      case "openAppSettings":
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
          return result(false)
        }
        UIApplication.shared.open(url) { opened in result(opened) }
      case "clipHint":
        SafeLinkClipboard.hint(result)
      case "takeCrash":
        result(SafeLinkCrashes.take())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Écran au premier plan, d'où présenter un sélecteur ou le partage.
  private func presenter() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }

  private func temporaryDirectory(_ name: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
  }

  // MARK: - Partage, pages officielles, e-mail, téléphone

  private func handleOutgoing(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "shareImage":
      guard let data = args["png"] as? FlutterStandardTypedData,
        let file = writeShared(data.data, name: "SafeLink.png")
      else { return result(false) }
      if let text = args["text"] as? String, !text.isEmpty {
        result(showSharing([file, text]))
      } else {
        result(showSharing([file]))
      }
    case "shareText":
      guard let text = args["text"] as? String, !text.isEmpty else { return result(false) }
      result(showSharing([text]))
    case "shareFile":
      guard let data = args["bytes"] as? FlutterStandardTypedData,
        !data.data.isEmpty, data.data.count <= SafeLinkChannels.maxSharedFileBytes
      else { return result(false) }
      let name = SafeLinkChannels.safeFileName(args["name"] as? String ?? "")
      guard let file = writeShared(data.data, name: name) else { return result(false) }
      result(showSharing([file]))
    case "openOfficial":
      guard let url = (args["url"] as? String).flatMap(URL.init(string:)),
        SafeLinkChannels.isOfficial(url)
      else { return result(false) }
      UIApplication.shared.open(url) { opened in result(opened) }
    case "openMail":
      guard let url = (args["url"] as? String).flatMap(URL.init(string:)),
        url.scheme == "mailto"
      else { return result(false) }
      UIApplication.shared.open(url) { opened in result(opened) }
    case "dial":
      // Ouvre l'appel avec le numéro, que l'utilisateur confirme lui-même.
      let number = args["number"] as? String ?? ""
      guard number.range(of: "^\\+?[0-9]{3,15}$", options: .regularExpression) != nil,
        let url = URL(string: "tel:\(number)")
      else { return result(false) }
      UIApplication.shared.open(url) { opened in result(opened) }
    case "systemVersion":
      result("iOS \(UIDevice.current.systemVersion)")
    case "deviceModel":
      result("Apple \(SafeLinkChannels.machineIdentifier())")
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Vrai si [url] est l'une des pages officielles (HTTPS, sans compte ni
  /// port, chemin exact).
  static func isOfficial(_ url: URL) -> Bool {
    guard url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
      url.fragment == nil, url.query == nil, let host = url.host
    else { return false }
    return officialPages[host] == url.path || (officialPages[host] == "/" && url.path.isEmpty)
  }

  /// Nom de fichier sans dossier ni caractère gênant.
  static func safeFileName(_ name: String) -> String {
    let base = (name as NSString).lastPathComponent
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " ._-"))
    let cleaned = String(base.unicodeScalars.filter { allowed.contains($0) }.map(Character.init))
    let trimmed = cleaned.trimmingCharacters(in: .whitespaces)
    return trimmed.isEmpty || trimmed.hasPrefix(".") ? "SafeLink.txt" : String(trimmed.prefix(80))
  }

  /// Modèle de l'iPhone (par exemple « iPhone15,2 »).
  static func machineIdentifier() -> String {
    var info = utsname()
    uname(&info)
    let machine = withUnsafeBytes(of: &info.machine) { raw -> String in
      let bytes = raw.prefix { $0 != 0 }
      return String(decoding: bytes, as: UTF8.self)
    }
    return machine.isEmpty ? "iPhone" : machine
  }

  private func showSharing(_ items: [Any]) -> Bool {
    guard let presenter = presenter() else { return false }
    let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
      popover.permittedArrowDirections = []
    }
    presenter.present(sheet, animated: true)
    return true
  }

  private func writeShared(_ data: Data, name: String) -> URL? {
    let dir = temporaryDirectory("partage")
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      let file = dir.appendingPathComponent(name)
      try data.write(to: file, options: [.atomic, .completeFileProtection])
      return file
    } catch {
      return nil
    }
  }

  // MARK: - Captures d'écran et photos

  private var captureDir: URL { temporaryDirectory("capture") }

  private func handleCapture(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "pick":
      pickImage(result)
    case "read":
      guard let uri = args["uri"] as? String else { return result(["status": "unreadable"]) }
      DispatchQueue.global(qos: .userInitiated).async {
        let reading = self.read(uri)
        DispatchQueue.main.async { result(reading) }
      }
    case "bytes":
      guard let uri = args["uri"] as? String else { return result(nil) }
      DispatchQueue.global(qos: .userInitiated).async {
        let bytes = self.photoBytes(uri)
        DispatchQueue.main.async { result(bytes) }
      }
    case "discard":
      if let path = args["path"] as? String { removeIfPrivate(URL(fileURLWithPath: path)) }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Efface [file] seulement s'il est dans le dossier privé des captures.
  private func removeIfPrivate(_ file: URL) {
    let path = file.standardizedFileURL.path
    if path.hasPrefix(captureDir.standardizedFileURL.path) {
      try? FileManager.default.removeItem(atPath: path)
    }
  }

  private func pickImage(_ result: @escaping FlutterResult) {
    guard pendingImage == nil, let presenter = presenter() else { return result(nil) }
    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.selectionLimit = 1
    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self
    pendingImage = result
    presenter.present(picker, animated: true)
  }

  /// Image choisie : copiée dans le dossier privé, son adresse remise à
  /// Flutter (le sélecteur d'Apple ne donne qu'une copie temporaire).
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let done = pendingImage else { return }
    pendingImage = nil
    guard let provider = results.first?.itemProvider,
      provider.hasItemConformingToTypeIdentifier(UTType.image.identifier)
    else { return done(nil) }
    provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
      var copied: String?
      if let url = url {
        do {
          try FileManager.default.createDirectory(
            at: self.captureDir, withIntermediateDirectories: true)
          let ext = url.pathExtension.isEmpty ? "img" : url.pathExtension.lowercased()
          let copy = self.captureDir.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext)
          try FileManager.default.copyItem(at: url, to: copy)
          copied = copy.absoluteString
        } catch {
          copied = nil
        }
      }
      DispatchQueue.main.async { done(copied) }
    }
  }

  /// Image droite (orientation de l'appareil photo appliquée) et prête à
  /// être affichée par Flutter : PNG ou JPEG gardés tels quels, autres
  /// formats (HEIC…) convertis en JPEG. `nil` si l'image est illisible.
  private func normalizedImage(_ file: URL) -> (image: CGImage, file: URL)? {
    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
      CGImageSourceGetCount(source) > 0
    else { return nil }
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    let orientation = properties[kCGImagePropertyOrientation] as? UInt32 ?? 1
    let type = (CGImageSourceGetType(source) as String?) ?? ""
    let plain = type == UTType.png.identifier || type == UTType.jpeg.identifier
    if plain && orientation == 1, let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
      return (image, file)
    }
    let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
    let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: max(width, height, 1),
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    let jpeg = file.deletingPathExtension().appendingPathExtension("jpg")
    guard
      let destination = CGImageDestinationCreateWithURL(
        jpeg as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(
      destination, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { return nil }
    if jpeg.path != file.path { try? FileManager.default.removeItem(at: file) }
    return (image, jpeg)
  }

  /// Lit le texte de l'image, mot par mot, avec sa place dans l'image (même
  /// format que `CaptureReader.kt`).
  private func read(_ uri: String) -> [String: Any] {
    guard let source = URL(string: uri), source.isFileURL else { return ["status": "unreadable"] }
    let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    if size > SafeLinkChannels.maxImageBytes {
      removeIfPrivate(source)
      return ["status": "tooLarge"]
    }
    guard let normalized = normalizedImage(source) else {
      removeIfPrivate(source)
      return ["status": "unreadable"]
    }
    let image = normalized.image
    let copy = normalized.file
    let width = image.width
    let height = image.height
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = ["fr-FR", "en-US"]
    do {
      try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
    } catch {
      return [
        "status": "ok", "text": "", "confidence": 0, "words": [], "path": copy.path,
        "width": width, "height": height,
      ]
    }
    var lines: [String] = []
    var words: [[String: Any]] = []
    var confidences: [Float] = []
    let pattern = try? NSRegularExpression(pattern: "\\S+")
    for (index, observation) in (request.results ?? []).enumerated() {
      guard let candidate = observation.topCandidates(1).first else { continue }
      let text = candidate.string
      lines.append(text)
      confidences.append(candidate.confidence)
      let ns = text as NSString
      for match in pattern?.matches(in: text, range: NSRange(location: 0, length: ns.length)) ?? [] {
        guard let range = Range(match.range, in: text),
          let box = try? candidate.boundingBox(for: range)?.boundingBox
        else { continue }
        // Vision : repère normalisé, origine en bas à gauche.
        words.append([
          "text": ns.substring(with: match.range),
          "line": index,
          "c": Int((candidate.confidence * 100).rounded()),
          "l": Int((box.minX * CGFloat(width)).rounded()),
          "t": Int(((1 - box.maxY) * CGFloat(height)).rounded()),
          "r": Int((box.maxX * CGFloat(width)).rounded()),
          "b": Int(((1 - box.minY) * CGFloat(height)).rounded()),
        ])
      }
    }
    let confidence =
      confidences.isEmpty
      ? 0 : Int((confidences.reduce(0, +) / Float(confidences.count) * 100).rounded())
    return [
      "status": "ok",
      "text": lines.joined(separator: "\n"),
      "confidence": confidence,
      "words": words,
      "path": copy.path,
      "width": width,
      "height": height,
    ]
  }

  /// Octets d'une photo choisie (photo de profil, image de la console),
  /// en PNG ou JPEG ; la copie privée est ensuite effacée.
  private func photoBytes(_ uri: String) -> FlutterStandardTypedData? {
    guard let source = URL(string: uri), source.isFileURL else { return nil }
    defer { removeIfPrivate(source) }
    let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    guard size <= SafeLinkChannels.maxPhotoBytes, let file = normalizedImage(source)?.file,
      let data = try? Data(contentsOf: file)
    else { return nil }
    if file.path != source.path { removeIfPrivate(file) }
    return data.count <= SafeLinkChannels.maxPhotoBytes ? FlutterStandardTypedData(bytes: data) : nil
  }

  // MARK: - Documents

  private func handleDocument(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "pick":
      pickDocument(result)
    case "read":
      guard let uri = args["uri"] as? String, let source = URL(string: uri), source.isFileURL
      else { return result(["status": "unreadable"]) }
      DispatchQueue.global(qos: .userInitiated).async {
        let reading = self.readDocument(source)
        DispatchQueue.main.async { result(reading) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func pickDocument(_ result: @escaping FlutterResult) {
    guard pendingDocument == nil, let presenter = presenter() else { return result(nil) }
    var types: [UTType] = [.pdf, .rtf, .html, .plainText, .zip]
    for ext in ["doc", "docx", "docm", "xls", "xlsx", "xlsm", "ppt", "pptx", "odt", "ods", "odp"] {
      if let type = UTType(filenameExtension: ext) { types.append(type) }
    }
    // Copie dans le dossier de l'appli : le fichier d'origine n'est jamais
    // ouvert ni modifié.
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    pendingDocument = result
    presenter.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let done = pendingDocument
    pendingDocument = nil
    done?(urls.first?.absoluteString)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let done = pendingDocument
    pendingDocument = nil
    done?(nil)
  }

  /// Document lu en mémoire puis remis à Flutter (même format que
  /// `DocumentFiles.kt`) ; la copie faite par le sélecteur est effacée.
  private func readDocument(_ source: URL) -> [String: Any] {
    let access = source.startAccessingSecurityScopedResource()
    defer {
      if access { source.stopAccessingSecurityScopedResource() }
      // Copie privée de l'appli (dossier temporaire ou « Inbox ») seulement.
      let path = source.standardizedFileURL.path
      let home = URL(fileURLWithPath: NSHomeDirectory()).standardizedFileURL.path
      if path.hasPrefix(home) { try? FileManager.default.removeItem(at: source) }
    }
    let name = source.lastPathComponent
    let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    if size > SafeLinkChannels.maxDocumentBytes { return ["status": "tooLarge", "name": name] }
    guard let data = try? Data(contentsOf: source) else {
      return ["status": "unreadable", "name": name]
    }
    return ["status": "ok", "name": name, "bytes": FlutterStandardTypedData(bytes: data)]
  }
}
