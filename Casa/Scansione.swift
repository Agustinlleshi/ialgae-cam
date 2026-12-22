import SwiftUI
import RoomPlan
import simd

/// Il giro della stanza con RoomPlan (iPhone e iPad con LiDAR).
struct ScansioneView: View {
    /// Chiamata con la stanza finita (oppure nil se l'utente annulla).
    let finito: (CapturedRoom?) -> Void

    @StateObject private var controllo = ControlloScansione()
    @State private var inElaborazione = false

    var body: some View {
        ZStack {
            CatturaStanza(controllo: controllo)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    BottoneTondo(simbolo: "xmark") {
                        controllo.ferma()
                        finito(nil)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(inElaborazione ? "Sto preparando il disegno" : "Muoviti piano lungo le pareti")
                            .font(Stile.carattere(15, .medio))
                        Text(inElaborazione
                             ? "Ci vuole qualche secondo."
                             : "Inquadra anche porte e finestre. Le linee bianche sono quello che ho già misurato.")
                            .font(Stile.carattere(13))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Stile.navy.opacity(0.78)))
                }
                if let errore = controllo.errore {
                    Text(errore)
                        .font(Stile.carattere(13, .medio))
                        .foregroundColor(.white)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Stile.arancio))
                }
                Spacer()
                Button(inElaborazione ? "Attendi…" : "Fine") {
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
            if let stanza = stanza { finito(stanza) }
        }
    }
}

/// Tiene la vista di RoomPlan e riceve la stanza finita.
@MainActor
final class ControlloScansione: NSObject, ObservableObject, RoomCaptureViewDelegate {
    let vista: RoomCaptureView
    @Published var risultato: CapturedRoom?
    @Published var errore: String?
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

    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        true
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        let fallita = error != nil && processedResult.walls.isEmpty
        Task { @MainActor in
            if fallita {
                self.errore = "Non sono riuscito a misurare la stanza. Riprova con più luce."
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
    init(da stanza: CapturedRoom, nome: String) {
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

        let dritta = Geometria.raddrizza(muri, aperture)
        muri = dritta.0
        aperture = dritta.1
        self.init(nome: nome, muri: muri, aperture: aperture)
    }
}
