import Foundation

/// Crea i file da mandare: DXF per AutoCAD, CSV per Excel, e il modello 3D (USDZ) se c'è.
enum Esporta {

    static func file(per s: Stanza) throws -> [URL] {
        let cartella = FileManager.default.temporaryDirectory.appendingPathComponent("Misura casa", isDirectory: true)
        try? FileManager.default.removeItem(at: cartella)
        try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let nome = nomeFile(s.nome)

        var elenco: [URL] = []
        let dxf = cartella.appendingPathComponent("\(nome).dxf")
        try datiDXF(s).write(to: dxf, options: .atomic)
        elenco.append(dxf)

        let csv = cartella.appendingPathComponent("\(nome) misure.csv")
        try testoCSV(s).data(using: .utf8)!.write(to: csv, options: .atomic)
        elenco.append(csv)

        let modello = Archivio.modello3D(s.id)
        if s.haModello3D, FileManager.default.fileExists(atPath: modello.path) {
            let copia = cartella.appendingPathComponent("\(nome) 3D.usdz")
            try FileManager.default.copyItem(at: modello, to: copia)
            elenco.append(copia)
        }
        return elenco
    }

    static func nomeFile(_ nome: String) -> String {
        let vietati = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let pulito = nome.components(separatedBy: vietati).joined(separator: "-").trimmingCharacters(in: .whitespaces)
        return pulito.isEmpty ? "Stanza" : pulito
    }

    // MARK: - CSV (si apre con Excel: separatore ; e virgola per i decimali)

    static func testoCSV(_ s: Stanza) -> String {
        var r: [String] = []
        r.append("Stanza;\(s.nome)")
        r.append("Superficie (m²);\(Formato.metri(s.area))")
        r.append("Altezza media (m);\(Formato.metri(s.altezza))")
        r.append("")
        r.append("Elemento;Larghezza (m);Altezza (m);Spessore muro (cm);Davanzale (m)")
        for (i, m) in s.muri.enumerated() {
            let sp = m.spessore > 0 ? Formato.cm(m.spessore) : ""
            r.append("Parete \(i + 1);\(Formato.metri(m.lunghezza));\(Formato.metri(m.altezza));\(sp);")
        }
        var conta: [TipoApertura: Int] = [:]
        for ap in s.aperture {
            conta[ap.tipo, default: 0] += 1
            let sp = (s.muro(di: ap)?.spessore ?? 0) > 0 ? Formato.cm(s.muro(di: ap)!.spessore) : ""
            let dav = ap.tipo == .finestra ? Formato.metri(ap.davanzale) : ""
            r.append("\(ap.tipo.nome) \(conta[ap.tipo]!);\(Formato.metri(ap.larghezza));\(Formato.metri(ap.altezza));\(sp);\(dav)")
        }
        r.append("")
        r.append("Rilievo veloce fatto con il telefono: per un progetto le misure le controlla il tecnico.")
        r.append("iAlgae Misura casa")
        return "\u{FEFF}" + r.joined(separator: "\r\n") + "\r\n"
    }

    // MARK: - DXF (AutoCAD R12, unità metri)

    static func datiDXF(_ s: Stanza) -> Data {
        var d = DXF()
        let c = s.centro

        // Muri: faccia interna e, se misurato, faccia esterna con lo spessore
        // (il muro resta aperto dove ci sono porte, finestre e passaggi)
        for m in s.muri {
            let n = Geometria.esterno(m, centro: c) * m.spessore
            for (p1, p2) in Geometria.pezzi(m, aperture: s.aperture) {
                d.linea(p1, p2, "MURI")
                if m.spessore > 0 {
                    d.linea(p1 + n, p2 + n, "MURI")
                    d.linea(p1, p1 + n, "MURI")
                    d.linea(p2, p2 + n, "MURI")
                }
            }
        }

        // Porte, finestre e passaggi
        for ap in s.aperture {
            let muro = s.muro(di: ap)
            let sp = muro?.spessore ?? 0
            let fuori = Geometria.interno(ap, centro: c) * -1
            let p1 = ap.centro - ap.direzione * (ap.larghezza / 2)
            let p2 = ap.centro + ap.direzione * (ap.larghezza / 2)
            switch ap.tipo {
            case .porta:
                let arco = Geometria.arcoPorta(ap, centro: c)
                let anta = arco.cardine + Geometria.interno(ap, centro: c) * ap.larghezza
                d.linea(arco.cardine, anta, "PORTE")
                d.arco(arco.cardine, raggio: arco.raggio,
                       da: arco.da * 180 / Double.pi, a: arco.a * 180 / Double.pi, "PORTE")
            case .finestra:
                let prof = sp > 0 ? sp : 0.10
                d.linea(p1, p2, "FINESTRE")
                d.linea(p1 + fuori * prof, p2 + fuori * prof, "FINESTRE")
                d.linea(p1 + fuori * (prof * 0.4), p2 + fuori * (prof * 0.4), "FINESTRE")
                d.linea(p1 + fuori * (prof * 0.6), p2 + fuori * (prof * 0.6), "FINESTRE")
                d.linea(p1, p1 + fuori * prof, "FINESTRE")
                d.linea(p2, p2 + fuori * prof, "FINESTRE")
            case .varco:
                d.linea(p1, p1 + fuori * max(sp, 0.10), "PORTE")
                d.linea(p2, p2 + fuori * max(sp, 0.10), "PORTE")
            }
            // misura dell'apertura, scritta dentro la stanza
            let dentro = ap.centro + Geometria.interno(ap, centro: c) * 0.22
            let etichetta = "\(ap.tipo == .finestra ? "F" : "P") \(Formato.cm(ap.larghezza))x\(Formato.cm(ap.altezza))"
            d.testo(etichetta, dentro, altezza: 0.08, rotazione: Geometria.angoloTesto(ap.direzione), "TESTI")
        }

        // Quote dei muri, fuori dalla stanza
        for m in s.muri {
            let n = Geometria.esterno(m, centro: c)
            let dist = m.spessore + 0.40
            let a = m.a + n * dist, b = m.b + n * dist
            d.linea(a, b, "QUOTE")
            d.linea(m.a + n * (m.spessore + 0.05), m.a + n * (dist + 0.08), "QUOTE")
            d.linea(m.b + n * (m.spessore + 0.05), m.b + n * (dist + 0.08), "QUOTE")
            let obliquo = (m.direzione + n).normalizzato * 0.06
            d.linea(a - obliquo, a + obliquo, "QUOTE")
            d.linea(b - obliquo, b + obliquo, "QUOTE")
            d.testo(Formato.metri(m.lunghezza), (a + b) * 0.5 + n * 0.09,
                    altezza: 0.11, rotazione: Geometria.angoloTesto(m.direzione), "QUOTE")
        }

        // Nome della stanza in mezzo
        d.testo(s.nome, c + Punto(x: 0, y: 0.12), altezza: 0.20, rotazione: 0, "TESTI")
        d.testo("\(Formato.area(s.area)) m² · h \(Formato.metri(s.altezza))", c - Punto(x: 0, y: 0.14),
                altezza: 0.11, rotazione: 0, "TESTI")

        // Cartiglio sotto il disegno
        let tutti = s.muri.flatMap { [$0.a, $0.b] }
        let minX = tutti.map(\.x).min() ?? 0
        let minY = tutti.map(\.y).min() ?? 0
        let df = DateFormatter()
        df.locale = Locale(identifier: "it_IT")
        df.dateFormat = "d MMMM yyyy"
        d.testoSinistra("iAlgae Misura casa - \(s.nome) - rilievo del \(df.string(from: s.data)) - misure in metri",
                        Punto(x: minX, y: minY - 1.2), altezza: 0.12, "TESTI")
        d.testoSinistra("Rilievo veloce fatto con il telefono: per un progetto le misure le controlla il tecnico.",
                        Punto(x: minX, y: minY - 1.42), altezza: 0.08, "TESTI")

        return d.dati()
    }
}

/// Scrittore DXF minimo (formato R12, il più compatibile: AutoCAD, BricsCAD, LibreCAD, DraftSight).
struct DXF {
    private var entita: [String] = []

    private mutating func g(_ codice: Int, _ valore: String) {
        entita.append(String(codice))
        entita.append(valore)
    }
    private mutating func n(_ codice: Int, _ v: Double) {
        g(codice, String(format: "%.4f", v))
    }

    mutating func linea(_ a: Punto, _ b: Punto, _ layer: String) {
        g(0, "LINE"); g(8, layer)
        n(10, a.x); n(20, a.y); n(30, 0)
        n(11, b.x); n(21, b.y); n(31, 0)
    }

    /// Angoli in gradi, in senso antiorario.
    mutating func arco(_ c: Punto, raggio: Double, da: Double, a: Double, _ layer: String) {
        g(0, "ARC"); g(8, layer)
        n(10, c.x); n(20, c.y); n(30, 0)
        n(40, raggio); n(50, da); n(51, a)
    }

    /// Testo centrato sul punto.
    mutating func testo(_ t: String, _ p: Punto, altezza: Double, rotazione: Double, _ layer: String) {
        g(0, "TEXT"); g(8, layer)
        n(10, p.x); n(20, p.y); n(30, 0)
        n(40, altezza); g(1, t); n(50, rotazione)
        g(72, "1"); g(73, "2")
        n(11, p.x); n(21, p.y); n(31, 0)
    }

    /// Testo allineato a sinistra.
    mutating func testoSinistra(_ t: String, _ p: Punto, altezza: Double, _ layer: String) {
        g(0, "TEXT"); g(8, layer)
        n(10, p.x); n(20, p.y); n(30, 0)
        n(40, altezza); g(1, t)
    }

    func dati() -> Data {
        var r: [String] = []
        func w(_ c: Int, _ v: String) { r.append(String(c)); r.append(v) }
        // intestazione
        w(0, "SECTION"); w(2, "HEADER")
        w(9, "$ACADVER"); w(1, "AC1009")
        w(9, "$DWGCODEPAGE"); w(3, "ANSI_1252")
        w(9, "$INSUNITS"); w(70, "6")
        w(0, "ENDSEC")
        // tipi di linea e layer
        w(0, "SECTION"); w(2, "TABLES")
        w(0, "TABLE"); w(2, "LTYPE"); w(70, "1")
        w(0, "LTYPE"); w(2, "CONTINUOUS"); w(70, "0"); w(3, "Solid line"); w(72, "65"); w(73, "0"); w(40, "0.0")
        w(0, "ENDTAB")
        let layer: [(String, Int)] = [("MURI", 7), ("PORTE", 5), ("FINESTRE", 4), ("QUOTE", 1), ("TESTI", 7)]
        w(0, "TABLE"); w(2, "LAYER"); w(70, String(layer.count))
        for (nome, colore) in layer {
            w(0, "LAYER"); w(2, nome); w(70, "0"); w(62, String(colore)); w(6, "CONTINUOUS")
        }
        w(0, "ENDTAB")
        w(0, "ENDSEC")
        // disegno
        w(0, "SECTION"); w(2, "ENTITIES")
        r.append(contentsOf: entita)
        w(0, "ENDSEC")
        w(0, "EOF")
        let testo = r.joined(separator: "\r\n") + "\r\n"
        return testo.data(using: .windowsCP1252, allowLossyConversion: true) ?? Data(testo.utf8)
    }
}
