# Translations

The report page and the README are translated. The command line, the MCP server, health findings and the other documents are in English.

## Report page

The English text in `web/index.html` and `web/js/*.js` is the key; `web/i18n/<language>.json` holds the translations:

```json
{
  "Open menu": "Menü öffnen",
  "Showing {shown} of {total}": "{shown} von {total} angezeigt",
  "{n} pages": { "one": "{n} Seite", "other": "{n} Seiten" }
}
```

- Keep every `{slot}`. The order may change.
- A counted text needs the plural forms of its language: `one`, `few`, `many` and `other` in Russian, also `two` in Arabic, and one plain text in Chinese, Japanese, Korean and Persian.
- A missing text is shown in English.

After a change:

```bash
dart run tool/ui_messages.dart
dart run tool/embed_assets.dart
dart test test/report
```

The first command lists missing, unused and wrong entries. The second one writes the catalogs into the report.

### Add a text

Write it in the code with `msg('Open menu')`, with `msgNodes(…)` when a value is an element, or with `plural('{n} page', '{n} pages', count)`. The text must be a plain single-quoted literal. Never pass a name, path or text of the scanned project as the message: those are facts and stay as they are.

### Add a language

1. Add its code and own name to `UI_LANGUAGES` in `web/js/00-i18n.js`, and to `UI_RTL` when it is written from right to left.
2. Add its plural forms to `pluralForms` in `tool/ui_messages.dart`, unless one text fits every count.
3. Add `web/i18n/<code>.json`. `dart run tool/ui_messages.dart --sources` prints every key, with the singular text of the counted ones.

## README

`doc/i18n/README.<language>.md` are translations of `README.md`, which is the reference. When you change the English one, change the same place in the others, or say in the pull request that they are behind.
