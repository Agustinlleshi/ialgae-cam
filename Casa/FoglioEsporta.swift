import SwiftUI

struct FileDaMandare: Identifiable {
    let id = UUID()
    let file: [URL]
}

/// Il foglio che si apre con "Esporta": l'utente sceglie i formati.
@MainActor
struct FoglioEsporta: View {
    let stanza: Stanza
    @State private var scelti: Set<TipoFile> = [.pdf, .dxf, .modello3D]
    @State private var condivisione: FileDaMandare?
    @State private var errore: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                Text(L("Esporta {nome}", ["nome": stanza.nome]))
                    .font(Stile.carattere(22, .forte))
                    .foregroundColor(Stile.navy)
                    .padding(.top, 22)
                Text(L("Scegli i file. Li mandi per mail, WhatsApp o AirDrop, oppure li salvi in File."))
                    .font(Stile.carattere(14))
                    .foregroundColor(Stile.grigioTesto)
                    .lineSpacing(2)
                    .padding(.bottom, 8)

                ForEach(TipoFile.allCases) { tipo in
                    riga(tipo)
                }

                Button(scelti.count == 1 ? L("Condividi il file") : L("Condividi i file")) { condividi() }
                    .buttonStyle(BottoneBlu())
                    .disabled(scelti.isEmpty)
                    .opacity(scelti.isEmpty ? 0.5 : 1)
                    .padding(.top, 8)
                Button(L("Tutto in un file ZIP")) { zip() }
                    .buttonStyle(BottoneGrigio())
                Text(L("Per la mail lo ZIP è il più sicuro: un solo allegato con dentro tutto."))
                    .font(Stile.carattere(12))
                    .foregroundColor(Stile.grigioTesto)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(Color.white)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(item: $condivisione) { pacchetto in
            Condividi(elementi: pacchetto.file)
        }
        .alert(L("Attenzione"), isPresented: Binding(get: { errore != nil }, set: { if !$0 { errore = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errore ?? "")
        }
    }

    private func riga(_ tipo: TipoFile) -> some View {
        let attivo = scelti.contains(tipo)
        return Button {
            if attivo { scelti.remove(tipo) } else { scelti.insert(tipo) }
        } label: {
            HStack(spacing: 14) {
                Text(tipo.sigla)
                    .font(Stile.carattere(12.5, .forte))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(tipo.colore))
                VStack(alignment: .leading, spacing: 2) {
                    Text(tipo.titolo)
                        .font(Stile.carattere(15.5, .medio))
                        .foregroundColor(Stile.navy)
                    Text(tipo.spiegazione)
                        .font(Stile.carattere(12.5))
                        .foregroundColor(Stile.grigioTesto)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                ZStack {
                    Circle()
                        .strokeBorder(attivo ? Stile.blu : Stile.bordo, lineWidth: 2)
                        .background(Circle().fill(attivo ? Stile.blu : Color.white))
                    if attivo {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 24, height: 24)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16).strokeBorder(attivo ? Stile.blu.opacity(0.35) : Stile.bordo))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func condividi() {
        do {
            condivisione = FileDaMandare(file: try Esporta.file(per: stanza, tipi: scelti))
        } catch {
            errore = L("Non sono riuscito a creare i file. Riprova.")
        }
    }

    private func zip() {
        do {
            condivisione = FileDaMandare(file: [try Esporta.zip(per: stanza)])
        } catch {
            errore = L("Non sono riuscito a creare lo ZIP. Prova a condividere i file.")
        }
    }
}

/// Il foglio A4 del PDF: intestazione, pianta quotata, tabella delle misure.
struct FoglioPDF: View {
    let stanza: Stanza

    private var data: String {
        let df = DateFormatter()
        df.locale = Lingua.locale
        df.dateFormat = "d MMMM yyyy"
        return df.string(from: stanza.data)
    }

    private struct Riga: Identifiable {
        let id = UUID()
        let nome: String
        let larghezza: String
        let altezza: String
        let note: String
    }

    private var righe: [Riga] {
        var r: [Riga] = []
        for (i, m) in stanza.muri.enumerated() {
            r.append(Riga(nome: L("Parete {n}", ["n": i + 1]), larghezza: "\(Formato.metri(m.lunghezza)) m",
                          altezza: "\(Formato.metri(m.altezza)) m",
                          note: m.spessore > 0 ? L("muro {n} cm", ["n": Formato.cm(m.spessore)]) : ""))
        }
        var conta: [TipoApertura: Int] = [:]
        for ap in stanza.aperture {
            conta[ap.tipo, default: 0] += 1
            r.append(Riga(nome: "\(ap.tipo.nome) \(conta[ap.tipo]!)", larghezza: "\(Formato.cm(ap.larghezza)) cm",
                          altezza: "\(Formato.cm(ap.altezza)) cm",
                          note: ap.tipo == .finestra ? L("davanzale {n} cm da terra", ["n": Formato.cm(ap.davanzale)])
                            : (ap.tipo == .porta ? ap.modoPorta.nome.lowercased() : "")))
        }
        for (i, p) in stanza.elencoPilastri.enumerated() {
            r.append(Riga(nome: "\(L("Pilastro")) \(i + 1)", larghezza: "\(Formato.cm(p.larghezza)) cm",
                          altezza: "\(Formato.metri(stanza.altezza)) m", note: L("profondità {n} cm", ["n": Formato.cm(p.profondita)])))
        }
        for ar in stanza.elencoArredi {
            r.append(Riga(nome: ar.tipo.nome, larghezza: ar.tondo ? "Ø \(Formato.cm(ar.larghezza)) cm" : "\(Formato.cm(ar.larghezza)) cm",
                          altezza: "\(Formato.cm(ar.altezza)) cm",
                          note: ar.tondo ? L("arredo") : L("profondità {n} cm", ["n": Formato.cm(ar.profondita)])))
        }
        for imp in stanza.elencoImpianti {
            r.append(Riga(nome: imp.tipo.nome, larghezza: "", altezza: imp.tipo == .luceSoffitto ? L("soffitto") : "h \(Formato.cm(imp.quota)) cm",
                          note: L("impianto")))
        }
        return r
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Image("Logo").resizable().scaledToFit().frame(height: 24)
                Text("CAM")
                    .font(Stile.carattere(9, .forte))
                    .tracking(1.2)
                    .foregroundColor(Color(esadecimale: 0x2B689D))
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(esadecimale: 0xE3F2FD)))
                Spacer()
                Text(L("Rilievo del {data}", ["data": data]))
                    .font(Stile.carattere(9))
                    .foregroundColor(Stile.grigioTesto)
            }
            Rectangle().fill(Stile.bordo).frame(height: 1).padding(.vertical, 12)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(stanza.nome)
                        .font(Stile.carattere(20, .forte))
                        .foregroundColor(Stile.navy)
                    Text("\(Formato.area(stanza.area)) m² · \(L("altezza")) \(Formato.metri(stanza.altezza)) m")
                        .font(Stile.carattere(10))
                        .foregroundColor(Stile.grigioTesto)
                    // chi ha fatto il rilievo (dalle Impostazioni)
                    ForEach(Array(Preferenze.righe.enumerated()), id: \.offset) { i, riga in
                        Text(i == 0 ? L("Rilevato da") + ": " + riga : riga)
                            .font(Stile.carattere(9, i == 0 ? .medio : .normale))
                            .foregroundColor(Stile.navy)
                            .padding(.top, i == 0 ? 6 : 0)
                    }
                }
                Spacer()
                if let logo = Preferenze.logo {
                    Image(uiImage: logo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 120, maxHeight: 48, alignment: .topTrailing)
                }
            }

            Pianta(stanza: stanza)
                .frame(height: 360)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)

            VStack(spacing: 0) {
                rigaTabella(L("Elemento"), L("Larghezza"), L("Altezza"), L("Note"), intestazione: true)
                ForEach(righe.prefix(24)) { r in
                    rigaTabella(r.nome, r.larghezza, r.altezza, r.note, intestazione: false)
                }
            }

            Spacer(minLength: 8)
            Text(L("Rilievo veloce fatto con il telefono: per un progetto le misure le controlla il tecnico."))
                .font(Stile.carattere(8.5))
                .foregroundColor(Stile.grigioTesto)
            Text("iAlgae Cam · ialgae.com")
                .font(Stile.carattere(8.5, .medio))
                .foregroundColor(Stile.grigioTesto)
                .padding(.top, 2)
        }
        .padding(40)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .background(Color.white)
    }

    private func rigaTabella(_ a: String, _ b: String, _ c: String, _ d: String, intestazione: Bool) -> some View {
        let font = Stile.carattere(9, intestazione ? .medio : .normale)
        let colore = intestazione ? Stile.grigioTesto : Stile.navy
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(a).frame(width: 120, alignment: .leading)
                Text(b).frame(width: 90, alignment: .leading)
                Text(c).frame(width: 90, alignment: .leading)
                Text(d).frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(font)
            .foregroundColor(colore)
            .padding(.vertical, 4)
            Rectangle().fill(Stile.bordo).frame(height: 0.6)
        }
    }
}
