import SwiftUI
import ServiceManagement

@main
struct PulsoApp: App {
    @StateObject private var estado = Estado()
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado

    var body: some Scene {
        // Janela que abre quando você abre o app (e de novo a cada duplo clique no Pulso).
        Window("Pulso", id: "painel") {
            Painel()
                .environmentObject(estado)
                .onAppear { NSApp.activate(ignoringOtherApps: true); Delegado.talvezTirarFoto() }
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            Painel().environmentObject(estado)
        } label: {
            estado.textoBarra
        }
        .menuBarExtraStyle(.window)
    }
}

func iconeBateria(_ b: Bateria) -> String {
    if b.carregando { return "battery.100.bolt" }
    switch b.nivel {
    case ..<13: return "battery.0"
    case ..<38: return "battery.25"
    case ..<63: return "battery.50"
    case ..<88: return "battery.75"
    default: return "battery.100"
    }
}

// MARK: - Estado

@MainActor
final class Estado: ObservableObject {
    @Published var cpuUso: Double = 0
    @Published var cpuTemp: Double?
    @Published var memoria = Memoria(usadaGB: 0, totalGB: 0)
    @Published var bateria: Bateria?
    @Published var bateriaTemp: Double?
    @Published var pressao = 1
    @Published var discos: [Disco] = []
    /// Quando o Modo de Jogo ligou (nil = desligado).
    @Published var jogoDesde: Date?
    /// Duração da última partida, para mostrar no painel depois que o jogo fecha.
    @Published var ultimaPartida: TimeInterval? = {
        let v = UserDefaults.standard.double(forKey: "ultimaPartida"); return v > 0 ? v : nil
    }()
    @Published var agora = Date()
    @Published var permissaoAcessibilidade = FecharNoX.temPermissao
    @Published var fecharNoX: Bool {
        didSet { UserDefaults.standard.set(fecharNoX, forKey: "fecharNoX"); aplicarFecharNoX() }
    }
    @Published var abrirComMac: Bool = SMAppService.mainApp.status == .enabled

    private let termometro = Termometro()
    private let medidorCPU = MedidorCPU()
    private let fechador = FecharNoX()
    private var timer: Timer?
    private var voltas = 0
    private var modoJogo: ModoJogo?
    private var relogioJogo: Timer?

    init() {
        fecharNoX = UserDefaults.standard.bool(forKey: "fecharNoX")
        _ = medidorCPU.ler()
        atualizar()
        aplicarFecharNoX()
        modoJogo = ModoJogo { [weak self] in Task { @MainActor in self?.conferirModoJogo() } }
        conferirModoJogo()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.atualizar() }
        }
    }

    /// Liga ou desliga o cronômetro conforme o Modo de Jogo.
    func conferirModoJogo() {
        let ligado = modoJogo?.ligado ?? false
        if ligado, jogoDesde == nil {
            jogoDesde = Date()
            agora = Date()
            // Enquanto joga, a barra atualiza a cada segundo para o cronômetro andar certinho.
            relogioJogo = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.agora = Date() }
            }
        } else if !ligado, let inicio = jogoDesde {
            let duracao = Date().timeIntervalSince(inicio)
            ultimaPartida = duracao
            UserDefaults.standard.set(duracao, forKey: "ultimaPartida")
            jogoDesde = nil
            relogioJogo?.invalidate()
            relogioJogo = nil
        }
    }

    /// Sistema sobrecarregado: CPU muito quente ou quase toda ocupada.
    var sobrecarregado: Bool { (cpuTemp ?? 0) >= 85 || cpuUso >= 90 }

    /// Na barra: blocos com rótulo pequeno em cima e número embaixo, mais a bateria colorida.
    var textoBarra: Image {
        let temp = cpuTemp.map { "\(Int($0.rounded()))°" } ?? "--°"
        var blocos: [IconeBarra.Bloco] = []
        if let inicio = jogoDesde {
            blocos.append(IconeBarra.Bloco(
                simbolo: sobrecarregado ? "exclamationmark.triangle.fill" : "gamecontroller.fill",
                nome: "GAME", valor: textoCronometro(agora.timeIntervalSince(inicio)),
                cor: sobrecarregado ? .systemRed : .systemOrange))
        }
        blocos += [
            IconeBarra.Bloco(simbolo: "thermometer.medium", nome: "TEMP", valor: temp),
            IconeBarra.Bloco(simbolo: "cpu", nome: "CPU", valor: "\(Int(cpuUso.rounded()))%"),
            IconeBarra.Bloco(simbolo: "memorychip", nome: "RAM", valor: "\(Int(memoria.percentual.rounded()))%"),
        ]
        return Image(nsImage: IconeBarra.imagem(blocos: blocos, bateria: bateria))
    }

    func atualizar() {
        cpuUso = medidorCPU.ler()
        cpuTemp = termometro.cpu
        memoria = Memoria.ler()
        pressao = Memoria.pressao()
        bateria = Bateria.ler()
        bateriaTemp = termometro.bateria
        conferirModoJogo()   // garantia, caso algum aviso do macOS se perca
        // Espaço em disco muda devagar: lê a cada 30 s.
        if voltas % 15 == 0 { discos = Disco.ler() }
        voltas += 1
        let p = FecharNoX.temPermissao
        if p != permissaoAcessibilidade { permissaoAcessibilidade = p; aplicarFecharNoX() }
    }

    private func aplicarFecharNoX() {
        if fecharNoX && FecharNoX.temPermissao { fechador.ligar() } else { fechador.desligar() }
    }

    func alternarAbrirComMac(_ ligar: Bool) {
        do {
            if ligar { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Pulso: login item falhou: \(error)")
        }
        abrirComMac = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Abrir a janela de novo

final class Delegado: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let janela = NSApp.windows.first(where: { $0.title == "Pulso" }) {
            janela.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return false
        }
        return true
    }

    /// Só para desenvolvimento: PULSO_FOTO=/caminho.png salva uma imagem da janela.
    static func talvezTirarFoto() {
        guard let destino = ProcessInfo.processInfo.environment["PULSO_FOTO"] else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            guard let janela = NSApp.windows.first(where: { $0.title == "Pulso" }),
                  let view = janela.contentView?.superview ?? janela.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: destino))
        }
    }
}
