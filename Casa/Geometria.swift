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
        let r = raddrizzaConTrasformazione(muri, aperture)
        return (r.muri, r.aperture)
    }

    /// Come raddrizza, e in più restituisce la funzione che sposta un punto qualsiasi
    /// (serve per gli impianti segnati durante la scansione).
    static func raddrizzaConTrasformazione(_ muri: [Muro], _ aperture: [Apertura])
        -> (muri: [Muro], aperture: [Apertura], punto: (Punto) -> Punto) {
        guard let lungo = muri.max(by: { $0.lunghezza < $1.lunghezza }) else { return (muri, aperture, { $0 }) }
        let alfa = -lungo.direzione.angolo
        let c = cos(alfa), s = sin(alfa)
        func gira(_ p: Punto) -> Punto { Punto(x: p.x * c - p.y * s, y: p.x * s + p.y * c) }
        let tutti = muri.flatMap { [gira($0.a), gira($0.b)] }
        let sposta = Punto(x: tutti.map(\.x).min() ?? 0, y: tutti.map(\.y).min() ?? 0)
        let trasforma: (Punto) -> Punto = { gira($0) - sposta }
        let nuoviMuri = muri.map { m -> Muro in
            var n = m
            n.a = trasforma(m.a)
            n.b = trasforma(m.b)
            return n
        }
        let nuoveAperture = aperture.map { ap -> Apertura in
            var n = ap
            n.centro = trasforma(ap.centro)
            n.direzione = gira(ap.direzione).normalizzato
            return n
        }
        return (nuoviMuri, nuoveAperture, trasforma)
    }

    /// Il muro più vicino a un punto.
    static func muroVicino(_ p: Punto, muri: [Muro]) -> UUID? {
        muri.min { distanza(p, da: $0.a, a: $0.b) < distanza(p, da: $1.a, a: $1.b) }?.id
    }

    // MARK: - Simboli delle porte

    struct Simbolo {
        var linee: [(Punto, Punto)] = []
        var tratteggi: [(Punto, Punto)] = []
        /// centro, raggio, angoli in radianti (da, a) in senso antiorario
        var archi: [(Punto, Double, Double, Double)] = []
    }

    /// Angoli (da, a) dell'arco in senso antiorario fra due direzioni, il più corto.
    static func arcoFra(_ d1: Punto, _ d2: Punto) -> (Double, Double) {
        let a1 = d1.angolo
        var diff = d2.angolo - a1
        while diff > Double.pi { diff -= 2 * Double.pi }
        while diff <= -Double.pi { diff += 2 * Double.pi }
        return diff >= 0 ? (a1, a1 + diff) : (a1 + diff, a1)
    }

    /// Il disegno della porta in pianta, secondo come si apre.
    static func simboloPorta(_ ap: Apertura, centro c: Punto) -> Simbolo {
        var s = Simbolo()
        let d = ap.direzione
        let w = ap.larghezza
        let p1 = ap.centro - d * (w / 2)
        let p2 = ap.centro + d * (w / 2)
        let dentro = interno(ap, centro: c)
        let apre = ap.versoPorta == .dentro ? dentro : dentro * -1

        switch ap.modoPorta {
        case .battenteSinistra, .battenteDestra:
            // guardando la porta da dentro la stanza
            let destraDaDentro = Punto(x: -dentro.y, y: dentro.x)
            let versoP2 = (p2 - p1).normalizzato
            let p2aDestra = versoP2.scalare(destraDaDentro) > 0
            let cardineADestra = ap.modoPorta == .battenteDestra
            let cardine = (cardineADestra == p2aDestra) ? p2 : p1
            let altro = cardine == p1 ? p2 : p1
            let chiusa = (altro - cardine).normalizzato
            s.linee.append((cardine, cardine + apre * w))
            let (da, a) = arcoFra(apre, chiusa)
            s.archi.append((cardine, w, da, a))
        case .doppiaAnta:
            let mezza = w / 2
            for (cardine, altro) in [(p1, p2), (p2, p1)] {
                let chiusa = (altro - cardine).normalizzato
                s.linee.append((cardine, cardine + apre * mezza))
                let (da, a) = arcoFra(apre, chiusa)
                s.archi.append((cardine, mezza, da, a))
            }
        case .scorrevole:
            // anta davanti al muro, dalla parte di dentro, con la freccia di dove scorre
            let off = dentro * 0.06
            s.linee.append((p1 - d * 0.05 + off, p2 + d * 0.05 + off))
            let punta = ap.centro + off * 2.6 + d * (w * 0.25)
            s.linee.append((ap.centro + off * 2.6 - d * (w * 0.25), punta))
            s.linee.append((punta, punta - d * 0.08 + dentro * 0.04))
            s.linee.append((punta, punta - d * 0.08 - dentro * 0.04))
        case .scomparsa:
            // l'anta entra nel muro: tratteggio dentro lo spessore
            s.linee.append((p1, p2))
            s.tratteggi.append((p1, p1 - d * w))
        case .basculante, .serranda:
            // ingombro tratteggiato dentro la stanza
            let prof = ap.modoPorta == .basculante ? min(w * 0.6, 1.6) : 0.25
            s.tratteggi.append((p1, p1 + dentro * prof))
            s.tratteggi.append((p2, p2 + dentro * prof))
            s.tratteggi.append((p1 + dentro * prof, p2 + dentro * prof))
            s.linee.append((p1 + dentro * 0.04, p2 + dentro * 0.04))
        }
        return s
    }

    // MARK: - Modifiche a mano

    /// Gli angoli della stanza: le estremità delle pareti, unendo quelle vicine.
    static func angoli(_ muri: [Muro], unisci: Double = 0.06) -> [Punto] {
        var r: [Punto] = []
        for m in muri {
            for p in [m.a, m.b] where !r.contains(where: { $0.distanza(p) < unisci }) {
                r.append(p)
            }
        }
        return r
    }

    /// Posizione di ogni apertura lungo il suo muro (0...1), per rimetterla al suo posto dopo una modifica.
    static func posizioni(_ s: Stanza) -> [UUID: Double] {
        var r: [UUID: Double] = [:]
        for ap in s.aperture {
            guard let m = s.muro(di: ap), m.lunghezza > 0 else { continue }
            r[ap.id] = (ap.centro - m.a).scalare(m.direzione) / m.lunghezza
        }
        return r
    }

    /// Rimette porte e finestre sui muri modificati, nella stessa posizione in proporzione.
    static func riposiziona(_ s: inout Stanza, _ pos: [UUID: Double]) {
        for i in s.aperture.indices {
            guard let f = pos[s.aperture[i].id], let m = s.muro(di: s.aperture[i]) else { continue }
            s.aperture[i].centro = m.a + (m.b - m.a) * f
            s.aperture[i].direzione = m.direzione
        }
    }

    /// Sposta un angolo (e tutte le pareti attaccate) in un nuovo punto.
    static func spostaAngolo(_ s: inout Stanza, da vecchio: Punto, a nuovo: Punto, pos: [UUID: Double]) {
        for i in s.muri.indices {
            if s.muri[i].a.distanza(vecchio) < 0.06 { s.muri[i].a = nuovo }
            if s.muri[i].b.distanza(vecchio) < 0.06 { s.muri[i].b = nuovo }
        }
        riposiziona(&s, pos)
    }

    /// Cambia la lunghezza di una parete: il punto A resta fermo, B si sposta lungo la parete
    /// e si porta dietro la parete attaccata.
    static func cambiaLunghezza(_ s: inout Stanza, muro id: UUID, metri: Double) {
        guard metri > 0.05, let i = s.muri.firstIndex(where: { $0.id == id }) else { return }
        let m = s.muri[i]
        let pos = posizioni(s)
        let nuovoB = m.a + m.direzione * metri
        spostaAngolo(&s, da: m.b, a: nuovoB, pos: pos)
    }

    /// Divide una parete in due: nasce un angolo nuovo in mezzo (per le stanze a L).
    static func dividi(_ s: inout Stanza, muro id: UUID) {
        guard let i = s.muri.firstIndex(where: { $0.id == id }) else { return }
        let pos = posizioni(s)
        let m = s.muri[i]
        let medio = (m.a + m.b) * 0.5
        var nuovo = Muro(a: medio, b: m.b, altezza: m.altezza)
        nuovo.spessore = m.spessore
        s.muri[i].b = medio
        s.muri.insert(nuovo, at: i + 1)
        for k in s.aperture.indices where s.aperture[k].muro == m.id && (pos[s.aperture[k].id] ?? 0) > 0.5 {
            s.aperture[k].muro = nuovo.id
        }
        for k in s.aperture.indices {
            if let mm = s.muro(di: s.aperture[k]) { s.aperture[k].direzione = mm.direzione }
        }
    }
}
