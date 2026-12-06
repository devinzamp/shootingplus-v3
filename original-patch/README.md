# Original patchado — ShootingPlus V3 + suporte do Geek

## Por que esta pasta existe

O rebuild reimplementado (`rebuild/`, runs #1–#4) foi **abandonado**: a UI
recriada em Swift não carregava o nib original (`ViewController` Swift
sem `@objc` vs. nib ObjC) e o app ficava em **tela branca** no device,
mesmo após o fix da run #4.

Esta rota faz o oposto: pega a **IPA original intacta** e modifica
**apenas** o que o Geek tem a mais. A UI original volta a carregar
porque nada nela é tocado.

## Patch 1 — aplicado aqui (só Info.plist, 1 chave)

`repack.py` adiciona ao Info.plist original:

```plist
UIApplicationSupportsIndirectInputEvents = true
```

- É a única chave de plist que o GeekGamer tem e o Shooting original
  não tinha (análise REA: o Geek tem **0** `GCKeyboard`/`GCMouse` em
  todos os binários; o mouse/teclado dele funciona porque o hardware
  se apresenta como BLE HID em Direct Play e o iOS entrega teclas +
  ponteiro quando esta chave está setada).
- `MinimumOSVersion` **mantido em 11.0** e as outras 43 chaves intactas
  (44 → 45 chaves). MinOS baixo não impede iOS 27 — o Geek roda no
  iOS 27 com SDK 26.5 e MinOS 13.0.
- Todo o resto do `.app` fica **byte-idêntico** ao original (verificado
  localmente: 3076 entradas, só `Payload/TestOne.app/Info.plist` difere).
- Repack: `Payload/TestOne.app/` no topo, Info.plist em XML como 3ª
  entrada (lição ESign 302), ZIP_STORED como o original.

O que o Patch 1 cobre: o iOS passa a entregar eventos de ponteiro
indireto (mouse/trackpad) e teclas HID ao app original. O que ele
**não** cobre sozinho: tratamento ativo de teclas/ponteiro dentro do
app — o original foi escrito para BLE + toque. Se as teclas HID já
chegarem via `UIResponder` do sistema, o plist basta; se o app
ignorar `UIPress`/ponteiro, falta a camada 2.

## Patch 2 — dylib helper (NÃO implementado neste turno)

Ideia: compilar no runner macOS (Xcode 27) uma dylib mínima que, ao
carregar, adicione `UIPointerInteraction` / tratamento de `UIPress` /
`GCKeyboard`/`GCMouse` ao view controller existente via swizzling,
sem tocar em storyboard ou UI; injetar o `LC_LOAD_DYLIB` com
`install_name_tool` no macOS; repackar sem assinatura.

Por que não está aqui: nesta VM Linux **não existem** `optool`,
`install_name_tool`, `ldid`, `clang` nem `swiftc` — não há como
compilar uma dylib arm64 iOS nem injetar o load command aqui com
segurança. Implementar isso sem teste de device poderia quebrar o
app original. **O teste de device da Patch 1 decide**: se mouse/
teclado via PG-9116 já funcionarem, a dylib é desnecessária; se não,
ela é o próximo passo, a ser feita no runner macOS.

## Build

```bash
python3 original-patch/repack.py --input Shotingv3.ipa \
  --output Shotingv3-original-geek.ipa \
  --expected-sha256 492b0cd3dfd88bc3a74f09682d4dcf4c7fd38bf899d52018346b85c5c24b30cf
```

Ou via GitHub Actions (workflow `build-ipa-original.yml`): push nesta
pasta dispara a build; o artefato sai como `Shotingv3-original-geek-ipa`.
A IPA sai sem assinatura — assinar com ESign (deixar "remover
mobileprovision" marcado).

## Smoke test em device (obrigatório)

iPhone iOS 27 + iPEGA PG-9116 (modo iOS, Left Ctrl + 2) + teclado/mouse
USB. Confirmar: (1) a UI original aparece, **sem tela branca**;
(2) o ponteiro aparece/move; (3) as teclas chegam e o app responde.
