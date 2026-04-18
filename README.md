# BRDX BeatCounter

App nativa macOS (SwiftUI) para produtores musicais. Ajuda a contar beats e saber em que número vais com base na pasta de projetos.

## Features

- **Contador grande** com sugestão automática do próximo número livre
- **Leitura de pasta** — deteta números em nomes como `Beat 01`, `beat_02`, `03 - idea.flp`, `#12`
- **Atalhos de teclado** para navegação rápida
- **Progresso por pasta** guardado em `UserDefaults` (persiste entre sessões)
- **Design dark** minimalista focado em produtividade
- **Marcar beats como feitos** com histórico visual

## Atalhos

| Ação | Tecla |
| --- | --- |
| Próximo beat | `→` |
| Beat anterior | `←` |
| Marcar / desmarcar | `⏎` |
| Próximo por fazer | `Space` |
| Abrir pasta | `⌘O` |
| Recarregar pasta | `⌘R` |

## Build

```bash
./build.sh
```

Gera:
- `build/BRDX BeatCounter.app` — app bundle
- `build/BRDX BeatCounter-1.0.0.dmg` — instalador

## Requisitos

- macOS 14 (Sonoma) ou superior
- Swift 5.9+ (já vem com Xcode Command Line Tools)

## Instalação

1. Abrir o `.dmg`
2. Arrastar **BRDX BeatCounter** para **Applications**
3. Primeira abertura: botão direito → **Open** (Gatekeeper, pois é ad-hoc signed)
