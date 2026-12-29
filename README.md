# RayoAI para iOS

Asistente visual en SwiftUI para iOS 17 o posterior. La migración desde Android está en curso. Consulta [MIGRATION.md](MIGRATION.md).

En macOS con Xcode 16 o posterior, instala XcodeGen con Homebrew y ejecuta desde la raíz del repositorio

```sh
brew install xcodegen
swift test
xcodegen generate
open RayoAI.xcodeproj
```

Selecciona el esquema RayoAI. Para ejecutar en dispositivo, configura tu equipo de firma y un identificador de aplicación disponible. En Ajustes guarda una clave de Gemini y revisa el consentimiento. No incluyas credenciales en el proyecto.

El paquete RayoCore también admite Swift 6 en Linux. Ejecuta `swift test` desde la raíz.

## Extensión de compartir

Registra los identificadores de la app y de RayoShare y habilita el mismo App Group en ambos perfiles. El valor inicial es `group.com.rayoai.ios`. Si lo cambias, actualiza Shared/Inbox.swift y Shared/RayoAI.entitlements. La extensión solo deposita el contenido en una bandeja local protegida. Abre la app para importarlo. El envío automático a Gemini requiere consentimiento y activar la opción correspondiente en Ajustes.

Consulta [DISTRIBUTION.md](DISTRIBUTION.md) para los requisitos de firma, las verificaciones en dispositivo y la generación local de un archivo para TestFlight.
