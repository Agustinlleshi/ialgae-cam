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
        case .porta: return L("Porta")
        case .finestra: return L("Finestra")
        case .varco: return L("Passaggio")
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
    /// Come si apre la porta (nil = battente, come l'ha vista la scansione).
    var modo: ModoPorta?
    /// Se la porta si apre verso dentro o verso fuori (nil = dentro).
    var verso: VersoPorta?

    var modoPorta: ModoPorta { modo ?? .battenteSinistra }
    var versoPorta: VersoPorta { verso ?? .dentro }
}

/// Come si apre una porta.
enum ModoPorta: String, Codable, CaseIterable, Identifiable {
    case battenteSinistra, battenteDestra, doppiaAnta, scorrevole, scomparsa, basculante, serranda
    var id: String { rawValue }

    var nome: String {
        switch self {
        case .battenteSinistra: return L("Battente a sinistra")
        case .battenteDestra: return L("Battente a destra")
        case .doppiaAnta: return L("Doppia anta")
        case .scorrevole: return L("Scorrevole")
        case .scomparsa: return L("A scomparsa")
        case .basculante: return L("Basculante")
        case .serranda: return L("Serranda o tapparella")
        }
    }
    var breve: String {
        switch self {
        case .battenteSinistra: return L("anta sx")
        case .battenteDestra: return L("anta dx")
        case .doppiaAnta: return L("doppia anta")
        case .scorrevole: return L("scorrevole")
        case .scomparsa: return L("a scomparsa")
        case .basculante: return L("basculante")
        case .serranda: return L("serranda")
        }
    }
    /// Le porte che girano su un cardine (hanno il verso dentro/fuori).
    var haVerso: Bool { self == .battenteSinistra || self == .battenteDestra || self == .doppiaAnta }
}

enum VersoPorta: String, Codable, CaseIterable, Identifiable {
    case dentro, fuori
    var id: String { rawValue }
    var nome: String { self == .dentro ? L("Verso dentro") : L("Verso fuori") }
}

/// Impianti segnati sul disegno.
enum TipoImpianto: String, Codable, CaseIterable, Identifiable {
    case presa, interruttore, luceSoffitto, luceParete, lavandino, doccia, vasca, wc, lavatrice, acqua, scarico, gas, reteTV
    var id: String { rawValue }

    var nome: String {
        switch self {
        case .presa: return L("Presa")
        case .interruttore: return L("Interruttore")
        case .luceSoffitto: return L("Luce a soffitto")
        case .luceParete: return L("Luce a parete")
        case .lavandino: return L("Lavandino")
        case .doccia: return L("Doccia")
        case .vasca: return L("Vasca")
        case .wc: return L("WC")
        case .lavatrice: return L("Lavatrice")
        case .acqua: return L("Attacco acqua")
        case .scarico: return L("Scarico")
        case .gas: return L("Gas")
        case .reteTV: return L("Rete o TV")
        }
    }
    /// Sigla corta per il DXF e la tabella.
    /// Sigla per il disegno e il DXF: in italiano quelle di sempre, nelle altre lingue dal nome tradotto.
    var sigla: String {
        Lingua.codice == "it" ? siglaItaliana : Lingua.sigla(nome)
    }
    private var siglaItaliana: String {
        switch self {
        case .presa: return "P"
        case .interruttore: return "I"
        case .luceSoffitto: return "LS"
        case .luceParete: return "LP"
        case .lavandino: return "LAV"
        case .doccia: return "DOC"
        case .vasca: return "VAS"
        case .wc: return L("WC")
        case .lavatrice: return "LVT"
        case .acqua: return "H2O"
        case .scarico: return "SC"
        case .gas: return "GAS"
        case .reteTV: return "TV"
        }
    }
    var simbolo: String {
        switch self {
        case .presa: return "bolt.fill"
        case .interruttore: return "switch.2"
        case .luceSoffitto: return "lightbulb.fill"
        case .luceParete: return "lightbulb.led.fill"
        case .lavandino: return "spigot.fill"
        case .doccia: return "shower.fill"
        case .vasca: return "bathtub.fill"
        case .wc: return "toilet.fill"
        case .lavatrice: return "washer.fill"
        case .acqua: return "drop.fill"
        case .scarico: return "arrow.down.to.line"
        case .gas: return "flame.fill"
        case .reteTV: return "tv.fill"
        }
    }
    /// Elettrico (blu) o idraulico e gas (turchese).
    var elettrico: Bool {
        switch self {
        case .presa, .interruttore, .luceSoffitto, .luceParete, .reteTV: return true
        default: return false
        }
    }
    /// Altezza da terra proposta quando si mette a mano (metri).
    var quotaTipica: Double {
        switch self {
        case .presa: return 0.30
        case .interruttore: return 1.10
        case .luceParete: return 1.80
        case .lavandino: return 0.55
        case .lavatrice: return 0.70
        case .acqua: return 0.50
        case .reteTV: return 0.30
        case .gas: return 0.60
        default: return 0
        }
    }
}

struct Impianto: Codable, Identifiable, Hashable {
    var id = UUID()
    var tipo: TipoImpianto
    var punto: Punto
    /// Altezza da terra in metri (per la luce a soffitto: l'altezza del soffitto).
    var quota: Double
}

/// Pilastro: un rettangolo pieno a tutta altezza.
struct Pilastro: Codable, Identifiable, Hashable {
    var id = UUID()
    var centro: Punto
    var larghezza: Double = 0.30
    var profondita: Double = 0.30

    var angoli: [Punto] {
        let a = larghezza / 2, b = profondita / 2
        return [Punto(x: centro.x - a, y: centro.y - b), Punto(x: centro.x + a, y: centro.y - b),
                Punto(x: centro.x + a, y: centro.y + b), Punto(x: centro.x - a, y: centro.y + b)]
    }
}

/// Che cosa è un arredo misurato.
enum TipoArredo: String, Codable, CaseIterable, Identifiable {
    case tavoloTondo, tavolo, divano, armadio, letto, mobile, altro
    var id: String { rawValue }

    var nome: String {
        switch self {
        case .tavoloTondo: return L("Tavolo tondo")
        case .tavolo: return L("Tavolo")
        case .divano: return L("Divano")
        case .armadio: return L("Armadio")
        case .letto: return L("Letto")
        case .mobile: return L("Mobile")
        case .altro: return L("Oggetto")
        }
    }

    var simbolo: String {
        switch self {
        case .tavoloTondo: return "circle"
        case .tavolo: return "table.furniture"
        case .divano: return "sofa"
        case .armadio: return "cabinet"
        case .letto: return "bed.double"
        case .mobile: return "archivebox"
        case .altro: return "shippingbox"
        }
    }

    /// Misure di partenza quando si aggiunge a mano (metri: larghezza, profondità, altezza).
    var misureTipiche: (Double, Double, Double) {
        switch self {
        case .tavoloTondo: return (1.00, 1.00, 0.75)
        case .tavolo: return (1.60, 0.90, 0.75)
        case .divano: return (2.10, 0.95, 0.85)
        case .armadio: return (2.00, 0.60, 2.40)
        case .letto: return (1.60, 2.00, 0.50)
        case .mobile: return (1.20, 0.45, 0.90)
        case .altro: return (0.60, 0.60, 0.60)
        }
    }
}

/// Un arredo nella pianta: tavolo tondo (cerchio) o un oggetto a scatola (rettangolo).
struct Arredo: Codable, Identifiable, Hashable {
    var id = UUID()
    var tipo: TipoArredo
    var centro: Punto
    /// Per il tavolo tondo è il diametro.
    var larghezza: Double
    var profondita: Double
    var altezza: Double
    /// Rotazione in pianta, in gradi.
    var rotazione: Double = 0

    var tondo: Bool { tipo == .tavoloTondo }

    /// I 4 angoli in pianta (per il tondo, il quadrato che lo contiene).
    var angoli: [Punto] {
        let a = larghezza / 2, b = (tondo ? larghezza : profondita) / 2
        let r = rotazione * .pi / 180, c = cos(r), s = sin(r)
        return [(-a, -b), (a, -b), (a, b), (-a, b)].map { q in
            Punto(x: centro.x + q.0 * c - q.1 * s, y: centro.y + q.0 * s + q.1 * c)
        }
    }

    /// "Ø 90 cm" oppure "210 × 95 cm"
    var misure: String {
        tondo ? "Ø \(Formato.cm(larghezza)) cm" : "\(Formato.cm(larghezza)) × \(Formato.cm(profondita)) cm"
    }

    /// Contiene il punto (in metri), con un margine.
    func contiene(_ q: Punto, margine: Double) -> Bool {
        if tondo { return q.distanza(centro) < larghezza / 2 + margine }
        let r = -rotazione * .pi / 180
        let d = q - centro
        let x = d.x * cos(r) - d.y * sin(r), y = d.x * sin(r) + d.y * cos(r)
        return abs(x) < larghezza / 2 + margine && abs(y) < profondita / 2 + margine
    }
}

/// Una cartella di disegni: cliente, indirizzo, piano.
struct Cartella: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var nota: String = ""
    var data = Date()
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
    /// Prese, luci, scarichi... (opzionali, così si leggono anche i disegni vecchi)
    var impianti: [Impianto]?
    var pilastri: [Pilastro]?
    /// La cartella in cui si trova (nil = senza cartella).
    var cartella: UUID?
    /// Tavoli, divani, armadi... misurati con gli Strumenti o aggiunti a mano.
    var arredi: [Arredo]?

    var elencoImpianti: [Impianto] {
        get { impianti ?? [] }
        set { impianti = newValue }
    }
    var elencoPilastri: [Pilastro] {
        get { pilastri ?? [] }
        set { pilastri = newValue }
    }
    var elencoArredi: [Arredo] {
        get { arredi ?? [] }
        set { arredi = newValue }
    }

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
        if p > 0 { cose.append(p == 1 ? L("1 porta") : "\(p) porte") }
        if f > 0 { cose.append(f == 1 ? L("1 finestra") : "\(f) finestre") }
        let i = elencoImpianti.count
        if i > 0 { cose.append(i == 1 ? L("1 impianto") : "\(i) impianti") }
        if !cose.isEmpty { parti.append(cose.joined(separator: ", ")) }
        return parti.joined(separator: " · ")
    }
}

/// I tipi di ambiente tra cui scegliere prima di misurare.
struct Ambiente: Identifiable, Hashable {
    let id: String
    let nome: String
    let icona: String

    static let altro = Ambiente(id: "altro", nome: L("Altro ambiente"), icona: "plus.square.dashed")
    static let tutti: [Ambiente] = [
        Ambiente(id: "camera", nome: L("Camera"), icona: "bed.double"),
        Ambiente(id: "soggiorno", nome: L("Soggiorno"), icona: "sofa"),
        Ambiente(id: "cucina", nome: L("Cucina"), icona: "fork.knife"),
        Ambiente(id: "bagno", nome: L("Bagno"), icona: "shower"),
        Ambiente(id: "capannone", nome: L("Capannone"), icona: "building.2"),
        Ambiente(id: "magazzino", nome: L("Magazzino"), icona: "shippingbox"),
        Ambiente.altro
    ]
}

enum Formato {
    /// 3.354 -> "3,35"
    static func metri(_ v: Double) -> String {
        String(format: "%.2f", v).replacingOccurrences(of: ".", with: Lingua.separatore)
    }
    /// 18.13 -> "18,1"
    static func area(_ v: Double) -> String {
        String(format: "%.1f", v).replacingOccurrences(of: ".", with: Lingua.separatore)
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
    @Published var cartelle: [Cartella] = []

    static var cartella: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var file: URL { Archivio.cartella.appendingPathComponent("stanze.json") }
    private var fileCartelle: URL { Archivio.cartella.appendingPathComponent("cartelle.json") }

    init() {
        carica()
        caricaCartelle()
    }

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

    private func caricaCartelle() {
        guard let dati = try? Data(contentsOf: fileCartelle),
              let elenco = try? JSONDecoder().decode([Cartella].self, from: dati) else { return }
        cartelle = elenco
    }

    private func salvaCartelle() {
        if let dati = try? JSONEncoder().encode(cartelle) {
            try? dati.write(to: fileCartelle, options: .atomic)
        }
    }

    // MARK: Cartelle

    func cartella(_ id: UUID) -> Cartella? { cartelle.first { $0.id == id } }

    func stanze(in cartella: UUID?) -> [Stanza] { stanze.filter { $0.cartella == cartella } }

    @discardableResult
    func nuovaCartella(_ nome: String, nota: String) -> Cartella {
        let c = Cartella(nome: nome, nota: nota)
        cartelle.insert(c, at: 0)
        salvaCartelle()
        return c
    }

    func aggiornaCartella(_ c: Cartella) {
        guard let i = cartelle.firstIndex(where: { $0.id == c.id }) else { return }
        cartelle[i] = c
        salvaCartelle()
    }

    /// Elimina la cartella; i disegni dentro si eliminano o restano "senza cartella".
    func eliminaCartella(_ id: UUID, conDisegni: Bool) {
        for s in stanze where s.cartella == id {
            if conDisegni {
                try? FileManager.default.removeItem(at: Archivio.modello3D(s.id))
            }
        }
        if conDisegni {
            stanze.removeAll { $0.cartella == id }
        } else {
            for i in stanze.indices where stanze[i].cartella == id { stanze[i].cartella = nil }
        }
        cartelle.removeAll { $0.id == id }
        salva()
        salvaCartelle()
    }

    // MARK: Copia di sicurezza

    private struct Copia: Codable {
        var app = "iAlgae Cam"
        var stanze: [Stanza]
        var cartelle: [Cartella]
    }

    func copiaDati() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted]
        // date in millisecondi: la stessa copia si apre anche nella versione online
        e.dateEncodingStrategy = .millisecondsSince1970
        return try e.encode(Copia(stanze: stanze, cartelle: cartelle))
    }

    /// Aggiunge i disegni e le cartelle della copia che non ci sono già. Restituisce quanti disegni ha aggiunto.
    func ripristina(_ dati: Data) -> Int? {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        guard let c = try? d.decode(Copia.self, from: dati), c.app == "iAlgae Cam" else { return nil }
        let cartelleNuove = c.cartelle.filter { n in !cartelle.contains { $0.id == n.id } }
        let stanzeNuove = c.stanze.filter { n in !stanze.contains { $0.id == n.id } }
            .map { s -> Stanza in var x = s; x.haModello3D = false; return x }
        cartelle.append(contentsOf: cartelleNuove)
        stanze.insert(contentsOf: stanzeNuove, at: 0)
        salva()
        salvaCartelle()
        return stanzeNuove.count
    }

    func sposta(_ stanza: UUID, in cartella: UUID?) {
        guard let i = stanze.firstIndex(where: { $0.id == stanza }) else { return }
        stanze[i].cartella = cartella
        salva()
    }

    func stanza(_ id: UUID) -> Stanza? { stanze.first { $0.id == id } }

    /// L("Camera"), e se c'è già "Camera 2", "Camera 3"...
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
