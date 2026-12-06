// AppDelegate.swift — ShootingPlus V3 (rebuild)
// Original: com.soft.TestOne / TestOne, ObjC, UIApplicationMain, sem scenes.
// Rebuild: UIKit + scene-based lifecycle (obrigatório no SDK iOS 27 —
// apps buildados com o SDK 27 sem UISceneManifest falham ao lançar).
// Aparência preservada: telas, assets e strings são os originais em
// Resources-original/; só a camada de baixo mudou.
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Mesmo comportamento do original: nada de UI aqui; a UI nasce na Scene.
        return true
    }

    // MARK: - UISceneSession Lifecycle (iOS 27 SDK exige scene-based)

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {}

    // MARK: - URL scheme original: V3:// (CFBundleURLSchemes = ["V3"])

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        // O original registava o scheme V3 para deep-link (fk.shootingplus.com.cn/shootingplus/open).
        // Mantido: repassar para a ViewController ativa.
        NotificationCenter.default.post(name: .shootingPlusOpenURL, object: url)
        return true
    }
}

extension Notification.Name {
    static let shootingPlusOpenURL = Notification.Name("com.soft.TestOne.openURL")
}
