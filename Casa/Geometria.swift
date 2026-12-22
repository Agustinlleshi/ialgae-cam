import Foundation

/// Conti sulla pianta: contorno, superficie, lati esterni, arco delle porte.
enum Geometria {

    /// Mette in fila le pareti una dopo l'altra e restituisce gli angoli della stanza.
    static func contorno(_ muri: [Muro]) -> [Punto] {
        guard muri.count >= 3 else { return [] }
        var rimasti = Array(muri.dropFirst())
        var punti: [Punto] = [muri[0].a]
        var fine = muri[0].b
        while !rimasti.isEmpty {
            var migliore = 0
            var inverti = false
            var minima = Double.greatestFiniteMagnitude
            for (i, m) in rimasti.enumerated() {
                let da = fine.distanza(m.a)
                let db = fine.distanza(m.b)
                if da < minima { minima = da; migliore = i; inverti = false }
                if db < minima { minima = db; migliore = i; inverti = true }
            }
            let m = rimasti.remove(at: migliore)
            let inizio = inverti ? m.b : m.a
            punti.append((fine + inizio) * 0.5)
            fine = inverti ? m.a : m.b
        }
        punti[0] = (punti[0] + fine) * 0.5
        return punti
    }

    /// Superficie di un poligono (formula dell'area di Gauss), in m².
    static func area(_ p: [Punto]) -> Double {
        guard p.count >= 3 else { return 0 }
        var s = 0.0
        for i in 0..<p.count {
            let a = p[i], b = p[(i + 1) % p.count]
            s += a.x * b.y - b.x * a.y
        }
        return abs(s) / 2
    }

    static func centro(_ p: [Punto]) -> Punto {
        guard !p.isEmpty else { return Punto(x: 0, y: 0) }
        let somma = p.reduce(Punto(x: 0, y: 0), +)
        return somma * (1.0 / Double(p.count))
    }

    /// Distanza di un punto da un segmento.
    static func distanza(_ p: Punto, da a: Punto, a b: Punto) -> Double {
        let ab = b - a
        let l2 = ab.scalare(ab)
        guard l2 > 0 else { return p.distanza(a) }
        let t = max(0, min(1, (p - a).scalare(ab) / l2))
        return p.distanza(a + ab * t)
    }

    /// Il lato del muro che guarda fuori dalla stanza (lunghezza 1).
    static func esterno(_ m: Muro, centro: Punto) -> Punto {
        let n = m.direzione.perpendicolare
        return n.scalare(m.medio - centro) >= 0 ? n : n * -1
    }

    /// Verso l'interno della stanza, per un'apertura.
    static func interno(_ ap: Apertura, centro: Punto) -> Punto {
        let n = ap.direzione.perpendicolare
        return n.scalare(centro - ap.centro) >= 0 ? n : n * -1
    }

    /// Angoli (in radianti) dell'arco della porta, sempre in senso antiorario: da, a.
    /// La porta gira sul cardine: dall'anta aperta (verso l'interno) all'anta chiusa (lungo il muro).
    static func arcoPorta(_ ap: Apertura, centro: Punto) -> (cardine: Punto, da: Double, a: Double, raggio: Double) {
        let cardine = ap.centro - ap.direzione * (ap.larghezza / 2)
        let aperta = interno(ap, centro: centro).angolo
        let chiusa = ap.direzione.angolo
        var diff = chiusa - aperta
        while diff > Double.pi { diff -= 2 * Double.pi }
        while diff <= -Double.pi { diff += 2 * Double.pi }
        if diff >= 0 {
            return (cardine, aperta, aperta + diff, ap.larghezza)
        } else {
            return (cardine, aperta + diff, aperta, ap.larghezza)
        }
    }

    /// Punti dell'arco (per disegnarlo a schermo).
    static func puntiArco(centro c: Punto, raggio r: Double, da: Double, a: Double, passi: Int = 16) -> [Punto] {
        (0...passi).map { i in
            let t = da + (a - da) * Double(i) / Double(passi)
            return c + Punto(x: cos(t), y: sin(t)) * r
        }
    }

    /// Angolo del testo lungo un muro, sempre leggibile (mai a testa in giù), in gradi.
    static func angoloTesto(_ d: Punto) -> Double {
        var g = d.angolo * 180 / Double.pi
        if g > 90.0001 { g -= 180 }
        if g <= -90.0001 { g += 180 }
        return g
    }

    /// Stanza rettangolare scritta a mano.
    static func rettangolo(larghezza l: Double, lunghezza p: Double, altezza h: Double) -> [Muro] {
        let a = Punto(x: 0, y: 0), b = Punto(x: l, y: 0), c = Punto(x: l, y: p), d = Punto(x: 0, y: p)
        return [Muro(a: a, b: b, altezza: h), Muro(a: b, b: c, altezza: h),
                Muro(a: c, b: d, altezza: h), Muro(a: d, b: a, altezza: h)]
    }

    /// I pezzi pieni di un muro, togliendo porte, finestre e passaggi (per disegnare il muro aperto).
    static func pezzi(_ m: Muro, aperture: [Apertura]) -> [(Punto, Punto)] {
        let l = m.lunghezza
        guard l > 0 else { return [] }
        let d = m.direzione
        let tagli: [(Double, Double)] = aperture
            .filter { $0.muro == m.id }
            .map { ap -> (Double, Double) in
                let t = (ap.centro - m.a).scalare(d)
                return (max(0, t - ap.larghezza / 2), min(l, t + ap.larghezza / 2))
            }
            .filter { $0.1 > $0.0 }
            .sorted { $0.0 < $1.0 }
        var risultato: [(Punto, Punto)] = []
        var pos = 0.0
        for (inizio, fine) in tagli {
            if inizio > pos + 0.001 { risultato.append((m.a + d * pos, m.a + d * inizio)) }
            pos = max(pos, fine)
        }
        if pos < l - 0.001 { risultato.append((m.a + d * pos, m.b)) }
        return risultato
    }

    /// Gira la stanza in modo che il muro più lungo sia dritto (orizzontale) e la sposta vicino a 0,0.
    static func raddrizza(_ muri: [Muro], _ aperture: [Apertura]) -> ([Muro], [Apertura]) {
        guard let lungo = muri.max(by: { $0.lunghezza < $1.lunghezza }) else { return (muri, aperture) }
        let alfa = -lungo.direzione.angolo
        let c = cos(alfa), s = sin(alfa)
        func gira(_ p: Punto) -> Punto { Punto(x: p.x * c - p.y * s, y: p.x * s + p.y * c) }
        var nuoviMuri = muri.map { m -> Muro in
            var n = m
            n.a = gira(m.a)
            n.b = gira(m.b)
            return n
        }
        var nuoveAperture = aperture.map { ap -> Apertura in
            var n = ap
            n.centro = gira(ap.centro)
            n.direzione = gira(ap.direzione).normalizzato
            return n
        }
        let tutti = nuoviMuri.flatMap { [$0.a, $0.b] }
        let sposta = Punto(x: tutti.map(\.x).min() ?? 0, y: tutti.map(\.y).min() ?? 0)
        for i in nuoviMuri.indices {
            nuoviMuri[i].a = nuoviMuri[i].a - sposta
            nuoviMuri[i].b = nuoviMuri[i].b - sposta
        }
        for i in nuoveAperture.indices {
            nuoveAperture[i].centro = nuoveAperture[i].centro - sposta
        }
        return (nuoviMuri, nuoveAperture)
    }

    /// Il muro più vicino a un punto.
    static func muroVicino(_ p: Punto, muri: [Muro]) -> UUID? {
        muri.min { distanza(p, da: $0.a, a: $0.b) < distanza(p, da: $1.a, a: $1.b) }?.id
    }
}
