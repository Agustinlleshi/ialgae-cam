import SwiftUI

struct IDScelto: Identifiable, Hashable { let id: UUID }

/// Cosa fa il dito sul disegno.
enum ModoModifica: String, CaseIterable, Identifiable {
    case angoli, misure, aperture, pilastri, impianti, arredi
    var id: String { rawValue }

    var nome: String {
        switch self {
        case .angoli: return L("Sposta angoli")
        case .misure: return L("Scrivi misure")
        case .aperture: return L("Porte e finestre")
        case .pilastri: return L("Pilastri")
        case .impianti: return L("Impianti")
        case .arredi: return L("Arredi")
        }
    }
    var aiuto: String {
        switch self {
        case .angoli: return L("Trascina gli angoli blu dove sono davvero.")
        case .misure: return L("Tocca una parete e scrivi la misura giusta. Puoi anche dividerla in due per fare una stanza a L.")
        case .aperture: return L("Tocca una porta o una finestra per cambiarla. Tocca un muro per aggiungere una porta.")
        case .pilastri: return L("Tocca dove c'è un pilastro per aggiungerlo. Trascinalo per spostarlo.")
        case .impianti: return L("Scegli l'impianto qui sotto e tocca il punto sul disegno. Trascinalo per spostarlo.")
        case .arredi: return L("Scegli l'arredo qui sotto e tocca il punto sul disegno. Trascinalo per spostarlo.")
        }
    }
}

/// Modifica a mano del disegno dopo la scansione.
struct ModificaView: View {
    let salva: (Stanza) -> Void
    @Environment(\.dismiss) private var chiudi

    private let originale: Stanza
    @State private var bozza: Stanza
    @State private var storia: [Stanza] = []
    @State private var modo: ModoModifica = .angoli
    @State private var scelto: UUID?
    @State private var tipoImpianto: TipoImpianto = .presa
    @State private var tipoArredo: TipoArredo = .tavoloTondo
    @State private var limiti: Limiti

    // trascinamento
    @State private var toccoIniziato = false
    @State private var prima: Stanza?
    @State private var estremi: [(Int, Bool)] = []
    @State private var posizioni: [UUID: Double] = [:]
    @State private var pilastroMosso: (UUID, Punto)?
    @State private var impiantoMosso: UUID?
    @State private var arredoMosso: (UUID, Punto)?
    /// Lente di ingrandimento mentre si trascina: punto del dito e misure da mostrare.
    @State private var lente: CGPoint?
    @State private var testoLente = ""

    // fogli
    @State private var foglioMuro: IDScelto?
    @State private var foglioApertura: IDScelto?
    @State private var foglioPilastro: IDScelto?
    @State private var foglioImpianto: IDScelto?
    @State private var foglioArredo: IDScelto?
    @State private var chiediUscita = false

    init(stanza: Stanza, salva: @escaping (Stanza) -> Void) {
        self.salva = salva
        originale = stanza
        _bozza = State(initialValue: stanza)
        _limiti = State(initialValue: Limiti.di(stanza, margine: 0.9))
    }

    var body: some View {
        VStack(spacing: 0) {
            barraAlta
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, size in
                        disegno(size).disegna(in: &ctx)
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in muovi(v, geo.size) }
                            .onEnded { v in fine(v, geo.size) }
                    )
                    if let dito = lente {
                        lenteView(dito: dito, size: geo.size)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 18).fill(Stile.grigioSfondo))
            .padding(.horizontal, 12)

            Text(modo.aiuto)
                .font(Stile.carattere(13))
                .foregroundColor(Stile.grigioTesto)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 8)

            if modo == .impianti { sceltaImpianto }
            if modo == .arredi { sceltaArredo }
            sceltaModo
            Button(L("Salva le modifiche")) {
                salva(bozza)
                chiudi()
            }
            .buttonStyle(BottoneBlu())
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 8)
        }
        .background(Color.white)
        .sheet(item: $foglioMuro) { s in foglioMuroView(s.id) }
        .sheet(item: $foglioApertura) { s in
            if let ap = bozza.aperture.first(where: { $0.id == s.id }) {
                FoglioApertura(apertura: ap) { nuova in aggiorna(apertura: s.id, con: nuova) }
            }
        }
        .sheet(item: $foglioPilastro) { s in foglioPilastroView(s.id) }
        .sheet(item: $foglioImpianto) { s in foglioImpiantoView(s.id) }
        .sheet(item: $foglioArredo) { s in foglioArredoView(s.id) }
        .confirmationDialog(L("Uscire senza salvare?"), isPresented: $chiediUscita, titleVisibility: .visible) {
            Button(L("Esci senza salvare"), role: .destructive) { chiudi() }
            Button(L("Salva ed esci")) {
                salva(bozza)
                chiudi()
            }
            Button(L("Continua a modificare"), role: .cancel) {}
        }
    }

    // MARK: - Barre

    private var barraAlta: some View {
        HStack(spacing: 10) {
            BottoneTondo(simbolo: "xmark") {
                if bozza != originale { chiediUscita = true } else { chiudi() }
            }
            Spacer()
            Text(L("Modifica {nome}", ["nome": bozza.nome]))
                .font(Stile.carattere(17, .forte))
                .foregroundColor(Stile.navy)
                .lineLimit(1)
            Spacer()
            Button {
                if let ultima = storia.popLast() {
                    bozza = ultima
                    scelto = nil
                }
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(storia.isEmpty ? Stile.grigioTesto.opacity(0.4) : Stile.navy)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Stile.grigioBottone))
            }
            .disabled(storia.isEmpty)
            .accessibilityLabel(L("Annulla l'ultima modifica"))
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var sceltaModo: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ModoModifica.allCases) { m in
                    Button {
                        modo = m
                        scelto = nil
                    } label: {
                        Text(m.nome)
                            .font(Stile.carattere(13.5, .medio))
                            .foregroundColor(modo == m ? .white : Stile.navy)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(RoundedRectangle(cornerRadius: 12).fill(modo == m ? Stile.blu : Stile.grigioBottone))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.top, 10)
    }

    private var sceltaImpianto: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TipoImpianto.allCases) { t in
                    Button { tipoImpianto = t } label: {
                        Label(t.nome, systemImage: t.simbolo)
                            .font(Stile.carattere(12.5, .medio))
                            .foregroundColor(tipoImpianto == t ? .white : Stile.navy)
                            .padding(.horizontal, 11)
                            .frame(height: 32)
                            .background(Capsule().fill(tipoImpianto == t ? Stile.navy : Color.white))
                            .overlay(Capsule().stroke(Stile.bordo, lineWidth: tipoImpianto == t ? 0 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.top, 8)
    }

    private var sceltaArredo: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TipoArredo.allCases) { t in
                    Button { tipoArredo = t } label: {
                        Label(t.nome, systemImage: t.simbolo)
                            .font(Stile.carattere(12.5, .medio))
                            .foregroundColor(tipoArredo == t ? .white : Stile.navy)
                            .padding(.horizontal, 11)
                            .frame(height: 32)
                            .background(Capsule().fill(tipoArredo == t ? Stile.navy : Color.white))
                            .overlay(Capsule().stroke(Stile.bordo, lineWidth: tipoArredo == t ? 0 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.top, 8)
    }

    // MARK: - Lente di ingrandimento

    private func lenteView(dito: CGPoint, size: CGSize) -> some View {
        let diametro: CGFloat = 124
        let zoom: CGFloat = 2.5
        let x = min(max(dito.x, diametro / 2 + 4), size.width - diametro / 2 - 4)
        // sopra il dito; se il dito è in alto, sotto
        let y = dito.y - 150 + diametro / 2 < diametro / 2 + 4 ? dito.y + 40 + diametro / 2 : dito.y - 150 + diametro / 2
        return ZStack {
            Canvas { ctx, lato in
                ctx.fill(Path(CGRect(origin: .zero, size: lato)), with: .color(.white))
                ctx.translateBy(x: lato.width / 2 - dito.x * zoom, y: lato.height / 2 - dito.y * zoom)
                ctx.scaleBy(x: zoom, y: zoom)
                disegno(size).disegna(in: &ctx)
            }
            // crocetta arancio sul punto preciso
            Path { p in
                p.move(to: CGPoint(x: diametro / 2 - 11, y: diametro / 2))
                p.addLine(to: CGPoint(x: diametro / 2 + 11, y: diametro / 2))
                p.move(to: CGPoint(x: diametro / 2, y: diametro / 2 - 11))
                p.addLine(to: CGPoint(x: diametro / 2, y: diametro / 2 + 11))
            }
            .stroke(Color(esadecimale: 0xB45309), lineWidth: 2)
            if !testoLente.isEmpty {
                VStack {
                    Spacer()
                    Text(testoLente)
                        .font(Stile.carattere(11, .forte))
                        .foregroundColor(Color(esadecimale: 0xB45309))
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.92)))
                        .padding(.bottom, 10)
                }
            }
        }
        .frame(width: diametro, height: diametro)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white, lineWidth: 3))
        .shadow(color: Stile.navy.opacity(0.28), radius: 11, y: 6)
        .position(x: x, y: y)
        .allowsHitTesting(false)
    }

    // MARK: - Disegno e tocchi

    private func disegno(_ size: CGSize) -> DisegnoPianta {
        DisegnoPianta(stanza: bozza, quote: true, size: size, limiti: limiti,
                      evidenzia: scelto, maniglie: modo == .angoli)
    }

    private func muovi(_ v: DragGesture.Value, _ size: CGSize) {
        let d = disegno(size)
        if !toccoIniziato {
            toccoIniziato = true
            inizia(at: d.metri(v.startLocation), tolleranza: 26 / d.scala)
        }
        let spostamento = hypot(v.translation.width, v.translation.height)
        guard spostamento > 4 else { return }
        let q = d.metri(v.location)

        if !estremi.isEmpty {
            let nuovo = Punto(x: (q.x * 100).rounded() / 100, y: (q.y * 100).rounded() / 100)
            for (i, sullaA) in estremi {
                if sullaA { bozza.muri[i].a = nuovo } else { bozza.muri[i].b = nuovo }
            }
            Geometria.riposiziona(&bozza, posizioni)
            testoLente = estremi.map { Formato.metri(bozza.muri[$0.0].lunghezza) }.joined(separator: " · ")
            lente = v.location
        } else if let pm = pilastroMosso, let i = bozza.elencoPilastri.firstIndex(where: { $0.id == pm.0 }) {
            bozza.elencoPilastri[i].centro = q + pm.1
            testoLente = ""
            lente = v.location
        } else if let id = impiantoMosso, let i = bozza.elencoImpianti.firstIndex(where: { $0.id == id }) {
            bozza.elencoImpianti[i].punto = q
            testoLente = ""
            lente = v.location
        } else if let am = arredoMosso, let i = bozza.elencoArredi.firstIndex(where: { $0.id == am.0 }) {
            bozza.elencoArredi[i].centro = q + am.1
            testoLente = bozza.elencoArredi[i].misure
            lente = v.location
        }
    }

    private func inizia(at q: Punto, tolleranza t: Double) {
        prima = bozza
        estremi = []
        pilastroMosso = nil
        impiantoMosso = nil
        arredoMosso = nil
        switch modo {
        case .angoli:
            if let angolo = Geometria.angoli(bozza.muri).min(by: { $0.distanza(q) < $1.distanza(q) }),
               angolo.distanza(q) < t {
                posizioni = Geometria.posizioni(bozza)
                for (i, m) in bozza.muri.enumerated() {
                    if m.a.distanza(angolo) < 0.06 { estremi.append((i, true)) }
                    if m.b.distanza(angolo) < 0.06 { estremi.append((i, false)) }
                }
            }
        case .pilastri:
            if let p = pilastro(at: q, tolleranza: t) {
                pilastroMosso = (p.id, p.centro - q)
                scelto = p.id
            }
        case .impianti:
            if let imp = impianto(at: q, tolleranza: t) {
                impiantoMosso = imp.id
                scelto = imp.id
            }
        case .arredi:
            if let ar = arredo(at: q, tolleranza: t) {
                arredoMosso = (ar.id, ar.centro - q)
                scelto = ar.id
            }
        default:
            break
        }
    }

    private func fine(_ v: DragGesture.Value, _ size: CGSize) {
        let d = disegno(size)
        let spostamento = hypot(v.translation.width, v.translation.height)
        if spostamento <= 4 {
            if let p = prima, p != bozza { bozza = p }
            tocco(at: d.metri(v.startLocation), tolleranza: 26 / d.scala)
        } else if let p = prima, p != bozza {
            storia.append(p)
            allarga()
        }
        toccoIniziato = false
        lente = nil
        prima = nil
        estremi = []
        pilastroMosso = nil
        impiantoMosso = nil
        arredoMosso = nil
    }

    /// Se un angolo è uscito dal disegno, rifà l'inquadratura.
    private func allarga() {
        let nuovi = Limiti.di(bozza, margine: 0.9)
        if nuovi.x0 < limiti.x0 || nuovi.x1 > limiti.x1 || nuovi.y0 < limiti.y0 || nuovi.y1 > limiti.y1 {
            limiti = nuovi
        }
    }

    private func ricorda() { storia.append(bozza) }

    private func tocco(at q: Punto, tolleranza t: Double) {
        switch modo {
        case .angoli, .misure:
            if let m = muro(at: q, tolleranza: t) {
                scelto = m.id
                foglioMuro = IDScelto(id: m.id)
            } else {
                scelto = nil
            }
        case .aperture:
            if let ap = apertura(at: q, tolleranza: t) {
                scelto = ap.id
                foglioApertura = IDScelto(id: ap.id)
            } else if let m = muro(at: q, tolleranza: t) {
                ricorda()
                let lungo = (q - m.a).scalare(m.direzione)
                let w = min(Preferenze.portaLarghezza, m.lunghezza)
                let pos = max(w / 2, min(m.lunghezza - w / 2, lungo))
                let nuova = Apertura(tipo: .porta, centro: m.a + m.direzione * pos, direzione: m.direzione,
                                     larghezza: w, altezza: min(Preferenze.portaAltezza, m.altezza), muro: m.id)
                bozza.aperture.append(nuova)
                scelto = nuova.id
                foglioApertura = IDScelto(id: nuova.id)
            } else {
                scelto = nil
            }
        case .pilastri:
            if let p = pilastro(at: q, tolleranza: t) {
                scelto = p.id
                foglioPilastro = IDScelto(id: p.id)
            } else {
                ricorda()
                let nuovo = Pilastro(centro: q)
                bozza.elencoPilastri.append(nuovo)
                scelto = nuovo.id
                allarga()
            }
        case .impianti:
            if let imp = impianto(at: q, tolleranza: t) {
                scelto = imp.id
                foglioImpianto = IDScelto(id: imp.id)
            } else {
                ricorda()
                let quota = tipoImpianto == .luceSoffitto ? bozza.altezza : tipoImpianto.quotaTipica
                let nuovo = Impianto(tipo: tipoImpianto, punto: q, quota: quota)
                bozza.elencoImpianti.append(nuovo)
                scelto = nuovo.id
                allarga()
            }
        case .arredi:
            if let ar = arredo(at: q, tolleranza: t) {
                scelto = ar.id
                foglioArredo = IDScelto(id: ar.id)
            } else {
                ricorda()
                let m = tipoArredo.misureTipiche
                let nuovo = Arredo(tipo: tipoArredo, centro: q, larghezza: m.0, profondita: m.1, altezza: m.2)
                bozza.elencoArredi.append(nuovo)
                scelto = nuovo.id
                allarga()
            }
        }
    }

    // MARK: - Cosa c'è sotto il dito

    private func muro(at q: Punto, tolleranza t: Double) -> Muro? {
        let m = bozza.muri.min { Geometria.distanza(q, da: $0.a, a: $0.b) < Geometria.distanza(q, da: $1.a, a: $1.b) }
        guard let m = m, Geometria.distanza(q, da: m.a, a: m.b) < t else { return nil }
        return m
    }

    private func apertura(at q: Punto, tolleranza t: Double) -> Apertura? {
        func dist(_ ap: Apertura) -> Double {
            Geometria.distanza(q, da: ap.centro - ap.direzione * (ap.larghezza / 2),
                               a: ap.centro + ap.direzione * (ap.larghezza / 2))
        }
        guard let ap = bozza.aperture.min(by: { dist($0) < dist($1) }), dist(ap) < t else { return nil }
        return ap
    }

    private func pilastro(at q: Punto, tolleranza t: Double) -> Pilastro? {
        bozza.elencoPilastri.first { p in
            abs(q.x - p.centro.x) < p.larghezza / 2 + t * 0.5 && abs(q.y - p.centro.y) < p.profondita / 2 + t * 0.5
        }
    }

    private func arredo(at q: Punto, tolleranza t: Double) -> Arredo? {
        bozza.elencoArredi.last { $0.contiene(q, margine: t * 0.3) }
    }

    private func impianto(at q: Punto, tolleranza t: Double) -> Impianto? {
        guard let i = bozza.elencoImpianti.min(by: { $0.punto.distanza(q) < $1.punto.distanza(q) }),
              i.punto.distanza(q) < t else { return nil }
        return i
    }

    // MARK: - Fogli di modifica

    private func aggiorna(apertura id: UUID, con nuova: Apertura?) {
        guard let i = bozza.aperture.firstIndex(where: { $0.id == id }) else { return }
        ricorda()
        if let nuova = nuova { bozza.aperture[i] = nuova } else { bozza.aperture.remove(at: i); scelto = nil }
    }

    @ViewBuilder
    private func foglioMuroView(_ id: UUID) -> some View {
        if let i = bozza.muri.firstIndex(where: { $0.id == id }) {
            let m = bozza.muri[i]
            FoglioNumeri(
                titolo: L("Parete {n}", ["n": i + 1]),
                spiegazione: L("Scrivi la misura giusta: la parete si allunga o si accorcia dalla sua fine, e la parete attaccata la segue."),
                campi: [
                    CampoNumero(nome: L("Lunghezza"), unita: "cm", valore: m.lunghezza * 100),
                    CampoNumero(nome: L("Altezza"), unita: "cm", valore: m.altezza * 100),
                    CampoNumero(nome: L("Spessore muro"), unita: "cm", valore: m.spessore * 100)
                ],
                testoElimina: L("Elimina parete"),
                salva: { valori in
                    ricorda()
                    if abs(valori[0] / 100 - m.lunghezza) > 0.004 {
                        Geometria.cambiaLunghezza(&bozza, muro: id, metri: valori[0] / 100)
                    }
                    if let j = bozza.muri.firstIndex(where: { $0.id == id }) {
                        if valori[1] > 10 { bozza.muri[j].altezza = valori[1] / 100 }
                        bozza.muri[j].spessore = max(0, min(valori[2], 200)) / 100
                    }
                    allarga()
                },
                elimina: {
                    ricorda()
                    bozza.muri.removeAll { $0.id == id }
                    bozza.aperture.removeAll { $0.muro == id }
                    scelto = nil
                },
                extra: (L("Dividi la parete in due (stanze a L)"), {
                    ricorda()
                    Geometria.dividi(&bozza, muro: id)
                    scelto = nil
                    modo = .angoli
                })
            )
        }
    }

    @ViewBuilder
    private func foglioPilastroView(_ id: UUID) -> some View {
        if let p = bozza.elencoPilastri.first(where: { $0.id == id }) {
            FoglioNumeri(
                titolo: L("Pilastro"),
                spiegazione: L("Misure del pilastro viste dall'alto. Per spostarlo, trascinalo sul disegno."),
                campi: [
                    CampoNumero(nome: L("Larghezza"), unita: "cm", valore: p.larghezza * 100),
                    CampoNumero(nome: L("Profondità"), unita: "cm", valore: p.profondita * 100)
                ],
                testoElimina: L("Elimina pilastro"),
                salva: { valori in
                    guard let i = bozza.elencoPilastri.firstIndex(where: { $0.id == id }) else { return }
                    ricorda()
                    if valori[0] >= 5 { bozza.elencoPilastri[i].larghezza = valori[0] / 100 }
                    if valori[1] >= 5 { bozza.elencoPilastri[i].profondita = valori[1] / 100 }
                },
                elimina: {
                    ricorda()
                    bozza.elencoPilastri.removeAll { $0.id == id }
                    scelto = nil
                }
            )
        }
    }

    @ViewBuilder
    private func foglioArredoView(_ id: UUID) -> some View {
        if let ar = bozza.elencoArredi.first(where: { $0.id == id }) {
            FoglioNumeri(
                titolo: ar.tipo.nome,
                spiegazione: L("Misure dell'arredo. Per spostarlo, trascinalo sul disegno."),
                campi: ar.tondo
                    ? [CampoNumero(nome: L("Diametro"), unita: "cm", valore: ar.larghezza * 100),
                       CampoNumero(nome: L("Altezza"), unita: "cm", valore: ar.altezza * 100)]
                    : [CampoNumero(nome: L("Larghezza"), unita: "cm", valore: ar.larghezza * 100),
                       CampoNumero(nome: L("Profondità"), unita: "cm", valore: ar.profondita * 100),
                       CampoNumero(nome: L("Altezza"), unita: "cm", valore: ar.altezza * 100),
                       CampoNumero(nome: L("Rotazione"), unita: "°", valore: ar.rotazione)],
                testoElimina: L("Elimina arredo"),
                salva: { valori in
                    guard let i = bozza.elencoArredi.firstIndex(where: { $0.id == id }) else { return }
                    ricorda()
                    if valori[0] >= 5 { bozza.elencoArredi[i].larghezza = valori[0] / 100 }
                    if ar.tondo {
                        if valori[1] >= 1 { bozza.elencoArredi[i].altezza = valori[1] / 100 }
                    } else {
                        if valori[1] >= 5 { bozza.elencoArredi[i].profondita = valori[1] / 100 }
                        if valori[2] >= 1 { bozza.elencoArredi[i].altezza = valori[2] / 100 }
                        bozza.elencoArredi[i].rotazione = valori[3].truncatingRemainder(dividingBy: 360)
                    }
                    allarga()
                },
                elimina: {
                    ricorda()
                    bozza.elencoArredi.removeAll { $0.id == id }
                    scelto = nil
                }
            )
        }
    }

    @ViewBuilder
    private func foglioImpiantoView(_ id: UUID) -> some View {
        if let imp = bozza.elencoImpianti.first(where: { $0.id == id }) {
            FoglioImpianto(impianto: imp) { nuovo in
                guard let i = bozza.elencoImpianti.firstIndex(where: { $0.id == id }) else { return }
                ricorda()
                if let nuovo = nuovo { bozza.elencoImpianti[i] = nuovo } else { bozza.elencoImpianti.remove(at: i); scelto = nil }
            }
        }
    }
}

// MARK: - Foglio con dei numeri da scrivere

struct CampoNumero {
    let nome: String
    let unita: String
    let valore: Double
}

struct FoglioNumeri: View {
    let titolo: String
    let spiegazione: String
    let campi: [CampoNumero]
    var testoElimina: String?
    let salva: ([Double]) -> Void
    var elimina: (() -> Void)?
    var extra: (String, () -> Void)?
    @Environment(\.dismiss) private var chiudi
    @State private var testi: [String]

    init(titolo: String, spiegazione: String, campi: [CampoNumero], testoElimina: String? = nil,
         salva: @escaping ([Double]) -> Void, elimina: (() -> Void)? = nil, extra: (String, () -> Void)? = nil) {
        self.extra = extra
        self.titolo = titolo
        self.spiegazione = spiegazione
        self.campi = campi
        self.testoElimina = testoElimina
        self.salva = salva
        self.elimina = elimina
        _testi = State(initialValue: campi.map { String(Int($0.valore.rounded())) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(titolo).font(Stile.carattere(22, .forte)).foregroundColor(Stile.navy)
            Text(spiegazione).font(Stile.carattere(13.5)).foregroundColor(Stile.grigioTesto).lineSpacing(2)
            ForEach(campi.indices, id: \.self) { i in
                RigaNumero(nome: campi[i].nome, unita: campi[i].unita, testo: $testi[i])
            }
            Button(L("Salva")) {
                salva(testi.enumerated().map { Formato.numero($0.element) ?? campi[$0.offset].valore })
                chiudi()
            }
            .buttonStyle(BottoneBlu())
            .padding(.top, 6)
            if let e = extra {
                Button(e.0) {
                    e.1()
                    chiudi()
                }
                .buttonStyle(BottoneGrigio())
            }
            if let t = testoElimina, let elimina = elimina {
                Button(t, role: .destructive) {
                    elimina()
                    chiudi()
                }
                .font(Stile.carattere(15, .medio))
                .frame(maxWidth: .infinity)
            }
            Spacer(minLength: 0)
        }
        .padding(22)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct RigaNumero: View {
    let nome: String
    let unita: String
    @Binding var testo: String

    var body: some View {
        HStack {
            Text(nome).font(Stile.carattere(15)).foregroundColor(Stile.navy)
            Spacer()
            TextField("0", text: $testo)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(Stile.carattere(17, .medio))
                .foregroundColor(Stile.navy)
                .frame(width: 90)
            Text(unita).font(Stile.carattere(14)).foregroundColor(Stile.grigioTesto).frame(width: 28, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(RoundedRectangle(cornerRadius: 12).fill(Stile.grigioSfondo))
    }
}

// MARK: - Porta o finestra

/// Cambia tipo, apertura e misure di una porta o finestra. nil = eliminata.
struct FoglioApertura: View {
    let salva: (Apertura?) -> Void
    @Environment(\.dismiss) private var chiudi
    @State private var ap: Apertura
    @State private var larghezza: String
    @State private var altezza: String
    @State private var davanzale: String

    init(apertura: Apertura, salva: @escaping (Apertura?) -> Void) {
        self.salva = salva
        _ap = State(initialValue: apertura)
        _larghezza = State(initialValue: Formato.cm(apertura.larghezza))
        _altezza = State(initialValue: Formato.cm(apertura.altezza))
        _davanzale = State(initialValue: Formato.cm(apertura.davanzale))
    }

    private let colonne = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(ap.tipo.nome).font(Stile.carattere(22, .forte)).foregroundColor(Stile.navy)

                Picker(L("Tipo"), selection: $ap.tipo) {
                    Text(L("Porta")).tag(TipoApertura.porta)
                    Text(L("Finestra")).tag(TipoApertura.finestra)
                    Text(L("Passaggio")).tag(TipoApertura.varco)
                }
                .pickerStyle(.segmented)

                if ap.tipo == .porta {
                    Text(L("Come si apre")).font(Stile.carattere(13, .medio)).foregroundColor(Stile.grigioTesto)
                    LazyVGrid(columns: colonne, spacing: 8) {
                        ForEach(ModoPorta.allCases) { m in
                            Button { ap.modo = m } label: {
                                Text(m.nome)
                                    .font(Stile.carattere(13.5, .medio))
                                    .foregroundColor(ap.modoPorta == m ? .white : Stile.navy)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(ap.modoPorta == m ? Stile.blu : Stile.grigioBottone))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if ap.modoPorta.haVerso {
                        Picker(L("Verso"), selection: Binding(get: { ap.versoPorta }, set: { ap.verso = $0 })) {
                            Text(L("Verso dentro")).tag(VersoPorta.dentro)
                            Text(L("Verso fuori")).tag(VersoPorta.fuori)
                        }
                        .pickerStyle(.segmented)
                    }
                    AnteprimaPorta(apertura: ap)
                        .frame(height: 120)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Stile.grigioSfondo))
                }

                Text(L("Misure")).font(Stile.carattere(13, .medio)).foregroundColor(Stile.grigioTesto).padding(.top, 4)
                RigaNumero(nome: L("Larghezza"), unita: "cm", testo: $larghezza)
                RigaNumero(nome: L("Altezza"), unita: "cm", testo: $altezza)
                if ap.tipo == .finestra {
                    RigaNumero(nome: L("Davanzale da terra"), unita: "cm", testo: $davanzale)
                }

                Button(L("Salva")) {
                    var nuova = ap
                    if let v = Formato.numero(larghezza), v >= 10 {
                        let w = v / 100
                        nuova.larghezza = w
                    }
                    if let v = Formato.numero(altezza), v >= 10 { nuova.altezza = v / 100 }
                    if let v = Formato.numero(davanzale), v >= 0 { nuova.davanzale = nuova.tipo == .finestra ? v / 100 : 0 }
                    salva(nuova)
                    chiudi()
                }
                .buttonStyle(BottoneBlu())
                .padding(.top, 6)
                Button(L(ap.tipo == .porta ? "Elimina porta" : ap.tipo == .finestra ? "Elimina finestra" : "Elimina passaggio"), role: .destructive) {
                    salva(nil)
                    chiudi()
                }
                .font(Stile.carattere(15, .medio))
                .frame(maxWidth: .infinity)
            }
            .padding(22)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

/// Disegnino della porta, con il muro orizzontale e la stanza sotto.
struct AnteprimaPorta: View {
    let apertura: Apertura

    var body: some View {
        Canvas { ctx, size in
            var ap = apertura
            ap.centro = Punto(x: 0, y: 0)
            ap.direzione = Punto(x: 1, y: 0)
            ap.larghezza = 1
            ap.muro = nil
            let muri = [Muro(a: Punto(x: -1.4, y: 0), b: Punto(x: -0.5, y: 0), altezza: 2.7),
                        Muro(a: Punto(x: 0.5, y: 0), b: Punto(x: 1.4, y: 0), altezza: 2.7)]
            let s = Stanza(nome: "", muri: muri, aperture: [])
            let d = DisegnoPianta(stanza: s, quote: false, size: size,
                                  limiti: Limiti(x0: -1.6, x1: 1.6, y0: -1.15, y1: 1.15))
            for m in muri {
                var path = Path()
                path.move(to: d.schermo(m.a))
                path.addLine(to: d.schermo(m.b))
                ctx.stroke(path, with: .color(Stile.navy), lineWidth: 4)
            }
            // la stanza è sotto il muro
            let simbolo = Geometria.simboloPorta(ap, centro: Punto(x: 0, y: -1))
            for (c, r, da, a) in simbolo.archi {
                var path = Path()
                let punti = Geometria.puntiArco(centro: c, raggio: r, da: da, a: a)
                if let primo = punti.first {
                    path.move(to: d.schermo(primo))
                    for q in punti.dropFirst() { path.addLine(to: d.schermo(q)) }
                }
                ctx.stroke(path, with: .color(Stile.blu), lineWidth: 1.5)
            }
            for (a, b) in simbolo.linee {
                var path = Path()
                path.move(to: d.schermo(a))
                path.addLine(to: d.schermo(b))
                ctx.stroke(path, with: .color(Stile.blu), lineWidth: 2)
            }
            for (a, b) in simbolo.tratteggi {
                var path = Path()
                path.move(to: d.schermo(a))
                path.addLine(to: d.schermo(b))
                ctx.stroke(path, with: .color(Stile.blu), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
            }
            let dentro = ctx.resolve(Text(L("dentro la stanza")).font(Stile.carattere(10)).foregroundColor(Stile.grigioTesto))
            ctx.draw(dentro, at: d.schermo(Punto(x: 0, y: -1.0)), anchor: .center)
        }
    }
}

// MARK: - Impianto

struct FoglioImpianto: View {
    let salva: (Impianto?) -> Void
    @Environment(\.dismiss) private var chiudi
    @State private var imp: Impianto
    @State private var quota: String

    init(impianto: Impianto, salva: @escaping (Impianto?) -> Void) {
        self.salva = salva
        _imp = State(initialValue: impianto)
        _quota = State(initialValue: Formato.cm(impianto.quota))
    }

    private let colonne = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(imp.tipo.nome).font(Stile.carattere(22, .forte)).foregroundColor(Stile.navy)
                LazyVGrid(columns: colonne, spacing: 8) {
                    ForEach(TipoImpianto.allCases) { t in
                        Button { imp.tipo = t } label: {
                            Label(t.nome, systemImage: t.simbolo)
                                .font(Stile.carattere(13.5, .medio))
                                .foregroundColor(imp.tipo == t ? .white : Stile.navy)
                                .frame(maxWidth: .infinity, minHeight: 42)
                                .background(RoundedRectangle(cornerRadius: 12).fill(imp.tipo == t ? Stile.blu : Stile.grigioBottone))
                        }
                        .buttonStyle(.plain)
                    }
                }
                RigaNumero(nome: imp.tipo == .luceSoffitto ? L("Altezza del soffitto") : L("Altezza da terra"),
                           unita: "cm", testo: $quota)
                Button(L("Salva")) {
                    var nuovo = imp
                    if let v = Formato.numero(quota), v >= 0 { nuovo.quota = v / 100 }
                    salva(nuovo)
                    chiudi()
                }
                .buttonStyle(BottoneBlu())
                .padding(.top, 6)
                Button(L("Elimina impianto"), role: .destructive) {
                    salva(nil)
                    chiudi()
                }
                .font(Stile.carattere(15, .medio))
                .frame(maxWidth: .infinity)
            }
            .padding(22)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
