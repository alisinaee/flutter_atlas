<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Dê ao seu agente de IA para código um mapa do seu app Flutter.</b><br>
  Telas, navegação, estado, chamadas de API e armazenamento, cada um com o arquivo e a linha que o comprovam.
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <b>Português (Brasil)</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> Esta é uma tradução do [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md). Se houver diferenças, vale a versão em inglês.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="versão no pub"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pontos no pub"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="Um agente pergunta como um usuário chega de Home a Puzzle history no app Lichess. A ferramenta navigation_graph responde com dois passos: HomeTabScreen para UserOrProfileScreen em following_carousel.dart, linha 84, e depois para PuzzleHistoryScreen em user_activity.dart, linha 159, somente quando entry.puzzles não é nulo." width="760">
</p>

<p align="center">O caminho, os arquivos e as linhas são a resposta real da ferramenta para o <a href="https://github.com/lichess-org/mobile">Lichess app</a> de código aberto (543 arquivos, 100 telas).</p>

No seu projeto Flutter:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Requer Dart 3.11 ou mais recente. Ele lê o seu código sem executá-lo, compilá-lo ou alterá-lo, e não faz requisições de rede.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Experimente a demo ao vivo</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Documentação</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">Conte o que ele deixou passar</a></b>
</p>

## O que o seu agente pode perguntar

| Pergunta | Ferramenta |
| --- | --- |
| Como um usuário chega desta tela àquela? | `navigation_graph` |
| Qual tela, estado e requisição este botão alcança? | `trace_links` |
| Quais arquivos e telas usam este arquivo? | `impact_of_file` |
| O que há neste arquivo? | `find_by_file` |
| Onde estão este endpoint, esta chave de armazenamento ou esta tela? | `search_map` |
| O que o scanner não conseguiu resolver? | `list_gaps` |
| Mostre as linhas por trás dessa resposta. | `get_evidence` |

São 15 ferramentas. Elas leem o projeto e nunca editam o seu código. O servidor analisa no primeiro uso, marca respostas como `stale` quando os arquivos mudaram depois da análise e lista o que não conseguiu resolver, em vez de adivinhar.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="Servidor MCP stdio com 15 ferramentas: fluxo de trabalho do flutter_atlas compatível com 7 editores de código com IA, com 10 ferramentas de consulta, 2 de diagnóstico e validação e 3 de manutenção local." width="840">
</p>

Funciona com Claude Code, Codex, Cursor, VS Code com Copilot, Gemini CLI, Antigravity e OpenCode. As configurações de cada um estão em [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). A pasta do plugin é `ai/`.

## O mesmo mapa para você

`flutter_atlas scan --open` gera um único arquivo HTML offline. `flutter_atlas serve` o exibe em `http://127.0.0.1:4040` e recarrega quando o seu código muda. Adicione `.flutter_atlas/` ao seu `.gitignore`.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="O relatório HTML offline no Lichess Mobile, navegando pelo painel, mapa do app, explorador de API, textos, diagramas e achados de saúde" width="760">
</p>

Clique em qualquer captura de tela para abrir essa visão na demo ao vivo.

### Painel, mapa do app e fluxos do usuário

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Visão geral do painel com métricas de KPI, detalhamento de funcionalidades pesquisável e resumo de saúde no Lichess Mobile" width="100%"></a><br><b>Visão geral do painel</b><br>KPIs, cards de funcionalidades pesquisáveis, resumo de saúde e atalhos rápidos respaldados por evidências <code>file:line</code>.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="Mapa do app categorizado de Início a Fim, no modo Colunas, mostrando funcionalidades, selos de rota, arestas e painel de resumo" width="100%"></a><br><b>Mapa do app categorizado (Início &rarr; Fim)</b><br>Alterne entre os modos Grafo, Colunas e Lista. Inspecione pontos de entrada, funcionalidades sem vínculo e dependências de código.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="Visão de wireframe do fluxo do usuário no E-Commerce Shop, com User Profile selecionado, mostrando condições e wireframe gerado pelo código" width="100%"></a><br><b>Fluxo do usuário &amp; Wireframes de telas</b><br>Wireframes sintetizados do código com guardas condicionais (<code>if state is UserLogged</code>), arestas de entrada e controles de rastreamento.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="Diagrama de sequência de ações rastreando um toque, do widget ao controlador Riverpod, ao repositório e à chamada de API POST" width="100%"></a><br><b>Ações &amp; Sequências de chamadas</b><br>Acompanhe toques em botões do widget &rarr; gerenciador de estado &rarr; repositório &rarr; chamada HTTP/armazenamento, como diagramas de sequência inline.</td>
  </tr>
</table>

### Swagger API Explorer, estado, armazenamento e textos

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Explorador de API no estilo Swagger mostrando endpoints, cabeçalhos, parâmetros de consulta, schemas de DTO e JSON de exemplo" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>Chamadas REST, WS, Firestore &amp; Supabase, <code>@JsonKey</code> nomes de transmissão, modelos DTO, JSON de exemplo &amp; exportação OpenAPI.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="Visão do gerenciamento de estado mostrando métodos do Notifier Riverpod PuzzleController mapeados para mutações de state.copyWith" width="100%"></a><br><b>Inspetor de gerenciamento de estado</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux &amp; e mais &mdash; mapeando métodos para mutações de estado e destacando estados de erro.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="Tabela de armazenamento e modelos listando chaves do SharedPreferences e do banco de dados, com os pontos exatos de leitura e escrita" width="100%"></a><br><b>Armazenamento &amp; Chaves de dados</b><br>Audite os pontos de leitura, escrita e exclusão em SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="Estúdio de textos RTL e LTR comparando chaves localizadas e strings fixas no código" width="100%"></a><br><b>Estúdio de textos (RTL/LTR)</b><br>ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; chaves do GetX ao lado de textos fixos da UI, com cópia de chave &amp; filtros.</td>
  </tr>
</table>

### Diagramas de engenharia inline e regras de saúde de precisão

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Diagramas de engenharia inline mostrando o grafo de navegação com faixa de detalhes inline" width="100%"></a><br><b>8 Diagramas de engenharia inline</b><br>Contexto, camadas, matriz, classes, pontos críticos, navegação, sequência &amp; estado &mdash; inspecione sem perder o fluxo.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Visão de achados de saúde listando 35 regras estáticas, com filtros de gravidade e vínculos de evidência" width="100%"></a><br><b>35 regras de saúde &amp; SARIF 2.1.0</b><br>Rotas, ciclos de vida, deep links, segredos, <code>deny_imports</code>, ciclos, baselines &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Também incluído: **Roteamento** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **Workspaces** (`pub workspace:` / Melos), **páginas de relatório declarativas personalizadas**, temas **Escuro/Claro/Sistema**, **`⌘K` pesquisa rápida**, e um **relatório em 11 idiomas**, com direção da direita para a esquerda para árabe e persa.

## Como o flutter_atlas se compara

| Recurso | flutter_atlas | `dart analyze` | Flutter DevTools | Docs manuais / Mermaid | IA com grep em arquivos |
| --- | :---: | :---: | :---: | :---: | :---: |
| Telas do app inteiro, mapa de navegação &amp; de fluxo | ✓ | – | Apenas em tempo de execução | Desatualiza rápido | Parcial / suposições |
| Explorador de API no estilo Swagger &amp; exportação OpenAPI 3.1 | ✓ | – | Apenas rede | Manual | Parcial |
| Cada fato respaldado por `file:line` evidência | ✓ | Diagnósticos | – | Manual | Risco de alucinação |
| Funciona offline, sem build e sem app em execução | ✓ | ✓ | Exige app em execução | ✓ | ✓ |
| Cobertura por categoria &amp; lacunas não resolvidas | ✓ | – | – | – | – |
| Servidor MCP somente leitura com 15 ferramentas para agentes de IA | ✓ | – | – | – | – |

## Comandos

| Comando | O que faz |
| --- | --- |
| `scan [path] [--out dir] [--json]` | Grava `.flutter_atlas/atlas.json` e `atlas.html` e imprime um resumo. `--languages en,fa` limita os idiomas. `--workspace` analisa cada pacote Flutter de um workspace. |
| `open [path] [--file lib/x.dart] [--out dir]` | Abre o relatório, opcionalmente indo direto para um arquivo. |
| `check [path] [--fail-on bug\|risk\|note]` | Saída 0 sem problemas, 1 com achados, 2 com erro. Também `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`. |
| `explain <file:line> [--json]` | Mostra em uma linha o que o scanner entendeu das chamadas e qual adaptador configurar se alguma passar despercebida. |
| `inspect <kind> [id] [--json]` | Imprime os itens salvos do mapa: `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`. |
| `validate [--json]` | Verifica `flutter_atlas.yaml`, ajustes e páginas personalizadas. Sai com código 1 se houver problemas. |
| `render [--out dir]` | Gera novamente `atlas.html` a partir do mapa salvo, sem nova análise. Também `--languages`. |
| `export [--out file]` | Exporta as chamadas HTTP do app como JSON OpenAPI 3.1 (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | Mostra o que mudou entre duas análises. Sem `new.json`, analisa a pasta atual. |
| `serve [path] [--port n]` | Pré-visualização local em `127.0.0.1` (porta padrão `4040`) que recarrega quando o código ou a configuração muda. |
| `mcp [path]` | Servidor MCP stdio somente leitura, com 15 ferramentas para agentes de código com IA. |
| `init-ai [path] [--tool name] [--write]` | Gera a configuração MCP e a configuração de skill para ferramentas de código com IA. Imprime na tela, a menos que `--write`. |

`explain` e `inspect` funcionam na pasta atual; passe `--project path` para outra. Adicione `--verbose` a qualquer comando para ver os detalhes completos dos erros.

## Configuração, ajustes e CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="Configuração do flutter_atlas, camada de projeto não destrutiva, verificador de desvio de evidências, portão de CI com baseline, SARIF 2.1.0, OpenAPI 3.1 e GitHub Action" width="840">
</p>

Um `flutter_atlas.yaml` opcional na raiz do projeto permite adaptar o scanner a helpers personalizados, impor limites de arquitetura e personalizar o layout do relatório:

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

`route_kind` é `push`, `replace`, `reset` ou `modal`. `method_arg` pode ser um `method: POST` fixo; `body_arg` e `query_arg` são opcionais. `op` é `read`, `write` ou `delete`. `from` e `to` recebem uma camada, `area:<name>`, `package:<name>` ou um padrão de caminho.

Os dois arquivos da camada de projeto são opcionais e podem ser versionados no git. `atlas.json` nunca muda por causa deles:

- `flutter_atlas/overrides.json` corrige ou adiciona fatos (cada um com um motivo e `file:line` verificado) e suprime achados incorretos. O relatório identifica de forma transparente cada ajuste.
- `flutter_atlas/views/<id>.json` adiciona páginas de relatório declarativas personalizadas (KPIs, markdown, tabelas, listas de endpoints, listas de arquivos, grafos de fluxo, cards), renderizadas sob a CSP offline estrita.

Formatos e exemplos estão na [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). Execute `flutter_atlas validate` após editar.

### Idioma do relatório

O relatório abre no idioma do seu navegador quando ele está em inglês, chinês (simplificado), espanhol, português (Brasil), francês, alemão, russo, japonês, coreano, árabe ou persa. Altere-o na parte inferior da barra lateral ou crie um link para um deles com `atlas.html?lang=fa`. Nomes, caminhos, textos do app e achados de saúde permanecem como a análise os escreveu. `--languages` é uma configuração diferente: ela limita quais traduções do seu app o relatório inclui.

### Uso em CI

`check --format sarif` grava SARIF 2.1.0 para code scanning (todo achado que não está no baseline; o código de saída segue `--fail-on`). `export --format openapi [--out file]` grava as chamadas HTTP feitas pelo app como OpenAPI 3.1.

#### Baseline

`check --write-baseline` registra os achados de hoje em `flutter_atlas_baseline.json`. `check --baseline flutter_atlas_baseline.json` então falha apenas nos novos. As entradas são comparadas por regra, arquivo e assunto (nunca por número de linha), então mover código não gera falsas falhas.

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

Os achados aparecem como anotações. Com `comment: 'true'`, a action também analisa o commit base e mantém um único comentário de diff no PR (registrando apenas um aviso quando um token de fork não tem permissão de escrita).

## API Dart

`scanProject` retorna o mapa e `AtlasView` expõe listas tipadas e somente leitura para testes de arquitetura. Veja [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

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

## Cobertura não é precisão

A cobertura é informada por categoria como **resolvidos de total**: quantos itens a ferramenta viu e também conseguiu resolver. Não há porcentagem geral combinada. A navegação não resolvida é listada explicitamente, nunca descartada em silêncio.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="Visão de cobertura com barras de resolvidos de total por categoria e vínculos não resolvidos explícitos, com referências arquivo:linha" width="760">
</p>

### O que é coberto

- Arquivos Dart em `lib/` (excluindo `*.g.dart`, `*.freezed.dart` e `lib/l10n`).
- `pubspec.yaml`, arquivos de tradução e configurações de plataforma Android, iOS e macOS.
- Commit do git, endereço remoto e contagens anuais de alterações quando dentro de um repositório.

Não coberto: rotas e URLs calculadas em tempo de execução, código nativo, código gerado e pacotes fora da pasta analisada. Em um workspace, cada pacote recebe o próprio mapa ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### Precisão medida

Medida contra gabaritos escritos à mão a partir do código-fonte (“encontrado” = recall, “correto” = precisão):

| Categoria | 3 apps com roteamento incomum (encontrados) | (corretos) | 9 apps de desenvolvimento (encontrados) | (corretos) |
| --- | :---: | :---: | :---: | :---: |
| Telas | 90% | 88% | 99% | 98% |
| Vínculos de página | 50% | 90% | 98% | 97% |
| Chamadas de API | 90% | 95% | 97% | 93% |
| Estado | 70% | 90% | 100% | 100% |
| Dados salvos | 81% | 94% | 98% | 89% |
| Diálogos e mensagens | 83% | 73% | 89% | 99% |

Depois, um segundo teste cego com outros 5 apps que abrem as páginas do seu próprio jeito (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). O gabarito foi escrito antes da primeira varredura, a partir de uma amostra aleatória de pontos de cada app, por isso mede apenas o que é encontrado:

| Categoria | Primeira varredura (encontrados) | Após as correções (encontrados) |
| --- | :---: | :---: |
| Vínculos de página | 44% (26 de 59) | 88% (52 de 59) |
| Estado | 76% (45 de 59) | 100% (59 de 59) |

Após as correções, 60 vínculos de página aleatórios foram conferidos à mão: 58 estavam certos e 2 citam a página de carregamento exibida antes da página real. Há mais 4 errados conhecidos em um app. O que falta está em [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). Se o seu app abre páginas de um jeito que o mapa não vê, [conte para nós](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

Os 3 apps eram desconhecidos quando foram medidos pela primeira vez (telas 67%, vínculos de página 27% encontrados); depois disso foram feitas correções, então eles não são mais um teste cego. Os dados salvos tinham 93% de precisão antes do suporte a HydratedBloc (12 pontos de HydratedBloc recém-encontrados em um app estão ausentes do gabarito anterior).

## Modelo de privacidade e de evidências

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="Modelo de confiança com evidências em primeiro lugar do flutter_atlas: evidência obrigatória de arquivo:linha, lacunas não resolvidas explícitas, cobertura por categoria, salvaguardas para entradas não confiáveis, CSP offline estrita e limites de privacidade somente local." width="840">
</p>

Análises e relatórios permanecem na sua máquina. A ferramenta não faz requisições de rede e não envia telemetria. `serve` escuta apenas em `127.0.0.1`.

Antes de compartilhar `atlas.json` ou `atlas.html`, lembre que eles incluem identificadores, textos e endereços do seu código, e `atlas.html` também inclui o caminho do projeto quando renderizado com `projectRoot`. Uma ferramenta de IA conectada por `mcp` envia o que lê ao provedor dessa ferramenta.

## Funciona bem com o LOGSPY

O flutter_atlas lê o seu código. O [LOGSPY](https://pub.dev/packages/logspy) mostra o app em execução: console, erros, chamadas de rede e navegação. Os dois têm um servidor MCP, então um agente pode ver uma requisição com falha no LOGSPY e procurar aqui o código que a envia.

## Saiba mais

| Documento | O que cobre |
| --- | --- |
| [Regras de saúde](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | Todas as 35 regras estáticas, suas gravidades e quando cada uma fica em silêncio. |
| [Configuração de MCP com IA &amp;](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Trechos de configuração para Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Arquitetura](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | O pipeline de análise e o que cada módulo faz. |
| [Esquema do mapa](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Formato `atlas.json` completo (esquema 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Suporte a múltiplos pacotes `pub workspace:` e Melos. |
| [Objetivos &amp; design](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Perguntas que o relatório responde e regras de design da UI. |
| [Traduções](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | Como corrigir uma tradução ou adicionar um idioma ao relatório e ao README. |
| [Roadmap](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | O que já foi lançado e o que vem a seguir. |
| [Artigo: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | O que aconteceu quando um agente usou o mapa e o que o scanner deixa passar em apps que nunca tinha visto (em inglês). |
| [Publicação no LinkedIn sobre o flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | Uma introdução curta com imagens, em persa e inglês. |
| [Changelog](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | Histórico de versões. |

## Perguntas e ideias

Abra uma [issue](https://github.com/alisinaee/flutter_atlas/issues) no GitHub. Se `flutter_atlas` ajudou você a entender ou limpar uma base de código Flutter, uma curtida no [pub.dev](https://pub.dev/packages/flutter_atlas) ou uma estrela no [GitHub](https://github.com/alisinaee/flutter_atlas) ajuda outras pessoas a encontrá-lo.

## Autor

Criado e mantido por **Ali Sinaee**, Desenvolvedor Flutter Sênior &amp; engenharia de agentes de IA (`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## Licença

MIT © 2026-present [Ali Sinaee](https://alisinaee.github.io). Veja [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).
