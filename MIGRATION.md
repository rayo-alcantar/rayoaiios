# RayoAI iOS · referencia Android 3112516

- Núcleo implementado. Conversaciones con adjuntos, niveles de detalle originales, catálogo de modelos y generateContent. Tres pruebas Swift en Linux. Falta validar con la API real.
- Siguiente fase. Cámara, galería, archivos, conversación, historial, voz, configuración y acceso seguro a la clave.
- Pendiente. Comparar los ajustes completos, migración y respaldo de modelos, Gemini Files, enlaces, PDF accesible, grabadora, Live, modo proactivo y objetos personales, compartir hacia la app, atajos, incorporación, novedades, ayuda y privacidad.
- Plataforma. iOS restringe la captura de otras apps. Evaluar Share Extension y ReplayKit con consentimiento. Actualizaciones mediante App Store y TestFlight en lugar del instalador APK.
- Validación pendiente. Xcode, VoiceOver en dispositivo, auditoría de accesibilidad, traducciones, permisos, firma, identidad de distribución y publicación.

## Interfaz inicial

SwiftUI implementado para capturar, elegir varias fotos, adjuntar archivos pequeños, enviar, cancelar, leer, copiar y compartir. Historial local protegido, búsqueda por título, cambio de nombre y borrado. Clave en Keychain y consentimiento para Gemini. Integrados logotipo, icono y sonido de Android. El icono procede del recurso xxxhdpi escalado, pendiente de original de alta resolución.

Validación local limitada al análisis sintáctico de App. El volumen de previsualización /tmp/codex-swift no está disponible. CI de macOS configurada sin ejecutar. Sin validación nativa de cámara, VoiceOver, Keychain ni red. El historial carga los adjuntos en memoria y el envío inline tiene límite de tamaño.

## Herramientas locales

Implementadas lectura de QR desde cámara o galería, extracción de texto con PDFKit y OCR Vision en páginas sin texto, compartir texto y adjuntar audio grabado hasta diez minutos. Análisis sintáctico correcto. Falta validar en dispositivo, escaneo QR continuo y exportación de PDF etiquetado.

## Gemini Live

WebSocket, audio PCM bidireccional, interrupción, cámara opcional, transcripción, reanudación al recibir goAway, selector de 30 voces, sensibilidad, pulsar para hablar y razonamiento. Seis pruebas acumuladas correctas en Linux, tres de protocolo Live. Pendientes la reconexión por pérdida de red, las pruebas de latencia y la validación de audio, orientación y permisos con hardware real.

## Modo proactivo

Tres perfiles editables con las ocho categorías y descripciones originales en español e inglés, objetivos personalizados por texto, procesamiento de un fotograma a la vez, avisos por VoiceOver o síntesis y cancelación al salir. Siete pruebas acumuladas correctas. Falta gestión independiente de objetos personales con perfil visual a partir de fotos, perfiles adicionales y prueba física. No es un sistema de navegación segura.

## Idiomas y ajustes

Localizaciones española e inglesa de los controles actuales y mensajes de permisos verificadas con plutil. Tema, texto ampliado respetando Dynamic Type, límite de fotos inicial de tres y detalle separado de video. Pendiente cotejo visual y de VoiceOver con ambos idiomas.

## Archivos y enlaces

Gemini Files con inicio de subida reanudable, envío, espera de procesamiento y solicitud de borrado posterior sin garantía ante pérdida de red. Límite local de 100 MB por envío. YouTube por fileData. Diez pruebas correctas en Linux. Pendientes pruebas contra el servicio, descarga desde otras redes, reintento de subida y reducción de reenvíos al continuar la conversación.

## Persistencia

Los adjuntos se guardan por separado bajo protección de archivos y solo se abren al seleccionar la conversación. La prueba de ciclo completo verifica que un adjunto de 1 MB deja un índice de menos de 1 KB, se restaura y se elimina con su conversación. Once pruebas correctas.

## Historial

Búsqueda por título y primera descripción, filtros de favoritos y ocultos, selección múltiple y borrado confirmado. Doce pruebas Swift correctas con cobertura de búsqueda y visibilidad. Ocultar es un filtro de presentación, sin autenticación adicional.

## Compartir hacia la app

RayoShare recibe imágenes, archivos compatibles, texto y enlaces HTTPS. Importación desde App Group al abrir RayoAI y descripción automática opcional. La clave permanece en el proceso principal. Sintaxis y plists validados. Pendiente activar el grupo en los perfiles de Apple y probar desde Fotos, Safari y Archivos.

## Validación de interfaz

CI para simulador iPhone con XCUITest en ambos idiomas, auditoría de contraste, tamaño táctil y descripción de elementos y conservación del xcresult. Añadido manifiesto de uso de preferencias y reloj monotónico. Sintaxis, YAML, shell y plist comprobados en Linux. No se ha ejecutado CI ni se han verificado las declaraciones finales de privacidad en App Store Connect.

## Cámara guiada

Vision detecta rostros localmente y anuncia izquierda, centro, derecha o cantidad. Captura tras tres muestras centradas, cámara frontal y trasera, linterna, retrato por segmentación, siete fondos y foto personalizada. Trece pruebas Swift correctas, incluida estabilidad de encuadre. Falta probar en dispositivo y ajustar orientación, calidad, iluminación automática y profundidad por hardware.

## Lotes compartidos

Tres o más fotos compartidas abren una cola secuencial con reducción a 2048 px, anuncios de progreso, reintentos, navegación y persistencia individual. Dos fotos quedan en un solo chat. Máximo de 50 elementos y 100 MB en total. Pendiente prueba desde Fotos, tratamiento de lotes por encima del límite y previsualización de cada imagen.

## Modelos y exportación

Migración de preferencias antiguas, nivel de razonamiento por modelo y reintentos ordenados ante modelo ausente, cuota o indisponibilidad. Sin reintentos por autenticación. Exportación local mediante Core Text de los resultados a PDF paginado. Catorce pruebas Swift correctas. Pendientes validar modelos y tarifas reales, semántica de tablas y estructura accesible de los PDF exportados.

## Ayuda y tareas

Bienvenida en Ajustes, guía de configuración, privacidad, versión, novedades, créditos y contacto originales. Acciones para transcripción literal de audio, extracción de texto e instrucciones cronológicas para video. Sin validación de las respuestas reales. Los canales de actualización y las opciones de apoyo económico requieren adaptación a la distribución de Apple.

## Objetos personales

Creación y eliminación de perfiles personalizados, selección independiente de objetos por perfil y generación opcional de rasgos a partir de hasta cuatro fotos. Solo se guardan nombre y descripción, sin duplicar las fotos. Quince pruebas correctas, incluida exclusión de objetos no seleccionados en la solicitud.

## Captura rápida

Acción App Intents para recibir una imagen de Atajos con desbloqueo del dispositivo y autorización explícita en Ajustes. Devuelve texto y guarda una conversación. En iOS se puede combinar con Tomar captura de pantalla y Leer texto, y asignar el atajo a Tocar atrás. No intercepta teclas globales ni inspecciona la interfaz de otra app. Prueba del flujo pendiente en iPhone.

## Recursos

La comprobación automatizada valida claves y formatos de localización, grupo compartido, extensión, manifiesto, dimensiones de icono y presencia de sonido y logotipo. Se corrigió la importación de RayoCore en Herramientas. Este control no sustituye a Xcode.

## Video de redes sociales

Resolución explícita con los servicios que usa Android para TikTok, Instagram y X. Se muestra el dominio antes de enviar el enlace, con sesión efímera y comprobaciones de destino, tipo y tamaño. Dieciséis pruebas locales correctas, incluidas muestras de respuesta y rechazo de dominios ajenos. No se han probado los servicios reales. Las condiciones de las plataformas y los permisos de uso deben revisarse antes de distribuir.

## PDF estructurado

Lectura por bloques de encabezados, párrafos, tablas con encabezados asociados, descripciones y firmas. Comparte texto o exporta PDF paginado. La conversión con Gemini es explícita. Diecisiete pruebas Swift correctas con orden de lectura y rechazo de documentos vacíos. No se certifica PDF/UA. Pendientes segmentación de documentos extensos y revisión de errores OCR.

## Interacción y protección

VisionKit para QR continuo en hardware compatible con alternativa de captura fotográfica, miniaturas de imágenes en el chat, guardado explícito en Fotos y compartir. Grabaciones temporales protegidas, ocultación de la pantalla principal al pasar a segundo plano y cancelación del envío de chat al desautorizar Gemini. Diecisiete pruebas aprobadas en Debug y Release del paquete. Validación de recursos con 218 textos y tres permisos por idioma.

## Revisión de OCR

Revisión explícita de texto con posibilidad de restaurar el original. Solo se aceptan cambios pequeños en palabras únicas de la línea indicada. Se rechazan conflictos, inserciones libres, alteraciones de cifras y puntuación. Se portaron cuatro casos completos de PdfTextRemediationTest de Android y una prueba de entradas inválidas. Veintidós pruebas correctas en Debug.

## Recuperación de red

Live limita los reintentos tras errores transitorios a tres esperas de uno, dos y cuatro segundos. Interrumpe la captura durante la espera, descarta muestras antiguas y evita el reintento al cancelar o ante un certificado inválido. Prueba de política de reintentos aprobada. Queda verificar interrupciones reales de red en dispositivo.
