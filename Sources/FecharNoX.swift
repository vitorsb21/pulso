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
        guard (subrole as? String) == kAXCloseButtonSubrole else { return }

        var pid: pid_t = 0
        AXUIElementGetPid(elemento, &pid)
        guard pid != getpid(),
              let app = NSRunningApplication(processIdentifier: pid),
              app.activationPolicy == .regular,
              !protegidos.contains(app.bundleIdentifier ?? "") else { return }

        // Espera a janela fechar de fato. Se aparecer "Salvar alterações?", isso conta como janela
        // e o programa não é fechado.
        for atraso in [0.7, 1.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + atraso) {
                if !app.isTerminated, Self.janelas(de: pid) == 0 { app.terminate() }
            }
        }
    }

    private static func janelas(de pid: pid_t) -> Int {
        var valor: CFTypeRef?
        let r = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid),
                                              kAXWindowsAttribute as CFString, &valor)
        guard r == .success, let lista = valor as? [AXUIElement] else { return -1 } // na dúvida, não fecha
        return lista.count
    }
}
