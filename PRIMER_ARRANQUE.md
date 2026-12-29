# Auditoría del primer arranque

Revisión de código de RayoAI Android en 3112516 y de iOS a partir de 67e477c. Los recorridos de esta tabla son criterios para la prueba en dispositivo.

| Etapa | Referencia Android | Comportamiento esperado en iOS |
| --- | --- | --- |
| Apertura | WelcomeScreen explica la necesidad de la clave y ofrece ayuda. | Antes se abría Ajustes directamente. Ahora se consulta el llavero y se presenta la bienvenida si falta la clave y nadie ha completado la guía. Sin solicitudes de sensores. |
| Elección | Aceptar lleva a Inicio y puede abrir Novedades. | Configurar Gemini abre Ajustes. Explorar abre Inicio. La guía resume los primeros pasos y Acerca de contiene las novedades específicas de iOS. |
| Obtener la clave | ApiInstructions es una ruta aparte. | La ayuda abre instrucciones con un enlace a Google AI Studio. Volver del navegador conserva la guía. La clave se pega en el campo seguro y se guarda en el llavero. |
| Primera consulta | Inicio reúne la conversación y sus adjuntos. | Inicio señala la configuración pendiente. Guardar con consentimiento vuelve a Inicio. Si se guarda primero, se puede activar el consentimiento después y tocar Inicio. Comprobar que el envío requiere la clave guardada y el consentimiento. |
| Volver a abrir | La bienvenida se marca como vista al continuar. | Cerrar antes de elegir conserva la bienvenida. Después de elegir se abre Inicio incluso sin clave. Una clave previa omite la bienvenida. Ajustes permite releerla. |

## Comprobaciones manuales pendientes

- En instalación limpia, abrir la ayuda, volver y explorar. Repetir en inglés, con texto de accesibilidad y VoiceOver. Verificar título, orden de lectura, botones completos y foco al volver. Comparar ambos temas con Android.
- Con un adjunto compartido pendiente, comprobar que no interrumpe la guía. Probar una clave sin guardar y revocar el consentimiento. Verificar que no se inicia un envío automático.
- En Inicio, abrir Cámara y Cámara guiada. Denegar, cancelar y comprobar que sigue disponible Galería mediante PhotosPicker. Habilitar desde Ajustes de iOS y volver a intentarlo.
- En Dictar mensaje, comprobar que el micrófono se pide al grabar. Denegar, abrir Ajustes y volver. Probar la transcripción local cuando falle Gemini y verificar la solicitud separada de reconocimiento de voz.
- Probar también Live, monitorización y grabación en Herramientas. Conservan sus propios avisos de error. Verificar los permisos al iniciar cada acción y que los sensores se detengan al salir.
- Con una clave de prueba autorizada, enviar una pregunta, comprobar Historial y reabrir la conversación. Evitar capturas y registros que contengan credenciales o datos personales.
