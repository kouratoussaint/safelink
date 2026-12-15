import SwiftUI
import WidgetKit

/// Widget « Coller et vérifier » de l'écran d'accueil (lot i3), comme le
/// widget d'Android : un toucher ouvre SafeLink, qui vérifie le texte copié
/// (`safelink://coller`). Le widget ne lit rien et ne garde rien.
struct PasteEntry: TimelineEntry {
  let date: Date
}

struct PasteProvider: TimelineProvider {
  func placeholder(in context: Context) -> PasteEntry { PasteEntry(date: Date()) }

  func getSnapshot(in context: Context, completion: @escaping (PasteEntry) -> Void) {
    completion(PasteEntry(date: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PasteEntry>) -> Void) {
    // Rien ne change : pas de mise à jour.
    completion(Timeline(entries: [PasteEntry(date: Date())], policy: .never))
  }
}

/// Couleurs de la charte de SafeLink.
private enum Charte {
  // 0F7A6C (couleur principale) vers 0E1A2B (encre).
  static let vert = Color(red: 0x0F / 255, green: 0x7A / 255, blue: 0x6C / 255)
  static let encre = Color(red: 0x0E / 255, green: 0x1A / 255, blue: 0x2B / 255)
}

struct PasteWidgetView: View {
  @Environment(\.widgetFamily) private var family

  var body: some View {
    let content = VStack(alignment: .leading, spacing: 6) {
      Image(systemName: "doc.on.clipboard")
        .font(.system(size: family == .systemSmall ? 30 : 26, weight: .semibold))
        .foregroundColor(.white)
      Spacer(minLength: 0)
      Text("Coller et vérifier")
        .font(.system(size: 17, weight: .bold))
        .foregroundColor(.white)
        .minimumScaleFactor(0.8)
      Text("Le lien ou le message copié")
        .font(.system(size: 12))
        .foregroundColor(.white.opacity(0.85))
        .lineLimit(2)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .widgetURL(URL(string: "safelink://coller"))

    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) {
        LinearGradient(colors: [Charte.vert, Charte.encre], startPoint: .topLeading, endPoint: .bottomTrailing)
      }
    } else {
      content
        .padding()
        .background(
          LinearGradient(colors: [Charte.vert, Charte.encre], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
    }
  }
}

@main
struct SafeLinkWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "com.fasosoft.safelink.coller", provider: PasteProvider()) { _ in
      PasteWidgetView()
    }
    .configurationDisplayName("Coller et vérifier")
    .description("Copiez un lien ou un message, puis touchez le widget : SafeLink le vérifie.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
