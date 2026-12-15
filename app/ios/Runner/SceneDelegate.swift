import Flutter
import UIKit

/// Liens `safelink://` de l'extension de partage et du widget (lot i3).
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts {
      SafeLinkShares.shared.open(context.url)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    let others = URLContexts.filter { !SafeLinkShares.shared.open($0.url) }
    if !others.isEmpty {
      super.scene(scene, openURLContexts: others)
    }
  }
}
