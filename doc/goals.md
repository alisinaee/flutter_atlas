# What the map is for

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

A person opens the map with a question about the app, not about its folders.
Every view must answer one of these, with a file and line behind each answer.

| Question | Where it is answered |
|---|---|
| What does this app do? | App map: features, and which feature opens which |
| How does a person go through this feature? | Feature → User flow, page by page |
| What does this page show and say? | Page details: outline and real texts in every language |
| What happens when I tap this? | Actions: tap → logic → server → screen |
| What does it send, receive and save? | Feature → Data |
| Where is it in the code? | Any item → open in the editor |
| What should I fix first? | Health |

## Rules for the interface
1. Features first, files last. Folders such as `controller/` or `service/` are never features.
2. Zoom has three levels only: app → feature → page. The path is always visible.
3. Every map can be shown as columns, a graph or a list, with adjustable spacing. The choice is remembered per map.
4. A line has a direction, and selecting an item says in words what the line means.
5. Say what is missing. A page with no known way in is shown as "no link found", never hidden and never guessed.
6. Texts appear as people see them, in the app's own language and direction.
7. Right-click gives the actions for that item; every one is also reachable without it.
