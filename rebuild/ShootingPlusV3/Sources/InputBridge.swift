// InputBridge.swift — ShootingPlus V3 (rebuild)
//
// Camada de entrada reconstruída. Junta em um só lugar as três rotas de
// conexão que o app original usava (ou deveria usar):
//
//  1) BLE via CoreBluetooth — É A ROTA ORIGINAL. O binário original
//     (TestOne, sha256 05b1f6ef…) NÃO linka GameController.framework
//     (0 ocorrências de GameController/GCKeyboard/GCMouse em strings) e
//     NÃO usa ExternalAccessory. Toda a conexão é CoreBluetooth através
//     do wrapper BabyBluetooth (BabyBluetooth, HKBabyBluetoothManager) +
//     Nordic iOSDFULibrary (DFU/OTA). O fluxo decompilado (Kuna,
//     ev_a5646452…, HKBabyBluetoothManager):
//       initBabyBluetooth: shareBabyBluetooth singleton + babyBluetoothDelegate
//       startScanPeripheral (0x1004909c0): limpa peripheralArr, scanForPeripherals, begin
//       scanResultPeripheral:advertisementData:rssi: (0x100490a74):
//           dedup por peripheral.identifier, HKPeripheralInfo(peripheral,
//           advertisementData, RSSI), delegate.getScanResultPeripherals
//       searchServerAndCharacteristicUUID (0x100491608):
//           having(currentPeripheral).and.channel("peripheralView")
//             .then.connectToPeripherals.discoverServices
//             .discoverCharacteristics.readValueForCharacteristic
//             .discoverDescriptorsForCharacteristic.readValueForDescriptors.begin
//       connectV3: (0x100097e88): compara a versão do iOS com "13.3.1"
//           (gate do bug BLE HID do iOS 13.4/13.5, texto embutido no binário),
//           estado "已连接" / "设备未连接", flag isPG.
//     Este arquivo reimplementa esse fluxo direto em CBCentralManager
//     (sem o wrapper BabyBluetooth), com os MESMOS UUIDs observados
//     no binário original.
//
//  2) GCKeyboard / GCMouse (GameController, iOS 14+) — NOVO. Reconhecimento
//     de mouses e teclados em geral: qualquer teclado Bluetooth/USB que o
//     iOS exponha aparece em GCKeyboard.coalesced; qualquer mouse aparece
//     em GCMouse.mice (iPadOS; no iPhone o mouse chega via AssistiveTouch
//     e GCMouse.mice pode voltar vazio — o código loga e não quebra).
//     ATENÇÃO: o iPEGA Super Converter (PG-9116, "SUPER CONVERTER" da
//     foto) NÃO aparece aqui como GameController — ele se apresenta ao
//     iOS como dispositivo BLE HID (teclado BLE) + periférico BLE com os
//     serviços abaixo. O reconhecimento dele continua sendo pela rota (1),
//     e o GCKeyboard passa a enxergar as teclas que ele injeta como HID
//     (como qualquer teclado BLE), sem depender do modo iOS do conversor.
//
//  3) UIKeyCommand — fallback para teclas quando a ViewController é first responder.
//
//  4) GeekGamer (portado da análise REA do Geekgamer.ipa, 2026-12-06 —
//     ver ~/workspace/projects/geekgamer/ANALISE_GEEK.md):
//     O Geek NÃO usa GCKeyboard/GCMouse (0 ocorrências em todos os
//     binários dele). O que faz mouse/teclado funcionar lá:
//       a) O HARDWARE se apresenta como BLE HID ("Bluetooth iOS Keyboard
//          & Mouse Direct Play" / "Bluetooth HID Mode" / "2.4G HID Mode" —
//          o PG-9116 faz o análogo com o modo iOS, Left Ctrl + 2) e o iOS
//          entrega as teclas e o ponteiro ao app sem API proprietária.
//       b) O app trata os eventos (Flutter: RawKeyboard + MouseRegion /
//          Pointer; aqui em UIKit: UIPresses + UIPointerInteraction —
//          ver ViewController.swift) e
//       c) Info.plist com UIApplicationSupportsIndirectInputEvents = true
//          (a chave que o Shooting não tinha; adicionada aqui).
//     BLE do Geek: flutter_blue_plus_darwin 8.2.1, serviço AE40 e
//     características AE41/AE42 (papel exato NÃO confirmado — mesma
//     ressalva dos UUIDs do Shooting). Os UUIDs do Geek entram aqui
//     como FALLBACK para hardware ZJ-* (ZJ-MB05 etc.), NUNCA substituindo
//     os UUIDs do Shooting (FEE0/FFC0) — são protocolos de hardwares
//     diferentes. Em fallback a característica é escolhida por
//     propriedades (.write / .notify / .read), não por UUID, e os UUIDs
//     descobertos são logados para validar no device.
//
// UUIDs OBSERVADOS NO BINÁRIO ORIGINAL (strings; papel exato de cada um
// — server vs write vs read — NÃO confirmado por decompilação; os arrays
// do original são configuráveis via setServerUUIDStringArray: /
// setWriteUUIDStringArray: / setReadUUIDStringArray: /
// setDevicePrefixArray:. Confirmar no device contra o PG-9116 antes de
// travar os defaults):
//   FEE0 / FEE1 / FEE2  (16-bit, forma longa FEE0-0000-1000-8000-00805F9B34FB)
//   FFC0 / FFC1 / FFC2  (forma longa FFC0-0451-4000-B000-000000000000)
//   1530/1531/1532/1534-1212-EFDE-1523-785FEABCD123
//   0001/0002/0003-1111-6666-8888-0123456789AB
//   0001/0002/0003-503E-4C75-BA94-3148F18D941E
//   0001/0002/0003/0004-F315-4F60-9FB8-838830DAEA50
//   DFU (Nordic): 0000FE59-0000-1000-8000-00805F9B34FB (Secure DFU)
//   Heart Rate 180D (presente nas strings, não é do conversor)
// Firmware embarcado no original: BM759_PG9121, BM759_PG9167, OTA_BM763_PG9167
// (chips BM759/BM763 — ver ATS exception www.bmchip.com no Info.plist).

import CoreBluetooth
import Foundation
import GameController
import UIKit

// MARK: - BLE: reimplementação de HKBabyBluetoothManager

protocol InputBridgeDelegate: AnyObject {
    func inputBridge(_ bridge: InputBridge, didDiscover peripherals: [HKPeripheralInfo])
    func inputBridge(_ bridge: InputBridge, didConnect peripheral: CBPeripheral)
    func inputBridge(_ bridge: InputBridge, didDisconnect peripheral: CBPeripheral, error: Error?)
    func inputBridge(_ bridge: InputBridge, didReceiveData data: Data, from characteristic: CBCharacteristic)
    func inputBridgeDidUpdateState(_ bridge: InputBridge, poweredOn: Bool)
}

/// Equivalente a HKPeripheralInfo do original.
final class HKPeripheralInfo: NSObject {
    let peripheral: CBPeripheral
    var advertisementData: [String: Any]
    var rssi: NSNumber
    init(peripheral: CBPeripheral, advertisementData: [String: Any], rssi: NSNumber) {
        self.peripheral = peripheral
        self.advertisementData = advertisementData
        self.rssi = rssi
    }
}

final class InputBridge: NSObject {

    weak var delegate: InputBridgeDelegate?

    // Arrays configuráveis — os mesmos setters do original:
    // setDevicePrefixArray: / setServerUUIDStringArray: /
    // setWriteUUIDStringArray: / setReadUUIDStringArray:
    // Defaults = UUIDs observados no binário; confirmar no device.
    var devicePrefixArray: [String] = ["ShootingPlus", "PG-", "GamepadPlus", "iPEGA"]
    var serverUUIDStringArray: [String] = [
        "FEE0", "FFC0",
        "1530-1212-EFDE-1523-785FEABCD123",
        "0001-1111-6666-8888-0123456789AB",
        "0001-503E-4C75-BA94-3148F18D941E",
        "0001-F315-4F60-9FB8-838830DAEA50",
    ]
    var writeUUIDStringArray: [String] = [
        "FEE1", "FFC1",
        "1531-1212-EFDE-1523-785FEABCD123",
        "0002-1111-6666-8888-0123456789AB",
        "0002-503E-4C75-BA94-3148F18D941E",
        "0002-F315-4F60-9FB8-838830DAEA50",
    ]
    var readUUIDStringArray: [String] = [
        "FEE2", "FFC2",
        "1532-1212-EFDE-1523-785FEABCD123",
        "0003-1111-6666-8888-0123456789AB",
        "0003-503E-4C75-BA94-3148F18D941E",
        "0003-F315-4F60-9FB8-838830DAEA50",
    ]

    private(set) var peripheralArr: [HKPeripheralInfo] = []  // = peripheralArr do original
    private(set) var currentPeripheral: CBPeripheral?
    private(set) var writeCharacteristic: CBCharacteristic?
    private(set) var readCharacteristic: CBCharacteristic?
    private(set) var isConnect = false

    private var central: CBCentralManager!
    private var scanServices: [CBUUID] { serverUUIDStringArray.map(CBUUID.init(string:)) }

    override init() {
        super.init()
        // Original: BabyBluetooth com CBCentralManagerOptionRestoreIdentifierKey
        // e UIBackgroundModes = bluetooth-central (Info.plist, mantido).
        central = CBCentralManager(
            delegate: self,
            queue: .main,
            options: [
                CBCentralManagerOptionRestoreIdentifierKey: "com.soft.TestOne.central",
                CBCentralManagerOptionShowPowerAlertKey: true,
            ]
        )
        observeGameControllers()
    }

    // MARK: - Scan / connect (startScanPeripheral / connectPeripheral: do original)

    func startScanPeripheral() {
        peripheralArr.removeAll()
        guard central.state == .poweredOn else { return }
        // O original escaneia sem filtro de serviço (BabyBluetooth
        // scanForPeripherals) e filtra por prefixo/nome no delegate.
        // Escaneamos com os serviços candidatos + allowDuplicates para RSSI.
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
    }

    func stopScanPeripheral() { central.stopScan() }

    func connectPeripheral(_ info: HKPeripheralInfo) {
        stopScanPeripheral()
        currentPeripheral = info.peripheral
        central.connect(info.peripheral, options: [
            CBConnectPeripheralOptionNotifyOnConnectionKey: true,
            CBConnectPeripheralOptionNotifyOnDisconnectionKey: true,
            CBConnectPeripheralOptionNotifyOnNotificationKey: true,
        ])
    }

    func disconnectPeripheral(_ peripheral: CBPeripheral) { central.cancelPeripheralConnection(peripheral) }

    func disconnectAllPeripherals() {
        for info in peripheralArr { central.cancelPeripheralConnection(info.peripheral) }
    }

    // MARK: - Write / read (write:withTpye: / readValue do original)

    /// Escreve bytes de configuração do key-mapping no conversor.
    /// `type` replica o parâmetro withTpye: do original (0 = write, 1 = writeWithoutResponse).
    func write(_ data: Data, withType type: Int = 0) {
        guard let ch = writeCharacteristic, let p = currentPeripheral else { return }
        p.writeValue(data, for: ch, type: type == 0 ? .withResponse : .withoutResponse)
    }

    func readValue() {
        guard let ch = readCharacteristic, let p = currentPeripheral else { return }
        p.readValue(for: ch)
    }

    // MARK: - iPEGA Super Converter (PG-9116) — modo iOS
    //
    // Procedimento oficial (App Store, ShootingPlus V3):
    //   1. Desemparelhar o Bluetooth do conversor no iOS.
    //   2. Desligar a alimentação do conversor e ligar de novo.
    //   3. Pressionar Left Ctrl + 2 (o "2" na tecla W) para trocar para iOS mode.
    //   4. Conectar o Bluetooth e só então abrir o app.
    // O app NÃO consegue trocar o modo sozinho: é combinação física no
    // conversor. O que o app faz é detectar o periférico BLE e enviar a
    // configuração de key-mapping (ver KeyMapSettingVC).

    /// Nome que o PG-9116 anuncia quando pareado (relato de usuário iOS 26.2).
    static let ipegaAdvertisedName = "ShootingPlus V3 i"

    func isIPEGAConverter(_ info: HKPeripheralInfo) -> Bool {
        let name = info.peripheral.name ?? ""
        return name.hasPrefix("ShootingPlus") || name.hasPrefix("PG-")
            || devicePrefixArray.contains { name.hasPrefix($0) }
    }

    // MARK: - GeekGamer — fallback BLE para hardware ZJ-* (portado, ver §4 do cabeçalho)
    //
    // UUIDs observados como strings no Dart do Geekgamer.ipa
    // (App.framework/App): AE40/AE41/AE42 na forma longa
    // 0000AE40/AE41/AE42-0000-1000-8000-00805F9B34FB (+ CCCD 2902, HID 1812).
    // Papel exato de AE41/AE42 NÃO confirmado — por isso o fallback
    // descobre características por propriedades (didDiscoverCharacteristics)
    // e loga os UUIDs encontrados, em vez de assumir write/read por ordem
    // numérica. Zero sobreposição com o Shooting: o Geek não tem FEE0/FFC0
    // e o Shooting não tem AE40 — fallback, não substituição.

    static let geekServiceUUID = "0000AE40-0000-1000-8000-00805F9B34FB"
    static let geekWriteCandidateUUID = "0000AE41-0000-1000-8000-00805F9B34FB"
    static let geekReadCandidateUUID = "0000AE42-0000-1000-8000-00805F9B34FB"

    var geekDevicePrefixes: [String] = ["ZJ-", "Geek", "MB05"]
    private(set) var usingGeekFallback = false

    func isGeekDevice(_ info: HKPeripheralInfo) -> Bool {
        isGeekDevice(peripheral: info.peripheral)
    }

    func isGeekDevice(peripheral: CBPeripheral) -> Bool {
        let name = peripheral.name ?? ""
        return geekDevicePrefixes.contains { name.hasPrefix($0) }
    }

    // MARK: - GameController: teclados e mouses em geral (NOVO)

    private func observeGameControllers() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardDidConnect),
            name: .GCKeyboardDidConnect, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(mouseDidConnect),
            name: .GCMouseDidConnect, object: nil
        )
        // Teclados/mouses já conectados antes do launch.
        // GCKeyboard.coalesced é o teclado coalescido (opcional, singular);
        // GCMouse.mice() é método de classe, não propriedade.
        if let keyboard = GCKeyboard.coalesced { attachKeyboard(keyboard) }
        for mouse in GCMouse.mice() { attachMouse(mouse) }
        logGameControllers()
    }

    @objc private func keyboardDidConnect(_ note: Notification) {
        if let kb = note.object as? GCKeyboard { attachKeyboard(kb) }
        logGameControllers()
    }

    @objc private func mouseDidConnect(_ note: Notification) {
        if let mouse = note.object as? GCMouse { attachMouse(mouse) }
        logGameControllers()
    }

    private func attachKeyboard(_ keyboard: GCKeyboard) {
        // Todas as teclas: o handler recebe o evento cru (keyCode GCKeyCode).
        keyboard.keyboardInput?.keyChangedHandler = { [weak self] _, _, keyCode, pressed in
            self?.handleGCKey(keyCode: keyCode, pressed: pressed)
        }
    }

    private func attachMouse(_ mouse: GCMouse) {
        mouse.mouseInput?.mouseMovedHandler = { [weak self] _, deltaX, deltaY in
            self?.handleGCMouseMove(deltaX: deltaX, deltaY: deltaY)
        }
        mouse.mouseInput?.leftButton.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.handleGCMouseButton(.left, pressed: pressed)
        }
        mouse.mouseInput?.rightButton?.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.handleGCMouseButton(.right, pressed: pressed)
        }
        mouse.mouseInput?.middleButton?.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.handleGCMouseButton(.middle, pressed: pressed)
        }
    }

    private func logGameControllers() {
        // No iPhone, GCMouse.mice costuma voltar vazio (mouse via
        // AssistiveTouch); no iPad, lista os mouses. Logar, não assumir.
        // print() em vez de NSLog variádico: CBCharacteristicProperties
        // (OptionSet) não é CVarArg e quebrava a compilação (run #1).
        print("[InputBridge] GCKeyboard.coalesced present=\(GCKeyboard.coalesced != nil) GCMouse.mice count=\(GCMouse.mice().count)")
    }

    // Ganchos para o key-mapping (KeyMapSettingVC): sobrescrever na ViewController.
    var onGCKey: ((GCKeyCode, Bool) -> Void)?
    var onGCMouseMove: ((Float, Float) -> Void)?
    var onGCMouseButton: ((GCMouseButton, Bool) -> Void)?

    private func handleGCKey(keyCode: GCKeyCode, pressed: Bool) { onGCKey?(keyCode, pressed) }
    private func handleGCMouseMove(deltaX: Float, deltaY: Float) { onGCMouseMove?(deltaX, deltaY) }

    enum GCMouseButton { case left, right, middle }
    private func handleGCMouseButton(_ button: GCMouseButton, pressed: Bool) {
        onGCMouseButton?(button, pressed)
    }
}

// MARK: - CBCentralManagerDelegate (BabyBluetooth chain, reescrito)

extension InputBridge: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        delegate?.inputBridgeDidUpdateState(self, poweredOn: central.state == .poweredOn)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        // scanResultPeripheral:advertisementData:rssi: — dedup por identifier.
        if peripheralArr.contains(where: { $0.peripheral.identifier == peripheral.identifier }) { return }
        let info = HKPeripheralInfo(peripheral: peripheral, advertisementData: advertisementData, rssi: RSSI)
        peripheralArr.append(info)
        delegate?.inputBridge(self, didDiscover: peripheralArr)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnect = true
        currentPeripheral = peripheral
        peripheral.delegate = self
        // GeekGamer (portado): hardware ZJ-* descobre o serviço AE40;
        // hardware Shooting/PG-9116 descobre FEE0/FFC0 como antes.
        // Fallback, não substituição — ver §4 do cabeçalho.
        if isGeekDevice(peripheral: peripheral) {
            usingGeekFallback = true
            print("[InputBridge] Geek device \(peripheral.name ?? "?") — discovering fallback service \(InputBridge.geekServiceUUID)")
            peripheral.discoverServices([CBUUID(string: InputBridge.geekServiceUUID)])
        } else {
            usingGeekFallback = false
            // searchServerAndCharacteristicUUID: discoverServices → characteristics → read.
            peripheral.discoverServices(scanServices.isEmpty ? nil : scanServices)
        }
        delegate?.inputBridge(self, didConnect: peripheral)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        isConnect = false
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        isConnect = false
        usingGeekFallback = false
        writeCharacteristic = nil
        readCharacteristic = nil
        delegate?.inputBridge(self, didDisconnect: peripheral, error: error)
    }

    // Restauração de sessão BLE (bluetooth-central background mode).
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        if let peripherals = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] {
            currentPeripheral = peripherals.first
        }
    }
}

// MARK: - CBPeripheralDelegate

extension InputBridge: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        if usingGeekFallback {
            // Fallback Geek (AE40/41/42): papel exato de AE41/AE42 NÃO
            // confirmado por decompilação — escolher por propriedades e
            // logar os UUIDs para validar no device (ver ANALISE_GEEK.md §7.4).
            for ch in characteristics {
                print("[InputBridge] Geek fallback characteristic \(ch.uuid.uuidString) properties=\(ch.properties)")
                if ch.properties.contains(.write) || ch.properties.contains(.writeWithoutResponse) {
                    writeCharacteristic = ch
                }
                if ch.properties.contains(.notify) || ch.properties.contains(.read) {
                    readCharacteristic = ch
                    peripheral.setNotifyValue(true, for: ch)
                    peripheral.readValue(for: ch)
                }
            }
            return
        }
        let writeUUIDs = Set(writeUUIDStringArray.map { CBUUID(string: $0) })
        let readUUIDs = Set(readUUIDStringArray.map { CBUUID(string: $0) })
        for ch in characteristics {
            if writeUUIDs.contains(ch.uuid) { writeCharacteristic = ch }
            if readUUIDs.contains(ch.uuid) {
                readCharacteristic = ch
                peripheral.setNotifyValue(true, for: ch)
                peripheral.readValue(for: ch)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        delegate?.inputBridge(self, didReceiveData: data, from: characteristic)
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        // O original confirma escrita via blockOnDidWriteValueForCharacteristic.
        if let error { print("[InputBridge] write error: \(error.localizedDescription)") }
    }
}
