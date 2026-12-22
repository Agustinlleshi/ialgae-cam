import SwiftUI
import RoomPlan

// MARK: - Prima schermata: le tue stanze

struct Home: View {
    @EnvironmentObject private var archivio: Archivio
    @State private var percorso: [UUID] = []
    @State private var scansione = false
    @State private var aMano = false
    @State private var metro = false
    @State private var senzaLidar = false
    @State private var avviso: String?

    var body: some View {
        NavigationStack(path: $percorso) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    intestazione
                    Text("Misura la tua casa, stanza per stanza")
                        .font(Stile.carattere(30, .forte))
                        .foregroundColor(Stile.navy)
                        .lineSpacing(-2)
                        .padding(.top, 18)
                    Text("Fai un giro con il telefono: alla fine hai il disegno con tutte le quote, pronto per AutoCAD.")
                        .font(Stile.carattere(15))
                        .foregroundColor(Stile.grigioTesto)
                        .lineSpacing(3)
                        .padding(.top, 8)
                        .padding(.bottom, 20)
                    elenco
                    Text("Le misure sono un rilievo veloce: per un progetto le controlla il tecnico.")
                        .font(Stile.carattere(12))
                        .foregroundColor(Stile.grigioTesto)
                        .padding(.top, 16)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 20)
            }
            .safeAreaInset(edge: .bottom) { bottoni }
            .background(Color.white)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                DettaglioView(id: id)
            }
        }
        .fullScreenCover(isPresented: $scansione) {
            ScansioneView { stanza in
                scansione = false
                if let stanza = stanza { nuova(stanza) }
            }
        }
        .sheet(isPresented: $aMano) {
            StanzaAMano { s in
                archivio.aggiungi(s)
                apri(s.id)
            }
        }
        .fullScreenCover(isPresented: $metro) {
            MetroView(titolo: "Metro",
                      spiegazione: "Punta il cerchio su un punto e tocca Segna. Poi sul secondo punto.")
        }
        .alert("Serve un iPhone con LiDAR", isPresented: $senzaLidar) {
            Button("Stanza a mano") { aMano = true }
            Button("Va bene", role: .cancel) {}
        } message: {
            Text("Il giro automatico funziona sugli iPhone Pro e iPad Pro con LiDAR. Puoi scrivere le misure a mano, prese con il metro dell'app o con un metro laser.")
        }
        .alert("Attenzione", isPresented: Binding(get: { avviso != nil }, set: { if !$0 { avviso = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(avviso ?? "")
        }
    }

    private var intestazione: some View {
        HStack(spacing: 6) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(height: 34)
            Text("Misura casa")
                .font(Stile.carattere(16, .medio))
                .foregroundColor(Stile.grigioTesto)
            Spacer()
            BottoneTondo(simbolo: "ruler") { metro = true }
        }
        .padding(.top, 8)
    }

    @ViewBuilder private var elenco: some View {
        if archivio.stanze.isEmpty {
            Text("Ancora nessuna stanza. Tocca \"Misura una stanza\" e fai il giro con il telefono, piano, lungo le pareti.")
                .font(Stile.carattere(14))
                .foregroundColor(Stile.grigioTesto)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 20).fill(Stile.grigioSfondo))
        } else {
            Text("Le tue stanze")
                .font(Stile.carattere(13, .medio))
                .foregroundColor(Stile.grigioTesto)
                .padding(.bottom, 8)
            VStack(spacing: 12) {
                ForEach(archivio.stanze) { s in
                    NavigationLink(value: s.id) {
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
            }
        }
    }

    private var bottoni: some View {
        VStack(spacing: 10) {
            Button("Stanza a mano") { aMano = true }
                .buttonStyle(BottoneGrigio())
            Button("Misura una stanza") {
                if RoomCaptureSession.isSupported {
                    scansione = true
                } else {
                    senzaLidar = true
                }
            }
            .buttonStyle(BottoneBlu())
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.white)
    }

    private func nuova(_ catturata: CapturedRoom) {
        var s = Stanza(da: catturata, nome: "Stanza \(archivio.stanze.count + 1)")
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
            percorso.append(id)
        }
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
                Text(stanza.nome)
                    .font(Stile.carattere(16, .medio))
                    .foregroundColor(Stile.navy)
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
    let crea: (Stanza) -> Void
    @Environment(\.dismiss) private var chiudi
    @State private var nome = "Stanza"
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
                                        aperture: []))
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
