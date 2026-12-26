import Foundation

/// Modello 3D in formato OBJ (si apre su qualsiasi PC: Blender, 3D Viewer, programmi CAD).
/// Asse Y verso l'alto, misure in metri. Muri con lo spessore, aperti su porte e finestre,
/// vetro nelle finestre e pavimento.
struct OBJ {
    private var vertici: [String] = []
    private var facce: [String] = []
    private var conta = 0

    static let materiali = """
    # iAlgae Cam
    newmtl muro
    Kd 0.93 0.94 0.96
    Ka 0.20 0.20 0.20
    newmtl pavimento
    Kd 0.78 0.70 0.60
    Ka 0.20 0.20 0.20
    newmtl arredo
    Kd 0.62 0.70 0.82
    Ka 0.20 0.20 0.20
    newmtl vetro
    Kd 0.55 0.75 0.95
    d 0.35
    Tr 0.65

    """

    var obj: String { (vertici + facce).joined(separator: "\n") + "\n" }

    private mutating func vertice(_ p: Punto, _ quota: Double) {
        vertici.append(String(format: "v %.4f %.4f %.4f", p.x, quota, -p.y))
        conta += 1
    }

    private mutating func gruppo(_ nome: String, _ materiale: String) {
        facce.append("g \(nome)")
        facce.append("usemtl \(materiale)")
    }

    /// Un blocco con la base data (in pianta) dalla quota z0 alla quota z1.
    private mutating func prisma(_ base: [Punto], da z0: Double, a z1: Double) {
        guard z1 - z0 > 0.001, base.count >= 3 else { return }
        let k = base.count
        let primo = conta + 1
        for p in base { vertice(p, z0) }
        for p in base { vertice(p, z1) }
        facce.append("f " + (0..<k).reversed().map { String(primo + $0) }.joined(separator: " "))
        facce.append("f " + (0..<k).map { String(primo + k + $0) }.joined(separator: " "))
        for i in 0..<k {
            let a = primo + i, b = primo + (i + 1) % k
            facce.append("f \(a) \(b) \(b + k) \(a + k)")
        }
    }

    static func stanza(_ s: Stanza, materiali: String) -> OBJ {
        var o = OBJ()
        o.vertici.append("# iAlgae Cam - \(s.nome) - misure in metri")
        o.vertici.append("mtllib \(materiali)")
        let c = s.centro

        for (i, m) in s.muri.enumerated() {
            let sp = m.spessore > 0 ? m.spessore : 0.10
            let n = Geometria.esterno(m, centro: c) * sp
            let h = m.altezza
            let d = m.direzione
            o.gruppo("parete_\(i + 1)", "muro")
            // pezzi pieni, a tutta altezza
            for (a, b) in Geometria.pezzi(m, aperture: s.aperture) {
                o.prisma([a, b, b + n, a + n], da: 0, a: h)
            }
            // sopra e sotto porte e finestre
            for ap in s.aperture where ap.muro == m.id {
                let t = (ap.centro - m.a).scalare(d)
                let t1 = max(0, t - ap.larghezza / 2), t2 = min(m.lunghezza, t + ap.larghezza / 2)
                guard t2 > t1 else { continue }
                let p1 = m.a + d * t1, p2 = m.a + d * t2
                let base = [p1, p2, p2 + n, p1 + n]
                let sotto = ap.tipo == .finestra ? max(0, ap.davanzale) : 0
                let sopra = min(h, sotto + ap.altezza)
                o.prisma(base, da: sopra, a: h)
                if sotto > 0 { o.prisma(base, da: 0, a: sotto) }
                if ap.tipo == .finestra {
                    let v1 = n * 0.45, v2 = n * 0.55
                    o.gruppo("vetro_parete_\(i + 1)", "vetro")
                    o.prisma([p1 + v1, p2 + v1, p2 + v2, p1 + v2], da: sotto, a: sopra)
                    o.gruppo("parete_\(i + 1)", "muro")
                }
            }
        }

        // pilastri a tutta altezza
        for (i, p) in s.elencoPilastri.enumerated() {
            o.gruppo("pilastro_\(i + 1)", "muro")
            o.prisma(p.angoli, da: 0, a: s.altezza)
        }

        // arredi: scatole e tavoli tondi (cilindro a 24 lati)
        for (i, ar) in s.elencoArredi.enumerated() {
            o.gruppo("arredo_\(i + 1)", "arredo")
            if ar.tondo {
                let r = ar.larghezza / 2
                let base = (0..<24).map { k -> Punto in
                    let t = Double(k) / 24 * 2 * Double.pi
                    return Punto(x: ar.centro.x + r * cos(t), y: ar.centro.y + r * sin(t))
                }
                o.prisma(base, da: max(0, ar.altezza - 0.04), a: ar.altezza)
                let gamba = ar.angoli.map { ar.centro + ($0 - ar.centro) * 0.06 }
                o.prisma(gamba, da: 0, a: max(0, ar.altezza - 0.04))
            } else {
                o.prisma(ar.angoli, da: 0, a: ar.altezza)
            }
        }

        // pavimento (solo se le pareti chiudono la stanza)
        let contorno = s.contorno
        if contorno.count >= 3 {
            o.gruppo("pavimento", "pavimento")
            o.prisma(contorno, da: -0.02, a: 0)
        }
        return o
    }
}
