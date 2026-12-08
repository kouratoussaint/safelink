import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import Vision

/// Fenêtre de SafeLink : grande au premier lancement (jusqu'à 1 024 × 1 000
/// points, sans dépasser l'écran), redimensionnable, plein écran possible,
/// jamais plus petite que 480 × 640. La taille choisie est retenue.
class MainFlutterWindow: NSWindow {
  private var channels: SafeLinkChannels?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.title = "SafeLink"
    self.contentMinSize = NSSize(width: 480, height: 640)
    self.collectionBehavior.insert(.fullScreenPrimary)
    if let screen = NSScreen.main?.visibleFrame {
      let size = NSSize(
        width: min(1024, max(480, screen.width * 0.8)),
        height: min(1000, max(640, screen.height * 0.92)))
      let origin = NSPoint(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2)
      self.setFrame(NSRect(origin: origin, size: size), display: true)
    } else {
      self.setContentSize(NSSize(width: 900, height: 860))
    }
    // Nouveau nom : l'ancienne petite fenêtre retenue n'est pas reprise.
    self.setFrameAutosaveName("SafeLinkFenetre")

    RegisterGeneratedPlugins(registry: flutterViewController)
    channels = SafeLinkChannels(controller: flutterViewController, window: self)

    super.awakeFromNib()
  }
}

/// Canaux de SafeLink sur Mac, mêmes noms et mêmes réponses que sur
/// Android (`MainActivity.kt`) :
/// - `com.fasosoft.safelink/outgoing` : partager une image ou un texte,
///   ouvrir une page officielle autorisée ou l'appli d'e-mail ;
/// - `com.fasosoft.safelink/capture` : choisir une image, en lire le texte
///   sur le Mac (Vision, français et anglais), effacer la copie.
/// Les autres canaux d'Android n'existent pas ici : l'appli les cache
/// (`PlatformFeatures`). Rien n'est envoyé, rien n'est écrit dans les
/// journaux.
final class SafeLinkChannels {
  private let outgoing: FlutterMethodChannel
  private let capture: FlutterMethodChannel
  private let document: FlutterMethodChannel
  private weak var window: NSWindow?

  /// Pages officielles que SafeLink peut ouvrir : nom du site → chemin.
  private static let officialPages: [String: String] = [
    "www.google.com": "/safebrowsing/report_phish/",
    "alerte.bclcc.gov.bf": "/",
    "fasosoft.com": "/projets/safelink/confidentialite.html",
  ]

  /// Image plus lourde : refusée (« tooLarge »), comme sur Android.
  private static let maxImageBytes = 30 * 1024 * 1024

  init(controller: FlutterViewController, window: NSWindow) {
    let messenger = controller.engine.binaryMessenger
    self.window = window
    outgoing = FlutterMethodChannel(name: "com.fasosoft.safelink/outgoing", binaryMessenger: messenger)
    capture = FlutterMethodChannel(name: "com.fasosoft.safelink/capture", binaryMessenger: messenger)
    document = FlutterMethodChannel(name: "com.fasosoft.safelink/document", binaryMessenger: messenger)
    outgoing.setMethodCallHandler { [weak self] call, result in
      self?.handleOutgoing(call, result) ?? result(FlutterMethodNotImplemented)
    }
    capture.setMethodCallHandler { [weak self] call, result in
      self?.handleCapture(call, result) ?? result(FlutterMethodNotImplemented)
    }
    document.setMethodCallHandler { [weak self] call, result in
      self?.handleDocument(call, result) ?? result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Documents

  /// Document plus lourd : refusé (« tooLarge »), comme sur Android.
  private static let maxDocumentBytes = 30 * 1024 * 1024

  /// Documents reçus : choisis, puis lus en mémoire et remis à Flutter, qui
  /// les examine sans les ouvrir (même format que `DocumentFiles.kt`).
  private func handleDocument(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "pick":
      let panel = NSOpenPanel()
      panel.canChooseDirectories = false
      panel.allowsMultipleSelection = false
      var types: [UTType] = [.pdf, .rtf, .html, .plainText, .zip]
      for ext in ["doc", "docx", "docm", "xls", "xlsx", "xlsm", "ppt", "pptx", "odt", "ods", "odp"] {
        if let type = UTType(filenameExtension: ext) { types.append(type) }
      }
      panel.allowedContentTypes = types
      panel.message = "Choisissez un document à vérifier (PDF, Word, Excel…)"
      panel.prompt = "Vérifier"
      let done: (NSApplication.ModalResponse) -> Void = { response in
        result(response == .OK ? panel.url?.absoluteString : nil)
      }
      if let window = window {
        panel.beginSheetModal(for: window, completionHandler: done)
      } else {
        done(panel.runModal())
      }
    case "read":
      guard let uri = args["uri"] as? String, let source = URL(string: uri), source.isFileURL else {
        return result(["status": "unreadable"])
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let name = source.lastPathComponent
        let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let reading: [String: Any]
        if size > SafeLinkChannels.maxDocumentBytes {
          reading = ["status": "tooLarge", "name": name]
        } else if let data = try? Data(contentsOf: source) {
          reading = ["status": "ok", "name": name, "bytes": FlutterStandardTypedData(bytes: data)]
        } else {
          reading = ["status": "unreadable", "name": name]
        }
        DispatchQueue.main.async { result(reading) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Partage et pages officielles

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
    case "openOfficial":
      guard let url = (args["url"] as? String).flatMap(URL.init(string:)),
        SafeLinkChannels.isOfficial(url)
      else { return result(false) }
      result(NSWorkspace.shared.open(url))
    case "openMail":
      guard let url = (args["url"] as? String).flatMap(URL.init(string:)),
        url.scheme == "mailto"
      else { return result(false) }
      result(NSWorkspace.shared.open(url))
    case "systemVersion":
      result("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Vrai si [url] est l'une des pages officielles (HTTPS, sans compte ni
  /// port, chemin exact).
  static func isOfficial(_ url: URL) -> Bool {
    guard url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
      url.fragment == nil, let host = url.host
    else { return false }
    return officialPages[host] == url.path || (officialPages[host] == "/" && url.path.isEmpty)
  }

  private func showSharing(_ items: [Any]) -> Bool {
    guard let view = window?.contentView else { return false }
    let picker = NSSharingServicePicker(items: items)
    let anchor = NSRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
    picker.show(relativeTo: anchor, of: view, preferredEdge: .minY)
    return true
  }

  private func writeShared(_ data: Data, name: String) -> URL? {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("partage", isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      let file = dir.appendingPathComponent(name)
      try data.write(to: file, options: .atomic)
      return file
    } catch {
      return nil
    }
  }

  // MARK: - Captures d'écran

  private var captureDir: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("capture", isDirectory: true)
  }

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
    case "discard":
      if let path = args["path"] as? String {
        let file = URL(fileURLWithPath: path).standardizedFileURL
        if file.path.hasPrefix(captureDir.standardizedFileURL.path) {
          try? FileManager.default.removeItem(at: file)
        }
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func pickImage(_ result: @escaping FlutterResult) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.allowedContentTypes = [.image]
    panel.message = "Choisissez une capture d’écran ou une image à vérifier"
    panel.prompt = "Vérifier"
    let done: (NSApplication.ModalResponse) -> Void = { response in
      result(response == .OK ? panel.url?.absoluteString : nil)
    }
    if let window = window {
      panel.beginSheetModal(for: window, completionHandler: done)
    } else {
      done(panel.runModal())
    }
  }

  /// Copie l'image dans un dossier privé puis en lit le texte, mot par mot,
  /// avec sa place dans l'image (même format que `CaptureReader.kt`).
  private func read(_ uri: String) -> [String: Any] {
    guard let source = URL(string: uri), source.isFileURL else { return ["status": "unreadable"] }
    let access = source.startAccessingSecurityScopedResource()
    defer { if access { source.stopAccessingSecurityScopedResource() } }
    let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    if size > SafeLinkChannels.maxImageBytes { return ["status": "tooLarge"] }
    let copy: URL
    do {
      try FileManager.default.createDirectory(at: captureDir, withIntermediateDirectories: true)
      let ext = source.pathExtension.isEmpty ? "png" : source.pathExtension.lowercased()
      copy = captureDir.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
      try FileManager.default.copyItem(at: source, to: copy)
    } catch {
      return ["status": "unreadable"]
    }
    guard let imageSource = CGImageSourceCreateWithURL(copy as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
    else {
      try? FileManager.default.removeItem(at: copy)
      return ["status": "unreadable"]
    }
    let width = image.width
    let height = image.height
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = ["fr-FR", "en-US"]
    do {
      try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
    } catch {
      return ["status": "ok", "text": "", "confidence": 0, "words": [], "path": copy.path,
              "width": width, "height": height]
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
    let confidence = confidences.isEmpty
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
}
