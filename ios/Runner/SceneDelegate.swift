import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let shortcutItem = connectionOptions.shortcutItem {
      PawsitiveNativeCoordinator.shared.handleShortcutItem(shortcutItem)
    }
  }

  override func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    if PawsitiveNativeCoordinator.shared.handleShortcutItem(shortcutItem) {
      completionHandler(true)
    } else {
      super.windowScene(windowScene, performActionFor: shortcutItem, completionHandler: completionHandler)
    }
  }

  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    PawsitiveNativeCoordinator.shared.setAppInactive(true)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    PawsitiveNativeCoordinator.shared.setAppInactive(false)
  }
}
