import SwiftUI
import RoomPlan
import ARKit
import simd

/// Un impianto segnato toccando lo schermo durante la scansione (coordinate del mondo AR).
struct SegnoScansione {
    let tipo: TipoImpianto
    let posizione: SIMD3<Float>
}

/// Il giro della stanza con RoomPlan (iPhone e iPad con LiDAR).
struct ScansioneView: View {
    /// Chiamata con la stanza finita (oppure nil se l'utente annulla).
    let finito: (CapturedRoom?, [SegnoScansione]) -> Void

    @StateObject private var controllo = ControlloScansione()
    @State private var inElaborazione = false
    @State private var segnaAperto = false
    @State private var tipoScelto: TipoImpianto?
    @State private var avviso: String?

    var body: some View {
        ZStack {
            CatturaStanza(controllo: controllo)
                .ignoresSafeArea()

            // tocco sullo schermo per segnare l'impianto scelto
            if segnaAperto, let tipo = tipoScelto, !inElaborazione {
                Color.white.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture(coordinateSpace: .local) { punto in
                        if controllo.segna(tipo, at: punto) {
                            mostra("\(tipo.nome) segnato")
                        } else {
                            mostra(L("Non trovo una superficie lì. Avvicinati e riprova."))
                        }
                    }
            }

            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    BottoneTondo(simbolo: "xmark") {
                        controllo.ferma()
                        finito(nil, [])
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(inElaborazione ? L("Sto preparando il disegno") : L("Muoviti piano lungo le pareti"))
                            .font(Stile.carattere(15, .medio))
                        Text(inElaborazione
                             ? L("Ci vuole qualche secondo.")
                             : L("Inquadra anche porte e finestre. Le linee bianche sono quello che ho già misurato."))
                            .font(Stile.carattere(13))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Stile.navy.opacity(0.78)))
                }
                if !inElaborazione {
                    HStack {
                        Button {
                            segnaAperto.toggle()
                            if !segnaAperto { tipoScelto = nil }
                        } label: {
                            Label(segnaAperto ? L("Chiudi impianti") : L("Segna impianti"),
                                  systemImage: segnaAperto ? "xmark.circle.fill" : "mappin.and.ellipse")
                                .font(Stile.carattere(14, .medio))
                                .foregroundColor(segnaAperto ? .white : Stile.navy)
                                .padding(.horizontal, 14)
                                .frame(height: 38)
                                .background(Capsule().fill(segnaAperto ? Stile.blu : Color.white.opacity(0.95)))
                        }
                        Spacer()
                        if !controllo.segni.isEmpty {
                            Text(controllo.segni.count == 1 ? L("1 impianto") : L("{n} impianti", ["n": controllo.segni.count]))
                                .font(Stile.carattere(13, .medio))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background(Capsule().fill(Stile.navy.opacity(0.78)))
                        }
                    }
                }
                if let avviso = avviso {
                    Text(avviso)
                        .font(Stile.carattere(13.5, .medio))
                        .foregroundColor(Stile.navy)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Capsule().fill(Color(esadecimale: 0x64C3CF)))
                        .transition(.opacity)
                }
                if let errore = controllo.errore {
                    Text(errore)
                        .font(Stile.carattere(13, .medio))
                        .foregroundColor(.white)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Stile.arancio))
                }
                Spacer()
                if segnaAperto && !inElaborazione { pannelloImpianti }
                Button(inElaborazione ? L("Attendi…") : L("Fine")) {
                    inElaborazione = true
                    controllo.ferma()
                }
                .buttonStyle(BottoneBlu())
                .disabled(inElaborazione)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .onReceive(controllo.$risultato) { stanza in
            if let stanza = stanza { finito(stanza, controllo.segni) }
        }
    }

    private var pannelloImpianti: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tipoScelto == nil ? L("Cosa segni? Poi tocca il punto sullo schermo.") : L("Fermati e tocca dove c'è: {tipo}", ["tipo": tipoScelto!.nome.lowercased()]))
                    .font(Stile.carattere(13, .medio))
                    .foregroundColor(.white)
                Spacer()
                if !controllo.segni.isEmpty {
                    Button(L("Togli l'ultimo")) {
                        controllo.segni.removeLast()
                        mostra(L("Ultimo impianto tolto"))
                    }
                    .font(Stile.carattere(13, .medio))
                    .foregroundColor(Color(esadecimale: 0x64C3CF))
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(TipoImpianto.allCases) { t in
                        Button { tipoScelto = t } label: {
                            Label(t.nome, systemImage: t.simbolo)
                                .font(Stile.carattere(13, .medio))
                                .foregroundColor(tipoScelto == t ? .white : Stile.navy)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .background(Capsule().fill(tipoScelto == t ? Stile.blu : Color.white.opacity(0.95)))
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(Stile.navy.opacity(0.78)))
    }

    private func mostra(_ testo: String) {
        withAnimation { avviso = testo }
        let questo = testo
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if avviso == questo { withAnimation { avviso = nil } }
        }
    }
}

/// Tiene la vista di RoomPlan e riceve la stanza finita.
@MainActor
final class ControlloScansione: NSObject, ObservableObject, RoomCaptureViewDelegate {
    let vista: RoomCaptureView
    @Published var risultato: CapturedRoom?
    @Published var errore: String?
    @Published var segni: [SegnoScansione] = []
    private var avviata = false

    override init() {
        vista = RoomCaptureView(frame: .zero)
        super.init()
        vista.delegate = self
    }

    required nonisolated init?(coder: NSCoder) { nil }
    nonisolated func encode(with coder: NSCoder) {}

    func avvia() {
        guard !avviata else { return }
        avviata = true
        vista.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    func ferma() {
        vista.captureSession.stop()
    }

    /// Cerca il punto 3D sotto il dito (parete, pavimento o soffitto) e lo segna.
    func segna(_ tipo: TipoImpianto, at punto: CGPoint) -> Bool {
        let sessione = vista.captureSession.arSession
        guard let frame = sessione.currentFrame else { return false }
        let size = vista.bounds.size
        guard size.width > 0, size.height > 0 else { return false }
        let inverso = frame.displayTransform(for: .portrait, viewportSize: size).inverted()
        let normale = CGPoint(x: punto.x / size.width, y: punto.y / size.height).applying(inverso)
        let richiesta = frame.raycastQuery(from: normale, allowing: .estimatedPlane, alignment: .any)
        guard let colpo = sessione.raycast(richiesta).first else { return false }
        let c = colpo.worldTransform.columns.3
        segni.append(SegnoScansione(tipo: tipo, posizione: SIMD3<Float>(c.x, c.y, c.z)))
        return true
    }

    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        true
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        let fallita = error != nil && processedResult.walls.isEmpty
        Task { @MainActor in
            if fallita {
                self.errore = L("Non sono riuscito a misurare la stanza. Riprova con più luce.")
            } else {
                self.risultato = processedResult
            }
        }
    }
}

struct CatturaStanza: UIViewRepresentable {
    let controllo: ControlloScansione

    func makeUIView(context: Context) -> RoomCaptureView {
        controllo.avvia()
        return controllo.vista
    }

    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}

// MARK: - Da RoomPlan alla nostra pianta

extension Stanza {
    /// Trasforma la stanza di RoomPlan (3D) nella pianta 2D in metri, raddrizzata.
    init(da stanza: CapturedRoom, nome: String, segni: [SegnoScansione] = []) {
        // Vista dall'alto: x resta x, la z di ARKit diventa -y (così la pianta non viene specchiata).
        func inPianta(_ t: simd_float4x4) -> (centro: Punto, direzione: Punto) {
            let c = t.columns.3
            let d = t.columns.0
            return (Punto(x: Double(c.x), y: Double(-c.z)),
                    Punto(x: Double(d.x), y: Double(-d.z)).normalizzato)
        }

        var muri: [Muro] = stanza.walls.map { w in
            let (c, d) = inPianta(w.transform)
            let l = Double(w.dimensions.x)
            return Muro(a: c - d * (l / 2), b: c + d * (l / 2), altezza: Double(w.dimensions.y))
        }

        // livello del pavimento: il punto più basso delle pareti
        let pavimento = stanza.walls
            .map { Double($0.transform.columns.3.y) - Double($0.dimensions.y) / 2 }
            .min() ?? 0

        var aperture: [Apertura] = []
        let gruppi: [([CapturedRoom.Surface], TipoApertura)] = [
            (stanza.doors, .porta), (stanza.windows, .finestra), (stanza.openings, .varco)
        ]
        for (superfici, tipo) in gruppi {
            for s in superfici {
                let (c, d) = inPianta(s.transform)
                let h = Double(s.dimensions.y)
                let basso = Double(s.transform.columns.3.y) - h / 2 - pavimento
                aperture.append(Apertura(tipo: tipo, centro: c, direzione: d,
                                         larghezza: Double(s.dimensions.x), altezza: h,
                                         davanzale: max(0, basso),
                                         muro: Geometria.muroVicino(c, muri: muri)))
            }
        }

        // impianti: quelli toccati dall'utente e quelli che RoomPlan riconosce da solo
        var impianti: [Impianto] = segni.map { s in
            let quota = max(0, Double(s.posizione.y) - pavimento)
            return Impianto(tipo: s.tipo, punto: Punto(x: Double(s.posizione.x), y: Double(-s.posizione.z)), quota: quota)
        }
        for o in stanza.objects {
            let tipo: TipoImpianto?
            switch o.category {
            case .sink: tipo = .lavandino
            case .toilet: tipo = .wc
            case .bathtub: tipo = .vasca
            case .washerDryer: tipo = .lavatrice
            default: tipo = nil
            }
            guard let t = tipo else { continue }
            let c = o.transform.columns.3
            let punto = Punto(x: Double(c.x), y: Double(-c.z))
            // se l'utente l'ha già segnato vicino, non lo metto due volte
            if impianti.contains(where: { $0.tipo == t && $0.punto.distanza(punto) < 0.6 }) { continue }
            impianti.append(Impianto(tipo: t, punto: punto, quota: t.quotaTipica))
        }

        let dritta = Geometria.raddrizzaConTrasformazione(muri, aperture)
        muri = dritta.muri
        aperture = dritta.aperture
        for i in impianti.indices { impianti[i].punto = dritta.punto(impianti[i].punto) }
        self.init(nome: nome, muri: muri, aperture: aperture)
        if !impianti.isEmpty { self.impianti = impianti }
    }
}
