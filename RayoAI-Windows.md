# RayoAI · Primera beta personal desde Windows

Compilación Release para iPhone o iPad con iOS o iPadOS 17 o posterior. Código de la [rama de la beta](https://github.com/rayo-alcantar/rayoaiios/tree/codex/beta-ipa-ios). Necesitas un cable de datos, internet, Windows y una cuenta de Apple gratuita con doble factor. Cada usuario debe firmar para su propio dispositivo.

## Preparar el PC

1. Inicia sesión en GitHub con acceso al repositorio. Abre la última ejecución correcta de [Actions](https://github.com/rayo-alcantar/rayoaiios/actions/workflows/ios.yml?query=branch%3Acodex%2Fbeta-ipa-ios) y descarga **RayoAI-unsigned** en Artifacts. Extrae el ZIP una vez con el Explorador. Conserva **RayoAI.ipa** intacto. Si tienes el IPA directamente, omite la extracción.
2. Descarga [Sideloadly para Windows](https://sideloadly.io/). Es una herramienta de terceros que necesitará autenticar tu cuenta con Apple. Úsala solo si confías en ella. Puedes dedicar una cuenta gratuita a las pruebas. Nunca compartas contraseñas o códigos en el chat, en GitHub ni con quien te envíe el IPA.
3. Sigue los requisitos actuales de Windows en esa página. Sideloadly pide las versiones web de iTunes e iCloud de Apple. Si tienes las de Microsoft Store, respalda antes los datos locales y sigue las instrucciones de sustitución del proveedor. Instala los componentes y reinicia Windows.
4. Conecta el dispositivo desbloqueado por USB, pulsa **Confiar** e introduce su código. Confirma que iTunes lo reconoce. Si falla, prueba otro cable de datos o puerto antes de continuar.

## Firmar e instalar

5. Abre Sideloadly. Selecciona tu dispositivo en **iDevice**, arrastra RayoAI.ipa a la ventana e introduce el correo de tu cuenta de Apple en **Apple ID**.
6. Usa el modo de firma **Apple ID** y deja activada la gestión automática del identificador de la app. Evita inyectar bibliotecas, conservar permisos personalizados o añadir App Groups. Si hay conflicto con el identificador, elige uno único en las opciones avanzadas y anótalo para renovaciones.
7. Pulsa **Start**. Autentícate en la herramienta y confirma el segundo factor si se solicita. Espera a **Done**. Si se propone revocar un certificado, revisa primero qué otras aplicaciones dependen de él. Revocarlo puede inutilizarlas.
8. En el dispositivo, abre **Ajustes → General → VPN y gestión de dispositivos**. En App del desarrollador, selecciona tu cuenta y confirma la confianza si aparece. Sigue los avisos de verificación o reinicio con conexión a internet.
9. En **Ajustes → Privacidad y seguridad → Modo de desarrollador**, actívalo si iOS lo exige. Reinicia y confirma con tu código. La opción puede aparecer después del primer intento de instalación. [Guía de Apple](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device).
10. Abre RayoAI. Comprueba la navegación y la selección de una foto de prueba desde la propia app. Para probar Gemini, configura tu clave en la app y utiliza datos sin información sensible. La clave de Gemini es independiente de la cuenta de Apple.

## Renovación y límites

- Con firma gratuita, el perfil caduca a los siete días. Repite la instalación antes de que caduque con la misma cuenta e identificador, encima de la instalación existente. Si ya caducó, vuelve a firmar. Evita borrar la app porque puedes perder datos locales.
- Habitualmente se admiten tres apps activas con firma gratuita por dispositivo y diez identificadores de app por equipo en siete días. Si agotas los identificadores, espera a que caduquen. Desinstalar una app no libera de inmediato su identificador. [Comparativa de Apple](https://developer.apple.com/support/compare-memberships/).
- RayoShare necesitaría su propio identificador y perfil, además del grupo compartido group.com.rayoai.ios autorizado en ambos perfiles. El equipo personal gratuito no admite App Groups. El IPA omite la extensión y está sin firmar, sin perfiles ni permisos de firma incrustados. No aparecerá RayoAI como destino de esa extensión en Compartir. Para recuperarla hay que compilar con la extensión y firmar ambos destinos con perfiles compatibles con el mismo grupo.
- Si aparece un error de permisos o de perfil, comprueba que usas el IPA de esta ejecución, sin modificaciones, con firma automática. No intentes añadir el grupo manualmente. Si la app deja de abrir, revisa la caducidad, la confianza y el modo de desarrollador.
