import AppKit
import ApplicationServices

/// Quando você clica no X vermelho e o programa fica sem nenhuma janela, ele é fechado de verdade
/// (como no Windows). Precisa da permissão de Acessibilidade.
final class FecharNoX {
    private var monitor: Any?
    /// Programas que nunca são fechados.
    private let protegidos: Set<String> = ["com.apple.finder", "com.apple.loginwindow"]

    static var temPermissao: Bool { AXIsProcessTrusted() }

    static func pedirPermissao() {
        let opcoes = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(opcoes),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    var ligado: Bool { monitor != nil }

    func ligar() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.cliqueu()
        }
    }

    func desligar() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func cliqueu() {
        guard Self.temPermissao, let tela = NSScreen.screens.first else { return }
        // O macOS conta o mouse de baixo pra cima; a Acessibilidade, de cima pra baixo.
        let m = NSEvent.mouseLocation
        let ponto = CGPoint(x: m.x, y: tela.frame.height - m.y)

        var elemento: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(),
                                               Float(ponto.x), Float(ponto.y), &elemento) == .success,
              let elemento else { return }

        var subrole: CFTypeRef?
        AXUIElementCopyAttributeValue(elemento, kAXSubroleAttribute as CFString, &subrole)
        var pid: pid_t = 0
        AXUIElementGetPid(elemento, &pid)
        let papel = Self.atributo(elemento, kAXRoleAttribute)
        let nomeProc = NSRunningApplication(processIdentifier: pid)?.localizedName ?? "?"

        // 1) Botão de fechar padrão do macOS.
        // 2) Apps que desenham os próprios botões (Steam, alguns apps feitos com navegador embutido):
        //    o clique cai na própria janela, bem no cantinho onde fica a bolinha vermelha.
        let botaoPadrao = (subrole as? String) == kAXCloseButtonSubrole
        let cantoDoX = papel == kAXWindowRole && Self.clicouNoCantoDoX(janela: elemento, ponto: ponto)
        guard botaoPadrao || cantoDoX else { return }
        Self.registrar("X clicado em \(nomeProc) (pid \(pid))")

        // A janela pode ser de um processo auxiliar (ex.: "Steam Helper"); sobe até o app principal.
        guard pid != getpid(),
              let app = Self.appPrincipal(de: pid),
              app.processIdentifier != getpid(),
              !protegidos.contains(app.bundleIdentifier ?? "") else { return }
        let pids = Array(Set([pid, app.processIdentifier]))
        let nome = app.localizedName ?? "?"

        // Espera a janela fechar de fato. Se aparecer "Salvar alterações?", isso conta como janela
        // e o programa não é fechado. Janela minimizada também conta.
        for atraso in [0.7, 1.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + atraso) {
                // -1 = não deu para ler; se nenhum processo respondeu, na dúvida não fecha.
                let contagens = pids.map { Self.janelas(de: $0) }
                let ax = contagens.allSatisfy { $0 < 0 } ? -1 : contagens.reduce(0) { $0 + max($1, 0) }
                let tela = Self.janelasNaTela(doApp: app.processIdentifier)
                Self.registrar("  \(atraso)s depois: \(nome) acessibilidade=\(ax) na tela=\(tela) \(pids.map { Self.descreverJanelas($0) }.joined(separator: " "))")
                // Só fecha se as duas formas de contar concordarem que não sobrou nenhuma janela.
                if !app.isTerminated, ax == 0, tela == 0 { app.terminate(); Self.registrar("  -> fechei \(nome)") }
            }
        }
    }

    /// Pergunta à janela onde fica o botão de fechar dela. Se ela não disser (apps que desenham os
    /// próprios botões), usa o cantinho de cima à esquerda, onde a bolinha vermelha costuma ficar.
    private static func clicouNoCantoDoX(janela: AXUIElement, ponto: CGPoint) -> Bool {
        var vBotao: CFTypeRef?
        if AXUIElementCopyAttributeValue(janela, kAXCloseButtonAttribute as CFString, &vBotao) == .success,
           let vBotao, CFGetTypeID(vBotao) == AXUIElementGetTypeID(),
           let quadro = quadro(de: vBotao as! AXUIElement) {
            return quadro.insetBy(dx: -3, dy: -3).contains(ponto)
        }
        guard let q = quadro(de: janela), q.width > 100 else { return false }
        let dx = ponto.x - q.minX, dy = ponto.y - q.minY
        return dx >= 0 && dx <= 26 && dy >= 0 && dy <= 30
    }

    private static func quadro(de e: AXUIElement) -> CGRect? {
        var vPos: CFTypeRef?, vTam: CFTypeRef?
        AXUIElementCopyAttributeValue(e, kAXPositionAttribute as CFString, &vPos)
        AXUIElementCopyAttributeValue(e, kAXSizeAttribute as CFString, &vTam)
        var pos = CGPoint.zero, tam = CGSize.zero
        guard let vPos, let vTam,
              AXValueGetValue(vPos as! AXValue, .cgPoint, &pos),
              AXValueGetValue(vTam as! AXValue, .cgSize, &tam) else { return nil }
        return CGRect(origin: pos, size: tam)
    }

    /// Janelas do app que estão mesmo na tela, pela lista de janelas do macOS: camada normal,
    /// visíveis (não transparentes) e com pelo menos 80x80. Inclui janelas de processos auxiliares
    /// do app (ex.: "Steam Helper"). Janelas escondidas depois de fechar não aparecem aqui.
    private static func janelasNaTela(doApp app: pid_t) -> Int {
        guard let lista = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                     kCGNullWindowID) as? [[String: Any]] else { return 0 }
        return lista.filter { j in
            guard (j[kCGWindowLayer as String] as? Int) == 0,
                  ((j[kCGWindowAlpha as String] as? Double) ?? 1) > 0,
                  let dono = j[kCGWindowOwnerPID as String] as? pid_t,
                  let b = j[kCGWindowBounds as String] as? [String: Double],
                  (b["Width"] ?? 0) >= 80, (b["Height"] ?? 0) >= 80 else { return false }
            return dono == app || ehFilho(dono, de: app)
        }.count
    }

    private static func ehFilho(_ pid: pid_t, de pai: pid_t) -> Bool {
        var atual = pid
        for _ in 0..<6 {
            var info = kinfo_proc()
            var tamanho = MemoryLayout<kinfo_proc>.stride
            var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, atual]
            guard sysctl(&mib, 4, &info, &tamanho, nil, 0) == 0 else { return false }
            let p = info.kp_eproc.e_ppid
            if p == pai { return true }
            guard p > 1, p != atual else { return false }
            atual = p
        }
        return false
    }

    /// Sobe pelos processos pais até achar um app "normal" (com ícone no Dock).
    private static func appPrincipal(de pid: pid_t) -> NSRunningApplication? {
        var atual = pid
        for _ in 0..<6 {
            if let app = NSRunningApplication(processIdentifier: atual), app.activationPolicy == .regular {
                return app
            }
            var info = kinfo_proc()
            var tamanho = MemoryLayout<kinfo_proc>.stride
            var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, atual]
            guard sysctl(&mib, 4, &info, &tamanho, nil, 0) == 0 else { return nil }
            let pai = info.kp_eproc.e_ppid
            guard pai > 1, pai != atual else { return nil }
            atual = pai
        }
        return nil
    }

    private static func janelas(de pid: pid_t) -> Int {
        var valor: CFTypeRef?
        let r = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid),
                                              kAXWindowsAttribute as CFString, &valor)
        guard r == .success, let lista = valor as? [AXUIElement] else { return -1 } // na dúvida, não fecha
        // Conta só janelas de verdade: normais, diálogos ("Salvar alterações?") e minimizadas.
        // Apps como a Steam deixam janelas invisíveis de tipo "desconhecido", que não contam.
        let reais: Set<String> = [kAXStandardWindowSubrole, kAXDialogSubrole, kAXSystemDialogSubrole]
        return lista.filter { j in
            var min: CFTypeRef?
            AXUIElementCopyAttributeValue(j, kAXMinimizedAttribute as CFString, &min)
            return reais.contains(atributo(j, kAXSubroleAttribute) ?? "") || (min as? Bool) == true
        }.count
    }

    // MARK: - Registro (para descobrir por que um app não fechou)

    private static let arquivoLog: URL = {
        let pasta = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs")
        return pasta.appendingPathComponent("Pulso.log")
    }()

    static func registrar(_ texto: String) {
        let linha = "\(Date().formatted(date: .omitted, time: .standard)) \(texto)\n"
        guard let dados = linha.data(using: .utf8) else { return }
        // Mantém o arquivo pequeno: passou de 200 KB, começa de novo.
        if let tam = (try? FileManager.default.attributesOfItem(atPath: arquivoLog.path))?[.size] as? Int,
           tam > 200_000 { try? FileManager.default.removeItem(at: arquivoLog) }
        if let h = try? FileHandle(forWritingTo: arquivoLog) {
            h.seekToEndOfFile(); h.write(dados); try? h.close()
        } else {
            try? dados.write(to: arquivoLog)
        }
    }

    private static func atributo(_ e: AXUIElement, _ nome: String) -> String? {
        var v: CFTypeRef?
        AXUIElementCopyAttributeValue(e, nome as CFString, &v)
        return v as? String
    }

    private static func descreverJanelas(_ pid: pid_t) -> String {
        var valor: CFTypeRef?
        AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &valor)
        guard let lista = valor as? [AXUIElement] else { return "" }
        return lista.map { j in
            var min: CFTypeRef?
            AXUIElementCopyAttributeValue(j, kAXMinimizedAttribute as CFString, &min)
            return "[\(atributo(j, kAXTitleAttribute) ?? "")|\(atributo(j, kAXSubroleAttribute) ?? "-")|min=\((min as? Bool) ?? false)]"
        }.joined(separator: " ")
    }
}
