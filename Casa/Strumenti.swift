import SwiftUI
import ARKit
import SceneKit

// MARK: - Gli strumenti

/// Gli strumenti di misura con la fotocamera.
enum Strumento: String, CaseIterable, Identifiable {
    case distanza, altezza, tavoloTondo, oggetto, angolo
    var id: String { rawValue }

    var nome: String {
        switch self {
        case .distanza: return L("Distanza")
        case .altezza: return L("Altezza")
        case .tavoloTondo: return L("Tavolo tondo")
        case .oggetto: return L("Oggetto 3D")
        case .angolo: return L("Angolo")
        }
    }

    var descrizione: String {
        switch self {
        case .distanza: return L("Da punto a punto, anche in catena")
        case .altezza: return L("Persone, mobili, soffitti")
        case .tavoloTondo: return L("Cerchi: 3 tocchi sul bordo")
        case .oggetto: return L("Divani, armadi, scatole: misure e volume")
        case .angolo: return L("Gradi tra due muri o due lati")
        }
    }

    var simbolo: String {
        switch self {
        case .distanza: return "arrow.up.left.and.arrow.down.right"
        case .altezza: return "arrow.up.and.down"
        case .tavoloTondo: return "circle.circle"
        case .oggetto: return "cube"
        case .angolo: return "angle"
        }
    }

    var nuovo: Bool { self == .tavoloTondo || self == .oggetto || self == .angolo }

    /// Cosa fare al passo n (n = punti già segnati).
    func passo(_ n: Int, chiedePavimento: Bool) -> String {
        switch self {
        case .distanza:
            return n == 0 ? L("Punta il cerchio sul primo punto e tocca Segna.")
                : L("Punta il punto successivo e tocca Segna. Puoi continuare in catena.")
        case .altezza:
            return n == 0 ? L("Punta la base, per terra, e tocca Segna.")
                : L("Ora punta la cima (la testa, il bordo del mobile, il soffitto) e tocca Segna.")
        case .tavoloTondo:
            return L("Tocca 3 punti sul bordo del tavolo, lontani tra loro. Punto {n} di 3.", ["n": n + 1])
        case .oggetto:
            if n < 3 {
                return [L("Segna un angolo in alto dell'oggetto."),
                        L("Segna l'angolo in alto accanto, lungo il lato più lungo."),
                        L("Segna il terzo angolo in alto, sul lato corto.")][n]
            }
            return chiedePavimento ? L("Non trovo il pavimento: segna un punto per terra accanto all'oggetto.") : ""
        case .angolo:
            return [L("Segna un punto sul primo lato."),
                    L("Segna il vertice, dove i due lati si incontrano."),
                    L("Segna un punto sul secondo lato.")][min(n, 2)]
        }
    }
}

// MARK: - Elenco degli strumenti

struct StrumentiView: View {
    @EnvironmentObject private var archivio: Archivio
    @State private var aperto: Strumento?
    private var colonne: [GridItem] { [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("Strumenti di misura"))
                    .font(Stile.carattere(30, .forte))
                    .foregroundColor(Stile.navy)
                    .padding(.top, 12)
                Text(L("Tavoli e oggetti misurati possono finire nel disegno, nel PDF, nel DXF e nel 3D."))
                    .font(Stile.carattere(15))
                    .foregroundColor(Stile.grigioTesto)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
                LazyVGrid(columns: colonne, spacing: 10) {
                    ForEach(Strumento.allCases) { s in
                        Button { aperto = s } label: { tessera(s) }
                            .buttonStyle(.plain)
                    }
                }
                Text(ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
                     ? L("Il tuo iPhone ha il LiDAR: le misure sono più precise.")
                     : L("Senza LiDAR le misure sono meno precise: avvicinati e muovi piano il telefono."))
                    .font(Stile.carattere(12))
                    .foregroundColor(Stile.grigioTesto)
                    .padding(.top, 14)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 30)
        }
        .background(Color.white)
        .fullScreenCover(item: $aperto) { s in MisuraARView(strumento: s).environmentObject(archivio) }
    }

    private func tessera(_ s: Strumento) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Image(systemName: s.simbolo)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(Stile.blu)
                Spacer()
                if s.nuovo {
                    Text(L("Nuovo"))
                        .font(Stile.carattere(11, .forte))
                        .foregroundColor(Stile.arancio)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color(esadecimale: 0xFDF0E3)))
                }
            }
            Text(s.nome)
                .font(Stile.carattere(16, .forte))
                .foregroundColor(Stile.navy)
                .padding(.top, 6)
            Text(s.descrizione)
                .font(Stile.carattere(12.5))
                .foregroundColor(Stile.grigioTesto)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Stile.bordo, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

// MARK: - Schermata con la fotocamera

struct MisuraARView: View {
    let strumento: Strumento
    @Environment(\.dismiss) private var chiudi
    @EnvironmentObject private var archivio: Archivio
    @StateObject private var c = ControlloMisura()
    @State private var tipo: TipoArredo = .divano
    @State private var sceltaStanza = false
    @State private var foto: FotoQuotata?
    @State private var messaggio: String?

    var body: some View {
        ZStack {
            VistaMisura(vista: c.vista).ignoresSafeArea()

            if !c.finito {
                Circle()
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: 34, height: 34)
                    .overlay(Circle().fill(Color.white).frame(width: 5, height: 5))
                    .shadow(color: .black.opacity(0.35), radius: 3)
                if let t = c.testoVivo {
                    Text(t)
                        .font(Stile.carattere(17, .forte))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Capsule().fill(Stile.blu))
                        .offset(y: -46)
                }
            }

            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    BottoneTondo(simbolo: "xmark") { chiudi() }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strumento.nome).font(Stile.carattere(15, .medio))
                        Text(c.avviso ?? (c.finito ? L("Fatto. Puoi ricominciare o salvare la misura.")
                                          : strumento.passo(c.punti.count, chiedePavimento: c.chiedePavimento)))
                            .font(Stile.carattere(13))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Stile.navy.opacity(0.78)))
                }
                Spacer()
                if c.finito, let r = c.risultato {
                    foglioRisultato(r)
                } else {
                    HStack(spacing: 10) {
                        Button(L("Indietro")) { c.togliUltimo() }
                            .buttonStyle(BottoneGrigio())
                            .frame(maxWidth: 130)
                            .disabled(c.punti.isEmpty)
                        Button(L("Segna")) { c.segna() }
                            .buttonStyle(BottoneBlu())
                    }
                    if strumento == .distanza && c.punti.count >= 2 {
                        Button(L("Fine")) { c.chiudiCatena() }
                            .buttonStyle(BottoneGrigio())
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .onAppear {
            c.strumento = strumento
            c.avvia()
        }
        .onDisappear { c.ferma() }
        .sheet(isPresented: $sceltaStanza) { sceltaDisegno }
        .sheet(item: $foto) { f in
            Condividi(elementi: [f.immagine])
        }
        .alert(messaggio ?? "", isPresented: Binding(get: { messaggio != nil }, set: { if !$0 { messaggio = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: Risultato

    private func foglioRisultato(_ r: Risultato) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(strumento == .oggetto ? tipo.nome : strumento.nome)
                .font(Stile.carattere(19, .forte))
                .foregroundColor(Stile.navy)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(r.valori.indices, id: \.self) { i in Riquadro(titolo: r.valori[i].0, valore: r.valori[i].1) }
            }
            if let passa = r.passa {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Passa dalla porta di {n} cm?", ["n": Formato.cm(Preferenze.portaLarghezza)]))
                        .font(Stile.carattere(12)).foregroundColor(Stile.grigioTesto)
                    Text(passa.0)
                        .font(Stile.carattere(15, .forte))
                        .foregroundColor(passa.1 ? Color(esadecimale: 0x1A8A5A) : Stile.arancio)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 14).fill(Stile.grigioSfondo))
            }
            Text(L("Precisione circa {n}", ["n": r.precisione]))
                .font(Stile.carattere(12))
                .foregroundColor(Stile.grigioTesto)
            if strumento == .oggetto {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(TipoArredo.allCases.filter { $0 != .tavoloTondo }) { t in
                            Button { tipo = t } label: {
                                Text(t.nome)
                                    .font(Stile.carattere(13, .medio))
                                    .foregroundColor(tipo == t ? .white : Stile.navy)
                                    .padding(.horizontal, 12).frame(height: 32)
                                    .background(Capsule().fill(tipo == t ? Stile.navy : Stile.grigioBottone))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                Button(L("Ricomincia")) { c.azzera() }
                    .buttonStyle(BottoneGrigio())
                Button {
                    foto = FotoQuotata(immagine: c.vista.snapshot())
                } label: {
                    Label(L("Foto quotata"), systemImage: "camera")
                }
                .buttonStyle(BottoneGrigio())
            }
            if r.arredo != nil {
                Button(L("Metti in un disegno")) {
                    if archivio.stanze.isEmpty {
                        messaggio = L("Non hai ancora disegni: prima misura o scrivi una stanza.")
                    } else {
                        sceltaStanza = true
                    }
                }
                .buttonStyle(BottoneBlu())
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color.white))
    }

    private var sceltaDisegno: some View {
        NavigationStack {
            List(archivio.stanze) { s in
                Button {
                    metti(in: s)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: s.icona ?? "square.dashed")
                            .foregroundColor(Stile.blu)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.nome).font(Stile.carattere(16, .medio)).foregroundColor(Stile.navy)
                            Text(s.riassunto).font(Stile.carattere(12)).foregroundColor(Stile.grigioTesto)
                        }
                    }
                }
            }
            .navigationTitle(L("In quale disegno?"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Annulla")) { sceltaStanza = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func metti(in stanza: Stanza) {
        guard var a = c.risultato?.arredo else { return }
        if strumento == .oggetto { a.tipo = tipo }
        var s = stanza
        // vicino al centro, ma non sopra il nome della stanza; ogni arredo nuovo un po' più in là
        let n = Double(s.elencoArredi.count)
        a.centro = s.centro + Punto(x: 0.35 * n, y: -(0.45 + a.profondita / 2) - 0.25 * n)
        s.elencoArredi.append(a)
        archivio.aggiorna(s)
        sceltaStanza = false
        let testo = L("Aggiunto a {nome}. Puoi spostarlo da Modifica disegno e misure.", ["nome": s.nome])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { messaggio = testo }
    }
}

struct FotoQuotata: Identifiable {
    let id = UUID()
    let immagine: UIImage
}

struct VistaMisura: UIViewRepresentable {
    let vista: ARSCNView
    func makeUIView(context: Context) -> ARSCNView { vista }
    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

// MARK: - Risultato di una misura

struct Risultato {
    /// (nome, valore) da mostrare nei riquadri
    var valori: [(String, String)]
    var precisione: String
    /// Testo e "sì/no" per la domanda "Passa dalla porta?"
    var passa: (String, Bool)?
    /// L'arredo da mettere nel disegno (tavolo tondo e oggetto 3D).
    var arredo: Arredo?
}

// MARK: - Il motore: punti nello spazio e calcoli

@MainActor
final class ControlloMisura: ObservableObject {
    let vista = ARSCNView(frame: .zero)
    var strumento: Strumento = .distanza

    @Published var punti: [simd_float3] = []
    @Published var avviso: String?
    @Published var testoVivo: String?
    @Published var finito = false
    @Published var chiedePavimento = false
    @Published var risultato: Risultato?

    private var nodi: [SCNNode] = []
    private var nodoVivo: SCNNode?
    private var orologio: Timer?
    private var avviata = false
    private let lidar = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)

    private static let blu = UIColor(red: 0x35 / 255, green: 0x73 / 255, blue: 0xE0 / 255, alpha: 1)

    func avvia() {
        guard !avviata else { return }
        avviata = true
        vista.automaticallyUpdatesLighting = true
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        if lidar { config.sceneReconstruction = .mesh }
        vista.session.run(config)
        orologio = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.aggiornaMira() }
        }
    }

    func ferma() {
        orologio?.invalidate()
        orologio = nil
        vista.session.pause()
    }

    // MARK: Punti

    private func mira() -> simd_float3? {
        let centro = CGPoint(x: vista.bounds.midX, y: vista.bounds.midY)
        guard let domanda = vista.raycastQuery(from: centro, allowing: .estimatedPlane, alignment: .any),
              let colpo = vista.session.raycast(domanda).first else { return nil }
        let t = colpo.worldTransform.columns.3
        return simd_float3(t.x, t.y, t.z)
    }

    func segna() {
        guard !finito else { return }
        guard let p = mira() else {
            avviso = L("Non vedo bene la superficie: avvicinati un po' e muovi piano il telefono.")
            return
        }
        avviso = nil
        punti.append(p)
        ridisegna()
        controllaFine()
    }

    func togliUltimo() {
        guard !punti.isEmpty else { return }
        punti.removeLast()
        terraOggetto = nil
        finito = false
        chiedePavimento = false
        risultato = nil
        avviso = nil
        ridisegna()
    }

    func azzera() {
        punti = []
        terraOggetto = nil
        finito = false
        chiedePavimento = false
        risultato = nil
        avviso = nil
        ridisegna()
    }

    /// Distanza in catena: chiude la misura.
    func chiudiCatena() {
        guard punti.count >= 2 else { return }
        finito = true
        risultato = calcola()
        ridisegna()
    }

    private func controllaFine() {
        switch strumento {
        case .distanza:
            return
        case .altezza:
            if punti.count == 2 { termina() }
        case .angolo:
            if punti.count == 3 { termina() }
        case .tavoloTondo:
            if punti.count == 3 {
                if cerchio(punti[0], punti[1], punti[2]) == nil {
                    punti.removeLast()
                    avviso = L("I punti sono troppo vicini o in fila: segnali più lontani sul bordo.")
                    ridisegna()
                } else {
                    termina()
                }
            }
        case .oggetto:
            if punti.count == 3 {
                if let f = pavimento(sotto: min(punti[0].y, punti[1].y, punti[2].y)) {
                    terraOggetto = f
                    termina()
                } else {
                    chiedePavimento = true
                }
            } else if punti.count == 4 {
                terraOggetto = punti[3].y
                chiedePavimento = false
                termina()
            }
        }
    }

    private var terraOggetto: Float?

    private func termina() {
        finito = true
        testoVivo = nil
        risultato = calcola()
        ridisegna()
    }

    /// Il pavimento: il piano orizzontale riconosciuto come pavimento, altrimenti il più basso sotto i punti.
    private func pavimento(sotto quota: Float) -> Float? {
        let piani = (vista.session.currentFrame?.anchors ?? []).compactMap { $0 as? ARPlaneAnchor }
            .filter { $0.alignment == .horizontal }
        let quote = piani.map { $0.transform.columns.3.y }.filter { $0 < quota - 0.12 }
        if let p = piani.first(where: { $0.classification == .floor }), p.transform.columns.3.y < quota - 0.12 {
            return p.transform.columns.3.y
        }
        return quote.min()
    }

    // MARK: Calcoli

    /// Cerchio che passa per 3 punti nello spazio: centro, raggio, normale.
    private func cerchio(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3) -> (simd_float3, Float, simd_float3)? {
        let u = a - c, v = b - c
        let w = simd_cross(u, v)
        let w2 = simd_length_squared(w)
        guard w2 > 1e-6 else { return nil }
        let centro = c + simd_cross(simd_length_squared(u) * v - simd_length_squared(v) * u, w) / (2 * w2)
        let r = simd_distance(centro, a)
        guard r > 0.03, r < 5 else { return nil }
        return (centro, r, simd_normalize(w))
    }

    /// I 4 angoli in alto e la base dell'oggetto: (angoli in alto, larghezza, profondità, quota alto, quota terra).
    private func scatola() -> ([simd_float3], Float, Float, Float, Float)? {
        guard punti.count >= 3, let terra = terraOggetto else { return nil }
        let alto = (punti[0].y + punti[1].y + punti[2].y) / 3
        var w = punti[1] - punti[0]; w.y = 0
        var d = punti[2] - punti[1]; d.y = 0
        let lw = simd_length(w)
        guard lw > 0.02 else { return nil }
        let wn = w / lw
        d -= wn * simd_dot(d, wn)
        let ld = simd_length(d)
        guard ld > 0.02 else { return nil }
        var a = punti[0]; a.y = alto
        let angoli = [a, a + w, a + w + d, a + d]
        return (angoli, lw, ld, alto, terra)
    }

    private func precisione(_ p: simd_float3?) -> String {
        var distanza: Float = 1
        if let p = p, let cam = vista.session.currentFrame?.camera.transform.columns.3 {
            distanza = simd_distance(p, simd_float3(cam.x, cam.y, cam.z))
        }
        if lidar {
            return distanza < 1.5 ? "± 1 cm" : (distanza < 3 ? "± 2 cm" : "± 4 cm")
        }
        return distanza < 1.5 ? "± 3 cm" : "± 5 cm"
    }

    private func cm(_ v: Float) -> String { "\(Int((v * 100).rounded())) cm" }

    private func lunghezzaCatena() -> Float {
        guard punti.count >= 2 else { return 0 }
        return (1..<punti.count).map { simd_distance(punti[$0 - 1], punti[$0]) }.reduce(0, +)
    }

    private func angoloGradi(_ a: simd_float3, _ v: simd_float3, _ b: simd_float3) -> Float {
        let x = simd_normalize(a - v), y = simd_normalize(b - v)
        return acos(max(-1, min(1, simd_dot(x, y)))) * 180 / .pi
    }

    private func calcola() -> Risultato? {
        let prec = precisione(punti.last)
        switch strumento {
        case .distanza:
            guard punti.count >= 2 else { return nil }
            var valori = [(L("Distanza"), cm(simd_distance(punti[punti.count - 2], punti[punti.count - 1])))]
            if punti.count > 2 { valori.append((L("Totale"), Formato.metri(Double(lunghezzaCatena())) + " m")) }
            return Risultato(valori: valori, precisione: prec)
        case .altezza:
            guard punti.count == 2 else { return nil }
            let h = abs(punti[1].y - punti[0].y)
            return Risultato(valori: [(L("Altezza"), cm(h)), (L("Distanza"), cm(simd_distance(punti[0], punti[1])))],
                             precisione: prec)
        case .angolo:
            guard punti.count == 3 else { return nil }
            let g = angoloGradi(punti[0], punti[1], punti[2])
            return Risultato(valori: [(L("Angolo"), String(format: "%.1f°", g).replacingOccurrences(of: ".", with: Lingua.separatore)),
                                      (L("Fuori squadra"), String(format: "%.1f°", abs(90 - g)).replacingOccurrences(of: ".", with: Lingua.separatore))],
                             precisione: prec)
        case .tavoloTondo:
            guard punti.count == 3, let giro = cerchio(punti[0], punti[1], punti[2]) else { return nil }
            let centro = giro.0, r = giro.1
            let diametro = Double(r * 2)
            var valori = [(L("Diametro"), cm(r * 2)),
                          (L("Circonferenza"), Formato.metri(Double.pi * diametro) + " m"),
                          (L("Superficie"), Formato.metri(Double.pi * Double(r * r)) + " m²")]
            var altezza = 0.75
            if let terra = pavimento(sotto: centro.y) {
                altezza = Double(centro.y - terra)
                valori.append((L("Altezza da terra"), cm(centro.y - terra)))
            }
            let a = Arredo(tipo: .tavoloTondo, centro: Punto(x: 0, y: 0), larghezza: diametro,
                           profondita: diametro, altezza: altezza)
            return Risultato(valori: valori, precisione: prec, arredo: a)
        case .oggetto:
            guard let sc = scatola() else { return nil }
            let lw = sc.1, ld = sc.2, alto = sc.3, terra = sc.4
            let h = max(0, alto - terra)
            let volume = Double(lw * ld * h)
            let valori = [(L("Larghezza"), cm(lw)), (L("Profondità"), cm(ld)), (L("Altezza"), cm(h)),
                          (L("Volume"), Formato.metri(volume) + " m³")]
            let a = Arredo(tipo: .divano, centro: Punto(x: 0, y: 0), larghezza: Double(lw),
                           profondita: Double(ld), altezza: Double(h))
            return Risultato(valori: valori, precisione: prec,
                             passa: Self.passaDallaPorta(Double(lw), Double(ld), Double(h)), arredo: a)
        }
    }

    /// Un oggetto passa da una porta se il lato corto entra nella larghezza e quello medio nell'altezza.
    static func passaDallaPorta(_ larghezza: Double, _ profondita: Double, _ altezza: Double) -> (String, Bool) {
        let porta = Preferenze.portaLarghezza, alta = Preferenze.portaAltezza
        if min(larghezza, profondita) <= porta - 0.01 && altezza <= alta - 0.01 {
            return (L("Sì, così com'è"), true)
        }
        let lati = [larghezza, profondita, altezza].sorted()
        if lati[0] <= porta - 0.01 && lati[1] <= alta - 0.01 {
            return (L("Sì, girato su un fianco"), true)
        }
        return (L("No: serve un vano di almeno {a} × {b} cm",
                  ["a": Formato.cm(lati[0]), "b": Formato.cm(lati[1])]), false)
    }

    // MARK: Misura dal vivo

    private func aggiornaMira() {
        nodoVivo?.removeFromParentNode()
        nodoVivo = nil
        guard !finito, let ultimo = punti.last, let p = mira() else {
            if punti.isEmpty || finito { testoVivo = nil }
            return
        }
        switch strumento {
        case .distanza:
            testoVivo = cm(simd_distance(ultimo, p))
        case .altezza:
            testoVivo = "↕ " + cm(abs(p.y - ultimo.y))
        case .angolo where punti.count == 2:
            testoVivo = String(format: "%.0f°", angoloGradi(punti[0], punti[1], p))
        case .oggetto where punti.count < 3:
            testoVivo = cm(simd_distance(ultimo, p))
        default:
            testoVivo = nil
        }
        if strumento != .tavoloTondo && !(strumento == .oggetto && punti.count >= 3) {
            let n = linee([(ultimo, p)], alpha: 0.6)
            vista.scene.rootNode.addChildNode(n)
            nodoVivo = n
        }
    }

    // MARK: Disegno nello spazio

    private func ridisegna() {
        nodi.forEach { $0.removeFromParentNode() }
        nodi = []
        func aggiungi(_ n: SCNNode) {
            vista.scene.rootNode.addChildNode(n)
            nodi.append(n)
        }
        for p in punti { aggiungi(pallino(p)) }

        switch strumento {
        case .distanza, .altezza, .angolo:
            if punti.count >= 2 {
                aggiungi(linee((1..<punti.count).map { (punti[$0 - 1], punti[$0]) }))
                if finito, let r = risultato, let primo = r.valori.first {
                    let medio = strumento == .angolo ? punti[1] : (punti[punti.count - 2] + punti[punti.count - 1]) / 2
                    aggiungi(etichetta(primo.1, medio + simd_float3(0, 0.04, 0)))
                }
            }
            if strumento == .altezza, punti.count == 2 {
                // la verticale vera, tratteggiata a parte
                var cima = punti[0]; cima.y = punti[1].y
                aggiungi(linee([(punti[0], cima)], alpha: 0.5))
            }
        case .tavoloTondo:
            if punti.count == 3, let cc = cerchio(punti[0], punti[1], punti[2]) {
                let centro = cc.0, r = cc.1, n = cc.2
                let u = simd_normalize(punti[0] - centro), v = simd_cross(n, u)
                let giro = (0...48).map { k -> simd_float3 in
                    let t = Float(k) / 48 * 2 * .pi
                    return centro + r * (cos(t) * u + sin(t) * v)
                }
                aggiungi(linee((1..<giro.count).map { (giro[$0 - 1], giro[$0]) }))
                aggiungi(linee([(centro - r * u, centro + r * u)], alpha: 0.7))
                aggiungi(etichetta("Ø " + cm(r * 2), centro + simd_float3(0, 0.05, 0)))
            }
        case .oggetto:
            if punti.count >= 2 && punti.count < 3 {
                aggiungi(linee([(punti[0], punti[1])]))
            } else if let sc = scatola() {
                let alto = sc.0, lw = sc.1, ld = sc.2, quotaAlto = sc.3, terra = sc.4
                let giu = alto.map { simd_float3($0.x, terra, $0.z) }
                var spigoli: [(simd_float3, simd_float3)] = []
                for i in 0..<4 {
                    spigoli.append((alto[i], alto[(i + 1) % 4]))
                    spigoli.append((giu[i], giu[(i + 1) % 4]))
                    spigoli.append((alto[i], giu[i]))
                }
                aggiungi(linee(spigoli))
                aggiungi(etichetta(cm(lw), (alto[0] + alto[1]) / 2 + simd_float3(0, 0.05, 0)))
                aggiungi(etichetta(cm(ld), (alto[1] + alto[2]) / 2 + simd_float3(0, 0.05, 0)))
                aggiungi(etichetta(cm(quotaAlto - terra), (alto[1] + giu[1]) / 2))
            } else if punti.count >= 3 {
                aggiungi(linee([(punti[0], punti[1]), (punti[1], punti[2])]))
            }
        }
    }

    private func pallino(_ p: simd_float3) -> SCNNode {
        let sfera = SCNSphere(radius: 0.007)
        sfera.firstMaterial?.diffuse.contents = UIColor.white
        sfera.firstMaterial?.lightingModel = .constant
        let nodo = SCNNode(geometry: sfera)
        nodo.simdPosition = p
        let anello = SCNSphere(radius: 0.0105)
        anello.firstMaterial?.diffuse.contents = Self.blu
        anello.firstMaterial?.lightingModel = .constant
        anello.firstMaterial?.transparency = 0.9
        let fuori = SCNNode(geometry: anello)
        fuori.renderingOrder = -1
        nodo.addChildNode(fuori)
        return nodo
    }

    /// Segmenti come cilindri sottili (le linee di SceneKit sono troppo fini sul telefono).
    private func linee(_ segmenti: [(simd_float3, simd_float3)], alpha: CGFloat = 1) -> SCNNode {
        let gruppo = SCNNode()
        for (a, b) in segmenti {
            let l = simd_distance(a, b)
            guard l > 0.001 else { continue }
            let cil = SCNCylinder(radius: 0.0022, height: CGFloat(l))
            cil.firstMaterial?.diffuse.contents = Self.blu.withAlphaComponent(alpha)
            cil.firstMaterial?.lightingModel = .constant
            let n = SCNNode(geometry: cil)
            n.simdPosition = (a + b) / 2
            let su = simd_float3(0, 1, 0), dir = simd_normalize(b - a)
            let asse = simd_cross(su, dir)
            let angolo = acos(max(-1, min(1, simd_dot(su, dir))))
            if simd_length(asse) > 1e-5 {
                n.simdOrientation = simd_quatf(angle: angolo, axis: simd_normalize(asse))
            } else if dir.y < 0 {
                n.simdOrientation = simd_quatf(angle: .pi, axis: simd_float3(1, 0, 0))
            }
            gruppo.addChildNode(n)
        }
        return gruppo
    }

    /// Etichetta blu con il numero, sempre girata verso il telefono (serve anche per la foto quotata).
    private func etichetta(_ testo: String, _ p: simd_float3) -> SCNNode {
        let t = SCNText(string: testo, extrusionDepth: 0)
        t.font = UIFont(name: "Manrope-ExtraBold", size: 12) ?? UIFont.systemFont(ofSize: 12, weight: .heavy)
        t.flatness = 0.2
        t.firstMaterial?.diffuse.contents = UIColor.white
        t.firstMaterial?.lightingModel = .constant
        t.firstMaterial?.readsFromDepthBuffer = false
        let nodoTesto = SCNNode(geometry: t)
        let (mn, mx) = t.boundingBox
        let larg = CGFloat(mx.x - mn.x), alt = CGFloat(mx.y - mn.y)
        nodoTesto.position = SCNVector3(-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, 0.01)
        nodoTesto.renderingOrder = 11

        let fondo = SCNPlane(width: larg + 10, height: alt + 7)
        fondo.cornerRadius = (alt + 7) / 2
        fondo.firstMaterial?.diffuse.contents = Self.blu
        fondo.firstMaterial?.lightingModel = .constant
        fondo.firstMaterial?.readsFromDepthBuffer = false
        let nodoFondo = SCNNode(geometry: fondo)
        nodoFondo.renderingOrder = 10

        let gruppo = SCNNode()
        gruppo.addChildNode(nodoFondo)
        gruppo.addChildNode(nodoTesto)
        gruppo.simdPosition = p
        gruppo.scale = SCNVector3(0.0022, 0.0022, 0.0022)
        let verso = SCNBillboardConstraint()
        verso.freeAxes = .all
        gruppo.constraints = [verso]
        return gruppo
    }
}
