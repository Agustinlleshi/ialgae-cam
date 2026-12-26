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

/// Il rettangolo (in metri) che il disegno deve far vedere.
struct Limiti: Equatable {
    var x0: Double, x1: Double, y0: Double, y1: Double

    static func di(_ stanza: Stanza, margine: Double) -> Limiti {
        let c = stanza.centro
        var punti: [Punto] = []
        for m in stanza.muri {
            let n = Geometria.esterno(m, centro: c) * m.spessore
            punti += [m.a, m.b, m.a + n, m.b + n]
        }
        for p in stanza.elencoPilastri { punti += p.angoli }
        for i in stanza.elencoImpianti { punti.append(i.punto) }
        for ar in stanza.elencoArredi { punti += ar.angoli }
        if punti.isEmpty { punti = [Punto(x: 0, y: 0), Punto(x: 1, y: 1)] }
        return Limiti(x0: (punti.map(\.x).min() ?? 0) - margine,
                      x1: (punti.map(\.x).max() ?? 1) + margine,
                      y0: (punti.map(\.y).min() ?? 0) - margine,
                      y1: (punti.map(\.y).max() ?? 1) + margine)
    }
}

struct DisegnoPianta {
    let stanza: Stanza
    let quote: Bool
    /// Elemento selezionato (muro, apertura, pilastro o impianto): disegnato in blu.
    var evidenzia: UUID?
    /// Angoli blu da trascinare (schermata Modifica).
    var maniglie = false
    let scala: Double
    private let minX: Double
    private let maxY: Double
    private let ox: Double
    private let oy: Double
    private let centro: Punto

    init(stanza: Stanza, quote: Bool, size: CGSize, limiti: Limiti? = nil,
         evidenzia: UUID? = nil, maniglie: Bool = false) {
        self.stanza = stanza
        self.quote = quote
        self.evidenzia = evidenzia
        self.maniglie = maniglie
        centro = stanza.centro
        let l = limiti ?? Limiti.di(stanza, margine: quote ? 0.75 : 0.12)
        let dx = max(l.x1 - l.x0, 0.5), dy = max(l.y1 - l.y0, 0.5)
        let s = min(Double(size.width) / dx, Double(size.height) / dy)
        minX = l.x0
        maxY = l.y1
        scala = s
        ox = (Double(size.width) - dx * s) / 2
        oy = (Double(size.height) - dy * s) / 2
    }

    /// Da metri a punto sullo schermo (lo schermo ha la y verso il basso).
    func schermo(_ q: Punto) -> CGPoint {
        CGPoint(x: ox + (q.x - minX) * scala, y: oy + (maxY - q.y) * scala)
    }

    /// Da punto sullo schermo a metri.
    func metri(_ c: CGPoint) -> Punto {
        Punto(x: (Double(c.x) - ox) / scala + minX, y: maxY - (Double(c.y) - oy) / scala)
    }

    private func p(_ q: Punto) -> CGPoint { schermo(q) }

    private func linea(_ a: Punto, _ b: Punto) -> Path {
        var path = Path()
        path.move(to: p(a))
        path.addLine(to: p(b))
        return path
    }

    private func arco(_ c: Punto, _ r: Double, _ da: Double, _ a: Double) -> Path {
        var curva = Path()
        let punti = Geometria.puntiArco(centro: c, raggio: r, da: da, a: a)
        if let primo = punti.first {
            curva.move(to: p(primo))
            for q in punti.dropFirst() { curva.addLine(to: p(q)) }
        }
        return curva
    }

    func disegna(in ctx: inout GraphicsContext) {
        let spessoreLinea: CGFloat = quote ? 3 : 2

        // muri (aperti dove ci sono porte e finestre)
        for m in stanza.muri {
            let scelto = m.id == evidenzia
            let colore = scelto ? Stile.blu : Stile.navy
            let n = Geometria.esterno(m, centro: centro) * m.spessore
            for (a, b) in Geometria.pezzi(m, aperture: stanza.aperture) {
                if m.spessore > 0 {
                    var pieno = Path()
                    pieno.move(to: p(a))
                    pieno.addLine(to: p(b))
                    pieno.addLine(to: p(b + n))
                    pieno.addLine(to: p(a + n))
                    pieno.closeSubpath()
                    ctx.fill(pieno, with: .color(colore.opacity(0.85)))
                }
                ctx.stroke(linea(a, b), with: .color(colore), lineWidth: scelto ? spessoreLinea + 2 : spessoreLinea)
            }
        }

        // pilastri
        for pil in stanza.elencoPilastri {
            let scelto = pil.id == evidenzia
            var r = Path()
            let v = pil.angoli
            r.move(to: p(v[0]))
            for q in v.dropFirst() { r.addLine(to: p(q)) }
            r.closeSubpath()
            ctx.fill(r, with: .color((scelto ? Stile.blu : Stile.navy).opacity(0.85)))
            if quote {
                ctx.stroke(linea(v[0], v[2]), with: .color(.white.opacity(0.7)), lineWidth: 0.8)
                ctx.stroke(linea(v[1], v[3]), with: .color(.white.opacity(0.7)), lineWidth: 0.8)
            }
        }

        // porte, finestre, passaggi
        for ap in stanza.aperture {
            let scelto = ap.id == evidenzia
            let p1 = ap.centro - ap.direzione * (ap.larghezza / 2)
            let p2 = ap.centro + ap.direzione * (ap.larghezza / 2)
            switch ap.tipo {
            case .porta:
                let simbolo = Geometria.simboloPorta(ap, centro: centro)
                let colore = GraphicsContext.Shading.color(scelto ? Stile.bluScuro : Stile.blu)
                for (c, r, da, a) in simbolo.archi {
                    ctx.stroke(arco(c, r, da, a), with: colore, lineWidth: scelto ? 2 : 1.2)
                }
                for (a, b) in simbolo.linee {
                    ctx.stroke(linea(a, b), with: colore, lineWidth: scelto ? 2.4 : 1.6)
                }
                for (a, b) in simbolo.tratteggi {
                    ctx.stroke(linea(a, b), with: colore, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                if scelto {
                    ctx.stroke(linea(p1, p2), with: .color(Stile.blu.opacity(0.35)), lineWidth: 8)
                }
            case .finestra:
                ctx.stroke(linea(p1, p2), with: .color(scelto ? Stile.blu : Stile.blu.opacity(0.45)),
                           lineWidth: quote ? 6 : 4)
            case .varco:
                ctx.stroke(linea(p1, p2), with: .color(scelto ? Stile.blu : Stile.grigioTesto),
                           style: StrokeStyle(lineWidth: scelto ? 2 : 1, dash: [4, 3]))
            }
        }

        // arredi: tavoli tondi e oggetti a scatola, con le misure dentro
        for ar in stanza.elencoArredi {
            let scelto = ar.id == evidenzia
            var forma = Path()
            if ar.tondo {
                let c = p(ar.centro)
                let r = CGFloat(ar.larghezza / 2 * scala)
                forma.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            } else {
                let v = ar.angoli
                forma.move(to: p(v[0]))
                for q in v.dropFirst() { forma.addLine(to: p(q)) }
                forma.closeSubpath()
            }
            ctx.fill(forma, with: .color(Stile.blu.opacity(scelto ? 0.16 : 0.07)))
            ctx.stroke(forma, with: .color(scelto ? Stile.blu : Stile.grigioTesto),
                       lineWidth: scelto ? 2.2 : (quote ? 1.2 : 0.8))
            if quote && ar.larghezza * scala > 44 {
                let t = ctx.resolve(Text(ar.misure)
                    .font(Stile.carattere(10, .medio))
                    .foregroundColor(scelto ? Stile.bluScuro : Stile.grigioTesto))
                ctx.draw(t, at: p(ar.centro), anchor: .center)
            }
        }

        // impianti
        for imp in stanza.elencoImpianti {
            let scelto = imp.id == evidenzia
            let c = p(imp.punto)
            let raggio: CGFloat = quote ? (scelto ? 12 : 10) : 2.5
            let cerchio = Path(ellipseIn: CGRect(x: c.x - raggio, y: c.y - raggio, width: raggio * 2, height: raggio * 2))
            let colore = imp.tipo.elettrico ? Stile.blu : Color(esadecimale: 0x2FA4B5)
            ctx.fill(cerchio, with: .color(colore))
            if quote {
                if scelto { ctx.stroke(cerchio, with: .color(Stile.navy), lineWidth: 2) }
                var icona = ctx.resolve(Image(systemName: imp.tipo.simbolo).renderingMode(.template))
                icona.shading = .color(.white)
                ctx.draw(icona, in: CGRect(x: c.x - raggio * 0.55, y: c.y - raggio * 0.55,
                                          width: raggio * 1.1, height: raggio * 1.1))
            }
        }

        // angoli da trascinare
        if maniglie {
            for a in Geometria.angoli(stanza.muri) {
                let c = p(a)
                let cerchio = Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18))
                ctx.fill(cerchio, with: .color(.white))
                ctx.stroke(cerchio, with: .color(Stile.blu), lineWidth: 3)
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
                .foregroundColor(m.id == evidenzia ? Stile.bluScuro : Stile.blu))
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
