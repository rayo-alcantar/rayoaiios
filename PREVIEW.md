# Previsualización interactiva de RayoAI en Codex Cloud

El objetivo es usar desde Windows el visor privado de iPhone y iPad de Codex con los mismos archivos SwiftUI del proyecto.

## Resultado de la comprobación

En la máquina Linux x86-64 de esta tarea se leyó la guía oficial de Codex Cloud `iphone-ipad-apps-and-games` y se verificó el SHA-256 del ejecutor incluido. Al invocar el ejecutor con el directorio App, tanto en modo normal como con `--offline`, devolvió el siguiente error antes de leer la aplicación.

```text
Swift preview failed: [Errno 2] No such file or directory: '/tmp/codex-swift'
```

El volumen privado pertenece a la infraestructura de Cloud. La guía indica que debe existir y que el agente nunca debe crearlo. El Swift instalado para compilar RayoCore en Linux no contiene el compilador y visor WebAssembly que espera el ejecutor. Las herramientas de esta tarea permiten consultar la máquina, pero no instalar ese volumen ni migrar la sesión a otra máquina compatible. El CLI disponible admite enviar una tarea nueva a un entorno identificado. El selector de entornos de codex cloud no devolvió otra máquina identificable. La consulta de tareas también falló con list_tasks. No se ha identificado otro entorno con ese volumen disponible.

## Prueba pendiente en una máquina compatible

1. Consultar el estado de Cloud y verificar el volumen. Cargar el ejecutor y verificar el digest de la versión de la guía que esté instalada.
2. Compilar los archivos SwiftUI reales del destino de aplicación. El visor usa un subconjunto de SwiftUI y omite dependencias de paquetes, ajustes de Xcode y catálogos de recursos. Revisar los diagnósticos de RayoCore y los marcos nativos como UIKit, AVFoundation, Vision, Speech, PDFKit y Security. No se ha llegado a esa etapa.
3. Si la compilación termina correctamente, verificar las acciones principales y los tamaños de iPhone y iPad. Publicar únicamente el portal HTTPS privado del propietario con los avisos de terceros del ejecutor. No se ha iniciado un servidor ni generado un enlace.

La compilación de GitHub Actions comprueba el proyecto nativo en macOS. Por sí sola no ofrece una sesión interactiva en el navegador.
