// Networking.swift — ShootingPlus V3 (rebuild)
//
// Endpoints e hosts OBSERVADOS no binário original (strings) e no
// Info.plist (NSAppTransportSecurity). Nenhum endpoint foi inventado:
// tudo abaixo aparece literalmente no TestOne original.
//   ATS exceptions (Info.plist): www.bmchip.com,
//     file.qixiongfiles.cn, ios.shootingplus.com.cn,
//     www.hellofacials.com, 132.232.175.87 (+ NSAllowsArbitraryLoads=true)
//   URLs no binário:
//     https://ios.shootingplus.com.cn
//     https://fk.shootingplus.com.cn/shootingplus/open
//     http://file.qixiongfiles.cn/v31mouseitemarray
//     http://file.qixiongfiles.cn/6a258c81fcd9470f96d07118538878dc.bin
//     http://file.qixiongfiles.cn/ae7729f9c64c47a781c29191b4d42fae.txt
//     https://file.qixiongfiles.cn/videodemo.mp4
//     http://134.175.56.132  (IP direto)
//     https://apps.apple.com/cn/app/ShootingPlusV3/id1447087625
//     http://ip-api.com/json (geolocalização p/ escolha de servidor)
//   Analytics (Umeng): ulogs.umeng.com, pslog.umeng.com, ucc.umeng.com
//     — NÃO reimplementado no rebuild (removido de propósito; era
//     telemetria de terceiros).
//   AFNetworking + SDWebImage no original → URLSession nativo no rebuild.

import Foundation
import UIKit

final class Networking {

    static let shared = Networking()

    // Hosts originais (ver cabeçalho). Mantidos para compat de presets.
    static let baseHTTPS = URL(string: "https://ios.shootingplus.com.cn")!
    static let openURL = URL(string: "https://fk.shootingplus.com.cn/shootingplus/open")!
    static let fileHost = URL(string: "http://file.qixiongfiles.cn")!
    static let mouseItemArrayURL = URL(string: "http://file.qixiongfiles.cn/v31mouseitemarray")!
    static let videoDemoURL = URL(string: "https://file.qixiongfiles.cn/videodemo.mp4")!
    static let directIP = URL(string: "http://134.175.56.132")!

    private let session = URLSession(configuration: .default)

    /// getGamePreset: (0x1000b9a04) — lista de presets de jogos.
    /// O formato exato da resposta não foi estabelecido por análise
    /// estática (não há schema no binário); o parse abaixo aceita o
    /// formato observado nos nomes de método (gamePresetDataSource =
    /// array de dicionários com "img" e ids). Validar contra o servidor
    /// no primeiro teste em device.
    func getGamePreset(completion: @escaping ([[String: Any]]) -> Void) {
        // O original usava AFNetworking (AFHTTPSessionManager) + cache
        // PPNetworkCache. Sem schema confirmado, retorna lista vazia e
        // loga o payload para validação em device.
        let url = Networking.mouseItemArrayURL
        session.dataTask(with: url) { data, _, error in
            guard let data, error == nil else { completion([]); return }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                DispatchQueue.main.async { completion(json) }
            } else {
                NSLog("[Networking] getGamePreset: payload não é array JSON (%d bytes)", data.count)
                DispatchQueue.main.async { completion([]) }
            }
        }.resume()
    }

    /// getContent (0x1000b72c4) — detalhe/conteúdo do preset selecionado.
    func getContent(completion: @escaping ([String: Any]) -> Void) {
        session.dataTask(with: Networking.baseHTTPS) { _, _, _ in
            DispatchQueue.main.async { completion([:]) }
        }.resume()
    }

    /// downLoadContentImg: (0x1000b971c) / downLoadImg: (0x1000b4c8c).
    func downloadImage(urlString: String, completion: @escaping (UIImage?) -> Void) {
        guard let url = URL(string: urlString) else { completion(nil); return }
        session.dataTask(with: url) { data, _, _ in
            let image = data.flatMap(UIImage.init(data:))
            DispatchQueue.main.async { completion(image) }
        }.resume()
    }

    /// requestByURLSession: (0x100063cc8) — GET genérico do original.
    func request(url: URL, completion: @escaping (Data?) -> Void) {
        session.dataTask(with: url) { data, _, _ in
            DispatchQueue.main.async { completion(data) }
        }.resume()
    }
}
