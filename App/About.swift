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
                Image("logo_rayoai").accessibilityHidden(true)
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

struct Welcome: View {
    var body: some View {
        Section(header: SectionTitle("Bienvenido a RayoAI")) {
            Text("RayoAI describe imágenes y videos, lee documentos y responde preguntas sobre tu entorno.")
            Text("Para usar Gemini, inicia sesión en Google AI Studio, crea una clave de API, cópiala y guárdala aquí. Revisa los límites de tu cuenta antes de enviar.")
            Text("Si un modelo no está disponible, RayoAI puede probar otros modelos. El uso de la API puede generar cargos.")
        }
    }
}
