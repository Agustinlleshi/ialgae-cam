import SwiftUI
import ARKit
import SceneKit

/// Metro con la fotocamera: due punti, una misura. Serve per lo spessore del muro sulla spalletta della porta.
struct MetroView: View {
    var titolo = L("Misura lo spessore del muro")
    var spiegazione = L("Punta il cerchio sul bordo della spalletta, tocca Segna. Poi sull'altro bordo.")
    /// Se c'è, compare il bottone L("Usa questa misura") (metri).
    var usa: ((Double) -> Void)?

    @Environment(\.dismiss) private var chiudi
    @StateObject private var metro = ControlloMetro()

    var body: some View {
        ZStack {
            VistaAR(metro: metro).ignoresSafeArea()

            // mirino al centro
            Circle()
                .stroke(Color.white, lineWidth: 2)
                .frame(width: 34, height: 34)
                .overlay(Circle().fill(Color.white).frame(width: 5, height: 5))
                .shadow(color: .black.opacity(0.35), radius: 3)

            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    BottoneTondo(simbolo: "xmark") { chiudi() }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(titolo).font(Stile.carattere(15, .medio))
                        Text(spiegazione).font(Stile.carattere(13))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Stile.navy.opacity(0.78)))
                }
                Spacer()
                if let d = metro.distanza {
                    Text("\(Formato.cm(Double(d))) cm")
                        .font(Stile.carattere(40, .forte))
                        .foregroundColor(.white)
                        .padding(.horizontal, 22).padding(.vertical, 8)
                        .background(Capsule().fill(Stile.arancio))
                } else if metro.avviso != nil {
                    Text(metro.avviso ?? "")
                        .font(Stile.carattere(13, .medio))
                        .foregroundColor(.white)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Stile.navy.opacity(0.78)))
                }
                HStack(spacing: 10) {
                    Button(L("Ricomincia")) { metro.azzera() }
                        .buttonStyle(BottoneGrigio())
                        .frame(maxWidth: 140)
                    if let d = metro.distanza, let usa = usa {
                        Button(L("Usa {n} cm", ["n": Formato.cm(Double(d))])) {
                            usa(Double(d))
                            chiudi()
                        }
                        .buttonStyle(BottoneBlu())
                    } else {
                        Button(metro.punti.isEmpty ? L("Segna il primo bordo") : L("Segna l'altro bordo")) {
                            metro.segna()
                        }
                        .buttonStyle(BottoneBlu())
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .onDisappear { metro.ferma() }
    }
}

@MainActor
final class ControlloMetro: ObservableObject {
    let vista = ARSCNView(frame: .zero)
    @Published var punti: [simd_float3] = []
    @Published var avviso: String?
    private var nodi: [SCNNode] = []
    private var avviata = false

    var distanza: Float? {
        punti.count == 2 ? simd_distance(punti[0], punti[1]) : nil
    }

    func avvia() {
        guard !avviata else { return }
        avviata = true
        vista.automaticallyUpdatesLighting = true
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        // con il LiDAR la misura è molto più precisa
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        vista.session.run(config)
    }

    func ferma() { vista.session.pause() }

    func segna() {
        let centro = CGPoint(x: vista.bounds.midX, y: vista.bounds.midY)
        guard let domanda = vista.raycastQuery(from: centro, allowing: .estimatedPlane, alignment: .any),
              let colpo = vista.session.raycast(domanda).first else {
            avviso = L("Non vedo bene la superficie: avvicinati un po' e muovi piano il telefono.")
            return
        }
        avviso = nil
        if punti.count >= 2 { azzera() }
        let t = colpo.worldTransform.columns.3
        let p = simd_float3(t.x, t.y, t.z)
        punti.append(p)
        aggiungiPallino(p)
        if punti.count == 2 { aggiungiLinea(punti[0], punti[1]) }
    }

    func azzera() {
        nodi.forEach { $0.removeFromParentNode() }
        nodi = []
        punti = []
        avviso = nil
    }

    private func aggiungiPallino(_ p: simd_float3) {
        let sfera = SCNSphere(radius: 0.006)
        sfera.firstMaterial?.diffuse.contents = UIColor(red: 0x35 / 255, green: 0x73 / 255, blue: 0xE0 / 255, alpha: 1)
        sfera.firstMaterial?.lightingModel = .constant
        let nodo = SCNNode(geometry: sfera)
        nodo.simdPosition = p
        vista.scene.rootNode.addChildNode(nodo)
        nodi.append(nodo)
    }

    private func aggiungiLinea(_ a: simd_float3, _ b: simd_float3) {
        let sorgente = SCNGeometrySource(vertices: [SCNVector3(a.x, a.y, a.z), SCNVector3(b.x, b.y, b.z)])
        let elemento = SCNGeometryElement(indices: [Int32(0), Int32(1)], primitiveType: .line)
        let geometria = SCNGeometry(sources: [sorgente], elements: [elemento])
        geometria.firstMaterial?.diffuse.contents = UIColor(red: 0xB4 / 255, green: 0x53 / 255, blue: 0x09 / 255, alpha: 1)
        geometria.firstMaterial?.lightingModel = .constant
        let nodo = SCNNode(geometry: geometria)
        vista.scene.rootNode.addChildNode(nodo)
        nodi.append(nodo)
    }
}

struct VistaAR: UIViewRepresentable {
    let metro: ControlloMetro

    func makeUIView(context: Context) -> ARSCNView {
        metro.avvia()
        return metro.vista
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}
