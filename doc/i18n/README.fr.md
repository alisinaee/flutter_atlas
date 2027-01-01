<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Donnez à votre agent de code IA une carte de votre app Flutter.</b><br>
  Écrans, navigation, état, appels d’API et stockage, chacun avec le fichier et la ligne qui le prouvent.
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <b>Français</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> Ceci est une traduction de [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md). En cas de différence, la version anglaise fait foi.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="version pub"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="points pub"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="Un agent demande comment un utilisateur passe de Home à l’historique des puzzles dans l’app Lichess : l’outil navigation_graph répond en deux étapes, de HomeTabScreen vers UserOrProfileScreen à following_carousel.dart, ligne 84, puis vers PuzzleHistoryScreen à user_activity.dart, ligne 159, uniquement si entry.puzzles n’est pas null." width="760">
</p>

<p align="center">Le chemin, les fichiers et les lignes sont la réponse réelle de l’outil pour l’<a href="https://github.com/lichess-org/mobile">app Lichess</a> open source (543 fichiers, 100 écrans).</p>

Dans votre projet Flutter :

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Nécessite Dart 3.11 ou plus récent. Il lit votre code sans l’exécuter, le compiler ni le modifier, et n’effectue aucune requête réseau.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Essayer la démo en ligne</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Documentation</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">Dites-nous ce qu’il a manqué</a></b>
</p>

## Ce que votre agent peut demander

| Question | Outil |
| --- | --- |
| Comment un utilisateur passe-t-il de cet écran à celui-là ? | `navigation_graph` |
| Quel écran, quel état et quelle requête ce bouton atteint-il ? | `trace_links` |
| Quels fichiers et écrans utilisent ce fichier ? | `impact_of_file` |
| Que contient ce fichier ? | `find_by_file` |
| Où se trouvent ce point de terminaison, cette clé de stockage ou cet écran ? | `search_map` |
| Que l’analyseur n’a-t-il pas pu résoudre ? | `list_gaps` |
| Montrez-moi les lignes derrière cette réponse. | `get_evidence` |

Il y a 15 outils. Ils lisent le projet et ne modifient jamais votre code. Le serveur analyse au premier usage, marque les réponses comme `stale` lorsque des fichiers ont changé depuis l’analyse, et liste ce qu’il n’a pas pu résoudre au lieu de deviner.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="Serveur MCP stdio de flutter_atlas à 15 outils, compatible avec 7 éditeurs de code IA : 10 outils de requête, 2 outils de diagnostic et de validation, et 3 outils de maintenance locale." width="840">
</p>

Il fonctionne avec Claude Code, Codex, Cursor, VS Code avec Copilot, Gemini CLI, Antigravity et OpenCode. Les réglages de chacun sont dans [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). Le dossier du plugin est `ai/`.

## La même carte pour vous

`flutter_atlas scan --open` écrit un seul fichier HTML hors ligne. `flutter_atlas serve` l’affiche sur `http://127.0.0.1:4040` et se recharge quand votre code change. Ajoutez `.flutter_atlas/` à votre `.gitignore`.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="Le rapport HTML hors ligne sur Lichess Mobile, parcourant le tableau de bord, la carte de l’app, l’explorateur d’API, les textes, les diagrammes et les constats de santé." width="760">
</p>

Cliquez sur une capture pour ouvrir cette vue dans la démo en ligne.

### Tableau de bord, carte de l’app et parcours utilisateur

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Vue d’ensemble du tableau de bord avec les indicateurs clés, la répartition des fonctionnalités consultable et le résumé de santé sur Lichess Mobile." width="100%"></a><br><b>Vue d’ensemble du tableau de bord</b><br>Indicateurs clés, cartes de fonctionnalités consultables, résumé de santé et accès rapides, appuyés sur les preuves <code>file:line</code>.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="Carte de l’app de Début à Fin, catégorisée en mode Colonnes, affichant les fonctionnalités, les badges de route, les arêtes et le panneau de résumé." width="100%"></a><br><b>Carte de l’app catégorisée (Début &rarr; Fin)</b><br>Basculez entre les modes Graphe, Colonnes et Liste. Inspectez les points d’entrée, les fonctionnalités non liées et les dépendances de code.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="Vue du parcours utilisateur en wireframe sur E-Commerce Shop, avec le profil utilisateur sélectionné, affichant les conditions et le wireframe construit à partir du code." width="100%"></a><br><b>Parcours utilisateur &amp; Wireframes d’écrans</b><br>Wireframes générés à partir du code, avec gardes conditionnelles (<code>if state is UserLogged</code>), arêtes entrantes et contrôles de suivi.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="Diagramme de séquence des actions suivant un appui, du widget au contrôleur Riverpod, au dépôt et à l’appel d’API POST." width="100%"></a><br><b>Actions &amp; Séquences d’appels</b><br>Suivez les appuis sur les boutons, du widget &rarr; gestionnaire d’état &rarr; dépôt &rarr; appel HTTP ou de stockage, sous forme de diagrammes de séquence intégrés.</td>
  </tr>
</table>

### Explorateur d’API Swagger, État, Stockage et Textes

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Explorateur d’API de type Swagger affichant les points de terminaison, les en-têtes, les paramètres de requête, les schémas DTO et un exemple JSON." width="100%"></a><br><b>API Swagger &amp; OpenAPI 3.1</b><br>Appels REST, WS, Firestore &amp; Supabase, noms <code>@JsonKey</code> sur le réseau, modèles DTO, exemple JSON &amp; export OpenAPI.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="Vue de la gestion d’état affichant les méthodes du Notifier Riverpod PuzzleController associées aux mutations state.copyWith." width="100%"></a><br><b>Inspecteur de gestion d’état</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux &amp; plus &mdash; associant les méthodes aux mutations d’état et mettant en évidence les états d’erreur.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="Tableau du stockage et des modèles listant les clés SharedPreferences et de base de données, avec les sites exacts d’appel en lecture et en écriture." width="100%"></a><br><b>Stockage &amp; Clés de données</b><br>Audite les emplacements de lecture, d’écriture et de suppression dans SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="Studio des textes RTL et LTR comparant les clés localisées et les chaînes écrites en dur." width="100%"></a><br><b>Studio des textes (RTL/LTR)</b><br>ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; clés GetX à côté des textes d’interface écrits en dur, avec copie de clés &amp; filtres.</td>
  </tr>
</table>

### Diagrammes d’ingénierie intégrés et règles de santé précises

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Diagrammes d’ingénierie intégrés affichant le graphe de navigation avec sa bande de détails." width="100%"></a><br><b>8 diagrammes d’ingénierie intégrés</b><br>Contexte, couches, matrice, classes, points chauds, navigation, séquence &amp; état &mdash; inspection sans perdre le fil.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Vue des constats de santé listant 35 règles statiques, avec filtres de gravité et liens vers les preuves." width="100%"></a><br><b>35 règles de santé &amp; SARIF 2.1.0</b><br>Routes, cycles de vie, liens profonds, secrets, <code>deny_imports</code>, cycles, bases de référence &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Inclus aussi : **Routage** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **Workspaces** (`pub workspace:` / Melos), **pages de rapport déclaratives personnalisées**, **thèmes sombre, clair et système**, **`⌘K` recherche rapide**, et un **rapport en 11 langues**, de droite à gauche pour l’arabe et le persan.

## Comparaison de flutter_atlas avec d’autres approches

| Capacité | flutter_atlas | `dart analyze` | Flutter DevTools | Documentation manuelle / Mermaid | Recherche IA dans les fichiers |
| --- | :---: | :---: | :---: | :---: | :---: |
| Écrans de toute l’app, carte de navigation &amp; flux | ✓ | – | Exécution uniquement | Vite obsolète | Partiel / suppositions |
| Explorateur d’API Swagger &amp; export OpenAPI 3.1 | ✓ | – | Réseau uniquement | Manuel | Partiel |
| Chaque fait appuyé par une preuve `file:line` | ✓ | Diagnostics | – | Manuel | Risque d’hallucination |
| Fonctionne hors ligne, sans build ni app en cours d’exécution | ✓ | ✓ | Nécessite l’exécution | ✓ | ✓ |
| Couverture par catégorie &amp; lacunes non résolues | ✓ | – | – | – | – |
| Serveur MCP en lecture seule à 15 outils pour agents IA | ✓ | – | – | – | – |

## Commandes

| Commande | Ce qu’elle fait |
| --- | --- |
| `scan [path] [--out dir] [--json]` | Écrit `.flutter_atlas/atlas.json` et `atlas.html`, affiche un résumé. `--languages en,fa` limite les langues. `--workspace` analyse chaque package Flutter d’un workspace. |
| `open [path] [--file lib/x.dart] [--out dir]` | Ouvre le rapport, en allant éventuellement directement à un fichier. |
| `check [path] [--fail-on bug\|risk\|note]` | Sortie 0 si propre, 1 si constats, 2 si erreur. Aussi `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`. |
| `explain <file:line> [--json]` | Affiche ce que l’analyseur déduit des appels sur une ligne, et l’adaptateur à configurer en cas d’oubli. |
| `inspect <kind> [id] [--json]` | Affiche les éléments de carte enregistrés : `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`. |
| `validate [--json]` | Vérifie `flutter_atlas.yaml`, les corrections et les pages personnalisées. Sortie 1 en cas de problème. |
| `render [--out dir]` | Régénère `atlas.html` à partir de la carte enregistrée, sans nouvelle analyse. Aussi `--languages`. |
| `export [--out file]` | Exporte les appels HTTP de l’app au format OpenAPI 3.1 JSON (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | Affiche ce qui a changé entre deux analyses. Sans `new.json`, analyse le dossier courant. |
| `serve [path] [--port n]` | Aperçu local sur `127.0.0.1` (port par défaut `4040`), qui se recharge quand le code ou la configuration change. |
| `mcp [path]` | Serveur MCP stdio en lecture seule, avec 15 outils pour agents de code IA. |
| `init-ai [path] [--tool name] [--write]` | Génère la configuration MCP et de skill pour les outils de code IA. Affiche le résultat, sauf `--write`. |

`explain` et `inspect` travaillent sur le dossier courant ; passez `--project path` pour un autre. Ajoutez `--verbose` à n’importe quelle commande pour le détail complet des erreurs.

## Configuration, corrections et CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="Configuration de flutter_atlas, couche projet non destructive, vérificateur de dérive des preuves, barrière CI à base de référence, SARIF 2.1.0, OpenAPI 3.1 et action GitHub." width="840">
</p>

Le fichier `flutter_atlas.yaml` facultatif à la racine du projet permet d’adapter l’analyseur aux helpers personnalisés, d’imposer des limites d’architecture et de personnaliser la mise en page du rapport :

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

`route_kind` est `push`, `replace`, `reset` ou `modal`. `method_arg` peut être une `method: POST` fixe à la place ; `body_arg` et `query_arg` sont facultatifs. `op` est `read`, `write` ou `delete`. `from` et `to` prennent une couche, `area:<name>`, `package:<name>` ou un motif de chemin.

Les deux fichiers de couche projet sont facultatifs et peuvent être versionnés dans git. `atlas.json` ne change jamais à cause d’eux :

- `flutter_atlas/overrides.json` corrige ou ajoute des faits (chacun avec une raison et une `file:line` vérifiée), et masque les constats erronés. Le rapport signale clairement chaque correction.
- `flutter_atlas/views/<id>.json` ajoute des pages de rapport déclaratives personnalisées (indicateurs, markdown, tableaux, listes de points de terminaison, listes de fichiers, graphes de flux, cartes) rendues sous la CSP hors ligne stricte.

Les formats et exemples sont dans le [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). Lancez `flutter_atlas validate` après modification.

### Langue du rapport

Le rapport s’ouvre dans la langue de votre navigateur si celle-ci est l’anglais, le chinois (simplifié), l’espagnol, le portugais (Brésil), le français, l’allemand, le russe, le japonais, le coréen, l’arabe ou le persan. Changez-la en bas de la barre latérale, ou créez un lien vers une langue avec `atlas.html?lang=fa`. Les noms, chemins, textes de l’app et constats de santé restent tels que l’analyse les a écrits. `--languages` est un réglage distinct : il limite les traductions de votre app incluses dans le rapport.

### Utilisation en CI

`check --format sarif` écrit du SARIF 2.1.0 pour le code scanning (chaque constat absent de la base de référence ; le code de sortie suit `--fail-on`). `export --format openapi [--out file]` écrit les appels HTTP de l’app au format OpenAPI 3.1.

#### Base de référence

`check --write-baseline` enregistre les constats du jour dans `flutter_atlas_baseline.json`. `check --baseline flutter_atlas_baseline.json` n’échoue ensuite que sur les nouveaux. Les entrées correspondent à la règle, au fichier et au sujet (jamais aux numéros de ligne), donc déplacer du code ne déclenche pas de faux échecs.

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

Les constats apparaissent sous forme d’annotations. Avec `comment: 'true'`, l’action analyse aussi le commit de base et tient à jour un seul commentaire de diff de PR (un simple avertissement est journalisé lorsqu’un jeton de fork n’a pas la permission d’écriture).

## API Dart

`scanProject` renvoie la carte et `AtlasView` expose des listes typées, en lecture seule, pour les tests unitaires d’architecture. Voir [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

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

## La couverture n’est pas l’exactitude

La couverture est indiquée par catégorie sous la forme **résolus sur total** : le nombre d’éléments vus par l’outil qu’il a aussi pu résoudre. Il n’existe aucun pourcentage global combiné. La navigation non résolue est listée explicitement, jamais écartée en silence.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="Vue de la couverture affichant, par catégorie, des barres résolus sur total et les liens non résolus explicites avec leurs références fichier:ligne." width="760">
</p>

### Ce qui est couvert

- Fichiers Dart sous `lib/` (hors `*.g.dart`, `*.freezed.dart` et `lib/l10n`).
- `pubspec.yaml`, fichiers de traduction, réglages de plateforme Android, iOS et macOS.
- Commit git, adresse distante et nombre de modifications annuelles lorsque l’on est dans un dépôt.

Non couverts : routes et URL calculées à l’exécution, code natif, code généré et packages hors du dossier analysé. Dans un workspace, chaque package a sa propre carte ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### Exactitude mesurée

Mesurée par rapport à des corrigés écrits à la main à partir du code source (« trouvé » = rappel, « correct » = précision) :

| Catégorie | 3 apps à routage inhabituel (trouvés) | (corrects) | 9 apps de dev (trouvés) | (corrects) |
| --- | :---: | :---: | :---: | :---: |
| Écrans | 90% | 88% | 99% | 98% |
| Liens de page | 50% | 90% | 98% | 97% |
| Appels d’API | 90% | 95% | 97% | 93% |
| État | 70% | 90% | 100% | 100% |
| Données enregistrées | 81% | 94% | 98% | 89% |
| Boîtes de dialogue et messages | 83% | 73% | 89% | 99% |

Ensuite, un second test à l’aveugle sur 5 autres apps qui ouvrent leurs pages à leur manière (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). Le corrigé a été écrit avant la première analyse, à partir d’un échantillon aléatoire d’endroits dans chaque app ; il ne mesure donc que ce qui est trouvé :

| Catégorie | Première analyse (trouvé) | Après corrections (trouvé) |
| --- | :---: | :---: |
| Liens de page | 44% (26 sur 59) | 88% (52 sur 59) |
| État | 76% (45 sur 59) | 100% (59 sur 59) |

Après les corrections, 60 liens de page pris au hasard ont été relus à la main : 58 étaient corrects et 2 nomment la page de chargement affichée avant la vraie page. On connaît 4 autres liens faux dans une app. Ce qui manque est listé dans [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). Si votre app ouvre des pages d’une façon que la carte ne voit pas, [dites-le-nous](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

Les 3 apps étaient inconnues lors de la première mesure (écrans 67 %, liens de page 27 % trouvés) ; des corrections ont été faites depuis, elles ne constituent donc plus un test à l’aveugle. Les données enregistrées étaient correctes à 93 % avant la prise en charge de HydratedBloc (12 emplacements HydratedBloc nouvellement trouvés dans une app sont absents de son ancien corrigé).

## Modèle de confidentialité et de preuves

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="Modèle de confiance de flutter_atlas axé sur les preuves : preuves file:line obligatoires, lacunes non résolues explicites, couverture par catégorie, garde-fous contre les entrées non fiables, CSP hors ligne stricte et frontières de confidentialité purement locales." width="840">
</p>

Les analyses et rapports restent sur votre machine. L’outil n’effectue aucune requête réseau et n’envoie aucune télémétrie. `serve` écoute uniquement sur `127.0.0.1`.

Avant de partager `atlas.json` ou `atlas.html`, sachez qu’ils contiennent des identifiants, des textes et des adresses de votre code, et que `atlas.html` contient aussi le chemin du projet lorsqu’il est généré avec `projectRoot`. Un outil IA connecté via `mcp` envoie ce qu’il lit au fournisseur de cet outil.

## Fonctionne bien avec LOGSPY

flutter_atlas lit votre code. [LOGSPY](https://pub.dev/packages/logspy) montre l’app en cours d’exécution : console, erreurs, appels réseau et navigation. Les deux ont un serveur MCP : un agent peut donc voir une requête en échec dans LOGSPY et retrouver ici le code qui l’envoie.

## En savoir plus

| Document | Ce qu’il couvre |
| --- | --- |
| [Règles de santé](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | Les 35 règles statiques, leurs gravités et les cas où chacune reste silencieuse. |
| [Configuration IA &amp; MCP](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Extraits de configuration pour Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Architecture](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | Le pipeline d’analyse et le rôle de chaque module. |
| [Schéma de la carte](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Format complet `atlas.json` (schéma 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Prise en charge multi-package `pub workspace:` et Melos. |
| [Objectifs &amp; conception](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Questions auxquelles répond le rapport et règles de conception de l’interface. |
| [Traductions](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | Comment corriger une traduction ou ajouter une langue au rapport et au README. |
| [Feuille de route](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | Ce qui est livré et ce qui est prévu ensuite. |
| [Article: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | Ce qui s’est passé quand un agent a utilisé la carte, et ce que le scanner manque dans des apps qu’il n’avait jamais vues (en anglais). |
| [Publication LinkedIn sur flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | Une courte présentation avec des images, en persan et en anglais. |
| [Journal des modifications](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | Historique des versions. |

## Questions et idées

Ouvrez une [issue](https://github.com/alisinaee/flutter_atlas/issues) sur GitHub. Si `flutter_atlas` vous a aidé à comprendre ou à nettoyer une base de code Flutter, un like sur [pub.dev](https://pub.dev/packages/flutter_atlas) ou une étoile sur [GitHub](https://github.com/alisinaee/flutter_atlas) aide d’autres personnes à le trouver.

## Auteur

Créé et maintenu par **Ali Sinaee**, développeur Flutter senior &amp; ingénierie d’agents IA (`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## Licence

MIT © 2026-présent [Ali Sinaee](https://alisinaee.github.io). Voir [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).
