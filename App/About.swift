import SwiftUI

struct About: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let release = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "\(release) (\(build))"
    }

    var body: some View {
        List {
            Section(header: SectionTitle("RayoAI")) {
                Image("logo_rayoai").frame(maxWidth: .infinity).accessibilityHidden(true)
                LabeledContent("Versión instalada", value: version)
                LabeledContent("Coautor y desarrollador", value: "Ángel De Jesús Alcántar Garza")
                LabeledContent("Coautora y diseñadora", value: "Jessica Herrera")
                Link("Contactar con el desarrollador", destination: URL(string: "mailto:contacto@rayoscompany.com")!)
                Link("Visitar sitio web", destination: URL(string: "https://rayoscompany.com/")!)
            }
            Section(header: SectionTitle("Novedades de iOS")) {
                Text("Cámara guiada con indicaciones de voz, lectura local de QR y PDF, conversaciones multimodales y Gemini Live.")
            }
            Section(header: SectionTitle("Privacidad")) {
                Text("La clave se guarda en el llavero de este dispositivo. Para eliminarla, vacía el campo y pulsa Guardar clave. Puedes borrar las conversaciones en Historial.")
                Text("Las imágenes y el audio de Live se envían durante la sesión. El modo proactivo envía fotos periódicamente. El análisis con inteligencia artificial puede cometer errores.")
                Link("Privacidad de Google", destination: URL(string: "https://policies.google.com/privacy")!)
                Link("Condiciones de Gemini", destination: URL(string: "https://ai.google.dev/gemini-api/terms")!)
            }
        }.navigationTitle("Acerca de")
    }
}

@MainActor
func openSystemSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
    }
}

struct Welcome: View {
    @Environment(\.colorScheme) private var scheme
    var finish: ((Bool) -> Void)? = nil

    var body: some View {
        List {
            Section {
                Image("logo_rayoai").frame(maxWidth: .infinity).accessibilityHidden(true)
                Text("RayoAI describe imágenes y videos, lee documentos y responde preguntas sobre tu entorno.")
                if finish != nil {
                    Text("Para empezar, configura tu clave de Google AI Studio en Ajustes. También puedes explorar la app sin enviar nada.")
                }
            }
            Section {
                if let finish {
                    Button { finish(true) } label: {
                        Text("Configurar Gemini").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                    .buttonBorderShape(.capsule)
                }
                NavigationLink("No sé cómo obtener una clave de API") {
                    List {
                        Text("1. Abre Google AI Studio e inicia sesión con tu cuenta de Google.")
                        Link("Obtener clave en Google AI Studio", destination: URL(string: "https://aistudio.google.com/apikey")!)
                        Text("2. Crea una clave de API, selecciona un proyecto y copia la clave. No la compartas.")
                        Text("3. Vuelve a Ajustes de RayoAI, pega la clave y pulsa Guardar clave. Revisa qué recibe Google antes de permitir el envío.")
                        Text("Si un modelo no está disponible, RayoAI puede probar otros modelos. El uso de la API puede generar cargos.")
                        if let finish {
                            Button("Configurar Gemini") { finish(true) }.frame(minHeight: 44)
                        }
                    }.navigationTitle("Cómo obtener una clave")
                }
                if let finish {
                    Button("Explorar la app") { finish(false) }.frame(minHeight: 44)
                }
            }
            Section(header: SectionTitle("Primeros pasos")) {
                Text("En Inicio, escribe una pregunta o adjunta una foto y pulsa Enviar a Gemini. En Historial puedes retomar la conversación.")
            }
            Section(header: SectionTitle("Permisos")) {
                Text("La cámara y el micrófono se solicitan al usar esas funciones. Puedes elegir fotos sin dar acceso a toda la galería.")
                Text("Puedes cambiar los permisos en los ajustes de iOS.")
                if finish == nil {
                    Button("Abrir ajustes de iOS") { openSystemSettings() }.frame(minHeight: 44)
                }
            }
        }
        .navigationTitle("Bienvenido a RayoAI")
        .navigationBarTitleDisplayMode(.inline)
    }
}
