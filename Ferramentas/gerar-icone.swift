// Gera o logo do Pulso (1024x1024).
// Uso: swiftc Ferramentas/gerar-icone.swift -o /tmp/gerar && /tmp/gerar chip Recursos/Pulso.png   (o logo escolhido é o "chip")
import AppKit

let estilo = CommandLine.arguments[1]
let destino = CommandLine.arguments[2]
let lado: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(lado), pixelsHigh: Int(lado),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func cor(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
let azul = cor(0x3B82F6), roxo = cor(0xA855F7), verde = cor(0x34C759), amarelo = cor(0xFFCC00), vermelho = cor(0xFF453A)
let centro = NSPoint(x: lado / 2, y: lado / 2)

// Fundo: quadrado arredondado padrão do macOS (824 de 1024), grafite escuro
let margem: CGFloat = 100
let caixa = NSRect(x: margem, y: margem, width: lado - 2 * margem, height: lado - 2 * margem)
let forma = NSBezierPath(roundedRect: caixa, xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let sombra = NSShadow()
sombra.shadowColor = NSColor.black.withAlphaComponent(0.35)
sombra.shadowOffset = NSSize(width: 0, height: -12)
sombra.shadowBlurRadius = 28
sombra.set()
cor(0x1C1C1E).setFill()
forma.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
forma.addClip()
NSGradient(colors: [cor(0x34343A), cor(0x16161A)])!.draw(in: caixa, angle: -90)

func arco(raio: CGFloat, de a: CGFloat, ate b: CGFloat, largura: CGFloat, cores: [NSColor]) {
    NSGraphicsContext.saveGraphicsState()
    let p = NSBezierPath()
    p.appendArc(withCenter: centro, radius: raio, startAngle: a, endAngle: b, clockwise: a > b)
    ctx.addPath(p.cgPath); ctx.setLineWidth(largura); ctx.setLineCap(.round)
    ctx.replacePathWithStrokedPath(); ctx.clip()
    NSGradient(colors: cores)!.draw(in: caixa, angle: 0)
    NSGraphicsContext.restoreGraphicsState()
}

switch estilo {
case "medidor":
    // Velocímetro: arco verde → amarelo → vermelho, ponteiro e marcações
    let raio: CGFloat = 270
    NSGraphicsContext.saveGraphicsState()
    let p = NSBezierPath(); p.appendArc(withCenter: centro, radius: raio, startAngle: 210, endAngle: -30, clockwise: true)
    p.lineWidth = 70; p.lineCapStyle = .round; cor(0xFFFFFF, 0.08).setStroke(); p.stroke()
    NSGraphicsContext.restoreGraphicsState()
    arco(raio: raio, de: 210, ate: -30, largura: 70, cores: [verde, amarelo, vermelho])
    // marcações
    cor(0xFFFFFF, 0.55).setStroke()
    for i in 0...8 {
        let ang = (210 - CGFloat(i) * 30) * .pi / 180
        let m = NSBezierPath()
        m.move(to: NSPoint(x: centro.x + cos(ang) * 185, y: centro.y + sin(ang) * 185))
        m.line(to: NSPoint(x: centro.x + cos(ang) * 210, y: centro.y + sin(ang) * 210))
        m.lineWidth = 14; m.lineCapStyle = .round; m.stroke()
    }
    // ponteiro
    let ang: CGFloat = 60 * .pi / 180
    NSGraphicsContext.saveGraphicsState()
    let s = NSShadow(); s.shadowColor = NSColor.black.withAlphaComponent(0.5); s.shadowBlurRadius = 20; s.set()
    let ponteiro = NSBezierPath()
    ponteiro.move(to: centro)
    ponteiro.line(to: NSPoint(x: centro.x + cos(ang) * 230, y: centro.y + sin(ang) * 230))
    ponteiro.lineWidth = 30; ponteiro.lineCapStyle = .round; NSColor.white.setStroke(); ponteiro.stroke()
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: centro.x - 52, y: centro.y - 52, width: 104, height: 104)).fill()
    NSGraphicsContext.restoreGraphicsState()
    cor(0x1C1C1E).setFill()
    NSBezierPath(ovalIn: NSRect(x: centro.x - 22, y: centro.y - 22, width: 44, height: 44)).fill()
    // P discreto embaixo
    let t = "P" as NSString
    let at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 150, weight: .heavy),
                                             .foregroundColor: cor(0xFFFFFF, 0.9)]
    let ts = t.size(withAttributes: at)
    t.draw(at: NSPoint(x: centro.x - ts.width / 2, y: 175), withAttributes: at)

case "chip":
    // Processador com pinos e três barras de uso dentro
    let chip = NSRect(x: 262, y: 262, width: 500, height: 500)
    cor(0xFFFFFF, 0.55).setFill()
    for i in 0..<5 {
        let pos = chip.minX + 75 + CGFloat(i) * 87.5
        for r in [NSRect(x: pos - 16, y: chip.maxY, width: 32, height: 70),
                  NSRect(x: pos - 16, y: chip.minY - 70, width: 32, height: 70),
                  NSRect(x: chip.minX - 70, y: pos - 16, width: 70, height: 32),
                  NSRect(x: chip.maxX, y: pos - 16, width: 70, height: 32)] {
            NSBezierPath(roundedRect: r, xRadius: 12, yRadius: 12).fill()
        }
    }
    NSGradient(colors: [cor(0x4A4A52), cor(0x2A2A30)])!
        .draw(in: NSBezierPath(roundedRect: chip, xRadius: 70, yRadius: 70), angle: -90)
    cor(0xFFFFFF, 0.25).setStroke()
    let b = NSBezierPath(roundedRect: chip.insetBy(dx: 3, dy: 3), xRadius: 67, yRadius: 67); b.lineWidth = 6; b.stroke()
    let alturas: [CGFloat] = [0.55, 0.85, 0.4]
    let cores = [azul, roxo, verde]
    for i in 0..<3 {
        let w: CGFloat = 86, base = chip.minY + 95, maxH: CGFloat = 310
        let x = chip.midX - 1.5 * w - 40 + CGFloat(i) * (w + 40)
        cor(0xFFFFFF, 0.08).setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: base, width: w, height: maxH), xRadius: 30, yRadius: 30).fill()
        cores[i].setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: base, width: w, height: maxH * alturas[i]), xRadius: 30, yRadius: 30).fill()
    }

default: // "barras"
    // Três anéis de medida, um dentro do outro, como mostradores
    let dados: [(CGFloat, NSColor, CGFloat)] = [(300, azul, 0.72), (215, roxo, 0.55), (130, verde, 0.88)]
    for (raio, c, frac) in dados {
        let p = NSBezierPath(); p.appendArc(withCenter: centro, radius: raio, startAngle: 0, endAngle: 360)
        p.lineWidth = 62; c.withAlphaComponent(0.18).setStroke(); p.stroke()
        let fim = 90 - 360 * frac
        arco(raio: raio, de: 90, ate: fim, largura: 62, cores: [c.blended(withFraction: 0.25, of: .white)!, c])
    }
}

cor(0xFFFFFF, 0.10).setStroke()
let borda = NSBezierPath(roundedRect: caixa.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
borda.lineWidth = 4
borda.stroke()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: destino))
