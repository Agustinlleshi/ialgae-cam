import Foundation

/// Testo tradotto. La chiave è la frase italiana (vedi le cartelle xx.lproj/Localizable.strings).
/// I valori sostituiscono i segnaposto tra graffe: L("Parete {n}", ["n": 2]).
func L(_ chiave: String, _ valori: [String: Any] = [:]) -> String {
    var testo = Bundle.main.localizedString(forKey: chiave, value: chiave, table: nil)
    for (k, v) in valori {
        testo = testo.replacingOccurrences(of: "{\(k)}", with: "\(v)")
    }
    return testo
}

/// La lingua in cui gira l'app (quella del telefono, o quella scelta in Impostazioni > iAlgae Cam > Lingua).
enum Lingua {
    static var codice: String { Bundle.main.preferredLocalizations.first ?? "it" }
    /// Inglese e irlandese usano il punto, le altre lingue la virgola.
    static var separatore: String { ["en", "ga"].contains(codice) ? "." : "," }
    static var locale: Locale { Locale(identifier: codice) }
    static var nomeLingua: String {
        ["it": "Italiano", "en": "English", "fr": "Français", "de": "Deutsch", "es": "Español", "sq": "Shqip",
         "nl": "Nederlands", "pl": "Polski", "fi": "Suomi", "sv": "Svenska", "nb": "Norsk", "hu": "Magyar",
         "ga": "Gaeilge", "is": "Íslenska"][codice] ?? codice
    }
    /// Polacco e ungherese hanno lettere che servono la tabella 1250 nel DXF.
    static var dxf1250: Bool { ["pl", "hu"].contains(codice) }

    /// Sigla corta dal nome tradotto: iniziali di due parole, o le prime tre lettere.
    static func sigla(_ nome: String) -> String {
        let pulito = nome.folding(options: .diacriticInsensitive, locale: nil).uppercased()
        let parole = pulito.split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init)
            .filter { $0.count > 2 || ($0.count >= 2 && $0.allSatisfy { $0.isLetter }) }
        guard let prima = parole.first else { return String(pulito.prefix(2)) }
        if parole.count > 1, let a = prima.first, let b = parole[1].first { return "\(a)\(b)" }
        return String(prima.prefix(3))
    }
}
