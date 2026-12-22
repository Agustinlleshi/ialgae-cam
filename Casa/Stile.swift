import SwiftUI

/// Colori e caratteri di iAlgae (skill ialgae-grafica).
enum Stile {
    static let blu = Color(esadecimale: 0x3573E0)
    static let bluScuro = Color(esadecimale: 0x2D60CF)
    static let navy = Color(esadecimale: 0x101729)
    static let grigioTesto = Color(esadecimale: 0x5F6368)
    static let grigioBottone = Color(esadecimale: 0xF2F3F4)
    static let grigioSfondo = Color(esadecimale: 0xF8FAFC)
    static let bordo = Color(esadecimale: 0xE6E9EF)
    /// Solo app per l'edilizia: avvisi, spessori, misure da controllare.
    static let arancio = Color(esadecimale: 0xB45309)

    static func carattere(_ grandezza: CGFloat, _ peso: Peso = .normale) -> Font {
        Font.custom(peso.nomeFont, size: grandezza)
    }

    enum Peso {
        case normale, medio, forte
        var nomeFont: String {
            switch self {
            case .normale: return "Manrope-Regular"
            case .medio: return "Manrope-SemiBold"
            case .forte: return "Manrope-ExtraBold"
            }
        }
    }
}

extension Color {
    init(esadecimale v: UInt32) {
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}

/// Bottone principale: blu pieno, a pillola (uno solo per schermata).
struct BottoneBlu: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Stile.carattere(17, .medio))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Capsule().fill(configuration.isPressed ? Stile.bluScuro : Stile.blu))
    }
}

/// Bottone secondario: grigio, angoli poco arrotondati.
struct BottoneGrigio: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Stile.carattere(15, .medio))
            .foregroundColor(Stile.navy)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 12).fill(Stile.grigioBottone.opacity(configuration.isPressed ? 0.6 : 1)))
    }
}

/// Bottone tondo grigio con un'icona (in alto nelle schermate).
struct BottoneTondo: View {
    let simbolo: String
    let azione: () -> Void
    var body: some View {
        Button(action: azione) {
            Image(systemName: simbolo)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Stile.navy)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Stile.grigioBottone))
        }
    }
}

/// Riquadro con un numero (Superficie, Altezza, Porte...).
struct Riquadro: View {
    let titolo: String
    let valore: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titolo).font(Stile.carattere(12)).foregroundColor(Stile.grigioTesto)
            Text(valore).font(Stile.carattere(18, .forte)).foregroundColor(Stile.navy)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Stile.grigioSfondo))
    }
}

/// Foglio di condivisione di iOS (Mail, WhatsApp, File, AirDrop...).
struct Condividi: UIViewControllerRepresentable {
    let elementi: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: elementi, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
