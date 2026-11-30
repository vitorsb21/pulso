import SwiftUI
import AppKit

/// Efeito de abertura do painel da barra de menus, parecido com o dos menus do macOS:
/// a janela aparece suavemente (de transparente a visível) e o conteúdo desce um tiquinho
/// enquanto cresce de 97% para 100%. Dura menos de 0,2 s para não atrasar ninguém.
struct AberturaSuave: ViewModifier {
    // (@State não compila sem o Xcode; um objeto observável faz o mesmo papel.)
    final class Estado: ObservableObject { @Published var aberto = false }
    @StateObject private var e = Estado()

    func body(content: Content) -> some View {
        content
            .opacity(e.aberto ? 1 : 0)
            .scaleEffect(e.aberto ? 1 : 0.97, anchor: .top)
            .offset(y: e.aberto ? 0 : -6)
            .background(JanelaQueSurge())
            .onAppear {
                e.aberto = false
                withAnimation(.easeOut(duration: 0.18)) { e.aberto = true }
            }
            .onDisappear { e.aberto = false }
    }
}

/// Faz a própria janela (com o fundo de vidro) surgir, não só o conteúdo.
private struct JanelaQueSurge: NSViewRepresentable {
    func makeNSView(context: Context) -> Vigia { Vigia() }
    func updateNSView(_ nsView: Vigia, context: Context) {}

    final class Vigia: NSView {
        private var observador: NSObjectProtocol?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let o = observador { NotificationCenter.default.removeObserver(o); observador = nil }
            guard let janela = window else { return }
            surgir(janela)
            // A janela do painel é reaproveitada: a cada nova abertura ela volta a ficar "principal".
            observador = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: janela, queue: .main) { [weak self] _ in
                guard let janela = self?.window else { return }
                self?.surgir(janela)
            }
        }

        private func surgir(_ janela: NSWindow) {
            janela.alphaValue = 0
            NSAnimationContext.runAnimationGroup { c in
                c.duration = 0.18
                c.timingFunction = CAMediaTimingFunction(name: .easeOut)
                janela.animator().alphaValue = 1
            }
        }

        deinit { if let o = observador { NotificationCenter.default.removeObserver(o) } }
    }
}

extension View {
    func aberturaSuave() -> some View { modifier(AberturaSuave()) }
}
