import UIKit
import UniformTypeIdentifiers

/// « Partager › Vérifier avec SafeLink » sur iPhone (lot i3) : reçoit un
/// lien ou un texte (WhatsApp, Safari, Messages…) et ouvre SafeLink avec
/// lui (`safelink://partage?texte=…`). Rien n'est vérifié ici, rien n'est
/// gardé ni envoyé : SafeLink fait la vérification, comme sur Android.
/// Si iOS refuse d'ouvrir SafeLink, le texte est copié et un message
/// explique quoi faire (le bandeau « lien copié » le reprendra).
final class ShareViewController: UIViewController {
  /// Au-delà, le texte est coupé (même limite que l'appli).
  private static let maxCharacters = 4000

  private let message = UILabel()

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    message.translatesAutoresizingMaskIntoConstraints = false
    message.numberOfLines = 0
    message.textAlignment = .center
    message.font = .preferredFont(forTextStyle: .body)
    message.text = "Ouverture de SafeLink…"
    view.addSubview(message)
    NSLayoutConstraint.activate([
      message.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      message.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      message.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
    ])
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    Task { await self.handle() }
  }

  @MainActor
  private func handle() async {
    let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
    guard let text = await Self.sharedText(items), !text.isEmpty else {
      return close(after: "SafeLink n’a trouvé ni lien ni texte à vérifier.")
    }
    let truncated = text.count > Self.maxCharacters
    let kept = truncated ? String(text.prefix(Self.maxCharacters)) : text
    var link = URLComponents()
    link.scheme = "safelink"
    link.host = "partage"
    link.queryItems = [URLQueryItem(name: "texte", value: kept)]
    if truncated { link.queryItems?.append(URLQueryItem(name: "coupe", value: "1")) }
    if let url = link.url, openApp(url) {
      extensionContext?.completeRequest(returningItems: nil)
    } else {
      UIPasteboard.general.string = kept
      close(after: "Le texte est copié. Ouvrez SafeLink : il vous proposera de le vérifier.")
    }
  }

  /// Texte et lien partagés, assemblés comme sur Android.
  private static func sharedText(_ items: [NSExtensionItem]) async -> String? {
    var parts: [String] = []
    for item in items {
      if let body = item.attributedContentText?.string, !body.isEmpty { parts.append(body) }
      for provider in item.attachments ?? [] {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
          let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
          !url.isFileURL
        {
          parts.append(url.absoluteString)
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
          let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier)
            as? String
        {
          parts.append(text)
        }
      }
    }
    var unique: [String] = []
    for part in parts.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) })
    where !part.isEmpty && !unique.contains(where: { $0.contains(part) }) {
      unique.append(part)
    }
    return unique.joined(separator: "\n")
  }

  /// Ouvre SafeLink par la chaîne des répondeurs : une extension de partage
  /// n'a pas droit à `UIApplication.open`, appelé ici par son sélecteur.
  private func openApp(_ url: URL) -> Bool {
    typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
    let selector = NSSelectorFromString("openURL:options:completionHandler:")
    var responder: UIResponder? = self
    while let current = responder {
      if current is UIApplication, current.responds(to: selector) {
        let open = unsafeBitCast(current.method(for: selector), to: Open.self)
        open(current, selector, url as NSURL, NSDictionary(), nil)
        return true
      }
      responder = current.next
    }
    return false
  }

  private func close(after text: String) {
    message.text = text
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
      self?.extensionContext?.completeRequest(returningItems: nil)
    }
  }
}
