# ShootingPlus V3 — Rebuild (iOS 27 + mouse/teclado + iPEGA Super Converter)

Reconstrução do app **ShootingPlus V3** (bundle `com.soft.TestOne`, versão
3.1.389) a partir da análise REA da IPA original
`Shotingv3.ipa` (SHA-256
`492b0cd3dfd88bc3a74f09682d4dcf4c7fd38bf899d52018346b85c5c24b30cf`).
Relatório completo da análise em `../ANALISE_E_REBUILD.md`.

## O que é isto — e o que NÃO é

- **É** um projeto Xcode 27 novo (Swift, UIKit) que **reimplementa** o app
  com os **assets originais byte-idênticos** (ver `Resources-original/`).
- **NÃO é** o binário original recompilado: o repo `devinzamp/shootingplus-v3`
  **não contém código-fonte iOS** (só `agent.py` — bot de Telegram do
  Gabriel — e `historico.json`). Não existe source para rebuildar; a
  reconstrução é reimplementação guiada pela análise REA + repack.
- **NÃO é** uma promessa de que o binário decompilado virou source: o
  pseudocódigo Kuna/Ghidra é reconstrução, não fonte original.

## Aparência — preservada, por exigência do Gabriel

Nada foi redesenhado. O rebuild reutiliza, sem alterar um byte:

- `Resources-original/Assets.car` (452.888 bytes, inclui `AppIcon`)
- `Resources-original/Base.lproj/Main.storyboardc` + `LaunchScreen.storyboardc`
  (storyboards compilados originais; o `.storyboard` fonte não existe na IPA)
- 2.923 PNGs originais (sprites de key-mapping `gp*`, `k*`, `f*`, `num*`,
  `lock1–6.gif`, `Q8_logo.png`, `Q8_dilong.png`, `AppIcon60x60@2x.png`
  120×120, `AppIcon76x76@2x~ipad.png` 152×152)
- `*.lproj/Localizable.strings` — 486 entradas × 17 idiomas
  (ar, de, en, es, fil, fr, ha, hu, ja, ko, ms, pl, pt-PT, ru, th,
  zh-Hans, zh-Hant) + `Main.strings` + `InfoPlist.strings`
- `MJRefresh.bundle`, `MBProgressHUD.bundle`, `UMCommonLog.bundle`
- `集成升级必读（iOS）.pdf`, `gpcolor.xml`, `LICENSE`, `PkgInfo`

A única coisa que muda por baixo: deployment target, lifecycle (scenes),
camada BLE reescrita em Swift e a nova camada GameController. Nenhum
asset precisou ser recriado.

## O que mudou por baixo

| Área | Original | Rebuild |
|---|---|---|
| SDK | iphoneos26.4 (Xcode 26.4.1) | iOS 27 SDK (Xcode 27, 27A266a) |
| MinimumOSVersion | 11.0 | **15.0** (piso do Xcode 27) |
| Lifecycle | AppDelegate sem scenes | **Scene-based** (obrigatório no SDK 27 — sem scenes o app falha ao lançar) |
| BLE | BabyBluetooth (ObjC) + Nordic DFU | `InputBridge` (CoreBluetooth direto, mesmo fluxo e mesmos UUIDs) |
| Teclado/mouse | **inexistente** (0 ocorrências de GameController/GCKeyboard/GCMouse) | **GameController**: `GCKeyboard` + `GCMouse` + `UIKeyCommand` + **UIPresses + UIPointerInteraction (portado do GeekGamer, ver abaixo)** |
| `UIApplicationSupportsIndirectInputEvents` | ausente | **true (portado do GeekGamer)** |
| BLE fallback | — | **AE40/AE41/AE42 (Geek) como fallback p/ hardware `ZJ-*`; FEE0/FFC0 intactos** |
| iPEGA PG-9116 | BLE HID + config por BLE | Mesma rota BLE + detecção por nome/prefixo + `GCKeyboard` p/ teclas HID |
| Analytics Umeng | `ulogs.umeng.com` etc. | **Removido** (telemetria de terceiros) |
| Versão | 3.1.389 / CFBundleVersion 1.0 | Mantidas |

## Arquivos

```
rebuild/
├── ShootingPlusV3.xcodeproj/project.pbxproj   # target TestOne, iOS 15.0–27
├── ShootingPlusV3/
│   ├── Info.plist                            # original + 2 chaves: MinimumOSVersion 15.0, UISceneManifest
│   ├── Sources/
│   │   ├── AppDelegate.swift                 # scene config + URL scheme V3
│   │   ├── SceneDelegate.swift               # window, storyboard Main original
│   │   ├── InputBridge.swift                 # BLE (rota original) + GCKeyboard/GCMouse (novo)
│   │   ├── ViewController.swift              # tela principal (346 métodos mapeados)
│   │   ├── Networking.swift                  # mesmos endpoints do original
│   │   ├── SettingsViewControllers.swift     # KeyMap/Joystick/Macro/Turbo/Motor
│   │   └── DFU.swift                         # OTA — requer pacote Nordic via SPM
│   └── Resources-original/                   # assets originais byte-idênticos (3.026 arquivos)
└── .github/workflows/build-ipa.yml           # build Xcode 27, IPA sem assinatura
```

## GeekGamer — o que foi portado (2026-12-06)

Análise REA completa em `../geekgamer/ANALISE_GEEK.md`. Resumo honesto:
o Geek **não usa GCKeyboard/GCMouse** (0 ocorrências em todos os
binários dele). O que faz mouse/teclado funcionar lá, em 3 camadas:

1. **O hardware se apresenta como BLE HID** ("Bluetooth iOS Keyboard &
   Mouse Direct Play" / "Bluetooth HID Mode" / "2.4G HID Mode") — o
   PG-9116 faz o análogo com o modo iOS (Left Ctrl + 2). O iOS entrega
   as teclas e o ponteiro sem API proprietária.
2. **O app trata os eventos** (Flutter: RawKeyboard + MouseRegion /
   Pointer). Equivalente UIKit portado: `UIPressesEvent`
   (`pressesBegan:`/`pressesEnded:`) + `UIPointerInteraction` +
   `UIHoverGestureRecognizer` em `ViewController.swift`.
3. **Info.plist com `UIApplicationSupportsIndirectInputEvents = true`**
   — a chave que o Shooting não tinha e o Geek tem. Sem ela o iOS não
   entrega eventos de ponteiro indireto ao app. Portada no `Info.plist`.

BLE do Geek (flutter_blue_plus_darwin 8.2.1, UUIDs AE40/AE41/AE42,
hardware `ZJ-MB05` etc.) entrou como **fallback** em
`InputBridge.swift`: periférico `ZJ-*` descobre AE40 e as
características são escolhidas por propriedades (papel de AE41/AE42
não confirmado); FEE0/FFC0 do Shooting intactos. `GCKeyboard`/`GCMouse`
continuam no rebuild como caminho extra — mas **não** são o mecanismo
do Geek, e o README anterior que os apresentava como tal estava errado
nesse ponto.

## Build

Esta VM Linux não tem Xcode. Rota: commitar este diretório no repo e
disparar `workflow_dispatch` em Actions → Build ShootingPlus V3 IPA.
O workflow arquiva sem assinatura e publica `ShootingPlusV3-rebuild.ipa`
(assinar depois com ESign/Feather/GBox, como as entregas anteriores).

```bash
# no repo devinzamp/shootingplus-v3 (NÃO subir a IPA original nem o binário):
git add rebuild/
git commit -m "ShootingPlus V3 rebuild: iOS 27 SDK + GCKeyboard/GCMouse + iPEGA PG-9116"
git push
# Actions > Build ShootingPlus V3 IPA > Run workflow
```

## Antes de considerar pronto — smoke test obrigatório em device

Build verde ≠ runtime OK. Testar no iPhone com iOS 27:

1. Instalar a IPA rebuildada (ESign) e abrir — tem que abrir (scene lifecycle).
2. iPEGA Super Converter PG-9116 com teclado+mouse USB:
   desemparelhar → religar → **Left Ctrl + 2** (modo iOS) → parear →
   abrir o app → aparecer em "ShootingPlus V3 i" → conectar.
3. Confirmar no log: UUIDs de serviço/escrita/leitura (defaults em
   `InputBridge.swift` são os observados no binário — papel exato de
   cada UUID **não confirmado**; ajustar conforme o que o conversor
   responder no device).
4. Teclado Bluetooth genérico: aparecer em `GCKeyboard.coalesced`;
   mouse Bluetooth (iPad): aparecer em `GCMouse.mice`; no iPhone o
   mouse chega via AssistiveTouch e `GCMouse.mice` pode voltar vazio.
   **Novo (portado do Geek)**: com o PG-9116 em modo iOS, o ponteiro
   tem que aparecer e se mover na tela (`UIPointerInteraction` /
   `UIHoverGestureRecognizer` logando `pointer move`), e as teclas
   físicas têm que chegar via `UIPressesEvent` (`UIPress down/up` no
   log) — sem depender de GameController. A chave
   `UIApplicationSupportsIndirectInputEvents` tem que estar `true` no
   Info.plist da IPA (conferir com `plutil` no artefato).
5. Key-mapping: enviar config e confirmar que o conversor responde
   (comparar bytes com o original antes de usar em jogo).
6. OTA/DFU: **não testado** — requer o pacote Nordic iOSDFULibrary
   via SPM (ver `DFU.swift`).

## Limitações conhecidas (honestas)

- O formato exato dos pacotes HEX de key-mapping e o papel exato de
  cada UUID BLE não foram estabelecidos por análise estática; validar
  no device contra o PG-9116.
- O mecanismo de injeção do conversor nos jogos (o app em si não
  injeta toques em outros apps) não foi totalmente estabelecido; o
  texto embutido no binário documenta que BLE HID parou de funcionar
  no iOS 13.4/13.5 — o comportamento no iOS 27 precisa de teste real.
- `Main.storyboard` fonte não existe na IPA; o rebuild empacota o
  `.storyboardc` compilado original (fase "Copy Original Resources").
- Umeng analytics removido de propósito; nada de telemetria no rebuild.
