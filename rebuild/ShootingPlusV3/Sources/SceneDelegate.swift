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
        // copiado para TestOne.app/Base.lproj/ pela fase "Copy Original
        // Resources", então UIStoryboard(name: "Main") o encontra.
        //
        // TELA BRANCA (run #3, 2026-12-05) — duas defesas, ambas com
        // evidência no código/nib:
        //  1) O fallback antigo `?? ViewController()` era código morto:
        //     quando o nib não acha a classe "ViewController", o UIKit
        //     instancia um UIViewController GENÉRICO (não nil) — o ??
        //     nunca dispara e a tela fica branca. Agora o tipo é
        //     verificado explicitamente: se o root não for ViewController,
        //     ele é substituído pelo ViewController programático.
        //  2) Se o storyboard nem existir no bundle, usa-se o
        //     ViewController programático direto, sem tentar instanciar.
        // A causa raiz mesmo foi resolvida com @objc(ViewController) na
        // classe (o nib referencia "ViewController" sem módulo); isto
        // aqui é a rede de segurança para o caso de o lookup falhar.
        let root: UIViewController
        if Bundle.main.path(forResource: "Main", ofType: "storyboardc") != nil {
            let storyboard = UIStoryboard(name: "Main", bundle: nil)
            let initial = storyboard.instantiateInitialViewController()
            if let vc = initial as? ViewController {
                root = vc
            } else {
                NSLog("[SceneDelegate] TELA BRANCA: storyboard instanciou %@ em vez de ViewController — usando ViewController programático",
                      String(describing: type(of: initial)))
                root = ViewController()
            }
        } else {
            NSLog("[SceneDelegate] Main.storyboardc não encontrado no bundle — usando ViewController programático")
            root = ViewController()
        }
        NSLog("[SceneDelegate] root=%@", String(describing: type(of: root)))
        window.rootViewController = root
        window.makeKeyAndVisible()
        self.window = window
    }
}
