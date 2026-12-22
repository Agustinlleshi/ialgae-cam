import Foundation

/// Un punto della pianta, in metri. x verso destra, y verso l'alto (come in AutoCAD).
struct Punto: Codable, Hashable {
    var x: Double
    var y: Double

    static func + (l: Punto, r: Punto) -> Punto { Punto(x: l.x + r.x, y: l.y + r.y) }
    static func - (l: Punto, r: Punto) -> Punto { Punto(x: l.x - r.x, y: l.y - r.y) }
    static func * (l: Punto, k: Double) -> Punto { Punto(x: l.x * k, y: l.y * k) }

    var lunghezza: Double { (x * x + y * y).squareRoot() }
    var normalizzato: Punto {
        let l = lunghezza
        return l > 0.000001 ? Punto(x: x / l, y: y / l) : Punto(x: 1, y: 0)
    }
    /// Ruotato di 90° a sinistra.
    var perpendicolare: Punto { Punto(x: -y, y: x) }
    func scalare(_ o: Punto) -> Double { x * o.x + y * o.y }
    func distanza(_ o: Punto) -> Double { (self - o).lunghezza }
    /// Angolo in radianti (0 = verso destra, senso antiorario).
    var angolo: Double { atan2(y, x) }
}

/// Una parete: la linea è la faccia interna del muro (quella che vede il telefono).
struct Muro: Codable, Identifiable, Hashable {
    var id = UUID()
    var a: Punto
    var b: Punto
    var altezza: Double
    /// Spessore del muro in metri (0 = non misurato). Si misura sulla spalletta della porta.
    var spessore: Double = 0

    var lunghezza: Double { a.distanza(b) }
    var direzione: Punto { (b - a).normalizzato }
    var medio: Punto { (a + b) * 0.5 }
}

enum TipoApertura: String, Codable {
    case porta, finestra, varco

    var nome: String {
        switch self {
        case .porta: return "Porta"
        case .finestra: return "Finestra"
        case .varco: return "Passaggio"
        }
    }
}

/// Porta, finestra o passaggio senza porta.
struct Apertura: Codable, Identifiable, Hashable {
    var id = UUID()
    var tipo: TipoApertura
    var centro: Punto
    /// Direzione lungo il muro (lunghezza 1).
    var direzione: Punto
    var larghezza: Double
    var altezza: Double
    /// Altezza da terra del bordo basso (per le finestre).
    var davanzale: Double = 0
    /// Il muro in cui si trova.
    var muro: UUID?
}

struct Stanza: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var data = Date()
    var muri: [Muro]
    var aperture: [Apertura]
    var haModello3D = false
    /// Icona dell'ambiente (simbolo di sistema), scelta in "Cosa misuri?".
    var icona: String?

    var altezza: Double {
        guard !muri.isEmpty else { return 0 }
        return muri.map(\.altezza).reduce(0, +) / Double(muri.count)
    }
    var contorno: [Punto] { Geometria.contorno(muri) }
    var area: Double { Geometria.area(contorno) }
    var centro: Punto { Geometria.centro(contorno.isEmpty ? muri.flatMap { [$0.a, $0.b] } : contorno) }
    var porte: [Apertura] { aperture.filter { $0.tipo == .porta } }
    var finestre: [Apertura] { aperture.filter { $0.tipo == .finestra } }

    func muro(di apertura: Apertura) -> Muro? {
        guard let id = apertura.muro else { return nil }
        return muri.first { $0.id == id }
    }

    /// Riga corta per l'elenco: "18,1 m² · h 2,75 · 1 porta, 1 finestra"
    var riassunto: String {
        var parti = ["\(Formato.area(area)) m²", "h \(Formato.metri(altezza))"]
        var cose: [String] = []
        let p = porte.count, f = finestre.count
        if p > 0 { cose.append(p == 1 ? "1 porta" : "\(p) porte") }
        if f > 0 { cose.append(f == 1 ? "1 finestra" : "\(f) finestre") }
        if !cose.isEmpty { parti.append(cose.joined(separator: ", ")) }
        return parti.joined(separator: " · ")
    }
}

/// I tipi di ambiente tra cui scegliere prima di misurare.
struct Ambiente: Identifiable, Hashable {
    let id: String
    let nome: String
    let icona: String

    static let altro = Ambiente(id: "altro", nome: "Altro ambiente", icona: "plus.square.dashed")
    static let tutti: [Ambiente] = [
        Ambiente(id: "camera", nome: "Camera", icona: "bed.double"),
        Ambiente(id: "soggiorno", nome: "Soggiorno", icona: "sofa"),
        Ambiente(id: "cucina", nome: "Cucina", icona: "fork.knife"),
        Ambiente(id: "bagno", nome: "Bagno", icona: "shower"),
        Ambiente(id: "capannone", nome: "Capannone", icona: "building.2"),
        Ambiente(id: "magazzino", nome: "Magazzino", icona: "shippingbox"),
        Ambiente.altro
    ]
}

enum Formato {
    /// 3.354 -> "3,35"
    static func metri(_ v: Double) -> String {
        String(format: "%.2f", v).replacingOccurrences(of: ".", with: ",")
    }
    /// 18.13 -> "18,1"
    static func area(_ v: Double) -> String {
        String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
    /// 0.301 -> "30"
    static func cm(_ v: Double) -> String { String(Int((v * 100).rounded())) }

    /// Legge un numero scritto all'italiana ("2,75" o "2.75").
    static func numero(_ testo: String) -> Double? {
        Double(testo.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }
}

/// Le stanze salvate sul telefono (Documenti/stanze.json).
final class Archivio: ObservableObject {
    @Published var stanze: [Stanza] = []

    static var cartella: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var file: URL { Archivio.cartella.appendingPathComponent("stanze.json") }

    init() { carica() }

    static func modello3D(_ id: UUID) -> URL {
        cartella.appendingPathComponent("\(id.uuidString).usdz")
    }

    func carica() {
        guard let dati = try? Data(contentsOf: file),
              let elenco = try? JSONDecoder().decode([Stanza].self, from: dati) else { return }
        stanze = elenco
    }

    func salva() {
        if let dati = try? JSONEncoder().encode(stanze) {
            try? dati.write(to: file, options: .atomic)
        }
    }

    func stanza(_ id: UUID) -> Stanza? { stanze.first { $0.id == id } }

    /// "Camera", e se c'è già "Camera 2", "Camera 3"...
    func nomeLibero(_ base: String) -> String {
        let usati = Set(stanze.map(\.nome))
        if !usati.contains(base) { return base }
        var n = 2
        while usati.contains("\(base) \(n)") { n += 1 }
        return "\(base) \(n)"
    }

    func aggiungi(_ s: Stanza) {
        stanze.insert(s, at: 0)
        salva()
    }

    func aggiorna(_ s: Stanza) {
        guard let i = stanze.firstIndex(where: { $0.id == s.id }) else { return }
        stanze[i] = s
        salva()
    }

    func elimina(_ id: UUID) {
        try? FileManager.default.removeItem(at: Archivio.modello3D(id))
        stanze.removeAll { $0.id == id }
        salva()
    }
}
