import Foundation
import SwiftUI

/// I formati che l'utente può scegliere quando esporta.
enum TipoFile: String, CaseIterable, Identifiable {
    case pdf, dxf, modello3D, excel
    var id: String { rawValue }

    var sigla: String {
        switch self {
        case .pdf: return "PDF"
        case .dxf: return "DXF"
        case .modello3D: return "3D"
        case .excel: return "XLS"
        }
    }
    var titolo: String {
        switch self {
        case .pdf: return L("PDF da stampare")
        case .dxf: return L("Disegno CAD")
        case .modello3D: return L("Modello 3D")
        case .excel: return L("Tabella Excel")
        }
    }
    var spiegazione: String {
        switch self {
        case .pdf: return L("Pianta con le quote e tabella delle misure")
        case .dxf: return L("Si apre in AutoCAD, BricsCAD, ArchiCAD")
        case .modello3D: return L("OBJ per il PC, USDZ per iPhone e Mac")
        case .excel: return L("Tutte le misure, una riga per elemento")
        }
    }
    var colore: Color {
        switch self {
        case .pdf: return Stile.blu
        case .dxf: return Stile.bluScuro
        case .modello3D: return Color(esadecimale: 0x64C3CF)
        case .excel: return Stile.navy
        }
    }
}

/// Crea i file da mandare: PDF, DXF per AutoCAD, CSV per Excel e il modello 3D (OBJ e, se c'è la scansione, USDZ).
/// I file restano nella cartella "Esportazioni" dell'app (si vede anche nell'app File),
/// così iOS non li cancella mentre Mail o WhatsApp li stanno allegando.
enum Esporta {

    static func cartella(per s: Stanza) -> URL {
        Archivio.cartella
            .appendingPathComponent("Esportazioni", isDirectory: true)
            .appendingPathComponent(nomeFile(s.nome), isDirectory: true)
    }

    @MainActor
    static func file(per s: Stanza, tipi: Set<TipoFile>) throws -> [URL] {
        let fm = FileManager.default
        let dir = cartella(per: s)
        try? fm.removeItem(at: dir)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let nome = nomeFile(s.nome)
        var elenco: [URL] = []

        if tipi.contains(.pdf) {
            let url = dir.appendingPathComponent("\(nome).pdf")
            try creaPDF(s, in: url)
            elenco.append(url)
        }
        if tipi.contains(.dxf) {
            let url = dir.appendingPathComponent("\(nome).dxf")
            try datiDXF(s).write(to: url, options: .atomic)
            elenco.append(url)
        }
        if tipi.contains(.excel) {
            let url = dir.appendingPathComponent("\(nome) \(L("misure")).csv")
            try testoCSV(s).data(using: .utf8)!.write(to: url, options: .atomic)
            elenco.append(url)
        }
        if tipi.contains(.modello3D) {
            // OBJ + MTL: nomi senza spazi, perché alcuni programmi 3D non li leggono
            let base = nome.replacingOccurrences(of: " ", with: "_") + "_3D"
            let obj = dir.appendingPathComponent("\(base).obj")
            let mtl = dir.appendingPathComponent("\(base).mtl")
            let modello = OBJ.stanza(s, materiali: "\(base).mtl")
            try modello.obj.data(using: .utf8)!.write(to: obj, options: .atomic)
            try OBJ.materiali.data(using: .utf8)!.write(to: mtl, options: .atomic)
            elenco += [obj, mtl]

            let scansione = Archivio.modello3D(s.id)
            if s.haModello3D, fm.fileExists(atPath: scansione.path) {
                let copia = dir.appendingPathComponent("\(nome) 3D.usdz")
                try fm.copyItem(at: scansione, to: copia)
                elenco.append(copia)
            }
        }
        return elenco
    }

    /// Tutti i formati in un solo file ZIP: un solo allegato, passa sempre per mail.
    @MainActor
    static func zip(per s: Stanza) throws -> URL {
        _ = try file(per: s, tipi: Set(TipoFile.allCases))
        let dir = cartella(per: s)
        let destinazione = dir.deletingLastPathComponent().appendingPathComponent("\(nomeFile(s.nome)).zip")
        try? FileManager.default.removeItem(at: destinazione)

        var erroreLettura: NSError?
        var erroreCopia: Error?
        NSFileCoordinator().coordinate(readingItemAt: dir, options: .forUploading, error: &erroreLettura) { zipTemporaneo in
            do { try FileManager.default.copyItem(at: zipTemporaneo, to: destinazione) } catch { erroreCopia = error }
        }
        if let e = erroreLettura { throw e }
        if let e = erroreCopia { throw e }
        return destinazione
    }

    // MARK: - PDF (un foglio A4)

    @MainActor
    static func creaPDF(_ s: Stanza, in url: URL) throws {
        let renderer = ImageRenderer(content: FoglioPDF(stanza: s))
        var riuscito = false
        renderer.render { size, disegna in
            var box = CGRect(origin: .zero, size: size)
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, [
                kCGPDFContextTitle as String: s.nome,
                kCGPDFContextCreator as String: "iAlgae Cam"
            ] as CFDictionary) else { return }
            ctx.beginPDFPage(nil)
            disegna(ctx)
            ctx.endPDFPage()
            ctx.closePDF()
            riuscito = true
        }
        if !riuscito { throw CocoaError(.fileWriteUnknown) }
    }

    static func nomeFile(_ nome: String) -> String {
        let vietati = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let pulito = nome.components(separatedBy: vietati).joined(separator: "-").trimmingCharacters(in: .whitespaces)
        return pulito.isEmpty ? L("Stanza") : pulito
    }

    // MARK: - CSV (si apre con Excel: separatore ; e virgola per i decimali)

    static func testoCSV(_ s: Stanza) -> String {
        var r: [String] = []
        r.append("\(L("Stanza"));\(s.nome)")
        r.append("\(L("Superficie (m²)"));\(Formato.metri(s.area))")
        r.append("\(L("Altezza media (m)"));\(Formato.metri(s.altezza))")
        r.append("")
        r.append([L("Elemento"), L("Larghezza (m)"), L("Altezza (m)"), L("Spessore muro") + " (cm)", L("Davanzale (m)")].joined(separator: ";"))
        for (i, m) in s.muri.enumerated() {
            let sp = m.spessore > 0 ? Formato.cm(m.spessore) : ""
            r.append("\(L("Parete {n}", ["n": i + 1]));\(Formato.metri(m.lunghezza));\(Formato.metri(m.altezza));\(sp);")
        }
        var conta: [TipoApertura: Int] = [:]
        for ap in s.aperture {
            conta[ap.tipo, default: 0] += 1
            let sp = (s.muro(di: ap)?.spessore ?? 0) > 0 ? Formato.cm(s.muro(di: ap)!.spessore) : ""
            let dav = ap.tipo == .finestra ? Formato.metri(ap.davanzale) : ""
            r.append("\(ap.tipo.nome) \(conta[ap.tipo]!);\(Formato.metri(ap.larghezza));\(Formato.metri(ap.altezza));\(sp);\(dav)")
        }
        for (i, p) in s.elencoPilastri.enumerated() {
            r.append("\(L("Pilastro")) \(i + 1);\(Formato.metri(p.larghezza));\(Formato.metri(s.altezza));;")
        }
        for ar in s.elencoArredi {
            r.append("\(ar.tipo.nome);\(Formato.metri(ar.larghezza));\(Formato.metri(ar.altezza));;")
        }
        if !s.elencoImpianti.isEmpty {
            r.append("")
            r.append("\(L("Impianto"));X (m);Y (m);\(L("Altezza da terra (m)"));")
            for imp in s.elencoImpianti {
                r.append("\(imp.tipo.nome);\(Formato.metri(imp.punto.x));\(Formato.metri(imp.punto.y));\(Formato.metri(imp.quota));")
            }
        }
        r.append("")
        r.append(L("Rilievo veloce fatto con il telefono: per un progetto le misure le controlla il tecnico."))
        r.append("iAlgae Cam")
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
                let simbolo = Geometria.simboloPorta(ap, centro: c)
                for (a, b) in simbolo.linee { d.linea(a, b, "PORTE") }
                for (cc, r, da, a) in simbolo.archi {
                    d.arco(cc, raggio: r, da: da * 180 / Double.pi, a: a * 180 / Double.pi, "PORTE")
                }
                // tratteggio fatto a pezzetti (R12 senza tipi di linea speciali)
                for (a, b) in simbolo.tratteggi {
                    let l = a.distanza(b)
                    let dir = (b - a).normalizzato
                    var t = 0.0
                    while t < l {
                        d.linea(a + dir * t, a + dir * min(l, t + 0.06), "PORTE")
                        t += 0.10
                    }
                }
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
            var etichetta = "\(ap.tipo == .finestra ? "F" : "P") \(Formato.cm(ap.larghezza))x\(Formato.cm(ap.altezza))"
            if ap.tipo == .porta, ap.modo != nil { etichetta += " \(ap.modoPorta.breve)" }
            d.testo(etichetta, dentro, altezza: 0.08, rotazione: Geometria.angoloTesto(ap.direzione), "TESTI")
        }

        // Pilastri: rettangolo con la croce
        for p in s.elencoPilastri {
            let v = p.angoli
            for i in 0..<4 { d.linea(v[i], v[(i + 1) % 4], "PILASTRI") }
            d.linea(v[0], v[2], "PILASTRI")
            d.linea(v[1], v[3], "PILASTRI")
        }

        // Arredi: cerchio o rettangolo, con le misure
        for ar in s.elencoArredi {
            if ar.tondo {
                d.cerchio(ar.centro, raggio: ar.larghezza / 2, "ARREDI")
            } else {
                let v = ar.angoli
                for i in 0..<4 { d.linea(v[i], v[(i + 1) % 4], "ARREDI") }
            }
            let nota = ar.tondo ? "D\(Formato.cm(ar.larghezza)) h\(Formato.cm(ar.altezza))"
                : "\(Formato.cm(ar.larghezza))x\(Formato.cm(ar.profondita)) h\(Formato.cm(ar.altezza))"
            d.testo(nota, ar.centro, altezza: 0.07, rotazione: 0, "ARREDI")
        }

        // Impianti: cerchio con la sigla e l'altezza da terra
        for imp in s.elencoImpianti {
            d.cerchio(imp.punto, raggio: 0.09, "IMPIANTI")
            if imp.tipo == .luceSoffitto || imp.tipo == .luceParete {
                let k = 0.09 * 0.7071
                d.linea(imp.punto + Punto(x: -k, y: -k), imp.punto + Punto(x: k, y: k), "IMPIANTI")
                d.linea(imp.punto + Punto(x: -k, y: k), imp.punto + Punto(x: k, y: -k), "IMPIANTI")
            }
            let nota = imp.tipo == .luceSoffitto ? imp.tipo.sigla : "\(imp.tipo.sigla) h\(Formato.cm(imp.quota))"
            d.testoSinistra(nota, imp.punto + Punto(x: 0.12, y: -0.04), altezza: 0.07, "IMPIANTI")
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
        d.testoSinistra("iAlgae Cam - \(s.nome) - \(L("Rilievo del {data}", ["data": df.string(from: s.data)])) - \(L("misure in metri"))",
                        Punto(x: minX, y: minY - 1.2), altezza: 0.12, "TESTI")
        d.testoSinistra(L("Rilievo veloce fatto con il telefono: per un progetto le misure le controlla il tecnico."),
                        Punto(x: minX, y: minY - 1.42), altezza: 0.08, "TESTI")
        for (i, riga) in Preferenze.righe.enumerated() {
            d.testoSinistra(i == 0 ? L("Rilevato da") + ": " + riga : riga,
                            Punto(x: minX, y: minY - 1.64 - Double(i) * 0.16), altezza: 0.09, "TESTI")
        }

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
    mutating func cerchio(_ c: Punto, raggio: Double, _ layer: String) {
        g(0, "CIRCLE"); g(8, layer)
        n(10, c.x); n(20, c.y); n(30, 0)
        n(40, raggio)
    }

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
        w(9, "$DWGCODEPAGE"); w(3, Lingua.dxf1250 ? "ANSI_1250" : "ANSI_1252")
        w(9, "$INSUNITS"); w(70, "6")
        w(0, "ENDSEC")
        // tipi di linea e layer
        w(0, "SECTION"); w(2, "TABLES")
        w(0, "TABLE"); w(2, "LTYPE"); w(70, "1")
        w(0, "LTYPE"); w(2, "CONTINUOUS"); w(70, "0"); w(3, "Solid line"); w(72, "65"); w(73, "0"); w(40, "0.0")
        w(0, "ENDTAB")
        let layer: [(String, Int)] = [("MURI", 7), ("PORTE", 5), ("FINESTRE", 4), ("QUOTE", 1), ("TESTI", 7),
                                        ("PILASTRI", 8), ("IMPIANTI", 6), ("ARREDI", 3)]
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
        return testo.data(using: Lingua.dxf1250 ? .windowsCP1250 : .windowsCP1252, allowLossyConversion: true) ?? Data(testo.utf8)
    }
}
