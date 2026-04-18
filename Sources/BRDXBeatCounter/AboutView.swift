import SwiftUI
import AppKit

struct AboutView: View {
    @Environment(\.openURL) var openURL

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        HStack(spacing: 0) {
            leftSide
                .frame(width: 260)
            Divider()
            rightSide
                .frame(width: 460)
        }
        .frame(height: 560)
        .background(Color(red: 0.06, green: 0.06, blue: 0.07))
        .preferredColorScheme(.dark)
    }

    private var leftSide: some View {
        VStack(spacing: 22) {
            Spacer()
            LogoView()
                .frame(width: 96, height: 96)
                .shadow(color: Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.35), radius: 24)

            VStack(spacing: 4) {
                Text("BRDX").font(.system(size: 26, weight: .heavy)).tracking(2)
                Text("BeatCounter")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 2) {
                Text("versão \(version)")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                Text("build \(build) · macOS 14+")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            VStack(spacing: 6) {
                Text("© 2026 BRDX")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Text("feito para produtores")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.3), Color.clear],
                startPoint: .top, endPoint: .bottom
            )
        )
    }

    private var rightSide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {

                AboutSection(title: "O QUE É") {
                    Text("Contador de beats minimalista que lê a tua pasta de projetos e mostra sempre em que número vais. Pensado para eliminar a dúvida \"que número é este beat?\" no meio de uma sessão no FL Studio.")
                        .font(.system(size: 13))
                        .foregroundStyle(.primary.opacity(0.9))
                        .lineSpacing(3)
                }

                AboutSection(title: "COMO USAR") {
                    Step(n: 1, title: "Escolhe a pasta", detail: "⌘O ou botão **Abrir Pasta**. Aponta para onde guardas os projetos (ex. `FL STUDIO DIAS/projectos`).")
                    Step(n: 2, title: "Vê o próximo número", detail: "O contador grande mostra logo o próximo beat a fazer. O último existente aparece no topo da lista com badge **ÚLTIMO**.")
                    Step(n: 3, title: "Copia com um atalho", detail: "No save dialog do FL Studio, carrega **⌃⌥⌘N** (funciona mesmo com o app em background). O número (ex. `0117`) é copiado. Depois **⌘V** para colar.")
                    Step(n: 4, title: "Recarrega", detail: "Depois de guardares o ficheiro novo, **⌘R** faz rescan e o contador avança para o próximo.")
                }

                AboutSection(title: "ATALHOS") {
                    ShortcutRow(keys: "⌃⌥⌘N", label: "Copiar próximo número  (GLOBAL — em qualquer app)")
                    ShortcutRow(keys: "⌘O", label: "Abrir pasta de projetos")
                    ShortcutRow(keys: "⌘R", label: "Recarregar pasta")
                    ShortcutRow(keys: "⌘⇧C", label: "Copiar próximo (dentro do app)")
                    ShortcutRow(keys: "→ / ←", label: "Navegar beats")
                    ShortcutRow(keys: "⏎", label: "Marcar / desmarcar o atual")
                    ShortcutRow(keys: "Space", label: "Saltar para próximo por fazer")
                    ShortcutRow(keys: "⌘⇧D", label: "Marcar todos como feitos")
                    ShortcutRow(keys: "⌘⇧U", label: "Desmarcar todos")
                    ShortcutRow(keys: "⌘⇧L", label: "Mostrar log no Finder")
                }

                AboutSection(title: "COMO DETETA O NÚMERO") {
                    VStack(alignment: .leading, spacing: 6) {
                        PatternRow(pattern: "0116 DIAS NASTY", match: "116")
                        PatternRow(pattern: "Beat 12", match: "12")
                        PatternRow(pattern: "beat_42_final.flp", match: "42")
                        PatternRow(pattern: "#88 idea", match: "88")
                    }
                }

                AboutSection(title: "SUPORTE") {
                    Text("Se algo correr mal, abre **Logs → Mostrar log no Finder** (⌘⇧L) e envia o ficheiro `app.log`. Regista launch, erros, e qualquer crash.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.primary.opacity(0.85))
                        .lineSpacing(3)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 28)
        }
    }
}

private struct AboutSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .tracking(2)
                .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.25))
            content
        }
    }
}

private struct Step: View {
    let n: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .stroke(Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.6), lineWidth: 1.5)
                Text("\(n)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.25))
            }
            .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(LocalizedStringKey(detail))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
            }
        }
    }
}

private struct ShortcutRow: View {
    let keys: String
    let label: String
    var body: some View {
        HStack(spacing: 10) {
            Text(keys)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.white.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(Color.white.opacity(0.09), lineWidth: 1)
                )
                .frame(minWidth: 76, alignment: .leading)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.primary.opacity(0.85))
            Spacer()
        }
    }
}

private struct PatternRow: View {
    let pattern: String
    let match: String
    var body: some View {
        HStack(spacing: 8) {
            Text(pattern)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
            Image(systemName: "arrow.right")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
            Text(match)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.25))
        }
    }
}
