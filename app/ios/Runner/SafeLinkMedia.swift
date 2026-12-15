import AVFoundation
import Flutter
import MetricKit
import UIKit

/// Voix enregistrées et sons des résultats sur iPhone (lot i3), canal
/// `com.fasosoft.safelink/voix` :
/// - `playFiles` (`files`) : lit l'une après l'autre les phrases
///   enregistrées, copies `.m4a` rangées dans l'appli (dossier `voix`, fait
///   par `tools/web/sons_web.py` depuis les `.webm` d'Android) ; répond vrai
///   à la fin, faux en cas d'arrêt ou d'erreur ;
/// - `earconFile` (`file`) : joue un son court du dossier `sons`, coupé par
///   le bouton silencieux de l'iPhone, comme Android en mode silencieux ;
/// - `stop` : interrompt la lecture.
final class SafeLinkVoice: NSObject, AVAudioPlayerDelegate {
  private let channel: FlutterMethodChannel
  private var queue: [URL] = []
  private var player: AVAudioPlayer?
  private var pending: FlutterResult?
  private var earcon: AVAudioPlayer?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "com.fasosoft.safelink/voix", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      self.handle(call, result)
    }
  }

  /// Fichier rangé dans l'appli (`voix/fr/x.m4a`, `sons/y.m4a`), sans
  /// jamais sortir de l'appli.
  static func bundled(_ path: String) -> URL? {
    guard !path.isEmpty, !path.contains(".."), !path.hasPrefix("/") else { return nil }
    let url = Bundle.main.bundleURL.appendingPathComponent(path)
    return FileManager.default.fileExists(atPath: url.path) ? url : nil
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "playFiles":
      let files = (args?["files"] as? [String] ?? []).compactMap(Self.bundled)
      guard !files.isEmpty else { return result(false) }
      finish(false)
      pending = result
      queue = files
      try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
      try? AVAudioSession.sharedInstance().setActive(true)
      next()
    case "earconFile":
      guard let file = Self.bundled(args?["file"] as? String ?? ""),
        let sound = try? AVAudioPlayer(contentsOf: file)
      else { return result(false) }
      // « Ambient » : le son respecte le bouton silencieux et se mêle à la
      // musique en cours.
      try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
      earcon = sound
      result(sound.play())
    case "stop":
      finish(false)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func next() {
    guard !queue.isEmpty else { return finish(true) }
    let file = queue.removeFirst()
    guard let clip = try? AVAudioPlayer(contentsOf: file) else { return finish(false) }
    clip.delegate = self
    player = clip
    if !clip.play() { finish(false) }
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    flag ? next() : finish(false)
  }

  func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
    finish(false)
  }

  private func finish(_ done: Bool) {
    queue.removeAll()
    player?.stop()
    player = nil
    pending?(done)
    pending = nil
  }
}

/// Ce qui vient d'être copié (méthode `clipHint` du canal des raccourcis),
/// sans lire le texte : iOS dit seulement s'il ressemble à un lien, sans
/// demander « Autoriser le collage ». Le texte n'est lu qu'au toucher de
/// « Vérifier le lien copié ». L'heure d'une copie est celle où SafeLink la
/// voit pour la première fois (iOS ne la donne pas).
enum SafeLinkClipboard {
  private static let countKey = "safelink.copie.numero"
  private static let seenKey = "safelink.copie.vue"

  static func hint(_ result: @escaping FlutterResult) {
    let board = UIPasteboard.general
    let count = board.changeCount
    let defaults = UserDefaults.standard
    let now = Date().timeIntervalSince1970 * 1000
    if defaults.integer(forKey: countKey) != count {
      defaults.set(count, forKey: countKey)
      defaults.set(now, forKey: seenKey)
    }
    let seen = defaults.double(forKey: seenKey)
    guard board.hasStrings || board.hasURLs else { return result(nil) }
    let answer: (Bool) -> Void = { link in
      DispatchQueue.main.async {
        result(link ? ["kind": "link", "stamp": Int(seen), "age": Int(now - seen)] : nil)
      }
    }
    if board.hasURLs { return answer(true) }
    board.detectPatterns(for: [.probableWebURL]) { found in
      answer((try? found.get())?.contains(.probableWebURL) == true)
    }
  }
}

/// Rapport d'erreur sur iPhone (lot i3) : MetricKit remet, au lancement
/// suivant (parfois jusqu'à un jour plus tard), le détail d'un arrêt de
/// SafeLink. Il est gardé sur l'iPhone, au format du rapport d'Android, puis
/// lu une fois par `takeCrash`. Rien ne part sans l'accord de l'utilisateur.
final class SafeLinkCrashes: NSObject, MXMetricManagerSubscriber {
  static let shared = SafeLinkCrashes()
  private static let key = "safelink.dernier_arret"
  private static let maxFrames = 30

  func start() {
    MXMetricManager.shared.add(self)
  }

  func didReceive(_ payloads: [MXDiagnosticPayload]) {
    guard let payload = payloads.last(where: { !($0.crashDiagnostics ?? []).isEmpty }),
      let crash = payload.crashDiagnostics?.last
    else { return }
    let type = crash.exceptionType.map { "EXC \($0)" }
      ?? crash.signal.map { "Signal \($0)" } ?? "Arrêt"
    var record: [String: Any] = [
      "at": Int(payload.timeStampEnd.timeIntervalSince1970 * 1000),
      "origin": "ios",
      "type": type,
      "message": String((crash.terminationReason ?? "").prefix(300)),
      "stack": Self.frames(crash.callStackTree.jsonRepresentation()),
      "model": crash.metaData.deviceType,
    ]
    if let signal = crash.signal { record["cause"] = "signal \(signal)" }
    if let data = try? JSONSerialization.data(withJSONObject: record),
      let text = String(data: data, encoding: .utf8)
    {
      UserDefaults.standard.set(text, forKey: Self.key)
    }
  }

  /// Rapport laissé par le dernier arrêt, effacé une fois lu.
  static func take() -> String? {
    let text = UserDefaults.standard.string(forKey: key)
    UserDefaults.standard.removeObject(forKey: key)
    return text
  }

  /// Appels du fil arrêté : module et adresse, sans contenu vérifié.
  private static func frames(_ json: Data) -> [String] {
    guard let tree = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
      let stacks = tree["callStacks"] as? [[String: Any]]
    else { return [] }
    let thread = stacks.first { ($0["threadAttributed"] as? Bool) == true } ?? stacks.first
    var lines: [String] = []
    var frame = (thread?["callStackRootFrames"] as? [[String: Any]])?.first
    while let current = frame, lines.count < maxFrames {
      let name = current["binaryName"] as? String ?? "?"
      let offset = current["offsetIntoBinaryTextSegment"] as? Int ?? 0
      lines.append("\(name) +\(offset)")
      frame = (current["subFrames"] as? [[String: Any]])?.first
    }
    return lines
  }
}

/// Partages reçus sur iPhone (lot i3), canal `com.fasosoft.safelink/share`
/// comme sur Android : l'extension « Vérifier avec SafeLink » ouvre
/// `safelink://partage?texte=…`, le widget `safelink://coller`. Le partage
/// est gardé jusqu'à ce que Flutter le prenne (`take`) ; Flutter est prévenu
/// (`available`) quand un nouveau arrive.
final class SafeLinkShares {
  static let shared = SafeLinkShares()
  private var channel: FlutterMethodChannel?
  private var pending: [String: Any]?

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.fasosoft.safelink/share", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "take" else { return result(FlutterMethodNotImplemented) }
      result(self?.pending)
      self?.pending = nil
    }
    self.channel = channel
  }

  /// Vrai si [url] était pour SafeLink.
  @discardableResult
  func open(_ url: URL) -> Bool {
    guard url.scheme == "safelink" else { return false }
    let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    switch url.host {
    case "partage":
      let text = query.first { $0.name == "texte" }?.value ?? ""
      pending = [
        "source": "share",
        "text": text,
        "truncated": query.contains { $0.name == "coupe" },
      ]
    case "coller":
      // Touché par l'utilisateur : iOS peut demander « Autoriser le
      // collage ».
      let text = UIPasteboard.general.string ?? ""
      pending = text.isEmpty
        ? ["source": "clipboard", "unreadable": true]
        : ["source": "clipboard", "text": text]
    default:
      return true
    }
    channel?.invokeMethod("available", arguments: nil)
    return true
  }
}
