import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Le scelte dell'utente, salvate sul telefono.
enum Preferenze {
    private static var d: UserDefaults { .standard }

    static var tecnico: String { d.string(forKey: "tecnicoNome") ?? "" }
    static var ditta: String { d.string(forKey: "tecnicoDitta") ?? "" }
    static var telefono: String { d.string(forKey: "tecnicoTelefono") ?? "" }
    static var email: String { d.string(forKey: "tecnicoEmail") ?? "" }

    /// Misure di partenza in metri.
    static var altezzaStanza: Double { Double(d.object(forKey: "altezzaStanzaCm") as? Int ?? 270) / 100 }
    static var spessoreMuro: Double { Double(d.object(forKey: "spessoreMuroCm") as? Int ?? 0) / 100 }
    static var portaLarghezza: Double { Double(d.object(forKey: "portaLarghezzaCm") as? Int ?? 80) / 100 }
    static var portaAltezza: Double { Double(d.object(forKey: "portaAltezzaCm") as? Int ?? 210) / 100 }

    static var fileLogo: URL { Archivio.cartella.appendingPathComponent("logo-ditta.png") }
    static var logo: UIImage? { UIImage(contentsOfFile: fileLogo.path) }

    /// Le righe "Rilevato da" per PDF e DXF (vuote se l'utente non ha scritto niente).
    static var righe: [String] {
        let prima = [tecnico, ditta].filter { !$0.isEmpty }.joined(separator: " · ")
        let seconda = [telefono, email].filter { !$0.isEmpty }.joined(separator: " · ")
        return [prima, seconda].filter { !$0.isEmpty }
    }

    /// Mette lo spessore di partenza ai muri che non ce l'hanno.
    static func applica(_ s: inout Stanza) {
        let sp = spessoreMuro
        guard sp > 0 else { return }
        for i in s.muri.indices where s.muri[i].spessore <= 0 { s.muri[i].spessore = sp }
    }
}

struct CopiaFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct ImpostazioniView: View {
    @EnvironmentObject private var archivio: Archivio
    @Environment(\.openURL) private var apri

    @AppStorage("tecnicoNome") private var tecnico = ""
    @AppStorage("tecnicoDitta") private var ditta = ""
    @AppStorage("tecnicoTelefono") private var telefono = ""
    @AppStorage("tecnicoEmail") private var email = ""
    @AppStorage("altezzaStanzaCm") private var altezzaCm = 270
    @AppStorage("spessoreMuroCm") private var spessoreCm = 0
    @AppStorage("portaLarghezzaCm") private var portaLCm = 80
    @AppStorage("portaAltezzaCm") private var portaHCm = 210

    @State private var fotoScelta: PhotosPickerItem?
    @State private var logo: UIImage? = Preferenze.logo
    @State private var copia: CopiaFile?
    @State private var scegliCopia = false
    @State private var messaggio: String?

    var body: some View {
        Form {
            Section(L("Generali")) {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { apri(url) }
                } label: {
                    HStack {
                        Label(L("Lingua"), systemImage: "globe")
                            .foregroundColor(Stile.navy)
                        Spacer()
                        Text(Lingua.nomeLingua)
                            .foregroundColor(Stile.grigioTesto)
                        Image(systemName: "arrow.up.forward.app")
                            .foregroundColor(Stile.grigioTesto)
                    }
                }
            }

            Section {
                TextField(L("Nome e cognome"), text: $tecnico)
                    .textContentType(.name)
                TextField(L("Ditta"), text: $ditta)
                    .textContentType(.organizationName)
                TextField(L("Telefono"), text: $telefono)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                TextField(L("Email"), text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack(spacing: 12) {
                    if let logo = logo {
                        Image(uiImage: logo)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 64, height: 40)
                    }
                    PhotosPicker(selection: $fotoScelta, matching: .images) {
                        Text(logo == nil ? L("Aggiungi logo") : L("Logo della ditta"))
                    }
                    Spacer()
                    if logo != nil {
                        Button(L("Togli logo"), role: .destructive) {
                            try? FileManager.default.removeItem(at: Preferenze.fileLogo)
                            logo = nil
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text(L("Nel PDF e nel DXF"))
            } footer: {
                Text(L("Questi dati restano sul telefono e compaiono solo nei file che esporti."))
            }

            Section {
                rigaNumero(L("Altezza stanza"), $altezzaCm)
                rigaNumero(L("Spessore muro"), $spessoreCm)
                rigaNumero(L("Porta standard") + " · " + L("Larghezza"), $portaLCm)
                rigaNumero(L("Porta standard") + " · " + L("Altezza"), $portaHCm)
            } header: {
                Text(L("Misure di partenza"))
            } footer: {
                Text(L("Valgono per le stanze nuove e le porte che aggiungi."))
            }

            Section {
                Button(L("Salva una copia dei disegni")) { salvaCopia() }
                Button(L("Ripristina da una copia")) { scegliCopia = true }
            } header: {
                Text(L("Copia di sicurezza"))
            } footer: {
                Text(L("La copia contiene disegni e cartelle. I modelli 3D della scansione restano sul telefono."))
            }
        }
        .navigationTitle(L("Impostazioni"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: fotoScelta) { _, nuova in
            guard let nuova = nuova else { return }
            Task {
                if let dati = try? await nuova.loadTransferable(type: Data.self),
                   let img = UIImage(data: dati),
                   let piccola = ImpostazioniView.riduci(img, lato: 600),
                   let png = piccola.pngData() {
                    try? png.write(to: Preferenze.fileLogo, options: .atomic)
                    logo = piccola
                }
            }
        }
        .sheet(item: $copia) { c in Condividi(elementi: [c.url]) }
        .fileImporter(isPresented: $scegliCopia, allowedContentTypes: [.json]) { risultato in
            guard case .success(let url) = risultato else { return }
            let accesso = url.startAccessingSecurityScopedResource()
            defer { if accesso { url.stopAccessingSecurityScopedResource() } }
            if let dati = try? Data(contentsOf: url), let n = archivio.ripristina(dati) {
                messaggio = L("Disegni ripristinati: {n}", ["n": n])
            } else {
                messaggio = L("Il file non è una copia di iAlgae Cam.")
            }
        }
        .alert(L("Copia di sicurezza"), isPresented: Binding(get: { messaggio != nil }, set: { if !$0 { messaggio = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messaggio ?? "")
        }
    }

    private func rigaNumero(_ nome: String, _ valore: Binding<Int>) -> some View {
        HStack {
            Text(nome)
            Spacer()
            TextField("0", value: valore, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 70)
            Text("cm").foregroundColor(Stile.grigioTesto)
        }
    }

    private func salvaCopia() {
        let url = Archivio.cartella.appendingPathComponent("iAlgae-Cam-copia.json")
        do {
            try archivio.copiaDati().write(to: url, options: .atomic)
            copia = CopiaFile(url: url)
        } catch {
            messaggio = L("Non sono riuscito a creare i file. Riprova.")
        }
    }

    static func riduci(_ img: UIImage, lato: CGFloat) -> UIImage? {
        let s = img.size
        let k = min(1, lato / max(s.width, s.height))
        let nuova = CGSize(width: s.width * k, height: s.height * k)
        return UIGraphicsImageRenderer(size: nuova).image { _ in img.draw(in: CGRect(origin: .zero, size: nuova)) }
    }
}
