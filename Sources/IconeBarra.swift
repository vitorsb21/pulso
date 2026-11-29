import AppKit

/// Desenha o que aparece na barra de menus: blocos com um rótulo pequeno (ícone + nome) em cima
/// e o número em negrito embaixo, seguidos da bateria colorida.
enum IconeBarra {
    struct Bloco { let simbolo: String; let nome: String; let valor: String }

    static func imagem(blocos: [Bloco], bateria: Bateria?) -> NSImage {
        let fonteNome = NSFont.systemFont(ofSize: 7.5, weight: .semibold)
        let fonteValor = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        let espacoEntre: CGFloat = 9
        let altura: CGFloat = 22

        // Mede cada bloco
        let larguras: [CGFloat] = blocos.map { b in
            let n = (b.nome as NSString).size(withAttributes: [.font: fonteNome]).width + 9
            let v = (b.valor as NSString).size(withAttributes: [.font: fonteValor]).width
            return ceil(max(n, v))
        }
        let iconeBat = bateria.map { IconeBateria.imagem(nivel: $0.nivel, carregando: $0.carregando) }
        let largura = larguras.reduce(0, +) + espacoEntre * CGFloat(max(blocos.count - 1, 0))
            + (iconeBat.map { $0.size.width + espacoEntre } ?? 0)

        let img = NSImage(size: NSSize(width: max(largura, 1), height: altura), flipped: false) { _ in
            let cor = NSColor.labelColor
            var x: CGFloat = 0
            for (i, b) in blocos.enumerated() {
                let w = larguras[i]
                // Linha de cima: ícone pequeno + nome
                let aNome: [NSAttributedString.Key: Any] = [.font: fonteNome, .foregroundColor: cor.withAlphaComponent(0.6)]
                let tamNome = (b.nome as NSString).size(withAttributes: aNome)
                let inicioNome = x + (w - (tamNome.width + 9)) / 2
                if let s = NSImage(systemSymbolName: b.simbolo, accessibilityDescription: nil)?
                    .withSymbolConfiguration(.init(pointSize: 7, weight: .semibold)
                        .applying(.init(paletteColors: [cor.withAlphaComponent(0.6)]))) {
                    s.draw(in: NSRect(x: inicioNome, y: 13.5 + (8 - s.size.height) / 2,
                                      width: s.size.width, height: s.size.height))
                }
                (b.nome as NSString).draw(at: NSPoint(x: inicioNome + 9, y: 12.5), withAttributes: aNome)

                // Linha de baixo: valor
                let aValor: [NSAttributedString.Key: Any] = [.font: fonteValor, .foregroundColor: cor]
                let tamValor = (b.valor as NSString).size(withAttributes: aValor)
                (b.valor as NSString).draw(at: NSPoint(x: x + (w - tamValor.width) / 2, y: -1), withAttributes: aValor)

                x += w + espacoEntre
            }
            if let iconeBat {
                iconeBat.draw(in: NSRect(x: x, y: (altura - iconeBat.size.height) / 2,
                                         width: iconeBat.size.width, height: iconeBat.size.height))
            }
            return true
        }
        img.isTemplate = false
        return img
    }
}
