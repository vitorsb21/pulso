import AppKit

/// Desenha uma bateria com o número dentro e o preenchimento colorido pelo nível:
/// verde acima de 50%, amarelo de 21% a 50%, vermelho até 20%.
enum IconeBateria {
    static func cor(nivel: Int, carregando: Bool) -> NSColor {
        if carregando { return .systemGreen }
        if nivel <= 20 { return .systemRed }
        if nivel <= 50 { return .systemYellow }
        return .systemGreen
    }

    static func imagem(nivel: Int, carregando: Bool, escala: CGFloat = 1) -> NSImage {
        let corpo = NSSize(width: 27 * escala, height: 13 * escala)
        let ponta = NSSize(width: 2 * escala, height: 5 * escala)
        let raioLargura: CGFloat = carregando ? 8 * escala : 0
        let tamanho = NSSize(width: corpo.width + ponta.width + 1 * escala + raioLargura, height: corpo.height)

        let img = NSImage(size: tamanho, flipped: false) { _ in
            let contorno = NSColor.labelColor
            let preenchimento = cor(nivel: nivel, carregando: carregando)

            // Corpo
            let rCorpo = NSRect(x: 0.5, y: 0.5, width: corpo.width - 1, height: corpo.height - 1)
            let caminho = NSBezierPath(roundedRect: rCorpo, xRadius: 3.5 * escala, yRadius: 3.5 * escala)
            contorno.withAlphaComponent(0.45).setStroke()
            caminho.lineWidth = 1 * escala
            caminho.stroke()

            // Nível
            let folga = 1.5 * escala
            let interno = rCorpo.insetBy(dx: folga, dy: folga)
            let largura = max(interno.height * 0.6, interno.width * CGFloat(min(max(nivel, 0), 100)) / 100)
            let rNivel = NSRect(x: interno.minX, y: interno.minY, width: largura, height: interno.height)
            preenchimento.setFill()
            NSBezierPath(roundedRect: rNivel, xRadius: 2.2 * escala, yRadius: 2.2 * escala).fill()

            // Ponta
            let rPonta = NSRect(x: corpo.width + 0.5 * escala, y: (corpo.height - ponta.height) / 2,
                                width: ponta.width, height: ponta.height)
            contorno.withAlphaComponent(0.45).setFill()
            NSBezierPath(roundedRect: rPonta, xRadius: 1 * escala, yRadius: 1 * escala).fill()

            // Número: centralizado pelo desenho real dos algarismos (não pela caixa do texto).
            // Fora do preenchimento usa a cor do texto da barra; dentro, uma cor de contraste.
            let fonte = NSFont.systemFont(ofSize: 9.5 * escala, weight: .bold)
            let sobreAmarelo = preenchimento == .systemYellow
            func linha(_ cor: NSColor) -> CTLine {
                CTLineCreateWithAttributedString(NSAttributedString(string: "\(nivel)",
                    attributes: [.font: fonte, .foregroundColor: cor]))
            }
            let tinta = CTLineGetBoundsWithOptions(linha(.white), .useGlyphPathBounds)
            let origem = CGPoint(x: rCorpo.midX - tinta.midX, y: rCorpo.midY - tinta.midY)
            let ctx = NSGraphicsContext.current!.cgContext

            for (area, cor) in [(NSRect(x: rNivel.maxX, y: 0, width: corpo.width, height: corpo.height), contorno),
                                (NSRect(x: 0, y: 0, width: rNivel.maxX, height: corpo.height),
                                 sobreAmarelo ? NSColor.black : NSColor.white)] {
                ctx.saveGState()
                ctx.clip(to: area)
                ctx.textMatrix = .identity
                ctx.textPosition = origem
                CTLineDraw(linha(cor), ctx)
                ctx.restoreGState()
            }

            // Raio quando está carregando
            if carregando,
               let raio = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 10 * escala, weight: .bold)) {
                let x = corpo.width + ponta.width + 2 * escala
                let r = NSRect(x: x, y: (corpo.height - raio.size.height) / 2,
                               width: raio.size.width, height: raio.size.height)
                raio.withSymbolConfiguration(.init(paletteColors: [contorno]))?.draw(in: r)
            }
            return true
        }
        img.isTemplate = false
        return img
    }
}
