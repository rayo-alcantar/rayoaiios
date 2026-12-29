import AppIntents
import Foundation
import RayoCore
import UIKit
import UniformTypeIdentifiers

struct DescribeScreenshot: AppIntent {
    static var title: LocalizedStringResource = "Describir captura con RayoAI"
    static var description = IntentDescription("Recibe una imagen de Atajos y envía la captura a Gemini para describir controles y texto.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @Parameter(title: "Captura de pantalla", supportedTypeIdentifiers: ["public.image"])
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Describir \(\.$screenshot)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let preferences = UserDefaults.standard
        guard preferences.bool(forKey: "consent"), preferences.bool(forKey: "quickCapture"),
              let key = try? Credential.read(), !key.isEmpty else {
            throw CaptureFailure.disabled
        }
        guard let image = UIImage(data: screenshot.data), let data = image.jpegData(compressionQuality: 0.9) else {
            throw CaptureFailure.invalid
        }
        let question = String(localized: "Describe esta captura de pantalla para una persona ciega. Incluye el texto visible, controles importantes y el contexto de la pantalla. No agregues información que no sea visible.")
        let turn = try await Gemini.send(key: key, model: preferences.string(forKey: "model") ?? Gemini.models[0],
            detail: DescriptionDetail(rawValue: preferences.string(forKey: "detail") ?? "") ?? .extensive,
            language: Locale.preferredLanguages.first ?? "es", history: [], question: question,
            media: [Media(data, mimeType: "image/jpeg")])
        var chat = Conversation()
        chat.append(turn)
        chat.title = String(turn.answer.prefix(72))
        let archive = Archive(root: URL.applicationSupportDirectory.appending(path: "Conversations"))
        try await archive.save(chat)
        return .result(value: turn.answer)
    }

    enum CaptureFailure: LocalizedError {
        case disabled, invalid
        var errorDescription: String? {
            switch self {
            case .disabled: String(localized: "Activa Captura rápida, guarda la clave y autoriza Gemini en Ajustes de RayoAI.")
            case .invalid: String(localized: "No se pudo leer la imagen.")
            }
        }
    }
}
