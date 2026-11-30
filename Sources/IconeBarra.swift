import AppKit
import CoreText

/// Desenha o que aparece na barra de menus: blocos com um rótulo pequeno (ícone + nome) em cima
/// e o número em negrito embaixo, seguidos da bateria colorida.
///
/// O nome fica centralizado exatamente sobre o número (pelo desenho real das letras), e o ícone
/// fica pendurado à esquerda do nome, sem empurrá-lo para o lado.
enum IconeBarra {
    struct Bloco {
        let simbolo: String; let nome: String; let valor: String
        var cor: NSColor? = nil   // cor própria (ex.: o bloco GAME); nil = cor normal da barra
    }

    private static let fonteNome = NSFont.systemFont(ofSize: 7.5, weight: .semibold)
    private static let fonteValor = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
    private static let espacoIcone: CGFloat = 1.5   // entre o ícone e o nome
    private static let espacoEntre: CGFloat = 11.5  // vão visível entre um bloco e outro (de tinta a tinta)
    private static let altura: CGFloat = 22

    /// Ajustes finos feitos à mão na página de ajuste (em pontos; x para a direita, y para cima).
    struct Ajuste { var icone = CGVector.zero; var nome = CGVector.zero; var numero = CGVector.zero }
    private static let ajustes: [String: Ajuste] = [
        "TEMP": Ajuste(icone: CGVector(dx: 0.25, dy: 0.5), numero: CGVector(dx: -1.75, dy: 0.25)),
        "CPU":  Ajuste(icone: CGVector(dx: 0.5, dy: 0.5),  numero: CGVector(dx: -4.25, dy: 0.25)),
        "RAM":  Ajuste(icone: CGVector(dx: 1, dy: 0.5),    numero: CGVector(dx: -4.5, dy: 0.25)),
    ]

    private static func linha(_ texto: String, _ fonte: NSFont, _ cor: NSColor) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(string: texto,
                                                            attributes: [.font: fonte, .foregroundColor: cor]))
    }

    /// Contorno real das letras (sem as sobras laterais da fonte).
    private static func tinta(_ l: CTLine) -> CGRect { CTLineGetBoundsWithOptions(l, .useGlyphPathBounds) }

    private static func simbolo(_ nome: String, cor: NSColor) -> NSImage? {
        NSImage(systemSymbolName: nome, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 7, weight: .semibold).applying(.init(paletteColors: [cor])))
    }

    static func imagem(blocos: [Bloco], bateria: Bateria?) -> NSImage {
        // Mede cada bloco: largura do nome, do número e do ícone. O bloco é simétrico em volta do
        // centro do nome, com espaço para o ícone dos dois lados, para nada ficar torto.
        // Cada bloco é desenhado em volta de um "centro" (o meio do nome). Aqui medimos até onde a
        // tinta vai para a esquerda (esq) e para a direita (dir) desse centro, contando ícone, nome,
        // número e os ajustes à mão. Assim o vão entre blocos é igual de verdade, seja qual for o ícone.
        struct Medida { let nome: CGRect; let valor: CGRect; let icone: CGSize; let aj: Ajuste
                        let esq: CGFloat; let dir: CGFloat }
        let medidas: [Medida] = blocos.map { b in
            let n = tinta(linha(b.nome, fonteNome, .white))
            let v = tinta(linha(b.valor, fonteValor, .white))
            let i = simbolo(b.simbolo, cor: .white)?.size ?? .zero
            // Blocos sem ajuste feito à mão (ex.: GAME): número centralizado sob ícone + nome juntos,
            // e o ícone meio ponto acima, como nos outros.
            let aj = ajustes[b.nome] ?? Ajuste(icone: CGVector(dx: 0, dy: 0.5),
                                               numero: CGVector(dx: -(i.width + espacoIcone) / 2, dy: 0.25))
            let esq = min(-n.width / 2 - espacoIcone - i.width + aj.icone.dx,
                          -n.width / 2 + aj.nome.dx, -v.width / 2 + aj.numero.dx)
            let dir = max(n.width / 2 + aj.nome.dx, v.width / 2 + aj.numero.dx)
            return Medida(nome: n, valor: v, icone: i, aj: aj, esq: esq, dir: dir)
        }
        let iconeBat = bateria.map { IconeBateria.imagem(nivel: $0.nivel, carregando: $0.carregando) }
        let largura = ceil(medidas.reduce(0) { $0 + $1.dir - $1.esq } + espacoEntre * CGFloat(max(blocos.count - 1, 0))
            + (iconeBat.map { $0.size.width + espacoEntre + 0.8 } ?? 0))

        let img = NSImage(size: NSSize(width: max(largura, 1), height: altura), flipped: false) { _ in
            let cor = NSColor.labelColor
            let corNome = cor.withAlphaComponent(0.6)
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.textMatrix = .identity

            let baseNome: CGFloat = 13.5    // linha de base do nome
            let baseValor: CGFloat = 1.5    // linha de base do número
            var x: CGFloat = 0
            for (i, b) in blocos.enumerated() {
                let m = medidas[i]
                let centro = x - m.esq
                let aj = m.aj

                // Nome centralizado pelo desenho das letras
                let corN = b.cor ?? corNome
                let lNome = linha(b.nome, fonteNome, corN)
                ctx.textPosition = CGPoint(x: centro - m.nome.midX + aj.nome.dx, y: baseNome + aj.nome.dy)
                CTLineDraw(lNome, ctx)

                // Ícone à esquerda do nome, alinhado no meio da altura das letras
                if let s = simbolo(b.simbolo, cor: corN) {
                    let inicioNome = centro - m.nome.width / 2
                    let meioLetras = baseNome + m.nome.midY
                    s.draw(in: NSRect(x: inicioNome - espacoIcone - s.size.width + aj.icone.dx,
                                      y: meioLetras - s.size.height / 2 + aj.icone.dy,
                                      width: s.size.width, height: s.size.height))
                }

                // Número centralizado pelo desenho dos algarismos
                let lValor = linha(b.valor, fonteValor, b.cor ?? cor)
                ctx.textPosition = CGPoint(x: centro - m.valor.midX + aj.numero.dx, y: baseValor + aj.numero.dy)
                CTLineDraw(lValor, ctx)

                x = centro + m.dir + espacoEntre
            }
            if let iconeBat {
                // +0,8: os símbolos dos blocos têm uma folguinha transparente que a bateria não tem
                iconeBat.draw(in: NSRect(x: x + 0.8, y: (altura - iconeBat.size.height) / 2,
                                         width: iconeBat.size.width, height: iconeBat.size.height))
            }
            return true
        }
        img.isTemplate = false
        return img
    }
}
