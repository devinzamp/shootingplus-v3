# ShootingPlus V3 — ORIGINAL patchado + suporte do Geek (rota atual)

> **PIVOT (run #4): o rebuild em `rebuild/` foi abandonado** — a UI
> recriada em Swift ficava em tela branca no device. A rota atual é
> `original-patch/`: a IPA original intacta + só o suporte do Geek
> (`UIApplicationSupportsIndirectInputEvents=true` no Info.plist).
> Build: workflow `build-ipa-original.yml` → artefato
> `Shotingv3-original-geek-ipa`. Detalhes em `original-patch/README.md`.

# ShootingPlus V3 — Rebuild (iOS 27 + mouse/teclado + iPEGA Super Converter) — histórico

Rebuild do app **ShootingPlus V3** (bundle `com.soft.TestOne`, versão
3.1.389) a partir da análise REA da IPA original `Shotingv3.ipa`.
Relatório completo da análise em
`../ANALISE_E_REBUILD.md` (projeto local) — o rebuild em si está em
`rebuild/`.

## Estrutura

- `rebuild/` — projeto Xcode 27 (`ShootingPlusV3.xcodeproj`), fontes
  Swift, `Info.plist` patchado (MinimumOS 15.0,
  `UIApplicationSupportsIndirectInputEvents=true`, SceneManifest) e
  assets originais byte-idênticos em
  `rebuild/ShootingPlusV3/Resources-original/`. Detalhes em
  `rebuild/README.md`.
- `.github/workflows/build-ipa.yml` — workflow GitHub Actions
  (Xcode 27, archive sem assinatura, IPA + verificação obrigatória).

## Build

Esta VM Linux não tem Xcode. Rota: `workflow_dispatch` em
Actions → Build ShootingPlus V3 IPA. A IPA sai sem assinatura —
assinar depois com ESign / Feather / GBox.

```bash
git push
# Actions > Build ShootingPlus V3 IPA > Run workflow
```

## Smoke test obrigatório em device

Build verde ≠ runtime OK. Ver `rebuild/README.md`: iPhone iOS 27 +
iPEGA Super Converter PG-9116 (modo iOS, Left Ctrl + 2) + teclado/mouse
USB — ponteiro tem que aparecer/mover e teclas chegarem via
`UIPress`, sem depender de GameController.
