<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Dale a tu agente de programación con IA un mapa de tu app Flutter.</b><br>
  Pantallas, navegación, estado, llamadas API y almacenamiento, cada uno con el archivo y la línea que lo demuestran.
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <b>Español</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> Esta es una traducción de [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md). Si hay diferencias, vale la versión en inglés.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="versión en pub"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="puntuación en pub"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="Un agente pregunta cómo llega un usuario de Home a Puzzle history en la app de Lichess, y la herramienta navigation_graph responde con dos pasos: de HomeTabScreen a UserOrProfileScreen en following_carousel.dart, línea 84, y de ahí a PuzzleHistoryScreen en user_activity.dart, línea 159, solo cuando entry.puzzles no es null." width="760">
</p>

<p align="center">La ruta, los archivos y las líneas son la respuesta real de la herramienta para la <a href="https://github.com/lichess-org/mobile">app Lichess</a> de código abierto (543 archivos, 100 pantallas).</p>

En tu proyecto Flutter:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Requiere Dart 3.11 o posterior. Lee tu código sin ejecutarlo, compilarlo ni modificarlo, y no hace peticiones de red.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Prueba la demo en vivo</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Documentación</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">Cuéntanos qué no encontró</a></b>
</p>

## Lo que tu agente puede preguntar

| Pregunta | Herramienta |
| --- | --- |
| ¿Cómo llega un usuario de esta pantalla a aquella? | `navigation_graph` |
| ¿Qué pantalla, estado y llamada API alcanza este botón? | `trace_links` |
| ¿Qué archivos y pantallas usan este archivo? | `impact_of_file` |
| ¿Qué contiene este archivo? | `find_by_file` |
| ¿Dónde están este endpoint, esta clave de almacenamiento o esta pantalla? | `search_map` |
| ¿Qué no pudo resolver el analizador? | `list_gaps` |
| Muéstrame las líneas detrás de esa respuesta. | `get_evidence` |

Hay 15 herramientas. Leen el proyecto y nunca editan tu código. El servidor analiza en el primer uso, marca con `stale` las respuestas cuando los archivos cambiaron después del análisis, y lista lo que no pudo resolver en lugar de adivinar.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas: servidor MCP stdio de 15 herramientas que admite 7 editores de código con IA, con 10 herramientas de consulta, 2 de diagnóstico y validación, y 3 de mantenimiento local" width="840">
</p>

Funciona con Claude Code, Codex, Cursor, VS Code con Copilot, Gemini CLI, Antigravity y OpenCode. La configuración de cada uno está en [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). La carpeta del plugin es `ai/`.

## El mismo mapa para ti

`flutter_atlas scan --open` genera un único archivo HTML sin conexión. `flutter_atlas serve` lo muestra en `http://127.0.0.1:4040` y se recarga cuando cambia tu código. Añade `.flutter_atlas/` a tu `.gitignore`.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="El informe HTML sin conexión en Lichess Mobile, recorriendo el panel, el mapa de la app, el explorador de API, los textos, los diagramas y los hallazgos de salud." width="760">
</p>

Haz clic en cualquier captura para abrir esa vista en la demo en vivo.

### Panel, mapa de la app y flujos de usuario

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Vista general del panel con métricas KPI, desglose de funcionalidades con búsqueda y resumen de salud en Lichess Mobile." width="100%"></a><br><b>Vista general del panel</b><br>KPI, tarjetas de funcionalidades con búsqueda, resumen de salud y accesos rápidos, todos respaldados por evidencia <code>file:line</code>.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="Mapa de la app categorizado de inicio a fin en modo Columnas, con funcionalidades, insignias de rutas, aristas y un panel de resumen." width="100%"></a><br><b>Mapa de la app categorizado (Inicio &rarr; Fin)</b><br>Cambia entre los modos Grafo, Columnas y Lista. Revisa los puntos de entrada, las funcionalidades sin enlace y las dependencias de código.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="Vista de wireframe del flujo de usuario en E-Commerce Shop, con el perfil de usuario seleccionado y el wireframe generado desde el código, con condiciones." width="100%"></a><br><b>Flujo de usuario &amp; wireframes de pantalla</b><br>Wireframes generados desde el código con protecciones condicionales (<code>if state is UserLogged</code>), aristas de entrada y controles de rastreo.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="Diagrama de secuencia de acciones que sigue un toque desde el widget hasta el controlador de Riverpod, el repositorio y la llamada API POST." width="100%"></a><br><b>Acciones &amp; secuencias de llamadas</b><br>Sigue los toques en botones desde el widget &rarr; contenedor de estado &rarr; repositorio &rarr; llamada HTTP o de almacenamiento, como diagramas de secuencia en línea.</td>
  </tr>
</table>

### Explorador de API estilo Swagger, estado, almacenamiento y textos

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Explorador de API estilo Swagger que muestra endpoints, cabeceras, parámetros de consulta, esquemas DTO y JSON de ejemplo." width="100%"></a><br><b>API Swagger &amp; OpenAPI 3.1</b><br>Llamadas REST, WS, Firestore &amp; Supabase, <code>@JsonKey</code> nombres en el cable, modelos DTO, JSON de ejemplo &amp; exportación OpenAPI.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="Vista del inspector de gestión de estado que asocia los métodos de PuzzleController, un Notifier de Riverpod, con las mutaciones state.copyWith." width="100%"></a><br><b>Inspector de gestión de estado</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux &amp; y más &mdash; que asocian métodos con mutaciones de estado y resaltan los estados de error.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="Tabla de almacenamiento y modelos con las claves de SharedPreferences y de base de datos, y los puntos exactos de lectura y escritura." width="100%"></a><br><b>Almacenamiento &amp; claves de datos</b><br>Audita los puntos de lectura, escritura y borrado en SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="Estudio de textos RTL y LTR que compara claves localizadas y cadenas fijas en el código." width="100%"></a><br><b>Estudio de textos (RTL/LTR)</b><br>ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; claves de GetX junto con textos fijos de la IU, con copia de claves y filtros &amp;.</td>
  </tr>
</table>

### Diagramas de ingeniería integrados y reglas de salud de precisión

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Diagramas de ingeniería integrados que muestran el grafo de navegación con una franja de detalle integrada." width="100%"></a><br><b>8 diagramas de ingeniería integrados</b><br>Contexto, capas, matriz, clases, puntos calientes, navegación, secuencia &amp; estado &mdash; revisa sin perder el flujo.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Vista de hallazgos de salud que enumera 35 reglas estáticas, con filtros por gravedad y enlaces a la evidencia." width="100%"></a><br><b>35 reglas de salud &amp; SARIF 2.1.0</b><br>Rutas, ciclos de vida, enlaces profundos, secretos, <code>deny_imports</code>, ciclos, líneas base &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Incluye también: **Enrutamiento** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **Workspaces** (`pub workspace:` / Melos), **páginas de informe declarativas personalizadas**, **temas oscuro, claro y del sistema**, **`⌘K` búsqueda rápida** y un **informe en 11 idiomas**, con escritura de derecha a izquierda para árabe y persa.

## Cómo se compara flutter_atlas

| Capacidad | flutter_atlas | `dart analyze` | Flutter DevTools | Documentación manual / Mermaid | IA buscando en archivos |
| --- | :---: | :---: | :---: | :---: | :---: |
| Pantallas de toda la app, navegación &amp; mapa de flujo | ✓ | – | Solo en ejecución | Se desactualiza rápido | Parcial o por suposición |
| Explorador de API estilo Swagger &amp; exportación OpenAPI 3.1 | ✓ | – | Solo de red | Manual | Parcial |
| Cada dato respaldado por evidencia `file:line` | ✓ | Diagnósticos | – | Manual | Riesgo de alucinación |
| Funciona sin conexión, sin compilar y sin ejecutar la app | ✓ | ✓ | Requiere ejecución | ✓ | ✓ |
| Cobertura por categoría &amp; huecos sin resolver | ✓ | – | – | – | – |
| Servidor MCP de solo lectura de 15 herramientas para agentes de IA | ✓ | – | – | – | – |

## Comandos

| Comando | Qué hace |
| --- | --- |
| `scan [path] [--out dir] [--json]` | Escribe `.flutter_atlas/atlas.json` y `atlas.html`, e imprime un resumen. `--languages en,fa` limita los idiomas. `--workspace` analiza cada paquete Flutter de un workspace. |
| `open [path] [--file lib/x.dart] [--out dir]` | Abre el informe, con la opción de ir directamente a un archivo. |
| `check [path] [--fail-on bug\|risk\|note]` | Salida 0 si está limpio, 1 si hay hallazgos, 2 si hay error. También `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`. |
| `explain <file:line> [--json]` | Muestra cómo interpreta el analizador las llamadas de una línea y qué adaptador configurar si se le escapa alguna. |
| `inspect <kind> [id] [--json]` | Imprime los elementos guardados del mapa: `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`. |
| `validate [--json]` | Comprueba `flutter_atlas.yaml`, las correcciones y las páginas personalizadas. Sale con código 1 si hay problemas. |
| `render [--out dir]` | Vuelve a generar `atlas.html` desde el mapa guardado, sin volver a analizar. También `--languages`. |
| `export [--out file]` | Exporta las llamadas HTTP de la app como JSON de OpenAPI 3.1 (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | Muestra qué cambió entre dos análisis. Sin `new.json`, analiza la carpeta actual. |
| `serve [path] [--port n]` | Vista previa local en `127.0.0.1` (puerto predeterminado `4040`) que se recarga cuando cambian el código o la configuración. |
| `mcp [path]` | Servidor MCP stdio de solo lectura con 15 herramientas para agentes de código con IA. |
| `init-ai [path] [--tool name] [--write]` | Genera la configuración de MCP y de skill para herramientas de código con IA. Imprime salvo que se use `--write`. |

`explain` y `inspect` trabajan sobre la carpeta actual; pasa `--project path` para usar otra. Añade `--verbose` a cualquier comando para ver todos los detalles de los errores.

## Configuración, correcciones y CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="Configuración de flutter_atlas, capa de proyecto no destructiva, verificador de desviación de la evidencia, control de CI con línea base, SARIF 2.1.0, OpenAPI 3.1 y GitHub Action" width="840">
</p>

Un `flutter_atlas.yaml` opcional en la raíz del proyecto permite adaptar el analizador a helpers propios, aplicar límites de arquitectura y personalizar el diseño del informe:

```yaml
name: My app
exclude: ['lib/generated/**']
areas: {'lib/legacy/**': legacy}
layers: {'lib/**_gateway.dart': data}   # interface, logic, domain, data, shared
rules: {empty-handler: off}             # ids: doc/rules.md

# Your own helpers, when the scanner cannot follow them
nav_helpers: [{call: AppNav.open, target_arg: 0, route_kind: push}]
api_clients: [{call: GatewayClient.send, path_arg: 0, method_arg: method}]
state_bases: [{base: BaseController, kind: Controller}]
storage_clients: [{call: AppKv.write, op: write, key_arg: 0}]

# Limits; breaking one is a bug
deny_imports: [{from: domain, to: data, reason: Keep domain clean.}]
max_import_cycles: 0
min_translation_coverage: 95

# Report layout
panel: {landing: overview, hidden_tabs: [packages], order: [big, network]}
```

`route_kind` es `push`, `replace`, `reset` o `modal`. `method_arg` puede ser un `method: POST` fijo en su lugar; `body_arg` y `query_arg` son opcionales. `op` es `read`, `write` o `delete`. `from` y `to` reciben una capa, `area:<name>`, `package:<name>` o un patrón de ruta.

Los dos archivos de la capa de proyecto son opcionales y se pueden versionar en git. `atlas.json` nunca cambia por ellos:

- `flutter_atlas/overrides.json` corrige o añade datos (cada uno con un motivo y `file:line` verificada), y suprime los hallazgos que son incorrectos. El informe indica de forma transparente cada corrección.
- `flutter_atlas/views/<id>.json` añade páginas de informe declarativas personalizadas (KPI, markdown, tablas, listas de endpoints, listas de archivos, grafos de flujo, tarjetas) que se renderizan bajo la CSP estricta sin conexión.

Los formatos y ejemplos están en la [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). Ejecuta `flutter_atlas validate` después de editar.

### Idioma del informe

El informe se abre en el idioma de tu navegador si es inglés, chino (simplificado), español, portugués (Brasil), francés, alemán, ruso, japonés, coreano, árabe o persa. Cámbialo en la parte inferior de la barra lateral, o enlaza a uno concreto con `atlas.html?lang=fa`. Los nombres, las rutas, los textos de la app y los hallazgos de salud se muestran tal como los escribió el análisis. `--languages` es un ajuste distinto: limita qué traducciones de tu app incluye el informe.

### Uso en CI

`check --format sarif` escribe SARIF 2.1.0 para code scanning (todos los hallazgos que no están en la línea base; el código de salida depende de `--fail-on`). `export --format openapi [--out file]` escribe las llamadas HTTP que hace la app como OpenAPI 3.1.

#### Línea base

`check --write-baseline` registra los hallazgos de hoy en `flutter_atlas_baseline.json`. `check --baseline flutter_atlas_baseline.json` falla después solo con los nuevos. Las entradas coinciden por regla, archivo y sujeto (nunca por número de línea), así que mover código no provoca fallos falsos.

#### GitHub Actions

```yaml
on: pull_request
permissions:
  contents: read
  pull-requests: write   # only for comment: true
jobs:
  atlas:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: alisinaee/flutter_atlas@main
        with:
          path: .              # folder of the Flutter project
          fail-on: bug         # bug, risk or note
          baseline: ''         # such as flutter_atlas_baseline.json
          comment: 'true'      # default 'false'
          version: ''          # empty: the code of the action itself
```

Los hallazgos aparecen como anotaciones. Con `comment: 'true'`, la acción también analiza el commit base y mantiene un único comentario de diferencias en el PR (solo registra una advertencia cuando el token de un fork no tiene permiso de escritura).

## API de Dart

`scanProject` devuelve el mapa y `AtlasView` expone listas tipadas de solo lectura para pruebas unitarias de arquitectura. Consulta [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

```dart
import 'package:flutter_atlas/flutter_atlas.dart';

Future<void> main() async {
  final atlas = await scanProject('.');
  final view = AtlasView(atlas);
  for (final imp in view.imports) {
    if (imp.from.layer == 'domain' && imp.to.layer == 'data') {
      throw StateError('${imp.from.path} imports ${imp.to.path}');
    }
  }
}
```

## La cobertura no equivale a precisión

La cobertura se informa por categoría como **resueltos de total**: cuántos elementos vio la herramienta que también pudo resolver. No hay un porcentaje global combinado. La navegación sin resolver se lista de forma explícita y nunca se descarta en silencio.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="Vista de cobertura con barras de resueltos de total por categoría y enlaces de navegación sin resolver, con referencias file:line." width="760">
</p>

### Qué cubre

- Archivos Dart en `lib/` (excluyendo `*.g.dart`, `*.freezed.dart` y `lib/l10n`).
- `pubspec.yaml`, archivos de traducción y la configuración de plataforma de Android, iOS y macOS.
- Commit de git, dirección remota y recuentos anuales de cambios cuando está dentro de un repositorio.

No cubre: rutas o URL calculadas en ejecución, código nativo, código generado ni paquetes fuera de la carpeta analizada. En un workspace, cada paquete tiene su propio mapa ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### Precisión medida

Medida frente a claves de respuestas escritas a mano a partir del código fuente («encontrado» = exhaustividad, «correcto» = precisión).

| Categoría | 3 apps con enrutado poco habitual (encontrado) | (correcto) | 9 apps de desarrollo (encontrado) | (correcto) |
| --- | :---: | :---: | :---: | :---: |
| Pantallas | 90% | 88% | 99% | 98% |
| Enlaces de página | 50% | 90% | 98% | 97% |
| Llamadas API | 90% | 95% | 97% | 93% |
| Estado | 70% | 90% | 100% | 100% |
| Datos guardados | 81% | 94% | 98% | 89% |
| Diálogos y mensajes | 83% | 73% | 89% | 99% |

Después, una segunda prueba a ciegas con otras 5 apps que abren las páginas a su manera (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). La clave de respuestas se escribió antes del primer escaneo, a partir de una muestra aleatoria de lugares de cada app, así que solo mide lo que se encuentra:

| Categoría | Primer escaneo (encontrado) | Tras las correcciones (encontrado) |
| --- | :---: | :---: |
| Enlaces de página | 44% (26 de 59) | 88% (52 de 59) |
| Estado | 76% (45 de 59) | 100% (59 de 59) |

Tras las correcciones se revisaron a mano 60 enlaces de página al azar: 58 eran correctos y 2 nombran la página de carga que se muestra antes de la real. Se conocen otros 4 incorrectos en una app. Lo que falta está en [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). Si tu app abre páginas de una forma que el mapa no ve, [cuéntanoslo](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

Las 3 apps no se habían visto cuando se midieron por primera vez (pantallas 67%, enlaces de página 27% encontrados); después se hicieron correcciones, así que ya no son una prueba a ciegas. Los datos guardados eran 93% correctos antes del soporte de HydratedBloc (los 12 sitios nuevos de HydratedBloc en una app no están en su clave de respuestas anterior).

## Modelo de privacidad y evidencia

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="Modelo de confianza centrado en la evidencia: evidencia obligatoria archivo:línea, huecos explícitos sin resolver, cobertura por categoría, salvaguardas para entradas no confiables, CSP estricta sin conexión y límites de privacidad solo local." width="840">
</p>

Los análisis y los informes se quedan en tu equipo. La herramienta no hace peticiones de red ni envía telemetría. `serve` escucha solo en `127.0.0.1`.

Antes de compartir `atlas.json` o `atlas.html`, ten en cuenta que incluyen identificadores, textos y direcciones de tu código, y `atlas.html` también incluye la ruta del proyecto cuando se renderiza con `projectRoot`. Una herramienta de IA conectada a través de `mcp` envía lo que lee al proveedor de esa herramienta.

## Funciona bien con LOGSPY

flutter_atlas lee tu código. [LOGSPY](https://pub.dev/packages/logspy) muestra la app en ejecución: consola, errores, llamadas de red y navegación. Ambos tienen un servidor MCP, así que un agente puede ver una petición fallida en LOGSPY y buscar aquí el código que la envía.

## Más información

| Documento | Qué cubre |
| --- | --- |
| [Reglas de salud](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | Las 35 reglas estáticas, su gravedad y cuándo guarda silencio cada una. |
| [Configuración de MCP con IA &amp;](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Fragmentos de configuración para Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Arquitectura](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | El flujo del análisis y lo que hace cada módulo. |
| [Esquema del mapa](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Formato completo `atlas.json` (esquema 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Soporte para varios paquetes `pub workspace:` y Melos. |
| [Objetivos &amp; diseño](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Preguntas que responde el informe y reglas de diseño de la interfaz. |
| [Traducciones](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | Cómo corregir una traducción o añadir un idioma al informe y al README. |
| [Hoja de ruta](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | Lo que ya está publicado y lo que se planea después. |
| [Artículo: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | Qué pasó cuando un agente usó el mapa y qué se le escapa al escáner en apps que nunca había visto (en inglés). |
| [Publicación de LinkedIn sobre flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | Una introducción breve con imágenes, en persa e inglés. |
| [Registro de cambios](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | Historial de versiones. |

## Preguntas e ideas

Abre un [issue](https://github.com/alisinaee/flutter_atlas/issues) en GitHub. Si `flutter_atlas` te ha ayudado a entender o limpiar una base de código Flutter, un like en [pub.dev](https://pub.dev/packages/flutter_atlas) o una estrella en [GitHub](https://github.com/alisinaee/flutter_atlas) ayuda a que otros lo encuentren.

## Autor

Creado y mantenido por **Ali Sinaee** — Desarrollador Senior de Flutter &amp; ingeniería de agentes de IA (`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## Licencia

MIT © 2026-present [Ali Sinaee](https://alisinaee.github.io). Consulta [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).
