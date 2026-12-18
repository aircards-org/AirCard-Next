<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="Logotipo de AirCard Next">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">Reemplaza el diseño de tus tarjetas de Apple Wallet en iOS 16 – 27.3, con copia de seguridad automática y restauración con un toque.</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.de.md">Deutsch</a> | Español | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/es/guide/">Guía de instalación</a>
</p>

## Compatibilidad

AirCard Next requiere iOS 16.0 o posterior, y los widgets del Centro de control requieren iOS 18.0 o posterior. No se necesita jailbreak.

## Funciones

- **Comunidad integrada** — Explora [aircards.org](https://aircards.org/) en la pestaña «Community», descarga un diseño de tarjeta y aplícalo a una tarjeta de Wallet o guárdalo en Fotos sin salir de la app.
- **Escanea y reemplaza** — Escanea las tarjetas de Apple Wallet y reemplaza el diseño de una tarjeta; lo que cambia es la imagen de la tarjeta que se muestra en tu dispositivo.
- **Copia automática, restauración con un toque** — El diseño original se guarda antes de cada reemplazo, y la pestaña «Backups» te permite restaurarlo con un toque.
- **Actualiza sin reiniciar** — Actualiza SpringBoard desde la pestaña «About» cuando el nuevo diseño aún no aparece, con un registro de sesión en el mismo sitio para solucionar problemas.
- **Widgets del Centro de control** — Añade widgets del Centro de control en iOS 18 y versiones posteriores.
- **Tres idiomas** — Incluye inglés, chino simplificado y chino tradicional; el inglés es el predeterminado y puedes cambiarlo en «About».
- **Tu cuenta se queda en la vista web** — El inicio de sesión de la pestaña «Community» vive en las cookies de WebView, las pantallas nativas nunca leen ni muestran tu estado de sesión en el sitio web, y no hay ningún sistema de cuentas nativo.

## Capturas de pantalla

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="Comunidad" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="Cartera" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="Copias de seguridad" width="22%">
  <img src="docs/screenshots/about.jpg" alt="Acerca de" width="22%">
</p>

## Instalación

El IPA no está firmado, así que hay que firmarlo antes de poder ejecutarlo.

1. Descarga el IPA de AirCard Next desde la [última versión de GitHub](https://github.com/aircards-org/aircard-next/releases/latest) (alternativa: la [guía de instalación](https://aircards.org/es/guide/#install) en aircards.org).
2. Fírmalo e instálalo con uno de los dos métodos siguientes.
3. Si iOS te lo pide, confía en el certificado de desarrollador en Ajustes y activa el Modo de desarrollador, y reinicia cuando se te indique.
4. Abre AirCard Next y continúa tras la pantalla de bienvenida. La [guía de instalación](https://aircards.org/es/guide/) recorre cada paso en detalle.

**Método 1: Fírmalo tú mismo con Xcode**

Inicia sesión en Xcode con tu Apple ID, conecta tu iPhone y luego firma e instala el IPA desde Window → Devices and Simulators: selecciona tu iPhone y añade el IPA en Installed Apps.

**Método 2: Herramientas de sideloading**

Instala el IPA con [SideStore](https://sidestore.io/), [AltStore](https://altstore.io/) o [Sideloadly](https://sideloadly.io/). Según el método que elijas, la configuración inicial del sideloading puede requerir un ordenador una vez.

O añade la fuente oficial de AltStore/SideStore e instala y actualiza AirCard Next con un toque, sin descargar el IPA manualmente:

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> Con un Apple ID gratuito, una app instalada por sideloading caduca a los 7 días y como máximo puede haber 3 apps de este tipo activas a la vez. Renueva la firma antes de que caduque en lugar de borrar la app.

## Uso

1. En la pestaña **«Community»**, elige en aircards.org un diseño de tarjeta que te guste.
2. Descárgalo y luego elige **Apply**, o guárdalo en Fotos.
3. Elige la tarjeta de Wallet que quieres cambiar y confirma el reemplazo. El diseño original se guarda automáticamente antes de escribir nada.
4. Si el nuevo diseño aún no aparece en Wallet, usa **Refresh SpringBoard** en la pestaña «About» y vuelve a abrir Wallet.
5. Para deshacer un cambio, abre la pestaña **«Backups»** y restaura el diseño original con un toque.

También puedes empezar desde la pestaña **«Wallet»** para escanear tus tarjetas y reemplazar un diseño con una imagen de Fotos.

## Comunidad

- 🌐 [aircards.org](https://aircards.org/) — Explora y descarga diseños de tarjetas, y comparte tus propios diseños.
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — Haz preguntas, pide ayuda y sigue las novedades de la app.

## Compilar desde el código fuente

Compilar desde el código fuente requiere Xcode y [XcodeGen](https://github.com/yonaskolb/XcodeGen). El proyecto de Xcode se genera a partir de `project.yml`:

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Selecciona el esquema `AirCardNext` en Xcode. Como alternativa, compila una configuración Release sin firmar desde la línea de comandos:

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

Consulta [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) para ver cómo está construida la app y [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) para notas sobre CI, pruebas y firma (ambos en inglés).

## Limitaciones conocidas

- **Actualizaciones de iOS** — Una actualización del sistema puede dejar de permitir el reemplazo de diseños hasta que el método subyacente se ponga al día. Considera restaurar tu diseño original antes de actualizar iOS.
- **Sincronización de Apple** — La sincronización de Wallet o volver a añadir una tarjeta puede sobrescribir el diseño reemplazado con el diseño de tu banco; vuelve a aplicar el diseño después.
- **Apple ID gratuito** — Las firmas de sideloading caducan a los 7 días, con un máximo de 3 apps instaladas así activas a la vez.
- **Apple Pay en la vista web** — Es posible que Apple Pay no esté disponible dentro de la vista web de la pestaña «Community», así que al pagar tendrás que introducir una tarjeta manualmente.
- **Widgets** — Los widgets del Centro de control requieren iOS 18 o posterior y una firma correcta; no están disponibles en iOS 16–17.
- **Cookies de sesión** — El inicio de sesión de la comunidad se guarda en cookies de WebView, así que borrar los datos de la app o reinstalarla cierra tu sesión en el sitio web.

## Agradecimientos

Las funciones de Wallet, Backups y About de AirCard Next se basan en Facet v0.2.3, de huami1314, usado bajo GPL-3.0 con modificaciones mínimas. El reemplazo de diseños se apoya en el método hotd0g descubierto por la comunidad. Gracias.

Facet: [github.com/huami1314/Facet](https://github.com/huami1314/Facet) · Avisos completos de terceros: [NOTICE.md](NOTICE.md)

## Licencia

AirCard Next se distribuye bajo la GNU General Public License v3.0 (GPL-3.0). Consulta [LICENSE](LICENSE) para el texto de la licencia y [NOTICE.md](NOTICE.md) para los avisos de terceros.

## Descargo de responsabilidad

AirCard Next no está afiliada a Apple. AirCard Next tampoco está afiliada a la anterior app AirCard de Mak5er.

AirCard Next cambia el diseño de tarjeta que se muestra en tu dispositivo; no cambia tu cuenta de la tarjeta ni cómo funcionan los pagos. Modificar archivos del sistema conlleva riesgos: **haz primero una copia de seguridad de tu dispositivo y continúa bajo tu propia responsabilidad.** Algunos cambios pueden requerir forzar el cierre de la app, hacer un respring o reiniciar el dispositivo.

Este software se proporciona tal cual, sin garantías, según los términos de la GPL-3.0.
