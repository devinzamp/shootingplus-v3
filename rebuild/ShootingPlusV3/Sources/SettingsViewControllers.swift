// SettingsViewControllers.swift — ShootingPlus V3 (rebuild)
//
// Telas de configuração do key-mapping. Classes e métodos mapeados no
// binário original (endereços TestOne):
//   KeyMapSettingVC        viewDidLoad 0x100033528, btnAction 0x1000342f4,
//                          tableView:cellForRowAtIndexPath: 0x100034b38,
//                          stringFromHexString: 0x100035440,
//                          getHexByDecimal: 0x100035494,
//                          NSString2NSData: 0x1000355dc, ADDNSDATA:NSData: 0x1000356c8
//   KeyJoystickSettingVC   viewDidLoad 0x100447fc8 (+ getBinaryByHex:/getDecimalByBinary:)
//   KeyMACROSettingVC      viewDidLoad 0x1000f6ba8
//   KeyTURBOSettingVC      viewDidLoad 0x10001c84c
//   KeyMotorSettingVC      viewDidLoad 0x100492a6c (vibração esq/dir min/max)
// Todas são UITableViewController com dataSource/dataSource2 + picker.
// O protocolo de escrita no conversor é o mesmo do original: os bytes
// de configuração são montados em HEX (getHexByDecimal / NSString2NSData /
// ADDNSDATA:) e enviados via InputBridge.write(_:withType:) para a
// característica de escrita BLE. O formato exato de cada pacote NÃO foi
// estabelecido por análise estática — os helpers abaixo reproduzem a
// codificação observada nos nomes de método; validar byte a byte contra
// o conversor no primeiro teste em device antes de enviar em produção.

import UIKit

// MARK: - Helpers HEX (idênticos em nome e função aos do original)

enum HexCoding {
    /// getHexByDecimal: — decimal → string HEX maiúscula, 2 dígitos.
    static func getHexByDecimal(_ decimal: Int) -> String { String(format: "%02X", decimal) }
    /// stringFromHexString: — HEX → string (decodificação do original).
    static func stringFromHexString(_ hex: String) -> String {
        var out = ""
        var i = hex.startIndex
        while i < hex.endIndex {
            let j = hex.index(i, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            if let byte = UInt8(hex[i..<j], radix: 16) { out.append(Character(UnicodeScalar(byte))) }
            i = j
        }
        return out
    }
    /// NSString2NSData: — string HEX → Data.
    static func nsString2NSData(_ hex: String) -> Data {
        var data = Data()
        var i = hex.startIndex
        while i < hex.endIndex {
            let j = hex.index(i, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            if let byte = UInt8(hex[i..<j], radix: 16) { data.append(byte) }
            i = j
        }
        return data
    }
    /// ADDNSDATA:NSData: — concatena dois Data (append do original).
    static func addNSData(_ a: Data, _ b: Data) -> Data { a + b }
}

// MARK: - Base das telas de setting

class KeySettingBaseVC: UITableViewController {
    var preset: [String: Any]?
    var dataSource: [[String: Any]] = []
    var dataSource2: [[String: Any]] = []
    var bridge: InputBridge?

    /// Envia um pacote HEX de configuração ao conversor (via BLE write).
    func sendConfig(hex: String) {
        bridge?.write(HexCoding.nsString2NSData(hex), withType: 0)
    }
}

// MARK: - KeyMapSettingVC — mapeamento tecla → botão do jogo

class KeyMapSettingVC: KeySettingBaseVC {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Key Mapping", comment: "")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "KeyMapCell")
    }
    override func numberOfSections(in tableView: UITableView) -> Int { 1 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { dataSource.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "KeyMapCell", for: indexPath)
        let row = dataSource[indexPath.row]
        cell.textLabel?.text = (row["title"] as? String) ?? ""
        cell.detailTextLabel?.text = (row["key"] as? String) ?? ""
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        // Abre o picker de teclas (CustomPickerView no original).
        tableView.deselectRow(at: indexPath, animated: true)
    }
    @objc func btnAction() { /* salvar mapping → sendConfig(hex:) */ }
}

// MARK: - KeyJoystickSettingVC — joystick esquerdo/direito, deadzone, calibração

class KeyJoystickSettingVC: KeySettingBaseVC {
    static func getBinaryByHex(_ hex: String) -> String {
        hex.compactMap { UInt8(String($0), radix: 16) }.map { String($0, radix: 2) }.joined()
    }
    static func getDecimalByBinary(_ binary: String) -> Int { Int(binary, radix: 2) ?? 0 }
    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Joystick", comment: "")
    }
    @objc func btnAction() {}
}

// MARK: - KeyMACROSettingVC — macros (sequência de teclas + delays)

class KeyMACROSettingVC: KeySettingBaseVC {
    var nameArray: [String] = []
    var keyArray: [String] = []
    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Macro", comment: "")
    }
    @objc func addAction() {}
}

// MARK: - KeyTURBOSettingVC — turbo / auto-fire (F4–F7 "pressure gun" no original)

class KeyTURBOSettingVC: KeySettingBaseVC {
    var titleDataSource: [String] = []
    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Turbo", comment: "")
    }
}

// MARK: - KeyMotorSettingVC — vibração (motores esq/dir min/max)

class KeyMotorSettingVC: KeySettingBaseVC {
    var titleDataSource: [String] = []
    var leftAndRightMotorMin = 0
    var leftAndRightMotorMax = 0
    var keyMotorMin = 0
    var keyMotorMax = 0
    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Motor", comment: "")
    }
}
