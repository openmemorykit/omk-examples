# omk-examples

Example resources for `omk_ui`, the NUI kit of OMK, an open source FiveM suite written in TypeScript: the same "Notes" menu written in Lua and in TypeScript, and the guide that builds it step by step.

## Status

Version 0.1.1. Both examples cover the whole kit API: a radial entry, a list with pages, a sub-menu, a form with rules and a server that checks again, a confirmation, notifications and a "Hold [E]" prompt. They are tested with the fake kits of `test/support/`. To see a real resource built the same way, read [`omk_access`](https://github.com/openmemorykit/omk_access), OMK's whitelist and queue resource.

## The guide

- [Create a menu from scratch](docs/create-a-menu.md) (English)
- [Créer un menu de zéro](docs/creer-un-menu.md) (français)

The guide goes from an empty folder to the working menu, in Lua and in TypeScript side by side: installing `omk_ui`, the manifest, the radial entry, the list, a sub-menu, a form, a confirmation, a notification, a prompt, pages, what happens when the kit restarts, and how to debug. It ends with a reference of every function and every vocabulary. Every code block of the guide is a copy of a file of this repository; a test fails if one is not.

## The two examples

- `omk_example_lua/`: the menu in Lua, with the Lua SDK of `omk_ui` (`'@omk_ui/lib/client.lua'`). No build step: copy the folder as it is.
- `src/omk_example_ts/`: the menu in TypeScript, with `@openmemorykit/ui/sdk`. The build writes `omk_example_ts/dist/client.js` and `server.js`, which `omk_example_ts/fxmanifest.lua` loads.

Both have the same screens, ids, texts and files (kebab-case in TypeScript, snake_case in Lua), so that you can compare them line by line. The notes of a player are kept in the server's memory and are lost when the resource restarts: this is on purpose, to keep the examples short. They are not a template for a large resource: they are flat, with one file per screen.

## Installation on a server

1. Install `omk_ui` version 0.4.0 or later (see its README, section "Server installation") and keep `ensure omk_ui` above your own resources in `server.cfg`.
2. Lua example: copy the `omk_example_lua/` folder into `resources/`.
3. TypeScript example: run `npm run release` (see Commands). It writes `release/omk_example_ts-<version>.zip` and `release/omk_example_lua-<version>.zip` (the Lua folder, with the licence): unzip the one you want into `resources/`.
4. Add `ensure omk_example_lua` or `ensure omk_example_ts` to `server.cfg`, after `ensure omk_ui`. Start one of them: each adds its own "Notes" entry to the radial menu, so both together would show two.

## Layout

- `omk_example_lua/`: the Lua resource (`fxmanifest.lua`, `client/`, `server/`, `shared/`)
- `omk_example_ts/`: the manifest of the TypeScript resource (`dist/` is produced by the build)
- `src/omk_example_ts/`: the TypeScript sources (`client/`, `server/`, `shared/`)
- `docs/`: the guide, in English and in French
- `test/`: tests of the TypeScript example, specs of the Lua example (`test/omk_example_lua/`), the fake kits (`test/support/`) and the test that guards the guide (`test/guide.test.ts`)
- `tools/`: build, type check, bundle guard, version check, archive writer, export to a folder, and the Lua test script

## Commands

Node and npm are not required on the host. Run everything in Docker. npm needs `git` to fetch the SDK (a tagged GitHub dependency), so use the `node:22` image, which ships it. `--user` keeps `node_modules` owned by you instead of root:

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npm run check'
```

`check` runs lint, type check, the tests (95 % coverage threshold on the sources), the build, the bundle guard and the version check. The tests include the guard of the guide: every function and every vocabulary of the kit is in the reference table of both guides, every code block is an exact extract of a file of the repository, and the English and French guides hold the same blocks in the same order.

The Lua checks run on the host, after `check` (they read the kit's fixtures from `node_modules`). They need Docker only:

```sh
tools/test-lua.sh
```

It builds the image of `tools/lua-test.Dockerfile` (Lua 5.4, busted), checks the syntax of every Lua file with `luac5.4 -p`, then runs the specs.

Build the TypeScript example with `npm run build` (in the same Docker command), and the archives with `npm run release`: it runs `check`, then writes `release/omk_example_ts-<version>.zip` and `release/omk_example_lua-<version>.zip`. `npm run export-build -- <folder>` copies both resources, checked, into a folder, for a deployment repository.

## Dependencies on other OMK repositories

- `omk-ui-sdk`, pinned to the `v0.4.0` tag (`@openmemorykit/ui`).
- `omk_ui` at run time, version 0.4.0 or later (the first one that ships the Lua SDK).

## License

MIT, see `LICENSE`.

---

# omk-examples (français)

Ressources d'exemple pour `omk_ui`, le kit NUI d'OMK, une suite FiveM open source écrite en TypeScript : le même menu « Notes » écrit en Lua et en TypeScript, et le guide qui le construit pas à pas.

## État

Version 0.1.1. Les deux exemples couvrent toute l'API du kit : une entrée radiale, une liste avec des pages, un sous-menu, un formulaire avec des règles et un serveur qui revérifie, une confirmation, des notifications et une invite « Maintenir [E] ». Ils sont testés avec les faux kits de `test/support/`. Pour voir une vraie ressource construite de la même façon, lis [`omk_access`](https://github.com/openmemorykit/omk_access), la ressource de liste blanche et de file d'OMK.

## Le guide

- [Create a menu from scratch](docs/create-a-menu.md) (English)
- [Créer un menu de zéro](docs/creer-un-menu.md) (français)

Le guide va d'un dossier vide au menu qui marche, en Lua et en TypeScript côte à côte : installer `omk_ui`, le manifeste, l'entrée radiale, la liste, un sous-menu, un formulaire, une confirmation, une notification, une invite, les pages, ce qui se passe quand le kit redémarre, et comment déboguer. Il se termine par une référence de chaque fonction et de chaque vocabulaire. Chaque bloc de code du guide est une copie d'un fichier de ce dépôt ; un test échoue si ce n'est pas le cas.

## Les deux exemples

- `omk_example_lua/` : le menu en Lua, avec le SDK Lua d'`omk_ui` (`'@omk_ui/lib/client.lua'`). Pas d'étape de build : copie le dossier tel quel.
- `src/omk_example_ts/` : le menu en TypeScript, avec `@openmemorykit/ui/sdk`. Le build écrit `omk_example_ts/dist/client.js` et `server.js`, que `omk_example_ts/fxmanifest.lua` charge.

Les deux ont les mêmes écrans, les mêmes identifiants, les mêmes textes et les mêmes fichiers (en kebab-case en TypeScript, en snake_case en Lua), pour que tu puisses les comparer ligne à ligne. Les notes d'un joueur sont gardées dans la mémoire du serveur et sont perdues quand la ressource redémarre : c'est voulu, pour garder les exemples courts. Ils ne sont pas un modèle pour une grosse ressource : ils sont à plat, avec un fichier par écran.

## Installation sur un serveur

1. Installe `omk_ui` en version 0.4.0 ou plus récente (voir son README, section « Installation sur un serveur ») et garde `ensure omk_ui` au-dessus de tes propres ressources dans `server.cfg`.
2. Exemple Lua : copie le dossier `omk_example_lua/` dans `resources/`.
3. Exemple TypeScript : lance `npm run release` (voir Commandes). Il écrit `release/omk_example_ts-<version>.zip` et `release/omk_example_lua-<version>.zip` (le dossier Lua, avec la licence) : décompresse celle que tu veux dans `resources/`.
4. Ajoute `ensure omk_example_lua` ou `ensure omk_example_ts` à `server.cfg`, après `ensure omk_ui`. Démarre-en un seul : chacun ajoute sa propre entrée « Notes » au menu radial, donc les deux ensemble en montreraient deux.

## Arborescence

- `omk_example_lua/` : la ressource Lua (`fxmanifest.lua`, `client/`, `server/`, `shared/`)
- `omk_example_ts/` : le manifeste de la ressource TypeScript (`dist/` est produit par le build)
- `src/omk_example_ts/` : les sources TypeScript (`client/`, `server/`, `shared/`)
- `docs/` : le guide, en anglais et en français
- `test/` : tests de l'exemple TypeScript, specs de l'exemple Lua (`test/omk_example_lua/`), faux kits (`test/support/`) et test qui garde le guide (`test/guide.test.ts`)
- `tools/` : build, vérification des types, garde du bundle, contrôle de version, écrivain d'archive, export vers un dossier, et script des tests Lua

## Commandes

Node et npm ne sont pas nécessaires sur la machine hôte. Tout se lance dans Docker. npm a besoin de `git` pour récupérer le SDK (dépendance GitHub étiquetée), donc on utilise l'image `node:22`, qui l'inclut. `--user` laisse `node_modules` à ton utilisateur plutôt qu'à root :

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npm run check'
```

`check` lance le lint, la vérification des types, les tests (seuil de couverture de 95 % sur les sources), le build, la garde du bundle et le contrôle de version. Les tests comprennent la garde du guide : chaque fonction et chaque vocabulaire du kit est dans la table de référence des deux guides, chaque bloc de code est un extrait exact d'un fichier du dépôt, et les guides anglais et français ont les mêmes blocs dans le même ordre.

Les contrôles Lua se lancent sur l'hôte, après `check` (ils lisent les fixtures du kit dans `node_modules`). Ils n'ont besoin que de Docker :

```sh
tools/test-lua.sh
```

Il construit l'image de `tools/lua-test.Dockerfile` (Lua 5.4, busted), vérifie la syntaxe de chaque fichier Lua avec `luac5.4 -p`, puis lance les specs.

Construis l'exemple TypeScript avec `npm run build` (dans la même commande Docker), et les archives avec `npm run release` : il lance `check`, puis écrit `release/omk_example_ts-<version>.zip` et `release/omk_example_lua-<version>.zip`. `npm run export-build -- <dossier>` copie les deux ressources, contrôlées, dans un dossier, pour un dépôt de déploiement.

## Dépendances vers les autres dépôts OMK

- `omk-ui-sdk`, figé sur l'étiquette `v0.4.0` (`@openmemorykit/ui`).
- `omk_ui` à l'exécution, en version 0.4.0 ou plus récente (la première qui livre le SDK Lua).

## Licence

MIT, voir `LICENSE`.
