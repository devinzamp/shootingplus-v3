// DFU.swift — ShootingPlus V3 (rebuild)
//
// OTA / atualização de firmware do conversor.
// Original: Nordic iOSDFULibrary (Swift, 40+ classes _TtC13iOSDFULibrary*)
//   DFUOperations / DFUViewController / DFUStartViewController / DFUHelper /
//   MZJDFUViewController + IntelHex2BinConverter + ZIPFoundation.
//   Arquivos de firmware observados no binário:
//     BM759_PG9121_V1_03_00_20200710.hex
//     BM759_PG9167_V1_0A_20200724.hex
//     OTA_BM763_PG9167_V1_03_00_20200708
//   Serviço Nordic Secure DFU: 0000FE59-0000-1000-8000-00805F9B34FB.
//
// O rebuild NÃO reimplementa o protocolo DFU do zero: o caminho correto
// é o pacote oficial Nordic iOSDFULibrary via Swift Package Manager
// (https://github.com/NordicSemiconductor/IOS-DFU-Library). Este arquivo
// deixa o ponto de integração pronto e documenta o que falta. Sem o
// pacote, touchUpdateFirmware só alerta. NÃO enviar firmware .hex/.bin
// sem validar o checksum contra o DFU do conversor.

import CoreBluetooth
import UIKit

final class DFUManager {

    static let shared = DFUManager()

    /// UUID do serviço Nordic Secure DFU (observado nas strings do original).
    static let secureDFUService = CBUUID(string: "0000FE59-0000-1000-8000-00805F9B34FB")

    /// Firmwares conhecidos do original (nomes literais no binário).
    static let knownFirmwareFiles = [
        "BM759_PG9121_V1_03_00_20200710.hex",
        "BM759_PG9167_V1_0A_20200724.hex",
        "OTA_BM763_PG9167_V1_03_00_20200708",
    ]

    private init() {}

    /// touchUpdateFirmware (0x10004b094) — ponto de entrada do OTA.
    func startUpdate(from viewController: UIViewController) {
        // TODO (bloqueador p/ OTA real): adicionar o pacote
        // NordicSemiconductor/IOS-DFU-Library via SPM no Xcode e chamar
        // DFUServiceInitiator aqui com o .zip/.hex do firmware.
        // Sem isso, o DFU NÃO executa — e não deve ser improvisado.
        let alert = UIAlertController(
            title: "Firmware Update",
            message: "DFU requer o pacote Nordic iOSDFULibrary (SPM). " +
                     "Firmwares conhecidos: \(Self.knownFirmwareFiles.joined(separator: ", ")).",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        viewController.present(alert, animated: true)
    }
}
