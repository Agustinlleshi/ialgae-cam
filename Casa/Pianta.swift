import SwiftUI

/// Il disegno della stanza visto dall'alto, con le quote.
struct Pianta: View {
    let stanza: Stanza
    var quote = true

    var body: some View {
        Canvas { ctx, size in
            DisegnoPianta(stanza: stanza, quote: quote, size: size).disegna(in: &ctx)
        }
    }
}

struct DisegnoPianta {
    let stanza: Stanza
    let quote: Bool
    private let minX: Double
    private let maxY: Double
    private let scala: Double
    private let ox: Double
    private let oy: Double
    private let centro: Punto

    init(stanza: Stanza, quote: Bool, size: CGSize) {
        self.stanza = stanza
        self.quote = quote
        let c = stanza.centro
        centro = c
        var punti: [Punto] = []
        for m in stanza.muri {
            let n = Geometria.esterno(m, centro: c) * m.spessore
            punti += [m.a, m.b, m.a + n, m.b + n]
        }
        if punti.isEmpty { punti = [Punto(x: 0, y: 0), Punto(x: 1, y: 1)] }
        let margine = quote ? 0.75 : 0.12
        let x0 = (punti.map(\.x).min() ?? 0) - margine
        let x1 = (punti.map(\.x).max() ?? 1) + margine
        let y0 = (punti.map(\.y).min() ?? 0) - margine
        let y1 = (punti.map(\.y).max() ?? 1) + margine
        let dx = max(x1 - x0, 0.5), dy = max(y1 - y0, 0.5)
        let s = min(Double(size.width) / dx, Double(size.height) / dy)
        minX = x0
        maxY = y1
        scala = s
        ox = (Double(size.width) - dx * s) / 2
        oy = (Double(size.height) - dy * s) / 2
    }

    /// Da metri a punto sullo schermo (lo schermo ha la y verso il basso).
    private func p(_ q: Punto) -> CGPoint {
        CGPoint(x: ox + (q.x - minX) * scala, y: oy + (maxY - q.y) * scala)
    }

    private func linea(_ a: Punto, _ b: Punto) -> Path {
        var path = Path()
        path.move(to: p(a))
        path.addLine(to: p(b))
        return path
    }

    func disegna(in ctx: inout GraphicsContext) {
        let spessoreLinea: CGFloat = quote ? 3 : 2

        // muri (aperti dove ci sono porte e finestre)
        for m in stanza.muri {
            let n = Geometria.esterno(m, centro: centro) * m.spessore
            for (a, b) in Geometria.pezzi(m, aperture: stanza.aperture) {
                if m.spessore > 0 {
                    var pieno = Path()
                    pieno.move(to: p(a))
                    pieno.addLine(to: p(b))
                    pieno.addLine(to: p(b + n))
                    pieno.addLine(to: p(a + n))
                    pieno.closeSubpath()
                    ctx.fill(pieno, with: .color(Stile.navy.opacity(0.85)))
                }
                ctx.stroke(linea(a, b), with: .color(Stile.navy), lineWidth: spessoreLinea)
            }
        }

        // porte, finestre, passaggi
        for ap in stanza.aperture {
            let p1 = ap.centro - ap.direzione * (ap.larghezza / 2)
            let p2 = ap.centro + ap.direzione * (ap.larghezza / 2)
            switch ap.tipo {
            case .porta:
                let arco = Geometria.arcoPorta(ap, centro: centro)
                let punti = Geometria.puntiArco(centro: arco.cardine, raggio: arco.raggio, da: arco.da, a: arco.a)
                var curva = Path()
                if let primo = punti.first {
                    curva.move(to: p(primo))
                    for q in punti.dropFirst() { curva.addLine(to: p(q)) }
                }
                ctx.stroke(curva, with: .color(Stile.blu), lineWidth: 1.2)
                let anta = arco.cardine + Geometria.interno(ap, centro: centro) * ap.larghezza
                ctx.stroke(linea(arco.cardine, anta), with: .color(Stile.blu), lineWidth: 1.6)
            case .finestra:
                ctx.stroke(linea(p1, p2), with: .color(Stile.blu.opacity(0.45)), lineWidth: quote ? 6 : 4)
            case .varco:
                ctx.stroke(linea(p1, p2), with: .color(Stile.grigioTesto),
                           style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }

        guard quote else { return }

        // quote dei muri, fuori dalla stanza
        for m in stanza.muri {
            let n = Geometria.esterno(m, centro: centro)
            let dist = m.spessore + 0.38
            let a = m.a + n * dist, b = m.b + n * dist
            let colore = GraphicsContext.Shading.color(Stile.blu)
            ctx.stroke(linea(a, b), with: colore, lineWidth: 1)
            ctx.stroke(linea(m.a + n * (m.spessore + 0.06), m.a + n * (dist + 0.08)), with: colore, lineWidth: 0.6)
            ctx.stroke(linea(m.b + n * (m.spessore + 0.06), m.b + n * (dist + 0.08)), with: colore, lineWidth: 0.6)
            let obliquo = (m.direzione + n).normalizzato * 0.06
            ctx.stroke(linea(a - obliquo, a + obliquo), with: colore, lineWidth: 1.2)
            ctx.stroke(linea(b - obliquo, b + obliquo), with: colore, lineWidth: 1.2)

            let testo = ctx.resolve(Text(Formato.metri(m.lunghezza))
                .font(Stile.carattere(11, .medio))
                .foregroundColor(Stile.blu))
            let dove = p((a + b) * 0.5 + n * 0.16)
            let sa = p(m.a), sb = p(m.b)
            var angolo = atan2(Double(sb.y - sa.y), Double(sb.x - sa.x))
            if angolo > Double.pi / 2 + 0.001 { angolo -= Double.pi }
            if angolo < -Double.pi / 2 - 0.001 { angolo += Double.pi }
            var c2 = ctx
            c2.translateBy(x: dove.x, y: dove.y)
            c2.rotate(by: .radians(angolo))
            c2.draw(testo, at: .zero, anchor: .center)
        }

        // nome e superficie in mezzo
        let nome = ctx.resolve(Text(stanza.nome).font(Stile.carattere(15, .forte)).foregroundColor(Stile.navy))
        let info = ctx.resolve(Text("\(Formato.area(stanza.area)) m² · h \(Formato.metri(stanza.altezza))")
            .font(Stile.carattere(11)).foregroundColor(Stile.grigioTesto))
        let c = p(centro)
        ctx.draw(nome, at: CGPoint(x: c.x, y: c.y - 2), anchor: .bottom)
        ctx.draw(info, at: CGPoint(x: c.x, y: c.y + 2), anchor: .top)
    }
}
