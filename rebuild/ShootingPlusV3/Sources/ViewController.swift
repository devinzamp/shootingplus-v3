// ViewController.swift — ShootingPlus V3 (rebuild)
//
// Tela principal do original: ViewController (346 métodos no binário
// original — a app inteira vive praticamente nela). Funções mapeadas no
// binário (endereços no TestOne original):
//   viewDidLoad            0x10004b6c4
//   createV3Views          0x100053c20   — monta a UI de presets do V3
//   createBottomView       0x10005946c
//   initView               0x100064c90
//   connectV3:             0x100097e88   — conecta o periférico selecionado
//   getDevInfoResult:      0x10009d8c0   — lê VID/PID (VIDStr/PIDStr)
//   getGamePreset:         0x1000b9a04   — baixa presets do servidor
//   getGamePresetDic / filterGamePreset / getContent / getLocalList
//   gotoBLEAction          0x10007b0cc   — abre a tela de scan BLE
//   touchUpdateFirmware    0x10004b094   — OTA/DFU
//   getVersion / getNetWork / checkLock / getGunInfo / getIosInfo
//   levitatedSphereAction  0x1000a2a4c   — botão flutuante
//   keyboardWillShow / touchesBegan / handlePan: / handleTouchDown:
//
// Layout/visual: NÃO redesenhado. As imagens são as originais
// (Resources-original/*.png: sprites gp*/k*/f*/num*, lock1-6.gif,
// Q8_logo.png, Q8_dilong.png), o Assets.car original, os storyboards
// originais e as 486 strings de Localizable.strings (17 idiomas).
// Esta classe é o esqueleto funcional: collection view de presets,
// scan/connect BLE via InputBridge, menus. Os métodos de rede apontam
// para os MESMOS endpoints do original (ver Networking.swift).

import CoreBluetooth
import GameController
import UIKit

// TELA BRANCA (run #3, 2026-12-05): a classe DEVE ter o nome ObjC
// "ViewController". O Main.storyboardc original referencia a classe pelo
// nome puro "ViewController" (UIClassName/UIOriginalClassName no nib
// UIViewController-BYZ-38-t0r.nib, sem módulo — classe ObjC do original).
// Sem @objc(ViewController), a classe Swift chama-se no runtime
// "TestOne.ViewController", NSClassFromString("ViewController") retorna
// nil e o UIKit instancia um UIViewController genérico no lugar: a view
// do nib (UIView branca 1,1,1 + UILabel) sem nenhum código — tela branca
// para sempre, sem crash. Com @objc(ViewController) o nib encontra a
// classe e viewDidLoad roda.
@objc(ViewController)
class ViewController: UIViewController {

    // MARK: - Estado (mesmos nomes de ivar do original)

    var inputBridge = InputBridge()
    var currPeripheral: AnyObject?
    var gamePresetDataSource: [[String: Any]] = []
    var gameListDataSource: [[String: Any]] = []
    var isConnected = false
    var isPG = false
    var hardwareVersion: String?
    var vidStr: String?   // VIDStr
    var pidStr: String?   // PIDStr
    var stateLabel: UILabel?
    var stateImg: UIImageView?

    private var collectionView: UICollectionView!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        // TELA BRANCA: a view do nib é branca (NSRGB 1,1,1). Sem cor de
        // fundo e sem layout, a tela fica branca mesmo com viewDidLoad
        // rodando — stateLabel/connectButton tinham frame zero.
        view.backgroundColor = .systemBackground
        inputBridge.delegate = self
        inputBridge.onGCKey = { [weak self] keyCode, pressed in
            self?.handleGCKey(keyCode: keyCode, pressed: pressed)
        }
        inputBridge.onGCMouseMove = { [weak self] dx, dy in
            self?.handleGCMouseMove(deltaX: dx, deltaY: dy)
        }
        inputBridge.onGCMouseButton = { [weak self] button, pressed in
            self?.handleGCMouseButton(button, pressed: pressed)
        }
        initView()
        createV3Views()
        createBottomView()
        // GeekGamer (portado): o Geek trata ponteiro/teclado com
        // MouseRegion/Pointer + RawKeyboard no Flutter. Equivalente UIKit:
        // UIPointerInteraction + UIHoverGestureRecognizer (ponteiro) e
        // UIPressesEvent (teclado físico) — ver MARK GeekGamer abaixo.
        // Só funciona com o mouse porque o Info.plist agora tem
        // UIApplicationSupportsIndirectInputEvents = true (chave do Geek).
        view.addInteraction(UIPointerInteraction(delegate: self))
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(hoverChanged(_:)))
        view.addGestureRecognizer(hover)
        // Presets locais primeiro (getLocalList), rede depois (getGamePreset:).
        getLocalList()
        getGamePreset()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        becomeFirstResponder()
    }

    override var canBecomeFirstResponder: Bool { true }

    // MARK: - UIKeyCommand (fallback p/ teclado físico — NOVO no rebuild)

    override var keyCommands: [UIKeyCommand]? {
        // WASD + teclas de ação mapeáveis; o original não tinha nenhum
        // UIKeyCommand (0 ocorrências no binário). Mantém o mapping
        // existente do conversor e adiciona o teclado direto do iOS.
        [
            UIKeyCommand(input: "w", modifierFlags: [], action: #selector(keyCommandAction(_:))),
            UIKeyCommand(input: "a", modifierFlags: [], action: #selector(keyCommandAction(_:))),
            UIKeyCommand(input: "s", modifierFlags: [], action: #selector(keyCommandAction(_:))),
            UIKeyCommand(input: "d", modifierFlags: [], action: #selector(keyCommandAction(_:))),
            UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(keyCommandAction(_:))),
        ]
    }

    @objc private func keyCommandAction(_ sender: UIKeyCommand) {
        NSLog("[ViewController] UIKeyCommand: %@", sender.input ?? "?")
    }

    // MARK: - GeekGamer: ponteiro indireto + teclado físico (portado)
    //
    // O Geek (Flutter) recebe mouse por MouseRegion/Pointer e teclado por
    // RawKeyboard/HardwareKeyboard, com UIApplicationSupportsIndirectInputEvents
    // = true no Info.plist. O equivalente UIKit é isto aqui: o ponteiro
    // (mouse/trackpad, ou o ponteiro convocado pelo PG-9116 em modo iOS)
    // chega via UIPointerInteraction/UIHoverGestureRecognizer, e as teclas
    // físicas chegam via UIPressesEvent — sem depender de GameController
    // (o Geek também não usa GCKeyboard/GCMouse: 0 ocorrências).

    @objc private func hoverChanged(_ recognizer: UIHoverGestureRecognizer) {
        let location = recognizer.location(in: view)
        handlePointerMove(location: location)
    }

    private func handlePointerMove(location: CGPoint) {
        // Gancho para o mapping (KeyMapSettingVC): a posição do ponteiro
        // aqui equivale ao PointerMove do Flutter no Geek.
        NSLog("[ViewController] pointer move x=%f y=%f", location.x, location.y)
        onPointerMove?(location)
    }

    var onPointerMove: ((CGPoint) -> Void)?

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for press in presses {
            if let key = press.key {
                // Tecla física crua (o RawKeyboard do Geek, em UIKit).
                // Não inventar GCKeyCode: o mapping lê a string da tecla.
                NSLog("[ViewController] UIPress down: %@", key.charactersIgnoringModifiers)
            }
        }
        super.pressesBegan(presses, with: event)
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for press in presses {
            if let key = press.key {
                NSLog("[ViewController] UIPress up: %@", key.charactersIgnoringModifiers)
            }
        }
        super.pressesEnded(presses, with: event)
    }

    // MARK: - Telas (nomes iguais aos do original)

    /// initView (0x100064c90) — collection view de presets de jogos.
    /// TELA BRANCA: antes o collectionView tinha frame = view.bounds mas
    /// sem itemSize e sem constraints; com dataSource vazio a tela era só
    /// um fundo branco. Agora tem layout com itemSize e constraints para
    /// a área entre o header e a barra inferior.
    private func initView() {
        let layout = UICollectionViewFlowLayout()
        layout.minimumLineSpacing = 8
        layout.minimumInteritemSpacing = 8
        layout.itemSize = CGSize(width: 120, height: 120)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .systemBackground
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(GameListCell.self, forCellWithReuseIdentifier: "GameListCell")
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 56),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -64),
        ])
    }

    /// createV3Views (0x100053c20) — header V3 + estado da conexão.
    /// TELA BRANCA: antes o label era criado com frame zero e sem
    /// constraints — invisível. Agora tem constraints no topo.
    private func createV3Views() {
        stateLabel = UILabel()
        stateLabel?.text = NSLocalizedString("设备未连接", comment: "device not connected")
        // Texto original: "设备未连接" (Localizable.strings, en: "Device not connected").
        stateLabel?.textAlignment = .center
        stateLabel?.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stateLabel!)
        NSLayoutConstraint.activate([
            stateLabel!.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            stateLabel!.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stateLabel!.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stateLabel!.heightAnchor.constraint(equalToConstant: 28),
        ])
    }

    /// createBottomView (0x10005946c) — barra inferior (conectar / ajuda / update).
    /// TELA BRANCA: antes o botão era criado com frame zero e sem
    /// constraints — invisível e intocável. Agora tem constraints na base.
    private func createBottomView() {
        let connectButton = UIButton(type: .system)
        connectButton.setTitle(NSLocalizedString("Connect", comment: ""), for: .normal)
        connectButton.addTarget(self, action: #selector(gotoBLEAction), for: .touchUpInside)
        connectButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(connectButton)
        NSLayoutConstraint.activate([
            connectButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            connectButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            connectButton.heightAnchor.constraint(equalToConstant: 44),
            connectButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 200),
        ])
    }

    // MARK: - BLE (gotoBLEAction 0x10007b0cc / connectV3: 0x100097e88)

    @objc func gotoBLEAction() {
        inputBridge.startScanPeripheral()
    }

    /// Equivalente funcional de connectV3:: o original comparava a versão
    /// do iOS com "13.3.1" (gate do bug BLE HID do iOS 13.4/13.5). No iOS 27
    /// o gate não se aplica mais; mantém-se o log e a checagem de estado.
    func connectV3(_ info: HKPeripheralInfo) {
        let iosVersion = UIDevice.current.systemVersion
        NSLog("[ViewController] connectV3: %@ iOS %@", info.peripheral.name ?? "?", iosVersion)
        if inputBridge.isIPEGAConverter(info) { isPG = true }
        inputBridge.connectPeripheral(info)
    }

    // MARK: - Dados (mesmos endpoints do original — ver Networking.swift)

    func getLocalList() { /* lê presets salvos em disco (getLocalList 0x1000b8ffc) */ }
    func getGamePreset() { Networking.shared.getGamePreset { [weak self] presets in self?.gamePresetDataSource = presets; self?.collectionView.reloadData() } }
    func getContent() { Networking.shared.getContent { _ in } }

    // MARK: - GCKeyboard / GCMouse (NOVO)

    private func handleGCKey(keyCode: GCKeyCode, pressed: Bool) {
        // Repassar ao key-mapping ativo (KeyMapSettingVC) — o mapping
        // em si continua sendo o do conversor; aqui só observamos.
        NSLog("[ViewController] GCKey %@ %@", keyCode.rawValue, pressed ? "down" : "up")
    }

    private func handleGCMouseMove(deltaX: Float, deltaY: Float) {
        // Mouse de perspectiva (视角鼠标) — delta aplicado à view ativa.
        NSLog("[ViewController] GCMouse move dx=%f dy=%f", deltaX, deltaY)
    }

    private func handleGCMouseButton(_ button: InputBridge.GCMouseButton, pressed: Bool) {
        NSLog("[ViewController] GCMouse button %@ %@", String(describing: button), pressed ? "down" : "up")
    }

    // MARK: - OTA / DFU (touchUpdateFirmware 0x10004b094)

    @objc func touchUpdateFirmware() {
        // DFU via Nordic Secure DFU (serviço 0xFE59). Implementação em DFU.swift.
        DFUManager.shared.startUpdate(from: self)
    }
}

// MARK: - InputBridgeDelegate

extension ViewController: InputBridgeDelegate {
    func inputBridge(_ bridge: InputBridge, didDiscover peripherals: [HKPeripheralInfo]) {
        // Lista de scan (ScannerViewController no original).
        NSLog("[ViewController] discovered %d peripherals", peripherals.count)
    }
    func inputBridge(_ bridge: InputBridge, didConnect peripheral: CBPeripheral) {
        isConnected = true
        currPeripheral = peripheral
        stateLabel?.text = NSLocalizedString("已连接", comment: "connected")
    }
    func inputBridge(_ bridge: InputBridge, didDisconnect peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        stateLabel?.text = NSLocalizedString("设备未连接", comment: "device not connected")
    }
    func inputBridge(_ bridge: InputBridge, didReceiveData data: Data, from characteristic: CBCharacteristic) {
        // getDevInfoResult: — parse de VID/PID e versão do hardware.
        NSLog("[ViewController] BLE data %d bytes from %@", data.count, characteristic.uuid)
    }
    func inputBridgeDidUpdateState(_ bridge: InputBridge, poweredOn: Bool) {
        if poweredOn { inputBridge.startScanPeripheral() }
    }
}

// MARK: - UIPointerInteractionDelegate (GeekGamer, portado)

extension ViewController: UIPointerInteractionDelegate {
    func pointerInteraction(_ interaction: UIPointerInteraction, regionFor request: UIPointerRegionRequest, defaultRegion: UIPointerRegion) -> UIPointerRegion? {
        // Região padrão da view inteira — o ponteiro indireto (mouse ou
        // ponteiro convocado pelo PG-9116) circula pela tela de presets.
        defaultRegion
    }

    func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
        // Sem estilo customizado: o ponteiro do sistema é o suficiente
        // (o Geek usa o ponteiro do Flutter; aqui o do iOS).
        nil
    }
}

// MARK: - Collection view (presets de jogos)

extension ViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        gamePresetDataSource.count
    }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "GameListCell", for: indexPath) as! GameListCell
        cell.configure(with: gamePresetDataSource[indexPath.item])
        return cell
    }
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        // Abre o editor de key-mapping do preset (KeyMapSettingVC).
        let vc = KeyMapSettingVC()
        vc.preset = gamePresetDataSource[indexPath.item]
        navigationController?.pushViewController(vc, animated: true)
    }
}

/// Célula de preset — imagem original (sprites gp*/Q8_*) via UIImage(named:).
final class GameListCell: UICollectionViewCell {
    private let imageView = UIImageView()
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(imageView)
        imageView.frame = contentView.bounds
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) não usado — UI original é código + storyboards") }
    func configure(with preset: [String: Any]) {
        // O original baixa a imagem do preset (downLoadContentImg:) e usa
        // os sprites locais gp*.png para o editor de mapping.
        if let urlString = preset["img"] as? String {
            Networking.shared.downloadImage(urlString: urlString) { [weak self] image in
                self?.imageView.image = image
            }
        }
    }
}
