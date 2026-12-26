import SwiftUI
import RoomPlan

// MARK: - Dove si va dalla pagina di benvenuto

enum ModoMisura: String, Hashable {
    case giro, aMano
}

enum Destinazione: Hashable {
    /// Scelta dell'ambiente; la cartella (se c'è) è dove va il nuovo disegno.
    case ambienti(ModoMisura, UUID?)
    case elenco
    case cartella(UUID)
    case stanza(UUID)
    case impostazioni
    case strumenti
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
    @State private var nomeScelto = L("Stanza")
    @State private var iconaScelta: String?
    @State private var cartellaScelta: UUID?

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
                            .padding(.trailing, -46)
                        Text("CAM")
                            .font(Stile.carattere(13.5, .forte))
                            .tracking(1.6)
                            .foregroundColor(Color(esadecimale: 0x2B689D))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 9).fill(Color(esadecimale: 0xE3F2FD)))
                            .padding(.top, 8)
                    }
                    .offset(x: 4)
                    .padding(.top, 34)
                    Text(saluto)
                        .font(Stile.carattere(22, .forte))
                        .foregroundColor(Stile.navy)
                        .multilineTextAlignment(.center)
                        .padding(.top, 40)
                    Text(L("Casa, capannone o magazzino: misuri con il telefono e hai il disegno con tutte le quote."))
                        .font(Stile.carattere(15))
                        .foregroundColor(Stile.grigioTesto)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .padding(.horizontal, 12)
                        .padding(.top, 6)
                        .padding(.bottom, 26)
                    sezioni
                    Text(L("Le misure sono un rilievo veloce: per un progetto le controlla il tecnico."))
                        .font(Stile.carattere(12))
                        .foregroundColor(Stile.grigioTesto)
                        .multilineTextAlignment(.center)
                        .padding(.top, 14)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 30)
            }
            .background(sfondo)
            .overlay(alignment: .topTrailing) { menuAlto }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destinazione.self) { d in
                switch d {
                case .ambienti(let modo, let cartella):
                    AmbientiView(modo: modo) { nome, icona in avvia(nome, icona, modo, cartella) }
                case .elenco:
                    ElencoView()
                case .cartella(let id):
                    CartellaView(id: id)
                case .stanza(let id):
                    DettaglioView(id: id)
                case .impostazioni:
                    ImpostazioniView()
                case .strumenti:
                    StrumentiView()
                }
            }
        }
        .fullScreenCover(isPresented: $scansione) {
            ScansioneView { stanza, segni in
                scansione = false
                if let stanza = stanza { nuova(stanza, segni) }
            }
        }
        .sheet(isPresented: $aMano) {
            StanzaAMano(nomeIniziale: nomeScelto, icona: iconaScelta) { s in
                var nuova = s
                nuova.cartella = cartellaScelta
                Preferenze.applica(&nuova)
                archivio.aggiungi(nuova)
                apri(nuova.id)
            }
        }
        .fullScreenCover(isPresented: $metro) {
            MetroView(titolo: L("Metro"),
                      spiegazione: L("Punta il cerchio su un punto e tocca Segna. Poi sul secondo punto."))
        }
        .alert(L("Serve un iPhone con LiDAR"), isPresented: $senzaLidar) {
            Button(L("Scrivi le misure")) { percorso.append(.ambienti(.aMano, nil)) }
            Button(L("Va bene"), role: .cancel) {}
        } message: {
            Text(L("Il giro con il telefono funziona sugli iPhone Pro e iPad Pro con LiDAR. Su questo telefono puoi scrivere le misure prese con il metro dell'app o con un metro laser."))
        }
        .alert(L("Attenzione"), isPresented: Binding(get: { avviso != nil }, set: { if !$0 { avviso = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(avviso ?? "")
        }
    }

    /// Il menu ⋯ in alto a destra.
    private var menuAlto: some View {
        Menu {
            Button {
                percorso.append(.impostazioni)
            } label: {
                Label(L("Impostazioni"), systemImage: "gearshape")
            }
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            } label: {
                Label(L("Lingua") + " · " + Lingua.nomeLingua, systemImage: "globe")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Stile.navy)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Stile.grigioBottone))
        }
        .accessibilityLabel(L("Menu"))
        .padding(.trailing, 16)
        .padding(.top, 6)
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
        case 5..<13: return L("Buongiorno, benvenuto") + " 👋"
        case 13..<18: return L("Buon pomeriggio, benvenuto") + " 👋"
        default: return L("Buonasera, benvenuto") + " 👋"
        }
    }

    private var testoDisegni: String {
        switch archivio.stanze.count {
        case 0: return L("Qui trovi quello che misuri")
        case 1: return L("1 ambiente · PDF, CAD, Excel e 3D")
        default: return L("{n} ambienti · PDF, CAD, Excel e 3D", ["n": archivio.stanze.count])
        }
    }

    private var sezioni: some View {
        VStack(spacing: 10) {
            Button {
                if RoomCaptureSession.isSupported {
                    percorso.append(.ambienti(.giro, nil))
                } else {
                    senzaLidar = true
                }
            } label: {
                RigaSezione(icona: "viewfinder", titolo: L("Misura con il telefono"),
                            testo: L("Fai il giro: pareti, porte e finestre"), principale: true)
            }
            Button {
                percorso.append(.ambienti(.aMano, nil))
            } label: {
                RigaSezione(icona: "square.and.pencil", titolo: L("Scrivi le misure"),
                            testo: L("Hai il metro laser? Inserisci i numeri"), principale: false)
            }
            Button {
                percorso.append(.strumenti)
            } label: {
                RigaSezione(icona: "ruler", titolo: L("Strumenti di misura"),
                            testo: L("Distanze, altezze, tavoli tondi, oggetti 3D, angoli"), principale: false)
            }
            Button {
                percorso.append(.elenco)
            } label: {
                RigaSezione(icona: "square.split.2x2", titolo: L("I miei disegni"),
                            testo: testoDisegni, principale: false)
            }
        }
        .buttonStyle(.plain)
    }

    private func avvia(_ nome: String, _ icona: String, _ modo: ModoMisura, _ cartella: UUID?) {
        nomeScelto = archivio.nomeLibero(nome)
        iconaScelta = icona
        cartellaScelta = cartella
        if modo == .giro && RoomCaptureSession.isSupported {
            scansione = true
        } else {
            aMano = true
        }
    }

    private func nuova(_ catturata: CapturedRoom, _ segni: [SegnoScansione]) {
        var s = Stanza(da: catturata, nome: archivio.nomeLibero(nomeScelto), segni: segni)
        s.icona = iconaScelta
        s.cartella = cartellaScelta
        Preferenze.applica(&s)
        guard s.muri.count >= 3 else {
            avviso = L("Ho visto poche pareti. Riprova facendo il giro completo della stanza.")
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
                Text(L("Cosa misuriamo oggi?"))
                    .font(Stile.carattere(30, .forte))
                    .foregroundColor(Stile.navy)
                    .padding(.top, 12)
                Text(modo == .giro ? L("Tocca l'ambiente: parte subito il giro.") : L("Tocca l'ambiente e scrivi le misure."))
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
                    TesseraAmbiente(icona: Ambiente.altro.icona, nome: Ambiente.altro.nome, nota: L("box, cantina, soffitta…"))
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Come si fa"))
                        .font(Stile.carattere(14, .medio))
                        .foregroundColor(Stile.navy)
                    Text(modo == .giro
                         ? L("Cammina piano lungo le pareti e inquadra anche porte e finestre. Alla fine tocca Fine. Capannoni grandi: fai tutto il perimetro.")
                         : L("Usa il metro dell'app o un metro laser. Lo spessore dei muri lo aggiungi dopo."))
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
        .navigationTitle(modo == .giro ? L("Misura con il telefono") : L("Scrivi le misure"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(L("Altro ambiente"), isPresented: $chiediNome) {
            TextField(L("box, cantina, soffitta…"), text: $nomeAltro)
            Button(L("Continua")) {
                let n = nomeAltro.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { avvia(n, Ambiente.altro.icona) }
            }
            Button(L("Annulla"), role: .cancel) {}
        } message: {
            Text(L("Scrivi il nome: diventa il nome nel disegno."))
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
    @State private var nuovaCartella = false
    @State private var nomeCartella = ""
    @State private var notaCartella = ""
    @State private var daRinominare: Cartella?
    @State private var cartellaDaEliminare: Cartella?
    @State private var stanzaDaEliminare: Stanza?
    @State private var stanzaDaSpostare: Stanza?

    var body: some View {
        List {
            Section {
                ForEach(archivio.cartelle) { c in
                    RigaCartella(cartella: c, quanti: archivio.stanze(in: c.id).count)
                        .background(NavigationLink(value: Destinazione.cartella(c.id)) { EmptyView() }.opacity(0))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { cartellaDaEliminare = c } label: {
                                Label(L("Elimina"), systemImage: "trash")
                            }
                            Button {
                                nomeCartella = c.nome
                                notaCartella = c.nota
                                daRinominare = c
                            } label: {
                                Label(L("Rinomina"), systemImage: "pencil")
                            }
                            .tint(Stile.grigioTesto)
                        }
                        .rigaPulita()
                }
                Button {
                    nomeCartella = ""
                    notaCartella = ""
                    nuovaCartella = true
                } label: {
                    Text(L("+ Nuova cartella"))
                        .font(Stile.carattere(15, .medio))
                        .foregroundColor(Stile.blu)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(RoundedRectangle(cornerRadius: 18)
                            .strokeBorder(Stile.blu.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                }
                .buttonStyle(.plain)
                .rigaPulita()
            } header: {
                TitoloElenco(testo: L("Cartelle"))
            }

            Section {
                let sciolte = archivio.stanze(in: nil)
                if archivio.stanze.isEmpty {
                    Text(L("Qui trovi gli ambienti che misuri, con il disegno quotato da mandare in PDF, CAD, Excel e 3D."))
                        .font(Stile.carattere(14))
                        .foregroundColor(Stile.grigioTesto)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Stile.grigioSfondo))
                        .rigaPulita()
                }
                ForEach(sciolte) { st in
                    RigaStanza(stanza: st, elimina: { stanzaDaEliminare = st }, sposta: { stanzaDaSpostare = st })
                }
                if !archivio.stanze.isEmpty {
                    Text(L("Scorri a sinistra per spostare o eliminare."))
                        .font(Stile.carattere(12))
                        .foregroundColor(Stile.grigioTesto)
                        .rigaPulita()
                }
            } header: {
                TitoloElenco(testo: archivio.cartelle.isEmpty ? L("Disegni") : L("Senza cartella"))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.white)
        .navigationTitle(L("I miei disegni"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(L("Nuova cartella"), isPresented: $nuovaCartella) {
            TextField(L("Cliente e indirizzo"), text: $nomeCartella)
            TextField(L("Piano o nota (facoltativo)"), text: $notaCartella)
            Button(L("Crea")) {
                let n = nomeCartella.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { archivio.nuovaCartella(n, nota: notaCartella.trimmingCharacters(in: .whitespaces)) }
            }
            Button(L("Annulla"), role: .cancel) {}
        } message: {
            Text(L("Per esempio: Rossi - Via Roma 12, Milano. Nella nota puoi scrivere il piano."))
        }
        .alert(L("Rinomina cartella"), isPresented: Binding(get: { daRinominare != nil }, set: { if !$0 { daRinominare = nil } })) {
            TextField(L("Cliente e indirizzo"), text: $nomeCartella)
            TextField(L("Piano o nota (facoltativo)"), text: $notaCartella)
            Button(L("Salva")) {
                if var c = daRinominare {
                    let n = nomeCartella.trimmingCharacters(in: .whitespaces)
                    if !n.isEmpty { c.nome = n }
                    c.nota = notaCartella.trimmingCharacters(in: .whitespaces)
                    archivio.aggiornaCartella(c)
                }
            }
            Button(L("Annulla"), role: .cancel) {}
        }
        .modifier(EliminaCartella(cartella: $cartellaDaEliminare))
        .modifier(AzioniStanza(daEliminare: $stanzaDaEliminare, daSpostare: $stanzaDaSpostare))
    }
}

/// Titolo di una sezione dell'elenco.
struct TitoloElenco: View {
    let testo: String
    var body: some View {
        Text(testo)
            .font(Stile.carattere(13, .medio))
            .foregroundColor(Stile.grigioTesto)
            .textCase(nil)
    }
}

extension View {
    /// Riga di una List senza righe grigie e con i margini dell'app.
    func rigaPulita() -> some View {
        self
            .listRowSeparator(.hidden)
            .listRowBackground(Color.white)
            .listRowInsets(EdgeInsets(top: 5, leading: 22, bottom: 5, trailing: 22))
    }
}

struct RigaCartella: View {
    let cartella: Cartella
    let quanti: Int

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "folder.fill")
                .font(.system(size: 20))
                .foregroundColor(Stile.blu)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(esadecimale: 0xEAF1FD)))
            VStack(alignment: .leading, spacing: 2) {
                Text(cartella.nome)
                    .font(Stile.carattere(16, .medio))
                    .foregroundColor(Stile.navy)
                    .lineLimit(2)
                Text([cartella.nota, quanti == 1 ? L("1 disegno") : L("{n} disegni", ["n": quanti])]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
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

/// Riga di un disegno con le azioni a scorrimento.
struct RigaStanza: View {
    let stanza: Stanza
    let elimina: () -> Void
    let sposta: () -> Void

    var body: some View {
        SchedaStanza(stanza: stanza)
            .background(NavigationLink(value: Destinazione.stanza(stanza.id)) { EmptyView() }.opacity(0))
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive, action: elimina) {
                    Label(L("Elimina"), systemImage: "trash")
                }
                Button(action: sposta) {
                    Label(L("Sposta"), systemImage: "folder")
                }
                .tint(Stile.blu)
            }
            .contextMenu {
                Button(action: sposta) { Label(L("Sposta in una cartella"), systemImage: "folder") }
                Button(role: .destructive, action: elimina) { Label(L("Elimina"), systemImage: "trash") }
            }
            .rigaPulita()
    }
}

/// Conferme per eliminare o spostare un disegno.
struct AzioniStanza: ViewModifier {
    @EnvironmentObject private var archivio: Archivio
    @Binding var daEliminare: Stanza?
    @Binding var daSpostare: Stanza?
    var dopoElimina: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(L("Eliminare {nome}?", ["nome": daEliminare?.nome ?? ""]),
                                isPresented: Binding(get: { daEliminare != nil }, set: { if !$0 { daEliminare = nil } }),
                                titleVisibility: .visible) {
                Button(L("Elimina il disegno"), role: .destructive) {
                    if let s = daEliminare {
                        archivio.elimina(s.id)
                        dopoElimina?()
                    }
                    daEliminare = nil
                }
                Button(L("Annulla"), role: .cancel) { daEliminare = nil }
            } message: {
                Text(L("Il disegno e il modello 3D vengono cancellati dal telefono. Poi puoi rifare la misura."))
            }
            .confirmationDialog(L("Sposta {nome}", ["nome": daSpostare?.nome ?? ""]),
                                isPresented: Binding(get: { daSpostare != nil }, set: { if !$0 { daSpostare = nil } }),
                                titleVisibility: .visible) {
                ForEach(archivio.cartelle) { c in
                    Button(c.nome) {
                        if let s = daSpostare { archivio.sposta(s.id, in: c.id) }
                        daSpostare = nil
                    }
                }
                Button(L("Senza cartella")) {
                    if let s = daSpostare { archivio.sposta(s.id, in: nil) }
                    daSpostare = nil
                }
                Button(L("Annulla"), role: .cancel) { daSpostare = nil }
            } message: {
                Text(archivio.cartelle.isEmpty ? L("Non hai ancora cartelle: creane una in I miei disegni.") : L("Scegli la cartella."))
            }
    }
}

/// Conferma per eliminare una cartella.
struct EliminaCartella: ViewModifier {
    @EnvironmentObject private var archivio: Archivio
    @Binding var cartella: Cartella?
    var dopo: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(L("Eliminare la cartella {nome}?", ["nome": cartella?.nome ?? ""]),
                                isPresented: Binding(get: { cartella != nil }, set: { if !$0 { cartella = nil } }),
                                titleVisibility: .visible) {
                Button(L("Elimina cartella e disegni"), role: .destructive) {
                    if let c = cartella { archivio.eliminaCartella(c.id, conDisegni: true); dopo?() }
                    cartella = nil
                }
                Button(L("Elimina solo la cartella")) {
                    if let c = cartella { archivio.eliminaCartella(c.id, conDisegni: false); dopo?() }
                    cartella = nil
                }
                Button(L("Annulla"), role: .cancel) { cartella = nil }
            } message: {
                Text(L("Se elimini solo la cartella, i disegni restano in I miei disegni."))
            }
    }
}

// MARK: - Una cartella

struct CartellaView: View {
    let id: UUID
    @EnvironmentObject private var archivio: Archivio
    @Environment(\.dismiss) private var chiudi
    @State private var rinomina = false
    @State private var nome = ""
    @State private var nota = ""
    @State private var daEliminare: Cartella?
    @State private var stanzaDaEliminare: Stanza?
    @State private var stanzaDaSpostare: Stanza?

    var body: some View {
        if let c = archivio.cartella(id) {
            contenuto(c)
        } else {
            Text(L("Cartella eliminata")).font(Stile.carattere(15)).foregroundColor(Stile.grigioTesto)
        }
    }

    private func contenuto(_ c: Cartella) -> some View {
        List {
            Section {
                if !c.nota.isEmpty {
                    Text(c.nota)
                        .font(Stile.carattere(14))
                        .foregroundColor(Stile.grigioTesto)
                        .rigaPulita()
                }
                RigaSezione(icona: "viewfinder", titolo: L("Nuova misura qui"),
                            testo: L("Il disegno finisce in questa cartella"), principale: true)
                    .background(NavigationLink(value: Destinazione.ambienti(RoomCaptureSession.isSupported ? .giro : .aMano, c.id)) {
                        EmptyView()
                    }.opacity(0))
                    .rigaPulita()

                let dentro = archivio.stanze(in: c.id)
                if dentro.isEmpty {
                    Text(L("La cartella è vuota. Misura un ambiente, oppure sposta qui un disegno da I miei disegni."))
                        .font(Stile.carattere(13))
                        .foregroundColor(Stile.grigioTesto)
                        .rigaPulita()
                }
                ForEach(dentro) { st in
                    RigaStanza(stanza: st, elimina: { stanzaDaEliminare = st }, sposta: { stanzaDaSpostare = st })
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.white)
        .navigationTitle(c.nome)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        nome = c.nome
                        nota = c.nota
                        rinomina = true
                    } label: { Label(L("Rinomina"), systemImage: "pencil") }
                    Button(role: .destructive) { daEliminare = c } label: {
                        Label(L("Elimina cartella"), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert(L("Rinomina cartella"), isPresented: $rinomina) {
            TextField(L("Cliente e indirizzo"), text: $nome)
            TextField(L("Piano o nota (facoltativo)"), text: $nota)
            Button(L("Salva")) {
                var nuova = c
                let n = nome.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { nuova.nome = n }
                nuova.nota = nota.trimmingCharacters(in: .whitespaces)
                archivio.aggiornaCartella(nuova)
            }
            Button(L("Annulla"), role: .cancel) {}
        }
        .modifier(EliminaCartella(cartella: $daEliminare, dopo: { chiudi() }))
        .modifier(AzioniStanza(daEliminare: $stanzaDaEliminare, daSpostare: $stanzaDaSpostare))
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


struct DettaglioView: View {
    let id: UUID
    @EnvironmentObject private var archivio: Archivio
    @State private var daMisurare: Scelta?
    @State private var daScrivere: Scelta?
    @State private var testoSpessore = ""
    @State private var esportaAperto = false
    @State private var modificaAperta = false
    @State private var aperturaScelta: IDScelto?
    @State private var daEliminare: Stanza?
    @State private var daSpostare: Stanza?
    @Environment(\.dismiss) private var chiudi
    @State private var errore: String?
    @State private var rinomina = false
    @State private var nuovoNome = ""

    var body: some View {
        if let s = archivio.stanza(id) {
            contenuto(s)
        } else {
            Text(L("Stanza non trovata")).font(Stile.carattere(15)).foregroundColor(Stile.grigioTesto)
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
                    Riquadro(titolo: L("Superficie"), valore: "\(Formato.area(s.area)) m²")
                    Riquadro(titolo: L("Altezza"), valore: "\(Formato.metri(s.altezza)) m")
                    Riquadro(titolo: L("Porte"), valore: "\(s.porte.count)")
                }
                Button {
                    modificaAperta = true
                } label: {
                    Label(L("Modifica disegno e misure"), systemImage: "hand.draw")
                }
                .buttonStyle(BottoneGrigio())
                if let c = s.cartella, let cartella = archivio.cartella(c) {
                    Label(cartella.nome, systemImage: "folder")
                        .font(Stile.carattere(13))
                        .foregroundColor(Stile.grigioTesto)
                }
                if !s.aperture.isEmpty {
                    titoloSezione(L("Porte e finestre"))
                    VStack(spacing: 0) {
                        ForEach(s.aperture) { ap in
                            rigaApertura(ap, s)
                        }
                    }
                }
                if !s.elencoImpianti.isEmpty || !s.elencoPilastri.isEmpty {
                    titoloSezione(L("Impianti e pilastri"))
                    VStack(spacing: 0) {
                        ForEach(s.elencoImpianti) { imp in
                            rigaSemplice(icona: imp.tipo.simbolo, testo: imp.tipo.nome,
                                         nota: imp.tipo == .luceSoffitto ? L("soffitto") : "h \(Formato.cm(imp.quota)) cm")
                        }
                        ForEach(s.elencoPilastri) { p in
                            rigaSemplice(icona: "square.fill", testo: L("Pilastro"),
                                         nota: "\(Formato.cm(p.larghezza)) × \(Formato.cm(p.profondita)) cm")
                        }
                    }
                }
                if !s.elencoArredi.isEmpty {
                    titoloSezione(L("Arredi"))
                    VStack(spacing: 0) {
                        ForEach(s.elencoArredi) { ar in
                            rigaSemplice(icona: ar.tipo.simbolo, testo: ar.tipo.nome,
                                         nota: ar.misure + " · h \(Formato.cm(ar.altezza))")
                        }
                    }
                }
                titoloSezione(L("Pareti"))
                VStack(spacing: 0) {
                    ForEach(Array(s.muri.enumerated()), id: \.element.id) { coppia in
                        rigaMuro(coppia.offset, coppia.element)
                    }
                }
                Text(L("Lo spessore del muro si misura sulla spalletta della porta. Entra nel disegno DXF."))
                    .font(Stile.carattere(12))
                    .foregroundColor(Stile.grigioTesto)
                    .lineSpacing(2)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom) {
            Button(L("Esporta PDF, CAD, Excel e 3D")) { esportaAperto = true }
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
                Menu {
                    Button {
                        nuovoNome = s.nome
                        rinomina = true
                    } label: { Label(L("Rinomina"), systemImage: "pencil") }
                    Button { modificaAperta = true } label: {
                        Label(L("Modifica disegno e misure"), systemImage: "hand.draw")
                    }
                    Button { daSpostare = s } label: { Label(L("Sposta in una cartella"), systemImage: "folder") }
                    Button(role: .destructive) { daEliminare = s } label: {
                        Label(L("Elimina il disegno"), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert(L("Nome della stanza"), isPresented: $rinomina) {
            TextField(L("Nome"), text: $nuovoNome)
            Button(L("Salva")) { cambiaNome(nuovoNome) }
            Button(L("Annulla"), role: .cancel) {}
        }
        .alert(L("Spessore del muro"), isPresented: scriviAperto) {
            TextField(L("Centimetri"), text: $testoSpessore)
                .keyboardType(.decimalPad)
            Button(L("Salva")) { salvaSpessoreScritto() }
            Button(L("Annulla"), role: .cancel) {}
        } message: {
            Text(L("Scrivi in centimetri quanto è spesso il muro, misurato sulla spalletta della porta."))
        }
        .alert(L("Attenzione"), isPresented: erroreAperto) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errore ?? "")
        }
        .fullScreenCover(item: $daMisurare) { scelta in
            MetroView(usa: { metri in imposta(spessore: metri, muro: scelta.id) })
        }
        .sheet(isPresented: $esportaAperto) {
            FoglioEsporta(stanza: s)
        }
        .fullScreenCover(isPresented: $modificaAperta) {
            ModificaView(stanza: s) { nuova in archivio.aggiorna(nuova) }
        }
        .sheet(item: $aperturaScelta) { scelta in
            if let ap = s.aperture.first(where: { $0.id == scelta.id }) {
                FoglioApertura(apertura: ap) { nuova in aggiorna(apertura: scelta.id, con: nuova) }
            }
        }
        .modifier(AzioniStanza(daEliminare: $daEliminare, daSpostare: $daSpostare, dopoElimina: { chiudi() }))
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
                Button {
                    aperturaScelta = IDScelto(id: ap.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(ap.tipo.nome) · \(Formato.cm(ap.larghezza)) × \(Formato.cm(ap.altezza)) cm")
                            .font(Stile.carattere(15))
                            .foregroundColor(Stile.navy)
                        if ap.tipo == .finestra {
                            Text(L("davanzale {n} cm da terra", ["n": Formato.cm(ap.davanzale)]) + " · " + L("tocca per cambiare"))
                                .font(Stile.carattere(12))
                                .foregroundColor(Stile.grigioTesto)
                        } else if ap.tipo == .porta {
                            Text(descrizionePorta(ap))
                                .font(Stile.carattere(12))
                                .foregroundColor(Stile.grigioTesto)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                if ap.tipo != .finestra, let m = s.muro(di: ap) {
                    menuSpessore(m)
                }
            }
            .padding(.vertical, 11)
            Divider()
        }
    }

    private func rigaSemplice(icona: String, testo: String, nota: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: icona)
                    .font(.system(size: 14))
                    .foregroundColor(Stile.blu)
                    .frame(width: 22)
                Text(testo).font(Stile.carattere(15)).foregroundColor(Stile.navy)
                Spacer()
                Text(nota).font(Stile.carattere(13)).foregroundColor(Stile.grigioTesto)
            }
            .padding(.vertical, 10)
            Divider()
        }
    }

    private func aggiorna(apertura id: UUID, con nuova: Apertura?) {
        guard var s = archivio.stanza(self.id), let i = s.aperture.firstIndex(where: { $0.id == id }) else { return }
        if let nuova = nuova { s.aperture[i] = nuova } else { s.aperture.remove(at: i) }
        archivio.aggiorna(s)
    }

    private func rigaMuro(_ i: Int, _ m: Muro) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("Parete {n}", ["n": i + 1]) + " · \(Formato.metri(m.lunghezza)) m")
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
                Label(L("Misura con la fotocamera"), systemImage: "camera.viewfinder")
            }
            Button {
                testoSpessore = m.spessore > 0 ? Formato.cm(m.spessore) : ""
                daScrivere = Scelta(id: m.id)
            } label: {
                Label(L("Scrivi a mano"), systemImage: "pencil")
            }
            if m.spessore > 0 {
                Button(role: .destructive) {
                    imposta(spessore: 0, muro: m.id)
                } label: {
                    Label(L("Togli lo spessore"), systemImage: "xmark")
                }
            }
        } label: {
            Text(m.spessore > 0 ? L("muro {n} cm", ["n": Formato.cm(m.spessore)]) : L("Spessore muro"))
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
    @State private var altezza = Formato.metri(Preferenze.altezzaStanza)

    private var misure: (Double, Double, Double)? {
        guard let l = Formato.numero(larghezza), let p = Formato.numero(lunghezza), let h = Formato.numero(altezza),
              l > 0, p > 0, h > 0 else { return nil }
        return (l, p, h)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Nome"), text: $nome)
                }
                Section {
                    campo(L("Larghezza"), $larghezza)
                    campo(L("Lunghezza"), $lunghezza)
                    campo(L("Altezza"), $altezza)
                } header: {
                    Text(L("Misure in metri"))
                } footer: {
                    Text(L("Usa il metro dell'app o un metro laser. Lo spessore dei muri lo aggiungi dopo."))
                }
            }
            .navigationTitle(L("Stanza a mano"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Annulla")) { chiudi() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Crea")) {
                        if let m = misure {
                            let n = nome.trimmingCharacters(in: .whitespaces)
                            crea(Stanza(nome: n.isEmpty ? L("Stanza") : n,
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

/// "battente a destra, verso dentro · tocca per cambiare"
func descrizionePorta(_ ap: Apertura) -> String {
    var t = ap.modoPorta.nome.lowercased()
    if ap.modoPorta.haVerso {
        t += ", " + (ap.versoPorta == .dentro ? L("verso dentro") : L("verso fuori"))
    }
    return t + " · " + L("tocca per cambiare")
}
