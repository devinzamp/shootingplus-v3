// SceneDelegate.swift — ShootingPlus V3 (rebuild)
// Substitui o window do AppDelegate do original (pré-scenes).
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        // A tela inicial original é o ViewController do Main.storyboard
        // (entry point UIViewController-BYZ-38-t0r). O storyboard original
        // está em Resources-original/Base.lproj/Main.storyboardc e é
        // reutilizado como está; este código só existe para o caso de o
        // storyboard não estar presente no target.
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        let root = storyboard.instantiateInitialViewController() ?? ViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()
        self.window = window
    }
}
