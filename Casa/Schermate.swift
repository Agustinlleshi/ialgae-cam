import SwiftUI
import RoomPlan

// MARK: - Dove si va dalla pagina di benvenuto

enum ModoMisura: String, Hashable {
    case giro, aMano
}

enum Destinazione: Hashable {
    case ambienti(ModoMisura)
    case elenco
    case stanza(UUID)
}

// MARK: - Pagina di benvenuto

struct Home: View {
    @EnvironmentObject private var archivio: Archivio
    @State private var percorso: [Destinazione] = []
    @State private var scansione = false
    @State private var aMano = false
    @State private var metro = false
    @State private var senzaLidar = false
    @State private var avviso: String?
    @State private var nomeScelto = "Stanza"
    @State private var iconaScelta: String?

    var body: some View {
        NavigationStack(path: $percorso) {
            ScrollView {
                VStack(spacing: 0) {
                    // logo iAlgae con l'etichetta CAM (stesso stile di iAlgae Jobs)
                    HStack(spacing: 6) {
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 230)
                            .padding(.vertical, -10)
                            .padding(.trailing, -38)
                        Text("CAM")
                            .font(Stile.carattere(19, .forte))
                            .tracking(2.5)
                            .foregroundColor(Color(esadecimale: 0x2B689D))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(esadecimale: 0xE3F2FD)))
                            .padding(.top, 6)
                    }
                    .offset(x: -12)
                    .padding(.top, 34)
                    Text(saluto)
                        .font(Stile.carattere(22, .forte))
                        .foregroundColor(Stile.navy)
                        .multilineTextAlignment(.center)
                        .padding(.top, 40)
                    Text("Casa, capannone o magazzino: misuri con il telefono e hai il disegno con tutte le quote.")
                        .font(Stile.carattere(15))
                        .foregroundColor(Stile.grigioTesto)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .padding(.horizontal, 12)
                        .padding(.top, 6)
                        .padding(.bottom, 26)
                    sezioni
                    Text("Le misure sono un rilievo veloce: per un progetto le controlla il tecnico.")
                        .font(Stile.carattere(12))
                        .foregroundColor(Stile.grigioTesto)
                        .multilineTextAlignment(.center)
                        .padding(.top, 14)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 30)
            }
            .background(sfondo)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destinazione.self) { d in
                switch d {
                case .ambienti(let modo):
                    AmbientiView(modo: modo) { nome, icona in avvia(nome, icona, modo) }
                case .elenco:
                    ElencoView()
                case .stanza(let id):
                    DettaglioView(id: id)
                }
            }
        }
        .fullScreenCover(isPresented: $scansione) {
            ScansioneView { stanza in
                scansione = false
                if let stanza = stanza { nuova(stanza) }
            }
        }
        .sheet(isPresented: $aMano) {
            StanzaAMano(nomeIniziale: nomeScelto, icona: iconaScelta) { s in
                archivio.aggiungi(s)
                apri(s.id)
            }
        }
        .fullScreenCover(isPresented: $metro) {
            MetroView(titolo: "Metro",
                      spiegazione: "Punta il cerchio su un punto e tocca Segna. Poi sul secondo punto.")
        }
        .alert("Serve un iPhone con LiDAR", isPresented: $senzaLidar) {
            Button("Scrivi le misure") { percorso.append(.ambienti(.aMano)) }
            Button("Va bene", role: .cancel) {}
        } message: {
            Text("Il giro con il telefono funziona sugli iPhone Pro e iPad Pro con LiDAR. Su questo telefono puoi scrivere le misure prese con il metro dell'app o con un metro laser.")
        }
        .alert("Attenzione", isPresented: Binding(get: { avviso != nil }, set: { if !$0 { avviso = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(avviso ?? "")
        }
    }

    /// Bianco, con una luce leggera in basso (blu e turchese di iAlgae).
    private var sfondo: some View {
        LinearGradient(colors: [Color.white, Color.white,
                                Stile.blu.opacity(0.06),
                                Color(esadecimale: 0x50B3D1).opacity(0.10)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    private var saluto: String {
        let ora = Calendar.current.component(.hour, from: Date())
        switch ora {
        case 5..<13: return "Buongiorno, benvenuto 👋"
        case 13..<18: return "Buon pomeriggio, benvenuto 👋"
        default: return "Buonasera, benvenuto 👋"
        }
    }

    private var testoDisegni: String {
        switch archivio.stanze.count {
        case 0: return "Qui trovi quello che misuri"
        case 1: return "1 ambiente · DXF, Excel e 3D"
        default: return "\(archivio.stanze.count) ambienti · DXF, Excel e 3D"
        }
    }

    private var sezioni: some View {
        VStack(spacing: 10) {
            Button {
                if RoomCaptureSession.isSupported {
                    percorso.append(.ambienti(.giro))
                } else {
                    senzaLidar = true
                }
            } label: {
                RigaSezione(icona: "viewfinder", titolo: "Misura con il telefono",
                            testo: "Fai il giro: pareti, porte e finestre", principale: true)
            }
            Button {
                percorso.append(.ambienti(.aMano))
            } label: {
                RigaSezione(icona: "square.and.pencil", titolo: "Scrivi le misure",
                            testo: "Hai già il metro laser? Inserisci i numeri", principale: false)
            }
            Button {
                metro = true
            } label: {
                RigaSezione(icona: "ruler", titolo: "Metro",
                            testo: "Una porta, un muro, una spalletta", principale: false)
            }
            Button {
                percorso.append(.elenco)
            } label: {
                RigaSezione(icona: "square.split.2x2", titolo: "I miei disegni",
                            testo: testoDisegni, principale: false)
            }
        }
        .buttonStyle(.plain)
    }

    private func avvia(_ nome: String, _ icona: String, _ modo: ModoMisura) {
        nomeScelto = archivio.nomeLibero(nome)
        iconaScelta = icona
        if modo == .giro && RoomCaptureSession.isSupported {
            scansione = true
        } else {
            aMano = true
        }
    }

    private func nuova(_ catturata: CapturedRoom) {
        var s = Stanza(da: catturata, nome: archivio.nomeLibero(nomeScelto))
        s.icona = iconaScelta
        guard s.muri.count >= 3 else {
            avviso = "Ho visto poche pareti. Riprova facendo il giro completo della stanza."
            return
        }
        do {
            try catturata.export(to: Archivio.modello3D(s.id), exportOptions: .parametric)
            s.haModello3D = true
        } catch {
            s.haModello3D = false
        }
        archivio.aggiungi(s)
        apri(s.id)
    }

    private func apri(_ id: UUID) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            percorso.append(.stanza(id))
        }
    }
}

/// Una riga della pagina di benvenuto: icona tonda, titolo, spiegazione, freccia.
struct RigaSezione: View {
    let icona: String
    let titolo: String
    let testo: String
    let principale: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icona)
                .font(.system(size: 19, weight: .medium))
                .foregroundColor(principale ? .white : Stile.blu)
                .frame(width: 44, height: 44)
                .background(Circle().fill(principale ? Color.white.opacity(0.18) : Color(esadecimale: 0xF2F6FE)))
            VStack(alignment: .leading, spacing: 1) {
                Text(titolo)
                    .font(Stile.carattere(16, .medio))
                    .foregroundColor(principale ? .white : Stile.navy)
                Text(testo)
                    .font(Stile.carattere(13))
                    .foregroundColor(principale ? Color.white.opacity(0.88) : Stile.grigioTesto)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(principale ? .white : Stile.grigioTesto)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(RoundedRectangle(cornerRadius: 20).fill(principale ? Stile.blu : Color.white))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(principale ? Stile.blu : Stile.bordo, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

// MARK: - Sezione: Cosa misuriamo oggi?

struct AmbientiView: View {
    let modo: ModoMisura
    let avvia: (String, String) -> Void

    @State private var chiediNome = false
    @State private var nomeAltro = ""
    private var colonne: [GridItem] { [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Cosa misuriamo oggi?")
                    .font(Stile.carattere(30, .forte))
                    .foregroundColor(Stile.navy)
                    .padding(.top, 12)
                Text(modo == .giro ? "Tocca l'ambiente: parte subito il giro." : "Tocca l'ambiente e scrivi le misure.")
                    .font(Stile.carattere(15))
                    .foregroundColor(Stile.grigioTesto)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
                LazyVGrid(columns: colonne, spacing: 10) {
                    ForEach(Ambiente.tutti.filter { $0.id != Ambiente.altro.id }) { a in
                        Button { avvia(a.nome, a.icona) } label: {
                            TesseraAmbiente(icona: a.icona, nome: a.nome, nota: nil)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button {
                    nomeAltro = ""
                    chiediNome = true
                } label: {
                    TesseraAmbiente(icona: Ambiente.altro.icona, nome: Ambiente.altro.nome, nota: "box, cantina, soffitta…")
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Come si fa")
                        .font(Stile.carattere(14, .medio))
                        .foregroundColor(Stile.navy)
                    Text(modo == .giro
                         ? "Cammina piano lungo le pareti e inquadra anche porte e finestre. Alla fine tocca Fine. Capannoni grandi: fai tutto il perimetro."
                         : "Scrivi larghezza, lunghezza e altezza prese con il metro dell'app o con un metro laser. Lo spessore dei muri lo aggiungi dopo.")
                        .font(Stile.carattere(13))
                        .foregroundColor(Stile.grigioTesto)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 18).fill(Stile.grigioSfondo))
                .padding(.top, 22)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
        }
        .background(Color.white)
        .navigationTitle(modo == .giro ? "Misura con il telefono" : "Scrivi le misure")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Altro ambiente", isPresented: $chiediNome) {
            TextField("Box, cantina, soffitta…", text: $nomeAltro)
            Button("Continua") {
                let n = nomeAltro.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { avvia(n, Ambiente.altro.icona) }
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Scrivi il nome: diventa il nome nel disegno.")
        }
    }
}

struct TesseraAmbiente: View {
    let icona: String
    let nome: String
    let nota: String?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icona)
                .font(.system(size: 19))
                .foregroundColor(nota == nil ? Stile.navy : Stile.blu)
                .frame(width: 24)
            Text(nome)
                .font(Stile.carattere(15, .medio))
                .foregroundColor(Stile.navy)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if let nota = nota {
                Text(nota)
                    .font(Stile.carattere(13))
                    .foregroundColor(Stile.blu)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Stile.bordo, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

// MARK: - Sezione: I miei disegni

struct ElencoView: View {
    @EnvironmentObject private var archivio: Archivio

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if archivio.stanze.isEmpty {
                    Text("Qui trovi gli ambienti che misuri, con il disegno quotato da mandare in DXF, Excel e 3D.")
                        .font(Stile.carattere(14))
                        .foregroundColor(Stile.grigioTesto)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Stile.grigioSfondo))
                } else {
                    ForEach(archivio.stanze) { s in
                        NavigationLink(value: Destinazione.stanza(s.id)) {
                            SchedaStanza(stanza: s)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                archivio.elimina(s.id)
                            } label: {
                                Label("Elimina", systemImage: "trash")
                            }
                        }
                    }
                    Text("Tieni premuto un ambiente per eliminarlo.")
                        .font(Stile.carattere(12))
                        .foregroundColor(Stile.grigioTesto)
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Color.white)
        .navigationTitle("I miei disegni")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SchedaStanza: View {
    let stanza: Stanza

    var body: some View {
        HStack(spacing: 14) {
            Pianta(stanza: stanza, quote: false)
                .frame(width: 46, height: 46)
                .padding(4)
                .background(RoundedRectangle(cornerRadius: 12).fill(Stile.grigioSfondo))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let icona = stanza.icona {
                        Image(systemName: icona)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Stile.grigioTesto)
                    }
                    Text(stanza.nome)
                        .font(Stile.carattere(16, .medio))
                        .foregroundColor(Stile.navy)
                }
                Text(stanza.riassunto)
                    .font(Stile.carattere(13))
                    .foregroundColor(Stile.grigioTesto)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Stile.grigioTesto)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Stile.bordo, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

// MARK: - Una stanza: disegno, misure, esporta

private struct Scelta: Identifiable { let id: UUID }
private struct Pacchetto: Identifiable {
    let id = UUID()
    let file: [URL]
}

struct DettaglioView: View {
    let id: UUID
    @EnvironmentObject private var archivio: Archivio
    @State private var daMisurare: Scelta?
    @State private var daScrivere: Scelta?
    @State private var testoSpessore = ""
    @State private var condivisione: Pacchetto?
    @State private var errore: String?
    @State private var rinomina = false
    @State private var nuovoNome = ""

    var body: some View {
        if let s = archivio.stanza(id) {
            contenuto(s)
        } else {
            Text("Stanza non trovata").font(Stile.carattere(15)).foregroundColor(Stile.grigioTesto)
        }
    }

    private var scriviAperto: Binding<Bool> {
        Binding(get: { daScrivere != nil }, set: { if !$0 { daScrivere = nil } })
    }
    private var erroreAperto: Binding<Bool> {
        Binding(get: { errore != nil }, set: { if !$0 { errore = nil } })
    }

    private func contenuto(_ s: Stanza) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Pianta(stanza: s)
                    .frame(height: 300)
                HStack(spacing: 8) {
                    Riquadro(titolo: "Superficie", valore: "\(Formato.area(s.area)) m²")
                    Riquadro(titolo: "Altezza", valore: "\(Formato.metri(s.altezza)) m")
                    Riquadro(titolo: "Porte", valore: "\(s.porte.count)")
                }
                if !s.aperture.isEmpty {
                    titoloSezione("Porte e finestre")
                    VStack(spacing: 0) {
                        ForEach(s.aperture) { ap in
                            rigaApertura(ap, s)
                        }
                    }
                }
                titoloSezione("Pareti")
                VStack(spacing: 0) {
                    ForEach(Array(s.muri.enumerated()), id: \.element.id) { coppia in
                        rigaMuro(coppia.offset, coppia.element)
                    }
                }
                Text("Lo spessore del muro si misura sulla spalletta della porta: tocca \"Spessore muro\". Entra nel disegno DXF.")
                    .font(Stile.carattere(12))
                    .foregroundColor(Stile.grigioTesto)
                    .lineSpacing(2)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Esporta DXF, Excel e 3D") { esporta(s) }
                .buttonStyle(BottoneBlu())
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .background(Color.white)
        }
        .background(Color.white)
        .navigationTitle(s.nome)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    nuovoNome = s.nome
                    rinomina = true
                } label: {
                    Image(systemName: "pencil")
                }
            }
        }
        .alert("Nome della stanza", isPresented: $rinomina) {
            TextField("Nome", text: $nuovoNome)
            Button("Salva") { cambiaNome(nuovoNome) }
            Button("Annulla", role: .cancel) {}
        }
        .alert("Spessore del muro", isPresented: scriviAperto) {
            TextField("Centimetri", text: $testoSpessore)
                .keyboardType(.decimalPad)
            Button("Salva") { salvaSpessoreScritto() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Scrivi in centimetri quanto è spesso il muro, misurato sulla spalletta della porta.")
        }
        .alert("Attenzione", isPresented: erroreAperto) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errore ?? "")
        }
        .fullScreenCover(item: $daMisurare) { scelta in
            MetroView(usa: { metri in imposta(spessore: metri, muro: scelta.id) })
        }
        .sheet(item: $condivisione) { pacchetto in
            Condividi(elementi: pacchetto.file)
        }
    }

    private func titoloSezione(_ t: String) -> some View {
        Text(t)
            .font(Stile.carattere(13, .medio))
            .foregroundColor(Stile.grigioTesto)
            .padding(.top, 6)
    }

    private func rigaApertura(_ ap: Apertura, _ s: Stanza) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(ap.tipo.nome) · \(Formato.cm(ap.larghezza)) × \(Formato.cm(ap.altezza)) cm")
                        .font(Stile.carattere(15))
                        .foregroundColor(Stile.navy)
                    if ap.tipo == .finestra {
                        Text("davanzale \(Formato.cm(ap.davanzale)) cm da terra")
                            .font(Stile.carattere(12))
                            .foregroundColor(Stile.grigioTesto)
                    }
                }
                Spacer()
                if ap.tipo != .finestra, let m = s.muro(di: ap) {
                    menuSpessore(m)
                }
            }
            .padding(.vertical, 11)
            Divider()
        }
    }

    private func rigaMuro(_ i: Int, _ m: Muro) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("Parete \(i + 1) · \(Formato.metri(m.lunghezza)) m")
                    .font(Stile.carattere(15))
                    .foregroundColor(Stile.navy)
                Spacer()
                menuSpessore(m)
            }
            .padding(.vertical, 11)
            Divider()
        }
    }

    private func menuSpessore(_ m: Muro) -> some View {
        Menu {
            Button {
                daMisurare = Scelta(id: m.id)
            } label: {
                Label("Misura con la fotocamera", systemImage: "camera.viewfinder")
            }
            Button {
                testoSpessore = m.spessore > 0 ? Formato.cm(m.spessore) : ""
                daScrivere = Scelta(id: m.id)
            } label: {
                Label("Scrivi a mano", systemImage: "pencil")
            }
            if m.spessore > 0 {
                Button(role: .destructive) {
                    imposta(spessore: 0, muro: m.id)
                } label: {
                    Label("Togli lo spessore", systemImage: "xmark")
                }
            }
        } label: {
            Text(m.spessore > 0 ? "muro \(Formato.cm(m.spessore)) cm" : "Spessore muro")
                .font(Stile.carattere(14, .medio))
                .foregroundColor(m.spessore > 0 ? Stile.arancio : Stile.blu)
        }
    }

    private func imposta(spessore: Double, muro: UUID) {
        guard var s = archivio.stanza(id), let i = s.muri.firstIndex(where: { $0.id == muro }) else { return }
        s.muri[i].spessore = max(0, min(spessore, 2))
        archivio.aggiorna(s)
    }

    private func salvaSpessoreScritto() {
        if let scelta = daScrivere, let cm = Formato.numero(testoSpessore), cm >= 0 {
            imposta(spessore: cm / 100, muro: scelta.id)
        }
        daScrivere = nil
    }

    private func cambiaNome(_ nome: String) {
        guard var s = archivio.stanza(id) else { return }
        let pulito = nome.trimmingCharacters(in: .whitespaces)
        if !pulito.isEmpty {
            s.nome = pulito
            archivio.aggiorna(s)
        }
    }

    private func esporta(_ s: Stanza) {
        do {
            condivisione = Pacchetto(file: try Esporta.file(per: s))
        } catch {
            errore = "Non sono riuscito a creare i file. Riprova."
        }
    }
}

// MARK: - Stanza scritta a mano (telefoni senza LiDAR)

struct StanzaAMano: View {
    let icona: String?
    let crea: (Stanza) -> Void
    @Environment(\.dismiss) private var chiudi
    @State private var nome: String

    init(nomeIniziale: String, icona: String?, crea: @escaping (Stanza) -> Void) {
        self.icona = icona
        self.crea = crea
        _nome = State(initialValue: nomeIniziale)
    }
    @State private var larghezza = ""
    @State private var lunghezza = ""
    @State private var altezza = "2,70"

    private var misure: (Double, Double, Double)? {
        guard let l = Formato.numero(larghezza), let p = Formato.numero(lunghezza), let h = Formato.numero(altezza),
              l > 0, p > 0, h > 0 else { return nil }
        return (l, p, h)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nome", text: $nome)
                }
                Section {
                    campo("Larghezza", $larghezza)
                    campo("Lunghezza", $lunghezza)
                    campo("Altezza", $altezza)
                } header: {
                    Text("Misure in metri")
                } footer: {
                    Text("Usa il metro dell'app o un metro laser. Lo spessore dei muri lo aggiungi dopo.")
                }
            }
            .navigationTitle("Stanza a mano")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { chiudi() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crea") {
                        if let m = misure {
                            let n = nome.trimmingCharacters(in: .whitespaces)
                            crea(Stanza(nome: n.isEmpty ? "Stanza" : n,
                                        muri: Geometria.rettangolo(larghezza: m.0, lunghezza: m.1, altezza: m.2),
                                        aperture: [],
                                        icona: icona))
                            chiudi()
                        }
                    }
                    .disabled(misure == nil)
                }
            }
        }
    }

    private func campo(_ titolo: String, _ valore: Binding<String>) -> some View {
        HStack {
            Text(titolo)
            Spacer()
            TextField("0,00", text: valore)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 110)
        }
    }
}
