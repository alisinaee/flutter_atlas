# Workspaces: several packages in one repository

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

Status: accepted design. The first slice is implemented; "Later" is not.

## Decisions

**One map per package.** Each Flutter package keeps its own `atlas.json` and report. A merged map would change every id and the output of every project that is not a workspace, and most questions ("what does this app open?") are about one app.

**Ids stay unique because maps stay separate.** Inside a map an id is unchanged (`HomeScreen`). Outside one it is written `package:id` (`shop_app:HomeScreen`). Two packages may both have a `HomeScreen`.

**Config and overrides live in the package they describe**, next to its `pubspec.yaml`. A file in the workspace root is not inherited, so a package scans the same way alone and inside its workspace.

**Evidence stays inside the scanned package.** A link to another member is proven by the import line in this package. The other end is named by member and path (`core`, `lib/api.dart`); it is never evidence.

## First slice

1. Find the workspace above a package: the nearest folder whose `pubspec.yaml` has a `workspace:` list naming the package, else a `melos.yaml` whose `packages:` globs match it. Members outside that folder and symbolic links are ignored. The search stops at the repository root.
2. `code.ws {kind, members[{n, p}], imp[[q, line, member, target]]}`: members, and each import of one. `q` is a file index, `p` the path from the workspace root, `target` the file inside the member, absent when it does not exist. The key is absent outside a workspace.
3. `deny_imports` accepts `package:<name>` in `from` and `to`. A name that is neither a member nor a dependency is a warning.
4. `scan --workspace` scans every Flutter member and writes each map into its own `.flutter_atlas/`.

## Later

- Follow calls into member packages, so a shared API client is traced from the app that uses it.
- A start page that links the reports of all members.
