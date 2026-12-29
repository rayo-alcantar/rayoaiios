# RayoAI iOS · registro de paridad

Referencia Android `3112516`. Se usó el código Kotlin, los recursos y las pruebas del repositorio original. La aplicación nativa todavía requiere validación con Xcode. No está aprobada para distribución.

## Estado verificable

- Swift 6.2.3 en Linux. Pasaron las 32 pruebas del paquete RayoCore tanto en Debug como en Release. Estas pruebas no contactan servicios externos.
- Análisis de sintaxis de App, Shared, Share y UITests. Validación de plists, icono, grupo de aplicaciones, 242 textos y cuatro permisos por idioma. El icono procede de la versión xxxhdpi de Android ampliada a 1024 píxeles. Conviene sustituirlo por el original de alta resolución.
- GitHub Actions configurado para generar el proyecto con XcodeGen, compilar el simulador y Release de dispositivo y ejecutar dos pruebas de interfaz con auditoría de accesibilidad. No hay resultados de macOS todavía.
- En la máquina actual faltan Xcode y el volumen de previsualización de SwiftUI de Codex. Quedan por verificar tipos y enlaces del SDK de Apple, permisos, VoiceOver, cámara, micrófono, proveedor de IA y servicios de video reales. Véase [DISTRIBUTION.md](DISTRIBUTION.md).

## Correspondencia de funciones

La columna central describe código implementado. La validación funcional de la interfaz y las integraciones sigue pendiente en todos los casos.

| Área de Android | Implementación iOS | Pendiente o diferencia |
| --- | --- | --- |
| Home y chat | SwiftUI, mensajes previos, dictado con revisión o envío y respaldo local de Speech cuando esté disponible, fotos, audio, video, texto y PDF, respuestas con contexto, cancelación, lectura, copia local con caducidad, compartir y guardar fotos | Validar conversación larga, dictado de hasta 60 segundos en dispositivo y foco por VoiceOver |
| Cámara | Captura del sistema, cámara guiada con Vision, guía hablada de posición y cantidad de rostros, captura automática tras tres muestras centradas, cámara frontal y trasera, linterna manual o automática, temporizador accesible y retrato por segmentación con desenfoque, siete colores o foto personalizada | Profundidad por hardware, validar exposición automática, orientación y calidad en iPhone |
| Gemini | Catálogo de Android, migración de preferencias, niveles de detalle separados, razonamiento y reintentos ordenados ante cuota, servidor o modelo ausente. Clave en Keychain local y consentimiento | Comprobar disponibilidad, costes y respuesta efectiva de los modelos con una cuenta de prueba |
| Archivos | Envío inline y protocolo Gemini Files con espera de procesamiento, borrado remoto solicitado al finalizar y rechazo de redirecciones | Video local hasta 550 MiB. Otros adjuntos, extensión y enlaces hasta 100 MB. Se reanudan cortes transitorios mediante consulta de posición durante la misma sesión. Pendiente validar contra Gemini y evitar reenvíos entre turnos. El borrado remoto puede fallar sin red |
| Historial | Archivos protegidos excluidos de copias de seguridad, adjuntos separados, búsqueda por título y primera descripción, favoritos, ocultos, renombrado y eliminación múltiple confirmada | Ocultar aplica un filtro visual. No constituye un bloqueo biométrico |
| Compartir hacia RayoAI | Extensión con App Group, bandeja protegida y descripción automática opcional al abrir. Dos fotos en el mismo chat. Desde tres fotos, cola secuencial, reducción a 2048 px, progreso, miniatura, resultados individuales y reanudación tras interrupciones | Activar grupo en ambos perfiles, probar hasta 50 elementos desde Fotos y confirmar la recuperación en dispositivo |
| QR | Escaneo continuo VisionKit, captura con cámara como alternativa y análisis de foto de galería con Vision | Probar dispositivos sin DataScanner y condiciones de poca luz |
| PDF y OCR | PDFKit, OCR local en páginas sin texto, revisión opcional con conservación del original, controles contra cambios de cifras o puntuación, lectura de encabezados, figuras y tablas con Gemini. Compartir y exportar PDF con Core Text | Procesamiento de cuatro páginas por solicitud con reanudación en la pantalla activa. Validar documentos largos en iPhone. La exportación no está certificada PDF/UA |
| Video y audio | Grabación protegida hasta diez minutos, transcripción literal, análisis cronológico, YouTube directo, resolución explícita de TikTok, Instagram y X por los proveedores de Android | Comprobar proveedores, permisos de contenido y formatos compatibles antes de distribuir |
| Gemini Live | WebSocket, PCM de entrada y salida, cámara opcional, 30 voces, razonamiento, detección de voz, pulsar para hablar, transcripción, interrupción, reanudación y reintentos de red limitados | Comprobar cortes de red, interrupciones de audio, rutas Bluetooth, tiempo de respuesta y orientación en hardware |
| Modo proactivo | Tres perfiles originales y perfiles editables, ocho objetivos bilingües, objetos personales por descripción o hasta cuatro fotos de referencia. Alertas por VoiceOver o síntesis, supresión de repeticiones y parada al salir | Solo se conserva el perfil visual de los objetos. Medir errores y latencia sin usarlo para navegación segura |
| Captura rápida | App Intent autenticado y opcional para encadenar Tomar captura de pantalla, Describir captura con RayoAI y Leer texto. Se puede asignar a Tocar atrás | iOS restringe la interceptación de teclas globales y la inspección de otras aplicaciones |
| Ajustes y ayuda | Español e inglés, bienvenida, guía de clave, tema, Dynamic Type, ampliación, cantidad de imágenes, sonido, envío automático, privacidad, novedades, créditos y contacto | Comparar textos en pantalla y navegación con VoiceOver. Revisar mecanismos de apoyo económico y condiciones de Apple |
| Publicación | Flujo de macOS, comprobaciones de recursos y script de archivo local | Registrar los identificadores y el grupo, completar privacidad, validar firma y distribución. TestFlight y App Store reemplazan la actualización APK |

## Cómo verificar

Desde la raíz del repositorio ejecutar `swift test`, `swift test -c release` y `python3 scripts/validate.py`. En la máquina Linux de Codex activar antes `source /workspace/.swift-6.2.3/activate`. El historial de Git conserva los cambios de cada fase.
