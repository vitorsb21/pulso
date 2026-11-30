import SwiftUI

/// Versão que está no Info.plist (definida no build.sh).
let versaoDoApp = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"

struct Painel: View {
    @EnvironmentObject var e: Estado

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Cabeçalho
            HStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 22, height: 22)
                Text("Pulso").font(.system(size: 15, weight: .bold))
                Text("v\(versaoDoApp)")
                    .font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                Spacer()
                Label("Up \(tempoLigado())", systemImage: "clock")
                    .font(.caption2).foregroundStyle(.secondary)
                Button { withAnimation(.easeInOut(duration: 0.15)) { e.mostrandoAjustes.toggle() } } label: {
                    Image(systemName: e.mostrandoAjustes ? "chevron.backward.circle.fill" : "gearshape.fill")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(e.mostrandoAjustes ? "Back" : "Settings")
            }

            if e.mostrandoAjustes {
                PaginaAjustes()
            } else {
                if e.painel("temps") {
                    // Temperaturas
                    Titulo("Temperatures")
                    HStack(spacing: 8) {
                        Cartao(icone: "cpu", nome: "CPU",
                               valor: e.cpuTemp.map { "\(Int($0.rounded())) °C" } ?? "—",
                               cor: corTemp(e.cpuTemp))
                        Cartao(icone: "battery.75", nome: "Battery",
                               valor: e.bateriaTemp.map { "\(Int($0.rounded())) °C" } ?? "—",
                               cor: .primary)
                    }
                }

                if e.painel("usage") {
                    // Uso
                    Titulo("Usage")
                    VStack(spacing: 9) {
                        LinhaUso(icone: "cpu", nome: "CPU", valor: e.cpuUso / 100,
                                 texto: "\(Int(e.cpuUso.rounded()))%", cor: .blue)
                        LinhaUso(icone: "memorychip", nome: "RAM", valor: e.memoria.percentual / 100,
                                 texto: "\(Int(e.memoria.percentual.rounded()))%", cor: .purple)
                        if let b = e.bateria {
                            LinhaUso(icone: b.carregando ? "bolt.fill" : "battery.100", nome: "Battery",
                                     valor: Double(b.nivel) / 100, texto: "\(b.nivel)%",
                                     cor: Color(nsColor: IconeBateria.cor(nivel: b.nivel, carregando: b.carregando)))
                        }
                    }
                    .padding(10)
                    .background(Fundo())
                }

                if e.painel("game") {
                    // Modo de Jogo
                    if e.jogoDesde != nil || e.ultimaPartida != nil {
                        Titulo("Game Mode")
                        VStack(spacing: 6) {
                            if let inicio = e.jogoDesde {
                                HStack {
                                    Label(e.sobrecarregado ? "Playing · system under heavy load" : "Playing",
                                          systemImage: e.sobrecarregado ? "exclamationmark.triangle.fill" : "gamecontroller.fill")
                                        .foregroundStyle(e.sobrecarregado ? .red : .orange)
                                    Spacer()
                                    Text(textoCronometro(e.agora.timeIntervalSince(inicio)))
                                        .monospacedDigit().fontWeight(.semibold)
                                }
                            } else if let u = e.ultimaPartida {
                                LinhaInfo(nome: "Last session", valor: textoCronometro(u))
                            }
                        }
                        .font(.callout)
                        .padding(10)
                        .background(Fundo())
                    }
                }

                if e.painel("memory") {
                    // Memória
                    Titulo("Memory")
                    HStack {
                        Text("Pressure").foregroundStyle(.secondary)
                        Etiqueta(pressao: e.pressao)
                        Spacer()
                        Text(String(format: "%.1f GB / %.0f GB", e.memoria.usadaGB, e.memoria.totalGB))
                            .monospacedDigit()
                    }
                    .font(.callout)
                    .padding(10)
                    .background(Fundo())
                }

                if e.painel("storage") {
                    // Disco
                    if !e.discos.isEmpty {
                        Titulo("Storage")
                        VStack(spacing: 9) {
                            ForEach(e.discos) { d in
                                VStack(spacing: 4) {
                                    HStack {
                                        Label(d.nome, systemImage: d.id == e.discos.first?.id ? "internaldrive" : "externaldrive")
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(gb(d.livreGB)) free of \(gb(d.totalGB))")
                                            .monospacedDigit().foregroundStyle(.secondary)
                                    }
                                    BarraFina(valor: d.usadoPercentual / 100, cor: corDisco(d.usadoPercentual))
                                }
                            }
                        }
                        .font(.callout)
                        .padding(10)
                        .background(Fundo())
                    }
                }

                if e.painel("battery") {
                    // Bateria
                    if let b = e.bateria {
                        Titulo("Battery")
                        VStack(spacing: 6) {
                            HStack {
                                Text(b.carregando ? "Charging" : b.naTomada ? "Plugged in" : "On battery")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Image(nsImage: IconeBateria.imagem(nivel: b.nivel, carregando: b.carregando, escala: 1.3))
                            }
                            if let m = b.minutosRestantes {
                                LinhaInfo(nome: b.carregando ? "Until full" : "Remaining", valor: horas(m))
                            }
                            if let s = b.saude {
                                LinhaInfo(nome: "Health", valor: "\(s)%" + (b.ciclos.map { " · \($0) cycles" } ?? ""))
                            } else if let c = b.ciclos {
                                LinhaInfo(nome: "Cycles", valor: "\(c)")
                            }
                        }
                        .font(.callout)
                        .padding(10)
                        .background(Fundo())
                    }
                }

            }


            Button { NSApp.terminate(nil) } label: {
                Label("Quit Pulso", systemImage: "power").frame(maxWidth: .infinity)
            }
            .controlSize(.large)

            // Café: só abre o navegador quando a pessoa clica (o Pulso não acessa a internet)
            Link(destination: URL(string: "https://ko-fi.com/vitorsb")!) {
                Label("Enjoying Pulso? Buy me a coffee", systemImage: "cup.and.saucer.fill")
                    .font(.caption)
                    .frame(maxWidth: .infinity)
            }
            .foregroundStyle(.secondary)
            .help("Opens ko-fi.com/vitorsb in your browser")
        }
        .padding(14)
        .frame(width: 320)
    }

    private func corTemp(_ t: Double?) -> Color {
        guard let t else { return .primary }
        return t >= 85 ? .red : t >= 70 ? .orange : .primary
    }

    private func corDisco(_ p: Double) -> Color { p >= 90 ? .red : p >= 80 ? .orange : .teal }

    private func gb(_ v: Double) -> String {
        v >= 1000 ? String(format: "%.2f TB", v / 1000) : String(format: "%.0f GB", v)
    }

    private func horas(_ m: Int) -> String { m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min" }
}

// MARK: - Ajustes (aberto pela engrenagem)

struct PaginaAjustes: View {
    @EnvironmentObject var e: Estado

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Titulo("Menu bar")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Estado.itensBarra, id: \.chave) { item in
                    LinhaChave(nome: item.nome, icone: item.icone, ligado: e.ligaBarra(item.chave))
                }
            }
            .modifier(Caixa())

            Titulo("Panel")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Estado.itensPainel, id: \.chave) { item in
                    LinhaChave(nome: item.nome, icone: item.icone, ligado: e.ligaPainel(item.chave))
                }
            }
            .modifier(Caixa())

            Titulo("General")
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quit apps with the red X")
                        Text("When an app's last window closes, the app quits. Finder is never quit.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Toggle("Quit apps with the red X", isOn: $e.fecharNoX).labelsHidden()
                }
                if e.fecharNoX && !e.permissaoAcessibilidade {
                    Button("Grant Accessibility access…") { FecharNoX.pedirPermissao() }
                        .controlSize(.small)
                }
                Divider()
                LinhaChave(nome: "Open at login", icone: nil, ligado: Binding(
                    get: { e.abrirComMac }, set: { e.alternarAbrirComMac($0) }))
            }
            .modifier(Caixa())
        }
    }
}

/// Nome à esquerda e chave encostada na direita.
struct LinhaChave: View {
    let nome: String
    let icone: String?
    @Binding var ligado: Bool
    var body: some View {
        HStack {
            if let icone {
                // Ícone numa coluna de largura fixa, para os nomes começarem todos no mesmo ponto
                Image(systemName: icone).frame(width: 20)
            }
            Text(nome)
            Spacer()
            Toggle(nome, isOn: $ligado).labelsHidden()
        }
    }
}

/// Caixinha com fundo usada nas listas de ajustes.
struct Caixa: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.callout)
            .toggleStyle(.switch)
            .controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Fundo())
    }
}

// MARK: - Peças

struct Fundo: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.primary.opacity(0.05))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08)))
    }
}

struct Titulo: View {
    let texto: String
    init(_ texto: String) { self.texto = texto }
    var body: some View {
        Text(texto).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            .padding(.bottom, -6)
    }
}

/// Cartãozinho: ícone + nome pequenos em cima, número grande embaixo.
struct Cartao: View {
    let icone: String
    let nome: String
    let valor: String
    let cor: Color

    var body: some View {
        VStack(spacing: 3) {
            Label(nome, systemImage: icone)
                .font(.caption2.weight(.medium)).foregroundStyle(.secondary)
            Text(valor).font(.system(size: 18, weight: .bold)).monospacedDigit().foregroundStyle(cor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(Fundo())
    }
}

struct LinhaUso: View {
    let icone: String
    let nome: String
    let valor: Double
    let texto: String
    let cor: Color

    var body: some View {
        HStack(spacing: 8) {
            Label(nome, systemImage: icone).frame(width: 82, alignment: .leading)
            BarraFina(valor: valor, cor: cor)
            Text(texto).monospacedDigit().fontWeight(.semibold).frame(width: 40, alignment: .trailing)
        }
        .font(.callout)
    }
}

struct BarraFina: View {
    let valor: Double
    let cor: Color

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule().fill(cor).frame(width: max(4, g.size.width * min(max(valor, 0), 1)))
            }
        }
        .frame(height: 5)
    }
}

struct Etiqueta: View {
    let pressao: Int

    var body: some View {
        let (texto, cor): (String, Color) = pressao >= 4 ? ("Critical", .red) : pressao >= 2 ? ("Warning", .orange) : ("Normal", .green)
        HStack(spacing: 4) {
            Circle().fill(cor).frame(width: 6, height: 6)
            Text(texto).font(.caption.weight(.semibold)).foregroundStyle(cor)
        }
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(Capsule().fill(cor.opacity(0.15)))
    }
}

struct LinhaInfo: View {
    let nome: String
    let valor: String
    var body: some View {
        HStack {
            Text(nome).foregroundStyle(.secondary)
            Spacer()
            Text(valor).monospacedDigit()
        }
    }
}
