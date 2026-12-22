# iAlgae Misura casa (versione di prova)

App per iPhone, nativa in Swift (SwiftUI + RoomPlan + ARKit). Misuri la casa stanza per stanza
e alla fine hai il disegno con tutte le quote, pronto per AutoCAD.

- **Giro della stanza** con RoomPlan (iPhone Pro / iPad Pro con LiDAR): pareti, porte, finestre, passaggi, altezza
- **Pianta raddrizzata** con le quote di ogni parete, superficie in m², altezza media
- **Spessore del muro** sulla spalletta della porta: con il metro della fotocamera (due punti) oppure scritto a mano
- **Metro** con la fotocamera per qualsiasi misura (con il LiDAR è molto più preciso)
- **Pagina di benvenuto** con il logo iAlgae grande, il saluto e 4 sezioni: Misura con il telefono, Scrivi le misure, Metro, I miei disegni
- **Cosa misuriamo oggi?**: tessere degli ambienti (camera, soggiorno, cucina, bagno, capannone, magazzino, oppure "Altro ambiente" con il nome che vuoi: box, cantina, soffitta...). Tocchi e parte subito la misura
- **Stanza a mano** per i telefoni senza LiDAR: larghezza, lunghezza, altezza
- **Esporta**: DXF per AutoCAD (layer MURI, PORTE, FINESTRE, QUOTE, TESTI, misure in metri),
  CSV per Excel (separatore ;), modello 3D USDZ della stanza
- Tutto resta sul telefono (Documenti/stanze.json). Nessun account, nessun server.

Le misure sono un rilievo veloce: per un progetto le controlla il tecnico.

## Costruire
Il progetto Xcode si crea da `project.yml` con XcodeGen (lo fa da solo il workflow).
GitHub → Actions → "Costruisci app iPhone" → Run workflow. Parte SOLO a mano.
- Senza chiavi Apple: controlla solo che l'app si costruisca.
- Con le chiavi: firma e manda su TestFlight. Servono nei Secrets di questo repository:
  APPLE_API_KEY_P8, APPLE_API_KEY_ID, APPLE_API_ISSUER_ID, APPLE_TEAM_ID (le stesse delle altre app).
- Su App Store Connect deve esistere l'app con Bundle ID `com.ialgae.misuracasa`.
- Serve iOS 17 o più nuovo.

## Prossimi passi
- Più stanze insieme nella stessa pianta (tutta la casa)
- Spessore dei muri preso da due stanze vicine
- PDF A3 da stampare in scala

Carattere Manrope: SIL Open Font License 1.1 (Casa/Font/OFL.txt).

Team iAlgae
