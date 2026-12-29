# Validación previa a TestFlight

## Requisitos de Apple

El proyecto utiliza iOS 17 como mínimo, Swift 6 para el paquete y modo Swift 5 para la interfaz. Usar una versión de Xcode aceptada por App Store Connect en la fecha del envío. Confirmar el registro de la app, la extensión y el grupo compartido con el equipo de Apple. Los valores iniciales de project.yml y Shared son provisionales. Cambiar los tres de forma coherente si ya pertenecen a otro equipo.

Configurar la cuenta en Xcode y generar los perfiles de la app y de la extensión con el mismo grupo. No incluir certificados, claves de API ni perfiles de aprovisionamiento en Git.

## Pruebas antes de firmar

- Confirmar el resultado de RayoAI iOS en GitHub Actions y revisar el xcresult. Verificar compilaciones del simulador y Release para dispositivo. Confirmar ambas pruebas de interfaz y las pruebas del paquete.
- En iPhone y iPad recorrer las pestañas en español e inglés con VoiceOver y tamaños de accesibilidad. Revisar orden, foco tras alertas, rotor de encabezados, contraste y tamaño táctil de al menos 44 puntos. Repetir en orientación horizontal.
- Probar denegación, revocación y recuperación de cámara, micrófono y fotos. Revisar las interrupciones por llamada, Bluetooth y segundo plano. Comprobar que cesan cámara y micrófono al salir.
- Probar una cuenta de Gemini controlada y sin datos sensibles. Revisar el consumo de los modelos de respaldo, límites, cancelación, fallos de red y borrado remoto de archivos. No subir capturas con credenciales.
- Probar la extensión desde Fotos con una, dos y tres imágenes, un lote con fallo, PDF desde Archivos y enlace desde Safari. Probar Atajos con dispositivo bloqueado y desbloqueado.
- Comprobar el historial tras reiniciar, seleccionar, renombrar, ocultar, borrar y revocar la clave. Confirmar que no quedan adjuntos en el directorio de la conversación eliminada.
- Validar Live con y sin cámara, pulsar para hablar, interrupciones y reanudación. Medir retraso y falsos positivos del modo proactivo en un entorno controlado.
- Revisar permisos de los recursos, condiciones de los proveedores, política de privacidad pública específica de iOS, declaración de datos compartidos con terceros, exportación de cifrado y clasificación por edades. El manifiesto local cubre motivos de acceso a API. Las declaraciones de App Store Connect dependen del uso real de cada proveedor.

## Archivo local

Con las credenciales de firma ya instaladas, definir DEVELOPMENT_TEAM y BUILD_NUMBER en el entorno de shell y ejecutar `scripts/archive.sh`. El script crea un archivo nuevo dentro de DerivedData, verifica las firmas, el número de compilación, el grupo compartido y la presencia del manifiesto. No sube el archivo. Ejecutar la validación de distribución en Organizer antes del envío autorizado a TestFlight.

Registrar modelo de dispositivo, iOS, versión, resultado y errores de cada prueba antes de decidir si procede la publicación.
