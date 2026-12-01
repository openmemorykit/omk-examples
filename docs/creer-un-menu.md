# Créer un menu de zéro

[English version](create-a-menu.md)

Ce guide te mène d'un dossier vide à un menu qui marche sur un serveur FiveM, avec le kit d'interface OMK (`omk_ui`). Tu construis un petit menu « Notes » : chaque joueur a une liste de notes qu'il peut ouvrir, enrichir et supprimer. Le code est écrit deux fois, en Lua et en TypeScript. Chaque étape montre d'abord le code Lua, puis le code TypeScript. Suis le langage que tu utilises ; l'autre sert à comparer.

Chaque morceau de code de ce guide est copié d'un fichier de ce dépôt (`omk_example_lua/` et `src/omk_example_ts/`). Le dépôt est à `https://github.com/openmemorykit/omk-examples`. Si quelque chose ne marche pas, compare ton fichier avec celui du dépôt.

## Ce que tu construis

- Une entrée « Notes » dans le menu radial (la roue qui s'ouvre avec F1).
- Une liste des notes du joueur, dix par page, avec un interrupteur qui montre ou cache une invite.
- Un formulaire « Add a note ». Le serveur revérifie le titre et peut le refuser.
- Un sous-menu pour une note, avec une action « Delete » qui demande une confirmation.
- Des notifications, et une invite « Hold [E]: count notes » qui reste à l'écran quand le menu est fermé.

Les notes sont gardées dans la mémoire du serveur. Elles sont perdues quand la ressource redémarre : c'est voulu, pour garder l'exemple court. Les textes de l'exemple (« Add a note », « Delete », « Hold [E]: count notes ») sont en anglais.

## Mots utilisés dans ce guide

- **Kit** : la ressource `omk_ui`. Elle dessine l'interface et lit les touches du joueur. Ta ressource ne dessine rien : elle demande au kit d'afficher des choses.
- **Panneau** : un écran dessiné par le kit. Il en existe deux sortes : un **menu** (une liste de lignes) et un **formulaire** (des lignes que le joueur remplit, avec un bouton d'envoi). Chaque panneau a un **identifiant**.
- **Identifiant** : un nom fait de lettres minuscules, de chiffres et des caractères `.`, `_`, `:` et `-`. Il commence par une lettre ou un chiffre et compte 64 caractères au plus. Il s'appelle `panelId` quand il nomme un panneau. Les exemples utilisent un point : `notes.list`.
- **Élément** : une ligne d'un panneau (une action, un lien, un interrupteur, un champ de texte...).
- **Menu radial** : la roue ouverte avec F1 (à la manette, en maintenant View). Chaque ressource peut y ajouter deux entrées au plus.
- **Invite** : une petite indication « Maintenir [E] » affichée en bas de l'écran pendant que le joueur se déplace librement.
- **Mode `Idle`** : rien du kit n'est ouvert, le joueur bouge normalement. Les invites s'affichent dans ce mode.
- **Contrat** : la forme exacte des données que tu donnes au kit (un panneau, un élément, une notification...). Le kit la vérifie et refuse ce qui ne convient pas.
- **`CallResult`** : ce que rend tout appel au kit, tout de suite. Soit `{ status = 'done' }`, soit `{ status = 'refused', errors = { ... } }`. **Refused** (refusé) veut dire que le kit n'a rien fait ; chaque erreur a un `path` (où), un `code` (pourquoi) et parfois un `detail`.
- **Réponse** : un message que le kit renvoie à ta ressource quand le joueur fait quelque chose (choisit une ligne, envoie un formulaire, ferme un panneau...). Le SDK transforme les réponses en appels de tes **gestionnaires**.
- **Gestionnaire** : une fonction que tu donnes au kit : `onSelect`, `onChange`, `onSubmit`, `onClose`, `onComplete`.
- **SDK** : une petite bibliothèque chargée par ta ressource, pour appeler des fonctions (`OmkUi.openMenu`, `ui.openMenu`) au lieu de gérer à la main les exports du kit et les réponses.

Pour le contrat complet, lis [la spécification](https://github.com/openmemorykit/omk/blob/main/docs/specs/2026-11-25-kit-nui-design.md) : sections 4.2 (types), 4.4 (vérifications), 4.5 (API publique) et 4.6 (SDK).

## Les différences entre Lua et TypeScript

| | Lua | TypeScript |
|---|---|---|
| Chargement du SDK | Le manifeste charge `'@omk_ui/lib/client.lua'` avant tes fichiers. Il crée une seule table globale, `OmkUi`. | Tu écris `createUiClient()` dans ton code client. Le SDK est inclus dans ton script. Chaque appel rend le même client. |
| La réponse d'un formulaire | `onSubmit(values)` rend directement le `FormResult`. Il tourne dans son propre thread, donc il peut attendre le serveur. | `onSubmit(values)` rend une promesse du `FormResult`. |
| Confirmation | `OmkUi.confirm(request)` attend la réponse et rend un booléen. Elle ne marche que dans un thread. | `ui.confirm(request)` rend une `Promise<boolean>`. |
| Longueur d'un texte | Comptée par `utf8.len`. | Comptée par `length`. |
| Noms globaux | La seule globale créée par le SDK est `OmkUi`. L'exemple ne crée que `NotesExample`. | Des modules : aucun nom global. |

À propos de la longueur des textes : le kit compte en unités UTF-16, comme JavaScript. `utf8.len` compte des points de code. Les deux diffèrent pour les caractères hors du plan de base, comme la plupart des emoji : un emoji vaut 2 unités pour le kit et 1 pour `utf8.len`. Un titre d'un emoji et d'une lettre passe la règle du kit « au moins 3 caractères » (2 + 1 unités), mais le serveur Lua compte 2 et le refuse. La réponse du serveur l'emporte, et l'exemple montre le message du serveur sous le champ. Dans l'autre sens, 40 emoji passent le serveur Lua (40 points de code) mais comptent 80 unités pour le kit, plus que les 64 que peut porter le libellé d'une ligne de la liste : le kit refuse alors la liste de ce joueur. Seule une requête forgée peut l'envoyer, car le formulaire s'arrête à 40 unités. Le test `accepts 40 emoji` de `notes_store_spec.lua` garde cet écart exprès.

**Un seul SDK par ressource.** Ne charge jamais le SDK Lua et le SDK TypeScript dans la même ressource : tous deux enregistrent l'export `omk_ui_reply` (celui que le kit appelle pour envoyer les réponses), et le dernier gagne sans bruit.

## Les fichiers de l'exemple, par étape

| Étape | Lua (`omk_example_lua/`) | TypeScript (`src/omk_example_ts/`) |
|---|---|---|
| 2 | `fxmanifest.lua`, `shared/notes_shared.lua` | `fxmanifest.lua` (dans `omk_example_ts/`), `shared/notes-shared.ts`, `package.json`, `tools/build.mjs` |
| 3 | `client/notes_radial.lua` | `client/notes-radial.ts` |
| 4 | `client/notes_server_link.lua`, `server/notes_store.lua`, `server/main.lua`, `client/notes_list.lua` | `client/notes-server-link.ts`, `server/notes-store.ts`, `server/main.ts`, `client/notes-list.ts` |
| 5 | `client/note_detail.lua` | `client/note-detail.ts` |
| 6 | `client/notes_form.lua` | `client/notes-form.ts` |
| 8 | `client/notes_notify.lua` | `client/notes-notify.ts` |
| 9 | `client/notes_prompt.lua`, `client/main.lua` | `client/notes-prompt.ts`, `client/main.ts` |

Les fichiers s'appellent entre eux : la ressource ne marche qu'une fois qu'ils existent tous, à la fin de l'étape 9. Crée les fichiers au fil de ta lecture, et démarre la ressource à la fin de l'étape 9. Vérifie chaque fichier dès que tu l'écris : la fin de l'étape 2 donne la commande. Les étapes 10 à 12 expliquent un comportement qui est déjà dans le code.

## Étape 1 : installer `omk_ui`

1. Télécharge `omk_ui-<version>.zip` dans les [versions publiées d'`omk_ui`](https://github.com/openmemorykit/omk_ui/releases). Prends la version 0.4.0 ou plus récente : c'est la première qui livre le SDK Lua (`lib/client.lua`).
2. Décompresse-la dans le dossier `resources/` de ton serveur. Tu obtiens un dossier `omk_ui/`. Garde ce nom : c'est le nom de la ressource.
3. Ajoute `ensure omk_ui` à ton `server.cfg`, au-dessus des lignes qui démarrent tes propres ressources. Pour lire les messages du kit en anglais, ajoute `setr omk_ui_locale en`.
4. Pour utiliser les commandes console en jeu, ajoute `add_ace group.admin omk_ui.admin allow`. Depuis la console du serveur, elles marchent sans.
5. Démarre le serveur et lance `omk_ui version` dans la console du serveur. Elle écrit la version du kit, celle du contrat (le format des données) et celle de l'artifact du serveur.

Le [README d'`omk_ui`](https://github.com/openmemorykit/omk_ui#readme) donne toutes les notes d'installation (artifact minimal du serveur, mises à jour, réglages).

## Étape 2 : créer la ressource

En Lua, crée un dossier dans `resources/`. Les exemples utilisent le nom `omk_example_lua` pour Lua et `omk_example_ts` pour TypeScript. Si tu choisis un autre nom, change `resource_name` (Lua) ou `RESOURCE_NAME` (TypeScript) dans le fichier partagé plus bas : il sert seulement à construire les noms des évènements réseau entre ton client et ton serveur, qui doivent donc être uniques parmi tes ressources.

**TypeScript** : le projet npm n'est pas la ressource. Crée le projet hors de `resources/` (par exemple `~/projets/omk_example_ts_project/`). Dans le projet, le dossier `omk_example_ts/` (le manifeste et `dist/`) est la ressource : après chaque build, copie-le dans `resources/` (ou fais un lien symbolique). Si tu crées tout le projet dans `resources/omk_example_ts/`, le build écrit `resources/omk_example_ts/omk_example_ts/dist/` et FiveM ne trouve pas ta ressource.

Le manifeste (`fxmanifest.lua`) dit à FiveM de quoi ta ressource est faite. Deux lignes comptent pour OMK :

- `dependency 'omk_ui'` fait démarrer le kit avant ta ressource par FiveM, et refuser de démarrer la tienne sans lui.
- Le fichier du SDK vient du kit lui-même (Lua) ou est inclus dans le script (TypeScript).

### Lua

`omk_example_lua/fxmanifest.lua` :

```lua
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'omk_example_lua'
description 'OMK example: a notes menu written in Lua with the omk_ui SDK'
version '0.1.0'
repository 'https://github.com/openmemorykit/omk-examples'
license 'MIT'

dependency 'omk_ui'

shared_script 'shared/notes_shared.lua'

client_scripts {
  '@omk_ui/lib/client.lua',
  'client/notes_radial.lua',
  'client/notes_notify.lua',
  'client/notes_list.lua',
  'client/notes_form.lua',
  'client/note_detail.lua',
  'client/notes_prompt.lua',
  'client/notes_server_link.lua',
  'client/main.lua',
}

server_scripts {
  'server/notes_store.lua',
  'server/main.lua',
}
```

`'@omk_ui/lib/client.lua'` est le premier script client : le préfixe `@omk_ui/` veut dire « un fichier de la ressource `omk_ui` ». Il définit la table `OmkUi` avant qu'aucun de tes fichiers ne tourne. Tes fichiers sont listés un par un, dans l'ordre où ils doivent se charger : chaque fichier lit les tables créées par les précédents, donc l'ordre compte. N'écris pas `client/*.lua` : FiveM charge les fichiers qui correspondent à un joker dans l'ordre alphabétique, et `note_detail.lua` se chargerait avant `notes_notify.lua`, dont il a besoin.

Le fichier partagé tourne des deux côtés (`shared_script`). Il crée la seule table globale de l'exemple, `NotesExample`, et porte les identifiants, les noms d'évènements et les limites que le client et le serveur utilisent tous les deux.

`omk_example_lua/shared/notes_shared.lua` :

```lua
-- Loaded on both sides (shared_script). Creates the only global of the
-- resource, NotesExample; every other file adds its own table to it.
local resource_name = 'omk_example_lua'

NotesExample = {
  notes_shared = {
    resource_name = resource_name,

    screen_ids = {
      main = 'notes.main',
      list = 'notes.list',
      add = 'notes.add',
      detail = 'notes.detail',
      prompt = 'notes.prompt',
      delete_confirmation = 'notes.delete',
    },

    event_names = {
      list_notes = resource_name .. ':listNotes',
      add_note = resource_name .. ':addNote',
      delete_note = resource_name .. ':deleteNote',
      reply = resource_name .. ':reply',
    },

    -- The kit counts text in UTF-16 units; utf8.len is the closest in Lua.
    limits = {
      title_min_length = 3,
      title_max_length = 40,
      notes_per_player_max = 50,
      notes_per_page = 10,
      reply_timeout_ms = 5000,
    },

    texts = {
      server_did_not_answer = 'Server did not answer',
    },

    note_count_text = function(count)
      if count == 1 then return '1 note' end
      return string.format('%d notes', count)
    end,

    -- Same values as OmkUi.FormOutcome. The server has no SDK, so it needs its own copy.
    form_outcome = {
      Accepted = 'accepted',
      Rejected = 'rejected',
    },

    value_types = {
      Boolean = 'boolean',
      Integer = 'integer',
      String = 'string',
      Table = 'table',
    },
  },
}
```

### TypeScript

Une ressource TypeScript est un petit projet npm. Le SDK est une dépendance, installée depuis une étiquette Git (il n'est pas publié sur npm). Voici l'organisation du projet de l'exemple, avec les noms de l'exemple. Le dossier du projet n'est pas la ressource : la ressource est son dossier `omk_example_ts/`.

```console
omk_example_ts_project/
  package.json
  tsconfig.base.json
  tsconfig.client.json
  tsconfig.server.json
  tools/build.mjs
  tools/main-module.mjs
  src/omk_example_ts/client/
  src/omk_example_ts/server/
  src/omk_example_ts/shared/
  omk_example_ts/fxmanifest.lua
  omk_example_ts/dist/client.js
  omk_example_ts/dist/server.js
```

Crée `package.json`. Les trois blocs ci-dessous sont des extraits du `package.json` de l'exemple. Le premier et le troisième vont à la racine de l'objet JSON, le deuxième va dans son objet `"scripts"`. Écris aussi un `"name"`, un `"version"` et `"private": true`, et sépare les parties par des virgules. Le fichier entier est `package.json` dans ce dépôt ; il a aussi des scripts pour les vérifications propres à l'exemple, dont tu n'as pas besoin. Pour construire et vérifier les types d'une ressource client seul, le plus petit jeu de dépendances de développement est `@citizenfx/client`, `esbuild` et `typescript` (ajoute `@citizenfx/server` pour un côté serveur, et `vitest` pour lancer des tests) ; les autres servent au lint et à la couverture de l'exemple.

```json
  "type": "module",
  "packageManager": "npm@11.21.3",
```

```json
    "build": "node tools/build.mjs",
```

```json
  "dependencies": {
    "@openmemorykit/ui": "github:openmemorykit/omk-ui-sdk#v0.3.2"
  },
  "devDependencies": {
    "@citizenfx/client": "2.0.38781-1",
    "@citizenfx/server": "2.0.38781-1",
    "@eslint/js": "10.0.1",
    "@vitest/coverage-v8": "5.1.1",
    "esbuild": "0.28.2",
    "eslint": "10.15.0",
    "typescript": "6.0.3",
    "typescript-eslint": "8.73.0",
    "vitest": "5.1.1"
  }
```

`omk_example_ts/fxmanifest.lua` liste les deux scripts que le build écrit dans `dist/` :

```lua
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'omk_example_ts'
description 'OMK example: a notes menu written in TypeScript with the omk_ui SDK'
version '0.1.0'
repository 'https://github.com/openmemorykit/omk-examples'
license 'MIT'

dependency 'omk_ui'

client_script 'dist/client.js'
server_script 'dist/server.js'
```

Le build utilise esbuild avec des réglages dont FiveM a besoin. `tools/build.mjs` les contient :

```js
import { join } from 'node:path'
import { build, formatMessages } from 'esbuild'
import { isMainModule } from './main-module.mjs'

const DIST_FOLDER = 'omk_example_ts/dist'
const TARGET = 'es2020'

const SIDES = [
  { entry: 'src/omk_example_ts/client/main.ts', output: 'client.js', format: 'iife', platform: 'neutral' },
  { entry: 'src/omk_example_ts/server/main.ts', output: 'server.js', format: 'iife', platform: 'node' },
]

export function scriptOptions(root, distFolder = join(root, DIST_FOLDER)) {
  return SIDES.map(({ entry, output, format, platform }) => ({
    entryPoints: [join(root, entry)],
    outfile: join(distFolder, output),
    bundle: true,
    minify: true,
    format,
    platform,
    target: TARGET,
    logLevel: 'silent',
  }))
}

async function buildOne(options) {
  const { warnings } = await build(options)
  if (warnings.length > 0) throw new Error((await formatMessages(warnings, { kind: 'warning' })).join('\n'))
}

export async function buildScripts(root = '.', distFolder = join(root, DIST_FOLDER)) {
  for (const options of scriptOptions(root, distFolder)) await buildOne(options)
}

async function main() {
  try {
    await buildScripts()
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error))
    process.exit(1)
  }
}

if (isMainModule(import.meta.url)) await main()
```

- `format: 'iife'` : un script FiveM n'est pas un module ES. Le code est enveloppé dans une fonction qui s'exécute aussitôt. N'utilise pas `cjs` : les noms minifiés entrent en collision avec des noms que le jeu définit.
- `platform: 'neutral'` pour le client et `'node'` pour le serveur : le script client tourne dans le moteur JavaScript du jeu, pas dans Node.
- `target: 'es2020'` : le JavaScript le plus ancien que tous les moteurs du jeu exécutent.
- Tout avertissement d'esbuild fait échouer le build, pour qu'un problème ne se cache pas dans la sortie.

Si tu as choisi un autre nom de ressource, change les noms de dossier dans `DIST_FOLDER` et dans `SIDES`. Si ta ressource n'a pas de côté serveur, garde seulement la première ligne de `SIDES` (celle du client), laisse la ligne `server_script` hors du manifeste et saute `tsconfig.server.json` plus bas.

`tools/build.mjs` importe un petit utilitaire qui dit si le fichier est lancé directement (`tools/main-module.mjs`). Copie-le tel quel :

```js
import { realpathSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

export function isMainModule(moduleUrl) {
  const entry = process.argv[1]
  if (entry === undefined) return false
  try {
    return realpathSync(entry) === realpathSync(fileURLToPath(moduleUrl))
  } catch {
    return false
  }
}
```

esbuild ne vérifie pas les types : ajoute trois fichiers pour cela. `tsconfig.base.json` porte les réglages que les deux autres partagent :

```json
{
  "compilerOptions": {
    "target": "ES2020",
    "module": "ESNext",
    "moduleResolution": "Bundler",
    "lib": ["ES2020"],
    "types": [],
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "isolatedModules": true,
    "verbatimModuleSyntax": true,
    "noEmit": true,
    "skipLibCheck": true
  }
}
```

`tsconfig.client.json` vérifie les fichiers du client et les fichiers partagés :

```json
{
  "extends": "./tsconfig.base.json",
  "compilerOptions": { "types": ["@citizenfx/client"] },
  "include": ["src/omk_example_ts/client", "src/omk_example_ts/shared"]
}
```

`tsconfig.server.json` fait la même chose pour les fichiers du serveur (saute-le si tu n'as pas de côté serveur) :

```json
{
  "extends": "./tsconfig.base.json",
  "compilerOptions": { "types": ["@citizenfx/server"] },
  "include": ["src/omk_example_ts/server", "src/omk_example_ts/shared"]
}
```

Le fichier partagé porte les identifiants, les noms d'évènements, les limites et les types des réponses du serveur. Les deux bundles, client et serveur, l'importent.

`src/omk_example_ts/shared/notes-shared.ts` :

```ts
import type { FormOutcome } from '@openmemorykit/ui/contract'

const RESOURCE_NAME = 'omk_example_ts'

export const NotesId = {
  Main: 'notes.main',
  List: 'notes.list',
  Add: 'notes.add',
  Detail: 'notes.detail',
  Prompt: 'notes.prompt',
  DeleteConfirmation: 'notes.delete',
} as const

export const NotesEvent = {
  ListNotes: `${RESOURCE_NAME}:listNotes`,
  AddNote: `${RESOURCE_NAME}:addNote`,
  DeleteNote: `${RESOURCE_NAME}:deleteNote`,
  Reply: `${RESOURCE_NAME}:reply`,
} as const

export const TITLE_MIN_LENGTH = 3
export const TITLE_MAX_LENGTH = 40
export const NOTES_PER_PLAYER_MAX = 50
export const NOTES_PER_PAGE = 10
export const REPLY_TIMEOUT_MS = 5000

export interface Note {
  readonly id: number
  readonly title: string
}

export interface ListNotesResult {
  readonly notes: readonly Note[]
}

export interface AddNoteResult {
  readonly outcome: FormOutcome
  readonly fieldErrors?: Readonly<Record<string, string>>
  readonly notes: readonly Note[]
}

export interface DeleteNoteResult {
  readonly deleted: boolean
  readonly notes: readonly Note[]
}

export const SERVER_DID_NOT_ANSWER = 'Server did not answer'

export function noteCountText(count: number): string {
  return count === 1 ? '1 note' : `${count} notes`
}
```

Lance ces commandes dans le dossier de ton projet. Node n'a pas besoin d'être installé sur ta machine : Docker le fait tourner. L'image `node:22` contient `git`, dont npm a besoin pour récupérer le SDK. La première fois, `install` écrit `package-lock.json` ; garde ce fichier et utilise `ci` ensuite. Lance le build quand tous les fichiers que ton `main.ts` importe existent : pour l'exemple, à la fin de l'étape 9 ; pour un menu à toi, dès que tes fichiers sont écrits.

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 install'
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npm run build'
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx tsc --noEmit -p tsconfig.client.json'
```

La première commande installe, la deuxième installe depuis le fichier de verrou et construit `omk_example_ts/dist/client.js` et `server.js`, la troisième vérifie les types du client.

`install` affiche des avertissements : `gitignore-fallback`, et `install-scripts` à propos d'`esbuild` (un script que npm ne lance pas tant que tu ne l'autorises pas). Ils sont normaux. Le build marche sans ce script, et tu n'as rien à approuver.

### Vérifier au fur et à mesure

N'attends pas la fin de l'étape 9 pour lancer quelque chose : après chaque fichier écrit, lance la vérification de ton langage. En Lua, la vérification de syntaxe lit chaque fichier `.lua` du dossier, donc elle couvre les fichiers déjà écrits. Elle tourne dans Docker, en root dans le conteneur, parce qu'elle installe le paquet Lua ; elle ne fait que lire tes fichiers. Remplace `omk_example_lua` par le nom de ton dossier.

```sh
docker run --rm -v "$PWD":/w:ro -w /w node:22-alpine sh -c 'apk add --no-cache lua5.4 > /dev/null && find omk_example_lua -name "*.lua" -print0 | xargs -0 -n1 luac5.4 -p'
```

En TypeScript, le build et la vérification des types (les deuxième et troisième commandes ci-dessus) attendent la fin de l'étape 9 : les fichiers s'importent entre eux, donc `tsc` signale comme absents les fichiers des étapes suivantes tant qu'ils n'existent pas tous. La vérification Lua n'affiche rien quand les fichiers sont corrects.

## Étape 3 : ajouter une entrée au menu radial

Le menu radial est le point d'entrée de tout menu OMK : le joueur l'ouvre avec F1 (à la manette, en maintenant View) et choisit une entrée. Une ressource ajoute ses entrées avec `addRadialEntry(entry, onSelect)`.

Une entrée a une `version` (toujours la version du contrat, `V1`), un `id`, un `label` (le titre affiché), une `description` et une `icon` choisie dans une liste fixe (`IconName`, voir la référence). Le gestionnaire `onSelect(childId)` tourne quand le joueur choisit l'entrée. Une entrée radiale peut avoir des entrées filles ; celle-ci n'en a pas, donc `childId` est absent (`nil` en Lua, `undefined` en TypeScript).

Une ressource peut ajouter 2 entrées. La roue en contient 8 en tout, partagées entre toutes les ressources : au-delà, l'appel est refusé (`RadialFull`). Quand le joueur choisit une entrée, le kit ferme d'abord tout ce qui est ouvert. Puis il attend jusqu'à une seconde, sans rien afficher, que ta ressource ouvre quelque chose. Réponds donc vite : ouvre un panneau tout de suite, même avec peu de données, et remplis-le ensuite avec `updatePanel` (étape 10).

Le SDK garde l'entrée. Ta ressource déclare la dépendance (étape 2), donc elle s'arrête avec le kit : après un redémarrage d'`omk_ui`, tape `ensure <ta ressource>` et l'entrée revient (étape 11). Une ressource sans la dépendance continue de tourner, et le SDK enregistre l'entrée de nouveau tout seul.

Lua, `omk_example_lua/client/notes_radial.lua` :

```lua
-- The "Notes" entry of the radial menu: selecting it opens the list.
local screen_ids = NotesExample.notes_shared.screen_ids

local notes_entry = {
  version = OmkUi.ContractVersion.V1,
  id = screen_ids.main,
  label = 'Notes',
  description = 'Your notes',
  icon = OmkUi.IconName.List,
}

local function add_notes_radial_entry(open_list)
  OmkUi.addRadialEntry(notes_entry, function() open_list() end)
end

NotesExample.notes_radial = {
  add_notes_radial_entry = add_notes_radial_entry,
}
```

TypeScript, `src/omk_example_ts/client/notes-radial.ts` :

```ts
import { ContractVersion, IconName, type RadialEntry } from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId } from '../shared/notes-shared'

const NOTES_ENTRY: RadialEntry = {
  version: ContractVersion.V1,
  id: NotesId.Main,
  label: 'Notes',
  description: 'Your notes',
  icon: IconName.List,
}

export function addNotesRadialEntry(ui: UiClient, openList: () => void): void {
  ui.addRadialEntry(NOTES_ENTRY, () => openList())
}
```

En TypeScript, un menu dans un seul fichier n'a pas besoin du câblage de l'étape 9 : `import { createUiClient } from '@openmemorykit/ui/sdk'`, puis `const ui = createUiClient()`, et appelle toi-même `ui.addRadialEntry(...)` et `ui.openMenu(...)`. Les types et les vocabulaires (`ContractVersion`, `PanelKind`, `ItemKind`, `MenuPanel`...) viennent de `@openmemorykit/ui/contract`, comme dans le bloc ci-dessus ; `UiClient`, le type de `ui`, vient de `@openmemorykit/ui/sdk/core`.

`openList` est la fonction qui ouvre la liste (étape 4). L'enveloppe `function() open_list() end` (`() => openList()`) laisse tomber le `childId`, dont la liste n'a pas besoin.

## Étape 4 : ouvrir la liste

La liste a besoin de données, et les données vivent sur le serveur. Il y a donc deux parties : un moyen d'interroger le serveur, et la liste.

### 4.1 : interroger le serveur

Le client envoie un évènement réseau avec un numéro de requête, et attend la réponse du serveur portant le même numéro. Si rien de valide n'arrive en 5 secondes, le lien abandonne et rend `nil` (`undefined` en TypeScript), et l'écran prévient le joueur. Cette partie est du FiveM ordinaire, sans rien de propre à OMK. En Lua, `request` attend la réponse, donc elle doit tourner dans un thread : tous les gestionnaires du SDK le font. Le lien vérifie aussi la forme de ce qu'il reçoit, car un message réseau peut contenir n'importe quoi.

Lua, `omk_example_lua/client/notes_server_link.lua` :

```lua
-- Asks the server and waits for the answer. One request id per request, so
-- an answer finds its request; no valid answer within the limit gives nil.
local shared = NotesExample.notes_shared
local events = shared.event_names
local limits = shared.limits
local value_types = shared.value_types

local function is_record(candidate)
  return type(candidate) == value_types.Table
end

local function is_note(candidate)
  return is_record(candidate)
    and math.type(candidate.id) == value_types.Integer
    and type(candidate.title) == value_types.String
end

local function has_notes(candidate)
  if not is_record(candidate) or not is_record(candidate.notes) then return false end
  for position, note in pairs(candidate.notes) do
    if math.type(position) ~= value_types.Integer or not is_note(note) then return false end
  end
  return true
end

local function is_form_outcome(candidate)
  for _, outcome in pairs(OmkUi.FormOutcome) do
    if outcome == candidate then return true end
  end
  return false
end

local function is_list_notes_result(candidate)
  return has_notes(candidate)
end

local function is_add_note_result(candidate)
  return has_notes(candidate) and is_form_outcome(candidate.outcome)
end

local function is_delete_note_result(candidate)
  return has_notes(candidate) and type(candidate.deleted) == value_types.Boolean
end

local waiting = {}
local last_request_id = 0

RegisterNetEvent(events.reply)
AddEventHandler(events.reply, function(request_id, result)
  local pending = waiting[request_id]
  if pending == nil or not pending.check(result) then return end
  waiting[request_id] = nil
  pending.answer:resolve(result)
end)

local function give_up_after_the_limit(request_id)
  Citizen.SetTimeout(limits.reply_timeout_ms, function()
    local pending = waiting[request_id]
    if pending == nil then return end
    waiting[request_id] = nil
    pending.answer:resolve(nil)
  end)
end

-- Returns the server's answer if it passes `check`, or nil when none came in time.
local function request(check, event_name, ...)
  last_request_id = last_request_id + 1
  local request_id = last_request_id
  local answer = promise.new()
  waiting[request_id] = { check = check, answer = answer }
  give_up_after_the_limit(request_id)
  TriggerServerEvent(event_name, request_id, ...)
  return Citizen.Await(answer)
end

NotesExample.notes_server_link = {
  list_notes = function() return request(is_list_notes_result, events.list_notes) end,
  add_note = function(title) return request(is_add_note_result, events.add_note, title) end,
  delete_note = function(note_id) return request(is_delete_note_result, events.delete_note, note_id) end,
}
```

TypeScript, `src/omk_example_ts/client/notes-server-link.ts` :

```ts
import { FormOutcome } from '@openmemorykit/ui/contract'
import {
  NotesEvent,
  REPLY_TIMEOUT_MS,
  type AddNoteResult,
  type DeleteNoteResult,
  type ListNotesResult,
  type Note,
} from '../shared/notes-shared'

export interface ServerTransport {
  send(eventName: string, ...args: unknown[]): void
  onReply(listener: (requestId: unknown, result: unknown) => void): void
}

export interface NotesServerLink {
  listNotes(): Promise<ListNotesResult | undefined>
  addNote(title: string): Promise<AddNoteResult | undefined>
  deleteNote(noteId: number): Promise<DeleteNoteResult | undefined>
}

type ResultCheck<Result> = (candidate: unknown) => candidate is Result

function isRecord(candidate: unknown): candidate is Readonly<Record<string, unknown>> {
  return typeof candidate === 'object' && candidate !== null
}

function isNote(candidate: unknown): candidate is Note {
  return isRecord(candidate) && Number.isInteger(candidate['id']) && typeof candidate['title'] === 'string'
}

type ReplyWithNotes = Readonly<Record<string, unknown>> & { readonly notes: readonly Note[] }

function hasNotes(candidate: unknown): candidate is ReplyWithNotes {
  return isRecord(candidate) && Array.isArray(candidate['notes']) && candidate['notes'].every(isNote)
}

function isFormOutcome(candidate: unknown): candidate is FormOutcome {
  return Object.values<unknown>(FormOutcome).includes(candidate)
}

const isListNotesResult: ResultCheck<ListNotesResult> = hasNotes

function isAddNoteResult(candidate: unknown): candidate is AddNoteResult {
  return hasNotes(candidate) && isFormOutcome(candidate['outcome'])
}

function isDeleteNoteResult(candidate: unknown): candidate is DeleteNoteResult {
  return hasNotes(candidate) && typeof candidate['deleted'] === 'boolean'
}

export function createNotesServerLink(transport: ServerTransport): NotesServerLink {
  const waiting = new Map<number, (result: unknown) => void>()
  let lastRequestId = 0

  transport.onReply((requestId, result) => {
    if (typeof requestId === 'number') waiting.get(requestId)?.(result)
  })

  function request<Result>(check: ResultCheck<Result>, eventName: string, ...args: unknown[]): Promise<Result | undefined> {
    lastRequestId += 1
    const requestId = lastRequestId
    return new Promise((settle) => {
      const timer = setTimeout(() => {
        waiting.delete(requestId)
        settle(undefined)
      }, REPLY_TIMEOUT_MS)
      waiting.set(requestId, (result) => {
        if (!check(result)) return
        clearTimeout(timer)
        waiting.delete(requestId)
        settle(result)
      })
      transport.send(eventName, requestId, ...args)
    })
  }

  return {
    listNotes: () => request(isListNotesResult, NotesEvent.ListNotes),
    addNote: (title) => request(isAddNoteResult, NotesEvent.AddNote, title),
    deleteNote: (noteId) => request(isDeleteNoteResult, NotesEvent.DeleteNote, noteId),
  }
}
```

Côté serveur, le magasin garde les notes de chaque joueur, et `main` répond aux trois évènements. Le joueur est toujours `source` (le joueur qui a envoyé l'évènement, donné par FiveM), jamais une valeur du message : un joueur ne doit pas pouvoir lire ni changer les notes d'un autre.

Lua, `omk_example_lua/server/notes_store.lua` :

```lua
-- The notes of each player, in memory. Lost when the resource restarts.
-- A player's record is replaced as a whole, never changed in place.
local shared = NotesExample.notes_shared
local limits = shared.limits
local form_outcome = shared.form_outcome
local value_types = shared.value_types

local title_error = {
  wrong_length = string.format('Title must have %d to %d characters', limits.title_min_length, limits.title_max_length),
  already_used = 'Title already used',
  too_many_notes = string.format('At most %d notes', limits.notes_per_player_max),
}

local first_note_id = 1
local nobody = { next_id = first_note_id, notes = {} }
local players = {}

local function player_of(owner)
  return players[owner] or nobody
end

local function copy_notes(notes)
  local copies = {}
  for position, note in ipairs(notes) do
    copies[position] = { id = note.id, title = note.title }
  end
  return copies
end

local function has_valid_length(title)
  if type(title) ~= value_types.String then return false end
  local length = utf8.len(title)
  return length ~= nil and length >= limits.title_min_length and length <= limits.title_max_length
end

local function refusal_of(title, player)
  for _, note in ipairs(player.notes) do
    if note.title == title then return title_error.already_used end
  end
  if #player.notes >= limits.notes_per_player_max then return title_error.too_many_notes end
  return nil
end

local function rejected(error_text, player)
  return { outcome = form_outcome.Rejected, fieldErrors = { title = error_text }, notes = copy_notes(player.notes) }
end

local function list(owner)
  return { notes = copy_notes(player_of(owner).notes) }
end

local function add(owner, title)
  local player = player_of(owner)
  if not has_valid_length(title) then return rejected(title_error.wrong_length, player) end
  local refusal = refusal_of(title, player)
  if refusal then return rejected(refusal, player) end
  local notes = copy_notes(player.notes)
  notes[#notes + 1] = { id = player.next_id, title = title }
  players[owner] = { next_id = player.next_id + 1, notes = notes }
  return { outcome = form_outcome.Accepted, notes = copy_notes(notes) }
end

local function notes_without(notes, note_id)
  local kept = {}
  for _, note in ipairs(notes) do
    if note.id ~= note_id then kept[#kept + 1] = { id = note.id, title = note.title } end
  end
  return kept
end

local function remove(owner, note_id)
  local player = player_of(owner)
  local notes = notes_without(player.notes, note_id)
  if #notes == #player.notes then return { deleted = false, notes = copy_notes(player.notes) } end
  players[owner] = { next_id = player.next_id, notes = notes }
  return { deleted = true, notes = copy_notes(notes) }
end

local function purge(owner)
  players[owner] = nil
end

NotesExample.notes_store = {
  list = list,
  add = add,
  remove = remove,
  purge = purge,
}
```

Lua, `omk_example_lua/server/main.lua` :

```lua
-- Wires the network events to the store. The player is always `source`,
-- the id FiveM gives the event, never something the client sent.
local shared = NotesExample.notes_shared
local events = shared.event_names
local store = NotesExample.notes_store
local value_types = shared.value_types

local player_dropped_event = 'playerDropped'

local function on_net(event_name, handler)
  RegisterNetEvent(event_name)
  AddEventHandler(event_name, handler)
end

-- answer(owner, argument) returns the result sent back with the request id.
local function answer_player(answer)
  return function(request_id, argument)
    local player = source
    if math.type(request_id) ~= value_types.Integer then return end
    if math.type(player) ~= value_types.Integer or player <= 0 then return end
    TriggerClientEvent(events.reply, player, request_id, answer(tostring(player), argument))
  end
end

on_net(events.list_notes, answer_player(function(owner) return store.list(owner) end))
on_net(events.add_note, answer_player(function(owner, title) return store.add(owner, title) end))
on_net(events.delete_note, answer_player(function(owner, note_id) return store.remove(owner, note_id) end))
AddEventHandler(player_dropped_event, function() store.purge(tostring(source)) end)
```

TypeScript, `src/omk_example_ts/server/notes-store.ts` :

```ts
import { FormOutcome } from '@openmemorykit/ui/contract'
import {
  NOTES_PER_PLAYER_MAX,
  TITLE_MAX_LENGTH,
  TITLE_MIN_LENGTH,
  type AddNoteResult,
  type DeleteNoteResult,
  type ListNotesResult,
  type Note,
} from '../shared/notes-shared'

export const TitleError = {
  WrongLength: `Title must have ${TITLE_MIN_LENGTH} to ${TITLE_MAX_LENGTH} characters`,
  AlreadyUsed: 'Title already used',
  TooManyNotes: `At most ${NOTES_PER_PLAYER_MAX} notes`,
} as const
type TitleError = (typeof TitleError)[keyof typeof TitleError]

interface PlayerNotes {
  readonly nextId: number
  readonly notes: readonly Note[]
}

export interface NotesStore {
  list(owner: string): ListNotesResult
  add(owner: string, title: unknown): AddNoteResult
  remove(owner: string, noteId: unknown): DeleteNoteResult
  purge(owner: string): void
}

const FIRST_NOTE_ID = 1
const NOBODY: PlayerNotes = { nextId: FIRST_NOTE_ID, notes: [] }

function hasValidLength(title: unknown): title is string {
  return typeof title === 'string' && title.length >= TITLE_MIN_LENGTH && title.length <= TITLE_MAX_LENGTH
}

function refusalOf(title: string, player: PlayerNotes): TitleError | undefined {
  if (player.notes.some((note) => note.title === title)) return TitleError.AlreadyUsed
  if (player.notes.length >= NOTES_PER_PLAYER_MAX) return TitleError.TooManyNotes
  return undefined
}

function rejected(error: TitleError, player: PlayerNotes): AddNoteResult {
  return { outcome: FormOutcome.Rejected, fieldErrors: { title: error }, notes: player.notes }
}

export function createNotesStore(): NotesStore {
  const players = new Map<string, PlayerNotes>()
  const playerOf = (owner: string): PlayerNotes => players.get(owner) ?? NOBODY

  return {
    list: (owner) => ({ notes: playerOf(owner).notes }),

    add(owner, title) {
      const player = playerOf(owner)
      if (!hasValidLength(title)) return rejected(TitleError.WrongLength, player)
      const refusal = refusalOf(title, player)
      if (refusal !== undefined) return rejected(refusal, player)
      const notes = [...player.notes, { id: player.nextId, title }]
      players.set(owner, { nextId: player.nextId + 1, notes })
      return { outcome: FormOutcome.Accepted, notes }
    },

    remove(owner, noteId) {
      const player = playerOf(owner)
      if (!player.notes.some((note) => note.id === noteId)) return { deleted: false, notes: player.notes }
      const notes = player.notes.filter((note) => note.id !== noteId)
      players.set(owner, { nextId: player.nextId, notes })
      return { deleted: true, notes }
    },

    purge(owner) {
      players.delete(owner)
    },
  }
}
```

TypeScript, `src/omk_example_ts/server/main.ts` :

```ts
import { NotesEvent } from '../shared/notes-shared'
import { createNotesStore } from './notes-store'

const store = createNotesStore()

type Answer = (owner: string, argument: unknown) => unknown

function answerPlayer(answer: Answer): (requestId: unknown, argument: unknown) => void {
  return (requestId, argument) => {
    const player = source
    if (!Number.isSafeInteger(requestId) || !Number.isSafeInteger(player) || player <= 0) return
    emitNet(NotesEvent.Reply, player, requestId, answer(String(player), argument))
  }
}

onNet(NotesEvent.ListNotes, answerPlayer((owner) => store.list(owner)))
onNet(NotesEvent.AddNote, answerPlayer((owner, title) => store.add(owner, title)))
onNet(NotesEvent.DeleteNote, answerPlayer((owner, noteId) => store.remove(owner, noteId)))
on('playerDropped', () => store.purge(String(source)))
```

### 4.2 : afficher la liste

`openMenu(panel, handlers)` demande au kit d'afficher un menu. Il rend tout de suite un `CallResult`. Si le résultat est `done`, le panneau est à l'écran, et ce que fait le joueur revient par les gestionnaires :

- `onSelect(itemId)` : le joueur a choisi une ligne d'action ou un lien. `itemId` est l'`id` de l'élément.
- `onChange(itemId, value)` : le joueur a changé un interrupteur (`value` vaut `true` ou `false`), une liste de choix ou un champ de texte.
- `onClose(reason)` : le panneau a disparu. `reason` dit pourquoi (`CloseReason` : `Back` quand le joueur est revenu en arrière, `CloseAll` quand il a tout fermé, `ClosedByOwner` quand ta ressource l'a fermé, `RadialSelection` quand le joueur a choisi une entrée radiale, `Discarded` quand le kit l'a écarté, `KitStopped` quand le kit s'est arrêté).

Tous les gestionnaires sont facultatifs. Un panneau a besoin de `version`, `kind`, `id`, `title` et `items`. Chaque élément a un `kind`, un `id` unique dans le panneau et un `label`. La liste utilise trois sortes d'élément : un `Toggle` (un interrupteur, avec une `value` qui vaut `true` ou `false`), une `Action` (un bouton, avec une `variant` qui règle son aspect) et des lignes `Link` (un libellé avec une `value` à droite, ici le numéro de la note ; la `value` est facultative). Un lien mène quelque part : c'est ce que le joueur choisit pour ouvrir une note. Choisir une ligne ne ferme pas le panneau : pour le fermer, appelle `closePanel(panelId)` dans `onSelect`, comme le fait l'étape 7.

Une valeur de champ est un texte ou `true`/`false`. La vérification propre du SDK Lua laisse passer un nombre (sauf NaN), mais le contrat le refuse : ne compte jamais sur un nombre comme valeur de champ. Les longueurs diffèrent aussi un peu : en Lua le SDK compte un texte en caractères (points de code), le kit en unités UTF-16, donc un texte de 500 émojis passe en Lua puis est refusé par le kit (`callRefused`).

Les fonctions qui construisent le panneau ne font que lire des données et rendre une table, donc le panneau se teste facilement. Les notes et la page courante sont gardées dans une seule valeur, `view`, remplacée en entier.

Lua, `omk_example_lua/client/notes_list.lua` :

```lua
-- The list of notes: a toggle for the prompt, an Add action, one link per
-- note, ten notes per page. The notes and the page being shown are one value,
-- `view`, replaced as a whole and never changed in place.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local limits = shared.limits
local value_types = shared.value_types
local notes_notify = NotesExample.notes_notify

local list_item_id = {
  prompt_toggle = 'prompt',
  add = 'add',
  previous_page = 'previous-page',
  next_page = 'next-page',
}

local first_page = 1

local function note_item_id(note)
  return 'note.' .. note.id
end

local function page_count_of(view)
  return math.max(1, (#view.notes + limits.notes_per_page - 1) // limits.notes_per_page)
end

local function notes_on_page(view)
  local notes = {}
  local first = (view.page - 1) * limits.notes_per_page + 1
  local last = math.min(#view.notes, view.page * limits.notes_per_page)
  for position = first, last do notes[#notes + 1] = view.notes[position] end
  return notes
end

local function note_item(note)
  return { kind = OmkUi.ItemKind.Link, id = note_item_id(note), label = note.title, value = '#' .. note.id }
end

local function page_link(id, label, target_page, page_count)
  return {
    kind = OmkUi.ItemKind.Link,
    id = id,
    label = label,
    value = string.format('%d/%d', target_page, page_count),
  }
end

local function previous_page_links(view)
  if view.page <= first_page then return {} end
  return { page_link(list_item_id.previous_page, 'Previous page', view.page - 1, page_count_of(view)) }
end

local function next_page_links(view)
  if view.page >= page_count_of(view) then return {} end
  return { page_link(list_item_id.next_page, 'Next page', view.page + 1, page_count_of(view)) }
end

local function append_all(items, more_items)
  table.move(more_items, 1, #more_items, #items + 1, items)
end

local function list_panel(view, prompt_shown)
  local items = {
    { kind = OmkUi.ItemKind.Toggle, id = list_item_id.prompt_toggle, label = 'Show prompt', value = prompt_shown },
    {
      kind = OmkUi.ItemKind.Action,
      id = list_item_id.add,
      label = 'Add a note',
      icon = OmkUi.IconName.Plus,
      variant = OmkUi.ActionVariant.Primary,
    },
  }
  append_all(items, previous_page_links(view))
  for _, note in ipairs(notes_on_page(view)) do items[#items + 1] = note_item(note) end
  append_all(items, next_page_links(view))
  return {
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Menu,
    id = screen_ids.list,
    title = 'Notes',
    subtitle = string.format('Page %d of %d, %s', view.page, page_count_of(view), shared.note_count_text(#view.notes)),
    items = items,
  }
end

local view = { notes = {}, page = first_page }

local function panel_now()
  return list_panel(view, NotesExample.notes_prompt.is_shown())
end

-- Keeps the page the player is on, unless the notes no longer reach it.
local function remember(notes)
  view = { notes = notes, page = math.min(view.page, page_count_of({ notes = notes, page = view.page })) }
end

local function refresh(notes)
  remember(notes)
  OmkUi.updatePanel(panel_now())
end

local function go_to_page(page)
  view = { notes = view.notes, page = page }
  OmkUi.updatePanel(panel_now())
end

-- select_item opens the form, whose close calls reopen, which sets select_item as the handler.
local reopen

local function find_chosen_note(item_id)
  for _, note in ipairs(notes_on_page(view)) do
    if note_item_id(note) == item_id then return note end
  end
  return nil
end

local selection_by_item_id = {
  [list_item_id.add] = function()
    NotesExample.notes_form.open({ on_added = remember, on_closed = reopen })
  end,
  [list_item_id.previous_page] = function() go_to_page(view.page - 1) end,
  [list_item_id.next_page] = function() go_to_page(view.page + 1) end,
}

local function select_item(item_id)
  local selection = selection_by_item_id[item_id]
  if selection then return selection() end
  local chosen = find_chosen_note(item_id)
  if chosen then NotesExample.note_detail.open(chosen, refresh) end
end

local function change_item(item_id, value)
  if item_id == list_item_id.prompt_toggle and type(value) == value_types.Boolean then
    NotesExample.notes_prompt.set_shown(value)
  end
end

function reopen()
  OmkUi.openMenu(panel_now(), { onSelect = select_item, onChange = change_item })
end

local function open()
  local result = NotesExample.notes_server_link.list_notes()
  if result == nil then
    notes_notify.notify_server_did_not_answer()
    return
  end
  view = { notes = result.notes, page = first_page }
  reopen()
end

NotesExample.notes_list = {
  open = open,
  reopen = reopen,
  remember = remember,
  refresh = refresh,
}
```

TypeScript, `src/omk_example_ts/client/notes-list.ts` :

```ts
import {
  ActionVariant,
  ContractVersion,
  IconName,
  ItemKind,
  PanelKind,
  type FieldValue,
  type Item,
  type MenuPanel,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NOTES_PER_PAGE, NotesId, noteCountText, type Note } from '../shared/notes-shared'
import type { NoteDetail } from './note-detail'
import type { NotesForm } from './notes-form'
import { notifyServerDidNotAnswer } from './notes-notify'
import type { NotesPrompt } from './notes-prompt'
import type { NotesServerLink } from './notes-server-link'

export interface NotesList {
  open(): Promise<void>
  reopen(): void
  remember(notes: readonly Note[]): void
  refresh(notes: readonly Note[]): void
}

export interface NotesListParts {
  readonly ui: UiClient
  readonly link: NotesServerLink
  readonly prompt: NotesPrompt
  readonly form: NotesForm
  readonly detail: NoteDetail
}

const ListItemId = { PromptToggle: 'prompt', Add: 'add', PreviousPage: 'previous-page', NextPage: 'next-page' } as const

interface ListView {
  readonly notes: readonly Note[]
  readonly page: number
}

const FIRST_PAGE = 1

const noteItemId = (note: Note): string => `note.${note.id}`
const pageCountOf = (view: ListView): number => Math.max(1, Math.ceil(view.notes.length / NOTES_PER_PAGE))
const notesOnPage = ({ notes, page }: ListView): readonly Note[] => notes.slice((page - 1) * NOTES_PER_PAGE, page * NOTES_PER_PAGE)
const noteItem = (note: Note): Item => ({ id: noteItemId(note), kind: ItemKind.Link, label: note.title, value: `#${note.id}` })
const pageLink = (id: string, label: string, targetPage: number, pageCount: number): Item => ({
  id,
  kind: ItemKind.Link,
  label,
  value: `${targetPage}/${pageCount}`,
})

function previousPageLinks(view: ListView): Item[] {
  return view.page > FIRST_PAGE ? [pageLink(ListItemId.PreviousPage, 'Previous page', view.page - 1, pageCountOf(view))] : []
}

function nextPageLinks(view: ListView): Item[] {
  return view.page < pageCountOf(view) ? [pageLink(ListItemId.NextPage, 'Next page', view.page + 1, pageCountOf(view))] : []
}

function listPanel(view: ListView, promptShown: boolean): MenuPanel {
  return {
    version: ContractVersion.V1,
    kind: PanelKind.Menu,
    id: NotesId.List,
    title: 'Notes',
    subtitle: `Page ${view.page} of ${pageCountOf(view)}, ${noteCountText(view.notes.length)}`,
    items: [
      { id: ListItemId.PromptToggle, kind: ItemKind.Toggle, label: 'Show prompt', value: promptShown },
      { id: ListItemId.Add, kind: ItemKind.Action, label: 'Add a note', icon: IconName.Plus, variant: ActionVariant.Primary },
      ...previousPageLinks(view),
      ...notesOnPage(view).map(noteItem),
      ...nextPageLinks(view),
    ],
  }
}

function changeItem(prompt: NotesPrompt, itemId: string, value: FieldValue): void {
  if (itemId === ListItemId.PromptToggle && typeof value === 'boolean') prompt.setShown(value)
}

export function createNotesList({ ui, link, prompt, form, detail }: NotesListParts): NotesList {
  let view: ListView = { notes: [], page: FIRST_PAGE }
  const panelNow = (): MenuPanel => listPanel(view, prompt.isShown())

  function remember(notes: readonly Note[]): void {
    view = { notes, page: Math.min(view.page, pageCountOf({ notes, page: view.page })) }
  }

  function reopen(): void {
    ui.openMenu(panelNow(), { onSelect: select, onChange: (itemId, value) => changeItem(prompt, itemId, value) })
  }

  function refresh(notes: readonly Note[]): void {
    remember(notes)
    ui.updatePanel(panelNow())
  }

  function goToPage(page: number): void {
    view = { ...view, page }
    ui.updatePanel(panelNow())
  }

  function select(itemId: string): void {
    if (itemId === ListItemId.Add) {
      form.open({ onAdded: remember, onClosed: reopen })
    } else if (itemId === ListItemId.PreviousPage) {
      goToPage(view.page - 1)
    } else if (itemId === ListItemId.NextPage) {
      goToPage(view.page + 1)
    } else {
      const chosen = notesOnPage(view).find((note) => noteItemId(note) === itemId)
      if (chosen !== undefined) detail.open(chosen, refresh)
    }
  }

  async function open(): Promise<void> {
    const result = await link.listNotes()
    if (result === undefined) {
      notifyServerDidNotAnswer(ui)
      return
    }
    view = { notes: result.notes, page: FIRST_PAGE }
    reopen()
  }

  return { open, reopen, remember, refresh }
}
```

Lis le code par le bas. `open` interroge le serveur, range la réponse dans `view`, puis appelle `reopen`, qui appelle `openMenu`. `select_item` (`select`) tourne à chaque `onSelect` : un id de l'action « Add », d'un lien de page ou d'une note. `change_item` (`changeItem`) tourne pour `onChange` et ne réagit qu'à l'interrupteur de l'invite. L'exemple interroge le serveur avant d'ouvrir la liste, parce que la réponse arrive en général bien avant la fin de la seconde d'attente du kit. Si tes données peuvent tarder, ouvre le panneau tout de suite avec ce que tu as, puis appelle `updatePanel` à l'arrivée de la réponse (étape 10).

La liste appelle des fichiers que tu écris aux étapes suivantes : le formulaire (étape 6), le détail (étape 5) et l'invite (étape 9).

## Étape 5 : ouvrir un sous-menu

Un sous-menu est un second panneau posé par-dessus le premier. Le joueur revient à la liste avec la touche Retour. Tu l'ouvres avec `pushMenu(panel, parentId, handlers)`. `parentId` est l'id de ton panneau qui doit être au sommet de la pile en ce moment (ici, la liste). Sinon, le kit refuse avec `NotOwner`. Si l'id du panneau est déjà ouvert, il refuse avec `AlreadyOpen`.

Le sous-menu montre le titre de la note et une seule action « Delete ». La variante `danger` rend le bouton rouge.

Lua, `omk_example_lua/client/note_detail.lua` :

```lua
-- The submenu of one note, with a Delete action that asks for confirmation.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local notes_notify = NotesExample.notes_notify

local detail_item_id = { delete = 'delete' }

local function detail_panel(note)
  return {
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Menu,
    id = screen_ids.detail,
    title = note.title,
    items = {
      {
        kind = OmkUi.ItemKind.Action,
        id = detail_item_id.delete,
        label = 'Delete',
        icon = OmkUi.IconName.Trash,
        variant = OmkUi.ActionVariant.Danger,
      },
    },
  }
end

local function delete_confirmation(note)
  return {
    version = OmkUi.ContractVersion.V1,
    id = screen_ids.delete_confirmation,
    title = 'Delete this note?',
    text = string.format('Delete "%s"? This cannot be undone.', note.title),
    confirmLabel = 'Delete',
    cancelLabel = 'Keep',
    danger = true,
  }
end

local function delete_after_confirmation(note, on_notes_changed)
  if not OmkUi.confirm(delete_confirmation(note)) then return end
  local result = NotesExample.notes_server_link.delete_note(note.id)
  if result == nil then
    notes_notify.notify_server_did_not_answer()
    return
  end
  OmkUi.closePanel(screen_ids.detail)
  on_notes_changed(result.notes)
  if result.deleted then
    notes_notify.notify_title(OmkUi.NotificationTone.Success, 'Note deleted')
  else
    notes_notify.notify_title(OmkUi.NotificationTone.Warning, 'Note not found')
  end
end

local function open(note, on_notes_changed)
  OmkUi.pushMenu(detail_panel(note), screen_ids.list, {
    onSelect = function(item_id)
      if item_id == detail_item_id.delete then delete_after_confirmation(note, on_notes_changed) end
    end,
  })
end

NotesExample.note_detail = {
  open = open,
}
```

TypeScript, `src/omk_example_ts/client/note-detail.ts` :

```ts
import {
  ActionVariant,
  ContractVersion,
  IconName,
  ItemKind,
  NotificationTone,
  PanelKind,
  type ConfirmRequest,
  type MenuPanel,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId, type Note } from '../shared/notes-shared'
import { notifyServerDidNotAnswer, notifyTitle } from './notes-notify'
import type { NotesServerLink } from './notes-server-link'

export interface NoteDetail {
  open(note: Note, onNotesChanged: (notes: readonly Note[]) => void): void
}

const DetailItemId = { Delete: 'delete' } as const

function detailPanel(note: Note): MenuPanel {
  return {
    version: ContractVersion.V1,
    kind: PanelKind.Menu,
    id: NotesId.Detail,
    title: note.title,
    items: [{ id: DetailItemId.Delete, kind: ItemKind.Action, label: 'Delete', icon: IconName.Trash, variant: ActionVariant.Danger }],
  }
}

function deleteConfirmation(note: Note): ConfirmRequest {
  return {
    version: ContractVersion.V1,
    id: NotesId.DeleteConfirmation,
    title: 'Delete this note?',
    text: `Delete "${note.title}"? This cannot be undone.`,
    confirmLabel: 'Delete',
    cancelLabel: 'Keep',
    danger: true,
  }
}

export function createNoteDetail(ui: UiClient, link: NotesServerLink): NoteDetail {
  return {
    open(note, onNotesChanged) {
      async function deleteAfterConfirmation(): Promise<void> {
        if (!(await ui.confirm(deleteConfirmation(note)))) return
        const result = await link.deleteNote(note.id)
        if (result === undefined) {
          notifyServerDidNotAnswer(ui)
          return
        }
        ui.closePanel(NotesId.Detail)
        onNotesChanged(result.notes)
        if (result.deleted) notifyTitle(ui, NotificationTone.Success, 'Note deleted')
        else notifyTitle(ui, NotificationTone.Warning, 'Note not found')
      }

      ui.pushMenu(detailPanel(note), NotesId.List, {
        onSelect(itemId) {
          if (itemId === DetailItemId.Delete) void deleteAfterConfirmation()
        },
      })
    },
  }
}
```

Choisir « Delete » demande une confirmation (étape 7).

## Étape 6 : un formulaire, avec des règles et la réponse du serveur

Un formulaire est un panneau de sorte `Form` : ses éléments sont des champs, et il a un `submitLabel` (le texte du bouton d'envoi). Tu l'ouvres avec `openForm(panel, handlers)`. Le champ du titre est un élément `Text`, avec un `maxLength` (le joueur ne peut pas taper plus) et des `rules` : `Required` et `MinLength` sont vérifiées par le kit dans la page, avant que rien ne t'arrive. Une autre règle, `Format`, vérifie une forme comme `Digits` ou `Slug` (voir `TextFormat`).

Quand le joueur envoie, `onSubmit(values)` tourne. `values` est une table des valeurs des champs, indexée par l'id des éléments. Tu rends un `FormResult` :

- `{ outcome = Accepted }` : le kit ferme le formulaire et ton `onClose` reçoit `ClosedByOwner`. Ajoute `keepOpen = true` pour garder le formulaire ouvert.
- `{ outcome = Rejected, fieldErrors = { title = 'texte' } }` : le formulaire reste ouvert et montre chaque texte sous son champ. Tu peux aussi donner un `message` pour tout le formulaire.

Pendant que ta fonction travaille, le formulaire montre qu'il attend. Le kit attend la réponse 10 secondes, puis affiche un message et laisse le joueur renvoyer. Le lien de l'exemple abandonne après 5 secondes, donc le joueur voit toujours une réponse. S'il abandonne, le formulaire affiche « Server did not answer ».

Les règles de la page sont là pour le confort du joueur, pas pour la sécurité : n'importe qui peut envoyer n'importe quoi (la section 3.8 de la spécification décrit le modèle de menace). Le serveur revérifie donc tout, et répond `Rejected` avec un message quand quelque chose ne va pas. Les lignes plus bas sont ces vérifications : le titre doit être une chaîne de 3 à 40 caractères, pas déjà utilisée, et le joueur doit avoir moins de 50 notes.

Lua, `omk_example_lua/client/notes_form.lua` :

```lua
-- The "Add a note" form. Its rules are a comfort for the player: a client can
-- send anything, so the server checks the title again and answers.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local limits = shared.limits
local value_types = shared.value_types
local notes_notify = NotesExample.notes_notify

local form_item_id = { title = 'title' }

-- Back, CloseAll and the other reasons end the menu: only the close that follows an accepted form brings the list back.
local reasons_that_reopen_the_list = { [OmkUi.CloseReason.ClosedByOwner] = true }

local add_note_form = {
  version = OmkUi.ContractVersion.V1,
  kind = OmkUi.PanelKind.Form,
  id = screen_ids.add,
  title = 'Add a note',
  submitLabel = 'Add',
  items = {
    {
      kind = OmkUi.ItemKind.Text,
      id = form_item_id.title,
      label = 'Title',
      value = '',
      maxLength = limits.title_max_length,
      placeholder = 'Shopping list',
      rules = {
        { kind = OmkUi.RuleKind.Required },
        { kind = OmkUi.RuleKind.MinLength, min = limits.title_min_length },
      },
    },
  },
}

local function title_of(values)
  local title = values[form_item_id.title]
  return type(title) == value_types.String and title or ''
end

-- The kit only accepts its own fields in a form result: the notes stay here.
local function submit(values, on_added)
  local result = NotesExample.notes_server_link.add_note(title_of(values))
  if result == nil then
    return { outcome = OmkUi.FormOutcome.Rejected, message = shared.texts.server_did_not_answer }
  end
  if result.outcome == OmkUi.FormOutcome.Accepted then
    on_added(result.notes)
    notes_notify.notify_title(OmkUi.NotificationTone.Success, 'Note added')
    return { outcome = OmkUi.FormOutcome.Accepted }
  end
  return { outcome = OmkUi.FormOutcome.Rejected, fieldErrors = result.fieldErrors }
end

local function open(handlers)
  OmkUi.openForm(add_note_form, {
    onSubmit = function(values) return submit(values, handlers.on_added) end,
    onClose = function(reason)
      if reasons_that_reopen_the_list[reason] then handlers.on_closed() end
    end,
  })
end

NotesExample.notes_form = {
  open = open,
}
```

TypeScript, `src/omk_example_ts/client/notes-form.ts` :

```ts
import {
  CloseReason,
  ContractVersion,
  FormOutcome,
  ItemKind,
  NotificationTone,
  PanelKind,
  RuleKind,
  type FieldValue,
  type FormPanel,
  type FormResult,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId, SERVER_DID_NOT_ANSWER, TITLE_MAX_LENGTH, TITLE_MIN_LENGTH, type Note } from '../shared/notes-shared'
import { notifyTitle } from './notes-notify'
import type { NotesServerLink } from './notes-server-link'

export interface NotesFormHandlers {
  readonly onAdded: (notes: readonly Note[]) => void
  readonly onClosed: () => void
}

export interface NotesForm {
  open(handlers: NotesFormHandlers): void
}

const FormItemId = { Title: 'title' } as const

const REASONS_THAT_REOPEN_THE_LIST: ReadonlySet<CloseReason> = new Set([CloseReason.ClosedByOwner])

const ADD_NOTE_FORM: FormPanel = {
  version: ContractVersion.V1,
  kind: PanelKind.Form,
  id: NotesId.Add,
  title: 'Add a note',
  submitLabel: 'Add',
  items: [
    {
      id: FormItemId.Title,
      kind: ItemKind.Text,
      label: 'Title',
      value: '',
      maxLength: TITLE_MAX_LENGTH,
      placeholder: 'Shopping list',
      rules: [{ kind: RuleKind.Required }, { kind: RuleKind.MinLength, min: TITLE_MIN_LENGTH }],
    },
  ],
}

const titleOf = (values: Readonly<Record<string, FieldValue>>): string => {
  const title = values[FormItemId.Title]
  return typeof title === 'string' ? title : ''
}

export function createNotesForm(ui: UiClient, link: NotesServerLink): NotesForm {
  return {
    open({ onAdded, onClosed }) {
      async function submit(values: Readonly<Record<string, FieldValue>>): Promise<FormResult> {
        const result = await link.addNote(titleOf(values))
        if (result === undefined) return { outcome: FormOutcome.Rejected, message: SERVER_DID_NOT_ANSWER }
        if (result.outcome === FormOutcome.Accepted) {
          onAdded(result.notes)
          notifyTitle(ui, NotificationTone.Success, 'Note added')
          return { outcome: FormOutcome.Accepted }
        }
        return result.fieldErrors === undefined ? { outcome: FormOutcome.Rejected } : { outcome: FormOutcome.Rejected, fieldErrors: result.fieldErrors }
      }

      function showListAgain(reason: CloseReason): void {
        if (REASONS_THAT_REOPEN_THE_LIST.has(reason)) onClosed()
      }

      ui.openForm(ADD_NOTE_FORM, { onSubmit: submit, onClose: showListAgain })
    },
  }
}
```

Les vérifications du serveur (les fichiers de l'étape 4), Lua :

```lua
local function has_valid_length(title)
  if type(title) ~= value_types.String then return false end
  local length = utf8.len(title)
  return length ~= nil and length >= limits.title_min_length and length <= limits.title_max_length
end

local function refusal_of(title, player)
  for _, note in ipairs(player.notes) do
    if note.title == title then return title_error.already_used end
  end
  if #player.notes >= limits.notes_per_player_max then return title_error.too_many_notes end
  return nil
end

local function rejected(error_text, player)
  return { outcome = form_outcome.Rejected, fieldErrors = { title = error_text }, notes = copy_notes(player.notes) }
end
```

```lua
local function add(owner, title)
  local player = player_of(owner)
  if not has_valid_length(title) then return rejected(title_error.wrong_length, player) end
  local refusal = refusal_of(title, player)
  if refusal then return rejected(refusal, player) end
  local notes = copy_notes(player.notes)
  notes[#notes + 1] = { id = player.next_id, title = title }
  players[owner] = { next_id = player.next_id + 1, notes = notes }
  return { outcome = form_outcome.Accepted, notes = copy_notes(notes) }
end
```

TypeScript :

```ts
function hasValidLength(title: unknown): title is string {
  return typeof title === 'string' && title.length >= TITLE_MIN_LENGTH && title.length <= TITLE_MAX_LENGTH
}

function refusalOf(title: string, player: PlayerNotes): TitleError | undefined {
  if (player.notes.some((note) => note.title === title)) return TitleError.AlreadyUsed
  if (player.notes.length >= NOTES_PER_PLAYER_MAX) return TitleError.TooManyNotes
  return undefined
}

function rejected(error: TitleError, player: PlayerNotes): AddNoteResult {
  return { outcome: FormOutcome.Rejected, fieldErrors: { title: error }, notes: player.notes }
}
```

```ts
    add(owner, title) {
      const player = playerOf(owner)
      if (!hasValidLength(title)) return rejected(TitleError.WrongLength, player)
      const refusal = refusalOf(title, player)
      if (refusal !== undefined) return rejected(refusal, player)
      const notes = [...player.notes, { id: player.nextId, title }]
      players.set(owner, { nextId: player.nextId + 1, notes })
      return { outcome: FormOutcome.Accepted, notes }
    },
```

Dans le formulaire, `onClose` ramène la liste après un ajout réussi : seule `ClosedByOwner` (la fermeture qui suit un formulaire accepté) le fait. Si le joueur a appuyé sur Retour, le menu reste fermé. Le kit envoie aussi `ClosedByOwner` après un rechargement de sa page (étape 11), ce qui rouvre aussi la liste.

## Étape 7 : demander une confirmation

`confirm(request)` affiche une question à deux boutons et te donne le choix du joueur sous forme de booléen. `danger = true` rend le bouton de confirmation rouge. La demande a un `id`, un `title`, un `text`, un `confirmLabel` et un `cancelLabel` facultatif.

En Lua, `OmkUi.confirm` attend la réponse, donc elle doit tourner dans un thread. Les gestionnaires du SDK (`onSelect`, `onSubmit`...) tournent déjà chacun dans leur propre thread : tu peux y appeler `confirm`. Au premier niveau d'un script, enveloppe l'appel dans `CreateThread`. Sinon elle échoue avec le message `OmkUi.confirm must run inside a thread (CreateThread)`. En TypeScript, `ui.confirm` rend une promesse : utilise `await`.

`confirm` rend `false` quand le joueur refuse, mais aussi quand le kit refuse de l'afficher (par exemple parce qu'un panneau d'une autre ressource est ouvert : `Occupied`) ou quand le kit s'arrête pendant que la question est à l'écran. Une ressource peut avoir une seule confirmation à la fois.

Voici les parties du fichier de détail qui l'utilisent. Lua, `omk_example_lua/client/note_detail.lua` :

```lua
local function delete_confirmation(note)
  return {
    version = OmkUi.ContractVersion.V1,
    id = screen_ids.delete_confirmation,
    title = 'Delete this note?',
    text = string.format('Delete "%s"? This cannot be undone.', note.title),
    confirmLabel = 'Delete',
    cancelLabel = 'Keep',
    danger = true,
  }
end

local function delete_after_confirmation(note, on_notes_changed)
  if not OmkUi.confirm(delete_confirmation(note)) then return end
  local result = NotesExample.notes_server_link.delete_note(note.id)
  if result == nil then
    notes_notify.notify_server_did_not_answer()
    return
  end
  OmkUi.closePanel(screen_ids.detail)
  on_notes_changed(result.notes)
  if result.deleted then
    notes_notify.notify_title(OmkUi.NotificationTone.Success, 'Note deleted')
  else
    notes_notify.notify_title(OmkUi.NotificationTone.Warning, 'Note not found')
  end
end
```

TypeScript, `src/omk_example_ts/client/note-detail.ts` :

```ts
function deleteConfirmation(note: Note): ConfirmRequest {
  return {
    version: ContractVersion.V1,
    id: NotesId.DeleteConfirmation,
    title: 'Delete this note?',
    text: `Delete "${note.title}"? This cannot be undone.`,
    confirmLabel: 'Delete',
    cancelLabel: 'Keep',
    danger: true,
  }
}
```

```ts
export function createNoteDetail(ui: UiClient, link: NotesServerLink): NoteDetail {
  return {
    open(note, onNotesChanged) {
      async function deleteAfterConfirmation(): Promise<void> {
        if (!(await ui.confirm(deleteConfirmation(note)))) return
        const result = await link.deleteNote(note.id)
        if (result === undefined) {
          notifyServerDidNotAnswer(ui)
          return
        }
        ui.closePanel(NotesId.Detail)
        onNotesChanged(result.notes)
        if (result.deleted) notifyTitle(ui, NotificationTone.Success, 'Note deleted')
        else notifyTitle(ui, NotificationTone.Warning, 'Note not found')
      }

      ui.pushMenu(detailPanel(note), NotesId.List, {
        onSelect(itemId) {
          if (itemId === DetailItemId.Delete) void deleteAfterConfirmation()
        },
      })
    },
  }
}
```

Quand le serveur a supprimé la note, le code ferme le sous-menu avec `closePanel(panelId)`, rafraîchit la liste (étape 10) et affiche une notification (étape 8). Si la note n'existe plus, le serveur répond `deleted = false`, et le joueur lit « Note not found ».

## Étape 8 : afficher une notification

`notify(notification)` affiche un court message dans un coin de l'écran. Elle demande une `version`, un `tone` (`Success`, `Info`, `Warning` ou `Error` : il règle la couleur) et un `title`. Elle peut aussi avoir un `text`, une `durationMs` (2000 à 15000) et une `key`. Une notification n'ouvre pas de panneau, donc les panneaux d'une autre ressource ne la refusent jamais. Le kit accepte 5 notifications par seconde et par ressource.

L'exemple garde cet appel dans un petit fichier, parce que plusieurs écrans s'en servent.

Lua, `omk_example_lua/client/notes_notify.lua` :

```lua
-- Several screens send these two notifications, so they are written once here.
local shared = NotesExample.notes_shared

local function notify_title(tone, title)
  OmkUi.notify({ version = OmkUi.ContractVersion.V1, tone = tone, title = title })
end

local function notify_server_did_not_answer()
  notify_title(OmkUi.NotificationTone.Error, shared.texts.server_did_not_answer)
end

NotesExample.notes_notify = {
  notify_title = notify_title,
  notify_server_did_not_answer = notify_server_did_not_answer,
}
```

TypeScript, `src/omk_example_ts/client/notes-notify.ts` :

```ts
import { ContractVersion, NotificationTone } from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { SERVER_DID_NOT_ANSWER } from '../shared/notes-shared'

export function notifyTitle(ui: UiClient, tone: NotificationTone, title: string): void {
  ui.notify({ version: ContractVersion.V1, tone, title })
}

export function notifyServerDidNotAnswer(ui: UiClient): void {
  notifyTitle(ui, NotificationTone.Error, SERVER_DID_NOT_ANSWER)
}
```

## Étape 9 : une invite « Maintenir [E] »

`showPrompt(prompt, onComplete)` affiche une invite en bas de l'écran, en mode `Idle` : elle est visible quand le menu est fermé, et le joueur continue de bouger. L'invite a un `id`, un `label` et un `mode` : `Hold` (le joueur maintient la touche 1,2 seconde par défaut ; règle `holdMs` entre 500 et 5000 pour changer) ou `Press`. La touche est E au clavier et la croix droite à la manette. Relâcher trop tôt annule. Quand le joueur tient assez longtemps, `onComplete()` tourne.

Une seule invite est visible à la fois : la dernière montrée. Une ressource peut en avoir 4. `hidePrompt(promptId)` la retire.

`onComplete` tourne à chaque fois que le joueur termine le maintien, tant que l'invite est affichée. Appelle `hidePrompt` pour l'arrêter. Dans l'exemple, éteindre « Show prompt » le fait. L'exemple garde l'interrupteur allumé seulement si le kit a accepté l'invite : si `showPrompt` est refusé (`QuotaExceeded`, par exemple), l'interrupteur reste éteint.

Lua, `omk_example_lua/client/notes_prompt.lua` :

```lua
-- The "Hold [E]: count notes" prompt. It stays on screen after the menu is
-- closed, until the player turns it off in the list.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local notes_notify = NotesExample.notes_notify

local count_notes_prompt = {
  version = OmkUi.ContractVersion.V1,
  id = screen_ids.prompt,
  label = 'Hold [E]: count notes',
  mode = OmkUi.PromptMode.Hold,
}

local prompt_shown = false

local function count_notes()
  local result = NotesExample.notes_server_link.list_notes()
  if result == nil then
    notes_notify.notify_server_did_not_answer()
  else
    notes_notify.notify_title(OmkUi.NotificationTone.Info, shared.note_count_text(#result.notes))
  end
end

local function set_shown(shown)
  if shown then
    local result = OmkUi.showPrompt(count_notes_prompt, count_notes)
    prompt_shown = result.status == OmkUi.CallStatus.Done
  else
    OmkUi.hidePrompt(screen_ids.prompt)
    prompt_shown = false
  end
end

NotesExample.notes_prompt = {
  is_shown = function() return prompt_shown end,
  set_shown = set_shown,
}
```

TypeScript, `src/omk_example_ts/client/notes-prompt.ts` :

```ts
import { CallStatus, ContractVersion, NotificationTone, PromptMode, type Prompt } from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId, noteCountText } from '../shared/notes-shared'
import { notifyServerDidNotAnswer, notifyTitle } from './notes-notify'
import type { NotesServerLink } from './notes-server-link'

export interface NotesPrompt {
  isShown(): boolean
  setShown(shown: boolean): void
}

const COUNT_NOTES_PROMPT: Prompt = {
  version: ContractVersion.V1,
  id: NotesId.Prompt,
  label: 'Hold [E]: count notes',
  mode: PromptMode.Hold,
}

export function createNotesPrompt(ui: UiClient, link: NotesServerLink): NotesPrompt {
  let promptShown = false

  async function countNotes(): Promise<void> {
    const result = await link.listNotes()
    if (result === undefined) notifyServerDidNotAnswer(ui)
    else notifyTitle(ui, NotificationTone.Info, noteCountText(result.notes.length))
  }

  return {
    isShown: () => promptShown,
    setShown(shown) {
      if (shown) {
        const result = ui.showPrompt(COUNT_NOTES_PROMPT, () => void countNotes())
        promptShown = result.status === CallStatus.Done
      } else {
        ui.hidePrompt(NotesId.Prompt)
        promptShown = false
      }
    },
  }
}
```

### Tout assembler et démarrer

Le dernier fichier relie tout. En Lua, il ne fait qu'enregistrer l'entrée, parce que les autres fichiers ont déjà ajouté leurs tables à `NotesExample` ; il se charge en dernier. En TypeScript, il construit chaque partie et lui donne ce dont elle a besoin.

Lua, `omk_example_lua/client/main.lua` :

```lua
-- Loaded last: every other file has added its table to NotesExample.
NotesExample.notes_radial.add_notes_radial_entry(NotesExample.notes_list.open)
```

TypeScript, `src/omk_example_ts/client/main.ts` :

```ts
import { createUiClient } from '@openmemorykit/ui/sdk'
import { NotesEvent } from '../shared/notes-shared'
import { createNoteDetail } from './note-detail'
import { createNotesForm } from './notes-form'
import { createNotesList } from './notes-list'
import { createNotesPrompt } from './notes-prompt'
import { addNotesRadialEntry } from './notes-radial'
import { createNotesServerLink } from './notes-server-link'

const ui = createUiClient()
const link = createNotesServerLink({
  send: (eventName, ...args) => emitNet(eventName, ...args),
  onReply: (listener) => onNet(NotesEvent.Reply, listener),
})

const list = createNotesList({
  ui,
  link,
  prompt: createNotesPrompt(ui, link),
  form: createNotesForm(ui, link),
  detail: createNoteDetail(ui, link),
})

addNotesRadialEntry(ui, () => void list.open())
```

Vérifie la syntaxe des fichiers Lua, ou construis le projet TypeScript. La vérification Lua tourne dans Docker, en root dans le conteneur, parce qu'elle installe le paquet Lua ; elle ne fait que lire tes fichiers. Remplace `omk_example_lua` par le nom de ton dossier.

```sh
docker run --rm -v "$PWD":/w:ro -w /w node:22-alpine sh -c 'apk add --no-cache lua5.4 > /dev/null && find omk_example_lua -name "*.lua" -print0 | xargs -0 -n1 luac5.4 -p'
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npm run build'
```

En TypeScript, copie d'abord le dossier `omk_example_ts/` de ton projet dans `resources/`, après le build, pour qu'il contienne `dist/`. Ajoute `ensure omk_example_lua` (ou `ensure omk_example_ts`) à `server.cfg`, après `ensure omk_ui`, et démarre le serveur. Puis, en jeu :

1. Appuie sur F1 et choisis « Notes ». La liste s'ouvre.
2. Choisis « Add a note », tape un titre d'au moins 3 caractères et envoie. La liste revient avec ta note.
3. Choisis la note, puis « Delete », et confirme.
4. Allume « Show prompt », ferme le menu et maintiens E. Une notification te dit combien de notes tu as. Maintiens E encore : elle compte de nouveau.

Depuis la console du serveur, `omk_ui owners <id>` (avec l'identifiant serveur du joueur) liste ce que ta ressource tient dans le kit : ses entrées radiales, ses panneaux, ses invites et ses confirmations, avec les quotas.

```console
[omk_ui] omk_example_lua: radial entries 1/2 · panels 0 · prompts 1/4 · confirmations 0/1
```

## Étape 10 : une longue liste, page par page

Un panneau peut contenir 1000 éléments, mais une longue liste est pénible à utiliser. Les exemples montrent dix notes par page. Le kit n'a rien de spécial pour les pages : c'est un usage d'éléments `Link` et de `updatePanel(panel)`.

- Le panneau garde toujours le même `id`. Un lien « Previous page » ou « Next page » est ajouté quand il faut, avec une `value` comme `2/5`. Le `subtitle` montre « Page 2 of 5, 42 notes ».
- Quand le joueur choisit un lien de page, `onSelect` reçoit son id. Le code règle la nouvelle page et appelle `updatePanel` avec le nouveau panneau. Le kit remplace le contenu et garde le focus sur la ligne de même id, donc le joueur peut appuyer sur Next encore et encore.
- Après un ajout ou une suppression, la même fonction rafraîchit la liste. Si la dernière page a disparu, le code revient à la dernière page qui existe encore.

`updatePanel` rend `UnknownPanel` quand le panneau n'est plus ouvert (le joueur l'a fermé pendant que tu travaillais). Ignore-le, ou rouvre le panneau si le joueur doit le voir.

Lua, `omk_example_lua/client/notes_list.lua` :

```lua
local function page_link(id, label, target_page, page_count)
  return {
    kind = OmkUi.ItemKind.Link,
    id = id,
    label = label,
    value = string.format('%d/%d', target_page, page_count),
  }
end

local function previous_page_links(view)
  if view.page <= first_page then return {} end
  return { page_link(list_item_id.previous_page, 'Previous page', view.page - 1, page_count_of(view)) }
end

local function next_page_links(view)
  if view.page >= page_count_of(view) then return {} end
  return { page_link(list_item_id.next_page, 'Next page', view.page + 1, page_count_of(view)) }
end
```

```lua
local function go_to_page(page)
  view = { notes = view.notes, page = page }
  OmkUi.updatePanel(panel_now())
end
```

```lua
local selection_by_item_id = {
  [list_item_id.add] = function()
    NotesExample.notes_form.open({ on_added = remember, on_closed = reopen })
  end,
  [list_item_id.previous_page] = function() go_to_page(view.page - 1) end,
  [list_item_id.next_page] = function() go_to_page(view.page + 1) end,
}
```

TypeScript, `src/omk_example_ts/client/notes-list.ts` :

```ts
const FIRST_PAGE = 1

const noteItemId = (note: Note): string => `note.${note.id}`
const pageCountOf = (view: ListView): number => Math.max(1, Math.ceil(view.notes.length / NOTES_PER_PAGE))
const notesOnPage = ({ notes, page }: ListView): readonly Note[] => notes.slice((page - 1) * NOTES_PER_PAGE, page * NOTES_PER_PAGE)
const noteItem = (note: Note): Item => ({ id: noteItemId(note), kind: ItemKind.Link, label: note.title, value: `#${note.id}` })
const pageLink = (id: string, label: string, targetPage: number, pageCount: number): Item => ({
  id,
  kind: ItemKind.Link,
  label,
  value: `${targetPage}/${pageCount}`,
})

function previousPageLinks(view: ListView): Item[] {
  return view.page > FIRST_PAGE ? [pageLink(ListItemId.PreviousPage, 'Previous page', view.page - 1, pageCountOf(view))] : []
}

function nextPageLinks(view: ListView): Item[] {
  return view.page < pageCountOf(view) ? [pageLink(ListItemId.NextPage, 'Next page', view.page + 1, pageCountOf(view))] : []
}
```

```ts
  function goToPage(page: number): void {
    view = { ...view, page }
    ui.updatePanel(panelNow())
  }

  function select(itemId: string): void {
    if (itemId === ListItemId.Add) {
      form.open({ onAdded: remember, onClosed: reopen })
    } else if (itemId === ListItemId.PreviousPage) {
      goToPage(view.page - 1)
    } else if (itemId === ListItemId.NextPage) {
      goToPage(view.page + 1)
    } else {
      const chosen = notesOnPage(view).find((note) => noteItemId(note) === itemId)
      if (chosen !== undefined) detail.open(chosen, refresh)
    }
  }
```

## Étape 11 : quand `omk_ui` redémarre ou que ta ressource s'arrête

Trois cas sont possibles : une ressource avec `dependency 'omk_ui'`, une ressource sans elle, et un rechargement de la page du kit. Voici ce que font le kit et le SDK, et ce que tu dois faire.

### Une ressource qui suit ce guide

L'étape 2 demande `dependency 'omk_ui'`. Avec elle, FiveM arrête ta ressource avant le kit quand tu lances `stop omk_ui`, `restart omk_ui` ou `ensure omk_ui`, et il ne la relance pas. La console du serveur affiche `Stopping resource <ta ressource>`, puis `Stopping resource omk_ui`, puis `Started resource omk_ui` seul.

| Évènement | Kit | SDK | Ta ressource |
|---|---|---|---|
| `omk_ui` s'arrête ou redémarre | Ta ressource est déjà arrêtée, donc le kit retire tout ce qu'elle tenait : entrées radiales, panneaux, confirmations et invites. Les panneaux se ferment. | Il s'arrête avec ta ressource. | Ton `onClose` n'est pas appelé. Après un `restart omk_ui`, tape `ensure <ta ressource>` dans la console du serveur. Un redémarrage du serveur marche aussi, parce que FiveM démarre alors les ressources dans l'ordre de leurs dépendances. |
| Ta ressource s'arrête | Le kit retire tout ce que ta ressource tenait. S'il ne reste aucun panneau, le jeu retrouve le focus. | Il s'arrête avec ta ressource. | Ton `onClose` n'est pas appelé. |

L'entrée radiale revient quand ta ressource redémarre, pas avant.

### Une ressource sans la dépendance

Si une ressource ne déclare pas `dependency 'omk_ui'`, FiveM la laisse tourner quand le kit s'arrête. Alors le SDK et le kit font ceci.

| Évènement | Kit | SDK | Ta ressource |
|---|---|---|---|
| `omk_ui` s'arrête (`stop omk_ui`, `restart omk_ui`) | Tout ce qui est à l'écran disparaît. | Chaque `confirm` en attente rend `false`. Le `onClose` de chaque panneau ouvert reçoit `KitStopped`. Les panneaux, les invites et les gestionnaires sont oubliés. | Rien n'est rouvert pour toi. Rouvre tes panneaux quand le joueur le demande. |
| `omk_ui` revient | Il déclenche l'évènement `omk_ui:ready`, une seule fois, quand sa page est chargée. | Il enregistre de nouveau tes entrées radiales. | Les invites ne sont pas enregistrées de nouveau : montre-les de nouveau. |

### Un rechargement de la page du kit

Un rechargement de la page du kit (après une erreur, par exemple) n'est pas un redémarrage du kit. Les panneaux qui étaient ouverts sont fermés, et ton `onClose` reçoit `ClosedByOwner` pour chacun. Rien d'autre ne change.

### Ce que font les exemples

Les exemples déclarent la dépendance, donc ils s'arrêtent avec le kit. Aucun `onClose` n'est appelé. Relance-les avec `ensure`.

Le code ci-dessous gère aussi une ressource sans la dépendance, où le kit s'arrête seul. Alors la liste n'a pas de `onClose`, donc rien ne se passe. Le `onClose` du formulaire ne ramène la liste que pour `ClosedByOwner`, donc après `KitStopped` il ne rouvre rien. Une suppression qui attendait sa confirmation s'arrête simplement, parce que `confirm` a rendu `false`. L'invite a disparu après le redémarrage d'`omk_ui`, mais l'exemple se souvient encore qu'elle était montrée : éteins-la et rallume-la dans la liste.

Lua, `omk_example_lua/client/notes_form.lua` :

```lua
-- Back, CloseAll and the other reasons end the menu: only the close that follows an accepted form brings the list back.
local reasons_that_reopen_the_list = { [OmkUi.CloseReason.ClosedByOwner] = true }
```

```lua
local function open(handlers)
  OmkUi.openForm(add_note_form, {
    onSubmit = function(values) return submit(values, handlers.on_added) end,
    onClose = function(reason)
      if reasons_that_reopen_the_list[reason] then handlers.on_closed() end
    end,
  })
end
```

TypeScript, `src/omk_example_ts/client/notes-form.ts` :

```ts
const REASONS_THAT_REOPEN_THE_LIST: ReadonlySet<CloseReason> = new Set([CloseReason.ClosedByOwner])
```

```ts
      function showListAgain(reason: CloseReason): void {
        if (REASONS_THAT_REOPEN_THE_LIST.has(reason)) onClosed()
      }
```

Lua, `omk_example_lua/client/notes_prompt.lua` :

```lua
local function set_shown(shown)
  if shown then
    local result = OmkUi.showPrompt(count_notes_prompt, count_notes)
    prompt_shown = result.status == OmkUi.CallStatus.Done
  else
    OmkUi.hidePrompt(screen_ids.prompt)
    prompt_shown = false
  end
end
```

TypeScript, `src/omk_example_ts/client/notes-prompt.ts` :

```ts
      if (shown) {
        const result = ui.showPrompt(COUNT_NOTES_PROMPT, () => void countNotes())
        promptShown = result.status === CallStatus.Done
      } else {
        ui.hidePrompt(NotesId.Prompt)
        promptShown = false
      }
    },
  }
```

Quand tu redémarres *ta propre* ressource, elle repart du début et enregistre de nouveau son entrée ; les notes de l'exemple sont perdues, parce qu'elles ne vivent que dans la mémoire du serveur.

## Étape 12 : déboguer

### Les commandes

La commande `omk_ui` marche dans la console du serveur, et en jeu avec la permission `omk_ui.admin` (étape 1). `<id>` est l'identifiant serveur du joueur.

```console
omk_ui trace on <id>
omk_ui owners <id>
omk_ui debug <id>
omk_ui close <id>
```

- `omk_ui trace on <id>` active le journal pour un joueur. Le kit écrit alors dans la console du serveur ce qui se passe à l'écran de ce joueur : les panneaux ouverts et fermés, les refus et les raisons d'attente, avec la ressource qui les a causés. Coupe-le avec `omk_ui trace off <id>`. `trace on all` ne couvre que les joueurs connectés à ce moment.
- `omk_ui owners <id>` liste ce que chaque ressource tient pour ce joueur, avec les quotas. Par exemple :

  ```console
  omk_example_lua : entrées radiales 1/2 · panneaux 0 · invites 0/4 · confirmations 0/1
  ```

  Lis `1/2` comme « 1 utilisée sur 2 permises ». Les panneaux n'affichent qu'un nombre.
- `omk_ui debug <id>` écrit tout l'état du kit pour ce joueur : mode, pile de panneaux, entrées radiales, invite, touches.
- `omk_ui close <id>` ferme tout chez ce joueur, le menu radial compris.

Le README d'`omk_ui` liste toutes les commandes. Où chercher les messages :

- La console client de ta ressource (F8 en jeu) montre les lignes du SDK, qui commencent par `[omk_ui sdk]`, et les lignes que le kit écrit quand il refuse un appel de ta ressource.
- La console du serveur montre le journal, une fois activé.

### Lire un refus

Chaque appel rend un `CallResult`. En Lua, le SDK écrit aussi une ligne pour chaque refus : `[omk_ui sdk] refused openPanel: ...` avec le chemin et le code de chaque erreur. En TypeScript rien n'est écrit : lis toi-même le résultat (`result.status === CallStatus.Refused`, puis `result.errors`). Ouvrir un panneau avec `openMenu` ou `openForm` est l'export `openPanel` du kit ; `pushMenu` est `pushPanel`.

| Code | Cause | Ce que voit le joueur | Ce que fait ta ressource |
|---|---|---|---|
| `Occupied` | Tu ouvres un panneau ou une confirmation pendant qu'une autre ressource a un panneau à l'écran, ou une confirmation en attente. | Rien de ta part. | Ne réessaie pas en boucle. Utilise `notify`, qui n'est jamais refusée pour cette raison, ou attends que le joueur redemande. |
| `OpenBlocked` | Le kit ne veut rien ouvrir pour le moment. La raison est dans le `detail` de l'erreur, une valeur de `OpenBlocker` (plus bas). | Rien ne s'ouvre. | Attends la prochaine action du joueur. La raison peut être passagère. |
| `QuotaExceeded` | Trop de choses à la fois : plus de 2 entrées radiales, 4 invites ou 1 confirmation par ressource. | La chose n'est pas montrée. | Retire ce dont tu n'as plus besoin (`removeRadialEntry`, `hidePrompt`) ou attends la réponse de la confirmation en attente. |
| `RateLimited` | Trop d'appels : plus de 30 par seconde (60 en rafale), 5 notifications par seconde, ou trop de données. Le `detail` dit lequel. | L'appel est perdu. | Ralentis. Groupe plusieurs changements dans un seul `updatePanel`. |
| `NotOwner` | `pushMenu` quand le panneau du sommet n'est pas le tien, ou n'est pas le `parentId` que tu as donné. | Rien. | Ouvre plutôt avec `openMenu`, ou vérifie le `parentId`. |
| `AlreadyOpen` | `pushMenu` avec l'id d'un panneau déjà ouvert. | Rien. | Utilise `updatePanel`, ou ferme le premier. |
| `UnknownPanel` | `updatePanel` sur un panneau qui n'est pas ouvert. | Rien. | Ignore-le, ou rouvre. |
| `RadialFull` | La roue a déjà 8 entrées. Le `detail` liste les ressources qui les tiennent. | L'entrée manque. | Libère une entrée, ou préviens le propriétaire du serveur. |
| `StackFull` | 8 panneaux sont déjà empilés. | Rien. | Ferme-en un d'abord. |
| `BadIdentifier`, `DuplicateId`, `TooLong`, `WrongType`, `Missing`, `UnknownValue`, `UnsupportedVersion`... | Les données ne respectent pas le contrat. Le `path` dit où, par exemple `items.2.id`. Les numéros commencent à 0, comme en JavaScript, même en Lua : `items.0` est le premier élément. | Rien ne s'ouvre. | Corrige les données. Le kit écrit une ligne dans la console client (F8), une par seconde au plus. |

Le kit n'écrit pas lui-même les refus `QuotaExceeded` et `RateLimited` : lis le résultat, ou active le journal (il écrit « Call limited »).

Valeurs d'`OpenBlocker` (le `detail` de `OpenBlocked`) :

| Raison | Cause | Attendre ? |
|---|---|---|
| `Cooldown` | Le joueur vient de fermer le menu (Retour à la racine, ou tout fermer). Pendant 2 secondes, les ressources ne peuvent rien ouvrir. Le délai s'arrête dès que le joueur rouvre le menu radial. | Oui |
| `PauseMenu` | Le menu pause du jeu est ouvert. | Oui |
| `ScreenFaded` | L'écran est en fondu au noir. | Oui |
| `OtherNuiFocus` | Une autre ressource tient le focus NUI (la souris et le clavier de la page). | Jusqu'à ce qu'elle le rende |
| `VehicleMoving` | Le joueur conduit plus vite que `input.vehicleSpeedLimit` de `config.lua`. | Jusqu'à ce que le véhicule ralentisse |
| `Reserved` | Le joueur vient de choisir une entrée radiale d'une autre ressource : pendant une seconde au plus, l'écran est réservé à cette ressource. | Oui |
| `NoRadialEntry` | Le joueur a appuyé sur F1 et aucune ressource n'a d'entrée radiale. Tu ne la reçois jamais après un appel : elle n'apparaît que dans le journal. | Non (jamais rendue à une ressource) |

En Lua, la ligne écrite ne montre pas la raison : elle montre le chemin et le code, donc pour `OpenBlocked` tu lis `: openBlocked`. Lis `result.errors[1].detail` pour la raison, ou active le journal : il écrit « Opening refused » avec la raison.

Deux autres cas :

- Le kit n'est pas démarré, ou est trop ancien : l'appel d'export échoue. Le SDK rend un refus avec le code `WrongType` et écrit `[omk_ui sdk] invalidCallResult: callResult`. Vérifie `ensure omk_ui` et la version du kit (`omk_ui version`).
- Un gestionnaire qui lève une erreur. En Lua, le SDK l'attrape et écrit `[omk_ui sdk] handlerFailed: ...`, et les réponses suivantes tournent toujours. En TypeScript, l'erreur est une erreur de script dans ta console client (F8).

### Avertissements du SDK

Le SDK écrit `[omk_ui sdk] <kind>: <detail>` (en anglais) quand quelque chose ne va pas, mais n'arrête jamais ta ressource.

| Genre | Sens |
|---|---|
| `invalidReply` | Le kit a envoyé une réponse que le SDK n'a pas pu lire. Elle est ignorée. |
| `unknownTarget` | Une réponse est arrivée pour un gestionnaire qui n'existe plus (un panneau fermé, une invite masquée). Elle est ignorée. |
| `submitFailed` | `onSubmit` a échoué ou n'a pas rendu un `FormResult`. Le joueur voit un refus générique. |
| `callRefused` | Un appel que le SDK a fait pour toi a été refusé : une confirmation, la réponse d'un formulaire, ou une entrée radiale enregistrée de nouveau. |
| `invalidCallResult` | La réponse du kit à un appel n'a pas pu être lue. |
| `handlerFailed` | Lua seulement. Un gestionnaire a levé une erreur : le SDK l'a attrapée et les réponses suivantes tournent toujours. |
| `refused` | Lua seulement. Un appel que tu as fait a été refusé : la ligne donne l'appel, puis le chemin et le code de chaque erreur (`[omk_ui sdk] refused openPanel: ...`). |

### Un seul SDK par ressource

Si une ressource charge les deux SDK, tous deux enregistrent `omk_ui_reply`, et le dernier gagne : l'autre ne reçoit jamais de réponse, donc ses gestionnaires ne tournent jamais et rien n'explique pourquoi. Garde un seul SDK dans une ressource. Deux ressources peuvent utiliser des SDK différents sans problème.

Une ligne `forgedCall` veut dire qu'une autre ressource a tenté d'appeler l'export de ton SDK, `omk_ui:ready` ou `onResourceStop` comme si elle était le kit : l'appel est ignoré, et écrit une fois par minute au plus.

## Tester ta propre ressource

Les deux exemples ont de faux kits pour que ton code se teste sans le jeu. Ils vérifient ce que tu envoies, comme le kit (celui de TypeScript avec les schémas du kit lui-même ; celui de Lua avec `test/support/contract_check.lua`), et laissent un test jouer ce que le kit renvoie : une sélection, un envoi de formulaire, une fermeture. Ils ne décident pas d'un refus eux-mêmes (`Occupied` dépend de ce qui est à l'écran) : tu dis au faux quel refus répondre, `result_by_call_name` en Lua et `resultByCallName` en TypeScript, et tu testes ce que fait ton code. Les refus d'un vrai kit sont à lire à l'étape 12.

Lua : un spec pour ta ressource demande cinq fichiers, avec cette organisation. Lance `busted` depuis le dossier du projet : `require('test.support.fivem_fake')` trouve les fichiers à partir de là, donc garde ces chemins.

```console
my_project/
  my_resource/fxmanifest.lua
  my_resource/client/my_menu.lua
  test/support/fake_omk_ui.lua
  test/support/contract_check.lua
  test/support/fivem_fake.lua
  test/my_resource/helpers.lua
  test/my_resource/my_menu_spec.lua
```

Copie `fake_omk_ui.lua`, `contract_check.lua` et `fivem_fake.lua` de `test/support/` des exemples dans `test/support/` de ton projet. Les trois restent ensemble : `fake_omk_ui.lua` requiert `test.support.contract_check`. Ils n'ont besoin d'aucune autre bibliothèque. Le faux monde remplace les fonctions de FiveM (`CreateThread`, `Citizen.Await`, évènements réseau) par un ordonnanceur que tu fais avancer à la main avec `world.run_threads()`.

Copie ensuite `test/omk_example_lua/helpers.lua` des exemples vers `test/my_resource/helpers.lua`. Il crée le faux monde et le faux `OmkUi`, met `OmkUi` là où `'@omk_ui/lib/client.lua'` le mettrait, et charge tes fichiers :

```lua
-- Shared setup for the specs: a fake FiveM world with the example loaded.
local fivem_fake = require('test.support.fivem_fake')
local fake_omk_ui = require('test.support.fake_omk_ui')

local helpers = {}

-- The element ids each screen agreed on with the TypeScript example; the
-- alignment test compares them to the ones in the source.
helpers.item_ids = {
  prompt_toggle = 'prompt',
  add = 'add',
  previous_page = 'previous-page',
  next_page = 'next-page',
  delete = 'delete',
  title = 'title',
}

-- Client side: the fake OmkUi takes the place of '@omk_ui/lib/client.lua'.
-- Returns the world, the OmkUi control (calls, simulated replies) and the
-- NotesExample table the scripts built.
function helpers.load_client()
  local world = fivem_fake.new_world()
  local OmkUi, control = fake_omk_ui.new(world)
  world.environment.OmkUi = OmkUi
  world.load_resource('client')
  world.forbid_new_globals()
  return world, control, world.environment.NotesExample
end

function helpers.load_server()
  local world = fivem_fake.new_world()
  world.load_resource('server')
  world.forbid_new_globals()
  return world, world.environment.NotesExample
end

-- Sends the server's answer to the last request the client made.
function helpers.reply_to_last_request(world, shared, result)
  local request = world.sent_to_server[#world.sent_to_server]
  world.receive_network_event(0, shared.event_names.reply, request.arguments[1], result)
end

function helpers.titles_of(notes)
  local titles = {}
  for _, note in ipairs(notes) do titles[#titles + 1] = note.title end
  return titles
end

function helpers.make_notes(count)
  local notes = {}
  for number = 1, count do notes[number] = { id = number, title = 'Note ' .. number } end
  return notes
end

-- Walks the real path: radial entry, request to the server, answer. Returns
-- the list panel the player sees.
function helpers.open_list(world, control, shared, notes)
  control.select_radial(shared.screen_ids.main)
  world.run_threads()
  helpers.reply_to_last_request(world, shared, { notes = notes })
  world.run_threads()
  return control.last_call('openMenu').arguments[1]
end

function helpers.item_ids_of(panel)
  local ids = {}
  for _, item in ipairs(panel.items) do ids[#ids + 1] = item.id end
  return ids
end

function helpers.find_item(panel, item_id)
  for _, item in ipairs(panel.items) do
    if item.id == item_id then return item end
  end
end

return helpers
```

Change trois choses pour ta ressource :

- Dans `load_client`, remplace `world.load_resource('client')` par un `world.load_file('my_resource/client/my_menu.lua')` pour chaque fichier client, dans l'ordre de ton manifeste. Le chemin part du dossier où tu lances busted. N'utilise pas `load_resource` : il lit le manifeste de l'exemple.
- Dans le `return` de `load_client`, retire `world.environment.NotesExample`. Après `world.forbid_new_globals()`, lire une globale qui n'existe pas lève une erreur. Si tes fichiers créent des globales exprès, retire aussi la ligne `forbid_new_globals` et rends ta propre table.
- Supprime ce que tu n'utilises pas : `load_server`, `item_ids`, `titles_of`, `make_notes`, `open_list`, `item_ids_of` et `find_item`. Garde `reply_to_last_request` seulement si ton client interroge un serveur (il demande une table `shared` avec `event_names.reply`).

Le faux `OmkUi` enregistre chaque appel et le vérifie comme le ferait le kit : un appel que le kit refuserait lève une erreur dans ton test. La table `control` que rend `load_client` lit les appels et joue ce que le kit renvoie :

| `control` | Ce qu'elle fait |
|---|---|
| `calls_named(name)` | Les appels à `OmkUi.<name>` jusqu'ici, dans l'ordre. Chacun est `{ name = ..., arguments = ... }` : `call.arguments[1]` est le premier argument. |
| `last_call(name)` | Le dernier de ces appels, ou `nil`. |
| `clear_calls()` | Oublie les appels faits jusqu'ici. |
| `select_radial(entryId, childId)` | Le joueur choisit ton entrée radiale : lance le `onSelect` donné à `addRadialEntry`. `childId` est facultatif. |
| `select(panelId, itemId)` | Le joueur choisit une ligne : lance le `onSelect` du panneau. |
| `change(panelId, itemId, value)` | Le joueur change un interrupteur, un choix ou un champ de texte : lance `onChange`. |
| `submit(panelId, values)` | Le joueur envoie un formulaire : lance `onSubmit(values)`. Rend une table ; son champ `result` porte le `FormResult` une fois le thread passé. |
| `close(panelId, reason)` | Le kit ferme le panneau : lance `onClose(reason)` (une `CloseReason`), puis oublie les gestionnaires du panneau. |
| `complete_prompt(promptId)` | Le joueur maintient l'invite assez longtemps : lance `onComplete`. |
| `confirm_answer` | La réponse que rend `OmkUi.confirm`. Elle vaut `false` au départ : écris `control.confirm_answer = true` avant l'appel que tu testes. |
| `version_answer` | La table que rend `OmkUi.version()`. |
| `result_by_call_name` | Pour un nom comme `openMenu`, le `CallResult` que rend chaque appel suivant de ce nom, au lieu de `{ status = 'done' }`. Sert à tester ce que ton code fait d'un refus. |

Chaque simulation lance un thread, comme le vrai SDK le fait pour une réponse. Appelle `world.run_threads()` ensuite, puis lis les appels. Les identifiants que tu donnes (un panneau, une entrée, une invite) doivent être ceux que ton code a enregistrés : sinon le faux lève une erreur qui dit ce qui manque.

Voici `test/omk_example_lua/notes_radial_spec.lua`, le spec de l'exemple. Un spec pour ta ressource a la même forme : `load_client` dans `before_each`, `control.select_radial('my.menu')` puis `world.run_threads()`, puis un regard sur `control.last_call('openMenu').arguments[1]`, le panneau que ton code a ouvert. Son troisième test répond à une requête au serveur : garde-le seulement si tu en as un.

```lua
local helpers = require('test.omk_example_lua.helpers')

describe('notes_radial (registered by client/main.lua)', function()
  local world, control, shared, OmkUi

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
  end)

  it('registers one radial entry titled Notes when the resource starts', function()
    local calls = control.calls_named('addRadialEntry')

    assert.equal(1, #calls)
    assert.same({
      version = OmkUi.ContractVersion.V1,
      id = shared.screen_ids.main,
      label = 'Notes',
      description = 'Your notes',
      icon = OmkUi.IconName.List,
    }, calls[1].arguments[1])
  end)

  it('asks the server for the notes when the entry is selected', function()
    control.select_radial(shared.screen_ids.main)
    world.run_threads()

    assert.equal(shared.event_names.list_notes, world.sent_to_server[1].name)
  end)

  it('opens the list only once the server has answered', function()
    control.select_radial(shared.screen_ids.main)
    world.run_threads()
    assert.equal(0, #control.calls_named('openMenu'))

    helpers.reply_to_last_request(world, shared, { notes = {} })
    world.run_threads()

    assert.equal(shared.screen_ids.list, control.last_call('openMenu').arguments[1].id)
  end)
end)
```

L'image qui lance busted est construite depuis `tools/lua-test.Dockerfile`. Depuis le dossier de ton projet, avec `EXAMPLES` réglé sur le dossier où tu as cloné les exemples (`git clone https://github.com/openmemorykit/omk-examples`) :

```sh
docker build -q -t omk-lua-test -f "$EXAMPLES/tools/lua-test.Dockerfile" "$EXAMPLES/tools"
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":"$PWD":ro -w "$PWD" omk-lua-test busted --lpath='./?.lua' --pattern=_spec test
```

TypeScript : copie `test/support/fake-ui-client.ts` dans ton projet et installe `vitest`. `createFakeUiClient()` rend un client qui enregistre chaque appel (`callsNamed('addRadialEntry')`) et laisse un test jouer le kit : `selectRadial`, `select`, `change`, `submit`, `closeFromKit`, `completePrompt`. Pour tester un refus, écris `ui.resultByCallName.set('openMenu', refusedCall([{ path: 'panel', code: ContractErrorCode.Occupied }]))` : chaque appel suivant de ce nom rend ce résultat (`refusedCall` et `ContractErrorCode` viennent de `@openmemorykit/ui/contract`). `ui.versionAnswer` est ce que rend `ui.version()` : la réponse du kit par défaut, `null` pour un kit qui ne répond pas. Un test, `test/omk_example_ts/notes-radial.test.ts` :

```ts
import { IconName } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi } from 'vitest'
import { addNotesRadialEntry } from '../../src/omk_example_ts/client/notes-radial'
import { NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeUiClient } from '../support/fake-ui-client'

describe('notes radial entry', () => {
  it('adds one entry titled Notes', () => {
    const ui = createFakeUiClient()
    addNotesRadialEntry(ui, vi.fn())
    expect(ui.callsNamed('addRadialEntry')).toHaveLength(1)
    expect(ui.callsNamed('addRadialEntry')[0]?.args[0]).toEqual({ version: 1, id: NotesId.Main, label: 'Notes', description: 'Your notes', icon: IconName.List })
  })

  it('opens the list when the entry is chosen', () => {
    const ui = createFakeUiClient()
    const openList = vi.fn()
    addNotesRadialEntry(ui, openList)
    ui.selectRadial(NotesId.Main)
    expect(openList).toHaveBeenCalledTimes(1)
  })
})
```

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npx vitest run'
```

## Référence

Chaque fonction du SDK, en Lua et en TypeScript. Elles ont les mêmes noms.

### Points d'entrée

| Nom | Lua | TypeScript |
|---|---|---|
| `createUiClient` | Pas utilisé : la table existe dès que la ligne du manifeste est chargée. | `import { createUiClient } from '@openmemorykit/ui/sdk'`, puis `const ui = createUiClient()`. Rend le client. Un second appel rend le même client. |
| `OmkUi` | La table globale créée par `'@omk_ui/lib/client.lua'`, listé en premier dans `client_scripts`. Elle porte toutes les fonctions et tous les vocabulaires ci-dessous. | Pas utilisé. |
| `@omk_ui/lib/client.lua` | L'entrée du manifeste qui charge le SDK. | Pas utilisé. |

### Fonctions

| Fonction | Ce qu'elle fait | Rend | Gestionnaires |
|---|---|---|---|
| `openMenu(panel, handlers)` | Affiche un menu. En Lua : `OmkUi.openMenu(...)` ; en TypeScript : `ui.openMenu(...)`. | `CallResult` | `onSelect(itemId)`, `onChange(itemId, value)`, `onClose(reason)` |
| `pushMenu(panel, parentId, handlers)` | Affiche un menu par-dessus ton menu `parentId`. | `CallResult` | les mêmes |
| `openForm(panel, handlers)` | Affiche un formulaire. | `CallResult` | `onSubmit(values)` rend un `FormResult` (une promesse en TypeScript), `onClose(reason)` |
| `updatePanel(panel)` | Remplace le contenu d'un panneau ouvert de même id. | `CallResult` | aucun |
| `closePanel(panelId)` | Ferme un de tes panneaux, et ceux qui sont au-dessus. Ton `onClose` reçoit `ClosedByOwner`. | `CallResult` | aucun |
| `confirm(request)` | Pose une question oui ou non. | Lua : `boolean`, attend (dans un thread). TypeScript : `Promise<boolean>`. | aucun |
| `notify(notification)` | Affiche une notification. | `CallResult` | aucun |
| `addRadialEntry(entry, onSelect)` | Ajoute une entrée au menu radial. | `CallResult` | `onSelect(childId)` |
| `removeRadialEntry(entryId)` | Retire ton entrée radiale. | `CallResult` | aucun |
| `showPrompt(prompt, onComplete)` | Affiche une invite. | `CallResult` | `onComplete()`, à chaque fin de maintien |
| `hidePrompt(promptId)` | Cache ton invite. | `CallResult` | aucun |
| `version()` | Demande ses versions au kit. | `{ kit, contract }`, ou `nil` / `null` quand le kit ne répond pas. `contract` est la liste des versions du contrat que le kit connaît. | aucun |

### Sortes d'élément

| Sorte | Une ligne qui... | Champs principaux | Gestionnaire |
|---|---|---|---|
| `Action` | fait quelque chose quand on la choisit | `variant` (`Primary`, `Secondary`, `Danger`), `icon` | `onSelect` |
| `Link` | mène quelque part | `value` affichée à droite (facultative), `badge` (facultatif) | `onSelect` |
| `Info` | montre seulement une valeur | `value` | aucun |
| `Toggle` | est un interrupteur | `value` (booléen) | `onChange` |
| `Cycle` | est un choix parmi quelques options | `options`, `value` (l'id d'une option) | `onChange` |
| `Text` | est un champ de texte | `value`, `maxLength`, `placeholder`, `rules` | `onSubmit` (dans un formulaire), `onChange` (dans un menu) |
| `Section` | est un titre entre des lignes | `label` | aucun |

### Vocabulaires

Un vocabulaire est une liste fermée de valeurs. En Lua ce sont des tables d'`OmkUi` (`OmkUi.CloseReason.Back`) ; en TypeScript elles s'importent de `@openmemorykit/ui/contract` (`CloseReason.Back`), sauf `SdkWarningKind`, qui vient de `@openmemorykit/ui/sdk`.

| Vocabulaire | Membres | Sert à |
|---|---|---|
| `ActionVariant` | `Danger`, `Primary`, `Secondary` | l'aspect d'un élément `Action` |
| `BadgeTone` | `Error`, `Info`, `Neutral`, `Success`, `Warning` | la couleur d'un badge sur un élément `Link` ou `Info` |
| `CallStatus` | `Done`, `Refused` | le `status` d'un `CallResult` |
| `CloseReason` | `Back`, `CloseAll`, `ClosedByOwner`, `Discarded`, `KitStopped`, `RadialSelection` | l'argument de `onClose` |
| `ContractErrorCode` | `AlreadyOpen`, `BadIdentifier`, `DuplicateId`, `FunctionNotAllowed`, `Missing`, `NotOwner`, `Occupied`, `OpenBlocked`, `OutOfRange`, `QuotaExceeded`, `RadialFull`, `RateLimited`, `SparseList`, `StackFull`, `TooLarge`, `TooLong`, `TooMany`, `UnknownPanel`, `UnknownValue`, `UnsupportedVersion`, `WrongType` | le `code` d'un refus (les valeurs sont les noms avec une minuscule au début : `occupied`) |
| `ContractVersion` | `V1` | la `version` de chaque panneau, notification, entrée, confirmation et invite |
| `FormOutcome` | `Accepted`, `Rejected` | l'`outcome` d'un `FormResult` |
| `IconName` | `Check`, `Close`, `Info`, `List`, `Plus`, `Power`, `Settings`, `Shield`, `Trash`, `User`, `Users`, `Warning` | l'`icon` d'un élément ou d'une entrée |
| `ItemKind` | `Action`, `Cycle`, `Info`, `Link`, `Section`, `Text`, `Toggle` | le `kind` d'un élément |
| `NotificationTone` | `Error`, `Info`, `Success`, `Warning` | le `tone` d'une notification |
| `OpenBlocker` | `Cooldown`, `NoRadialEntry`, `OtherNuiFocus`, `PauseMenu`, `Reserved`, `ScreenFaded`, `VehicleMoving` | le `detail` d'un refus `OpenBlocked` |
| `PanelKind` | `Form`, `Menu` | le `kind` d'un panneau |
| `PromptMode` | `Hold`, `Press` | le `mode` d'une invite |
| `ReplyKind` | `ConfirmAnswered`, `FormSubmitted`, `ItemSelected`, `PanelClosed`, `PromptCompleted`, `RadialSelected`, `ValueChanged` | les sortes de réponse que le kit envoie ; avec le SDK, tu ne les traites pas toi-même |
| `RuleKind` | `Format`, `MinLength`, `Required` | le `kind` d'une règle sur un élément `Text` |
| `SdkWarningKind` | `CallRefused`, `InvalidCallResult`, `InvalidReply`, `SubmitFailed`, `UnknownTarget` | les genres d'avertissement du SDK (étape 12) |
| `TextFormat` | `Digits`, `Hex`, `PlayerIdentifier`, `Slug` | le `format` d'une règle `Format` |

## Pour aller plus loin

- [La spécification](https://github.com/openmemorykit/omk/blob/main/docs/specs/2026-11-25-kit-nui-design.md) : le contrat complet (4.2), les vérifications (4.4), l'API (4.5) et le SDK (4.6), les touches (5), les commandes console (7.3).
- [`omk_ui`](https://github.com/openmemorykit/omk_ui#readme) : installation, réglages, commandes console et SDK Lua.
- [`omk-ui-sdk`](https://github.com/openmemorykit/omk-ui-sdk#readme) : le contrat, la validation et le SDK TypeScript.

Quand ta ressource dépasse ces exemples à plat, lis [`omk_access`](https://github.com/openmemorykit/omk_access), la ressource de liste blanche et de file d'OMK. C'est l'exemple de référence d'une ressource de taille réelle, écrite en couches : les règles dans un dossier, les cas d'usage dans un autre, les adaptateurs vers FiveM et vers le kit dans un troisième, et un fichier qui les relie.
