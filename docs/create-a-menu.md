# Create a menu from scratch

[Version française](creer-un-menu.md)

This guide takes you from an empty folder to a working menu on a FiveM server, with the OMK UI kit (`omk_ui`). You build a small "Notes" menu: each player has a list of notes that they can open, add to and delete from. The code is written twice, in Lua and in TypeScript. Each step shows the Lua code first, then the TypeScript code. Follow the language you use; the other one is there to compare.

Every piece of code in this guide is copied from a file of this repository (`omk_example_lua/` and `src/omk_example_ts/`). The repository is at `https://github.com/openmemorykit/omk-examples`. If something does not work, compare your file with the one in the repository.

## What you build

- An entry called "Notes" in the radial menu (the wheel that opens with F1).
- A list of the player's notes, ten per page, with a switch that shows or hides a prompt.
- An "Add a note" form. The server checks the title again and can refuse it.
- A sub-menu for one note, with a "Delete" action that asks for confirmation.
- Notifications, and a "Hold [E]: count notes" prompt that stays on screen when the menu is closed.

The notes are kept in the server's memory. They are lost when the resource restarts: this is on purpose, to keep the example short.

## Words used in this guide

- **Kit**: the `omk_ui` resource. It draws the interface and reads the player's keys. Your resource does not draw anything: it asks the kit to show things.
- **Panel**: one screen drawn by the kit. There are two kinds: a **menu** (a list of lines) and a **form** (lines the player fills in, with a submit button). Each panel has an **id**.
- **Id**: a name made of lowercase letters, digits and the characters `.`, `_`, `:` and `-`. It starts with a letter or a digit and has 64 characters at most. It is written in a variable called `panelId` when it names a panel. The examples use a dot: `notes.list`.
- **Item**: one line of a panel (an action, a link, a switch, a text field...).
- **Radial menu**: the wheel opened with F1 (on a gamepad, by holding View). Each resource can add up to two entries.
- **Prompt**: a small "Hold [E]" indication shown at the bottom of the screen while the player is moving freely.
- **Mode `Idle`**: nothing of the kit is open, the player moves normally. Prompts are shown in this mode.
- **Contract**: the exact shape of the data you give to the kit (a panel, an item, a notification...). The kit checks it and refuses what does not fit.
- **`CallResult`**: what every call to the kit returns, right away. Either `{ status = 'done' }`, or `{ status = 'refused', errors = { ... } }`. **Refused** means the kit did nothing; each error has a `path` (where), a `code` (why) and sometimes a `detail`.
- **Reply**: a message the kit sends back to your resource when the player does something (selects a line, submits a form, closes a panel...). The SDK turns replies into calls of your **handlers**.
- **Handler**: a function you give to the kit: `onSelect`, `onChange`, `onSubmit`, `onClose`, `onComplete`.
- **SDK**: a small library loaded by your resource, so that you call functions (`OmkUi.openMenu`, `ui.openMenu`) instead of kit exports and replies by hand.

For the complete contract, read [the specification](https://github.com/openmemorykit/omk/blob/main/docs/specs/2026-11-25-kit-nui-design.md) (in French): sections 4.2 (types), 4.4 (checks), 4.5 (public API) and 4.6 (SDK).

## The differences between Lua and TypeScript

| | Lua | TypeScript |
|---|---|---|
| Loading the SDK | The manifest loads `'@omk_ui/lib/client.lua'` before your files. It creates one global table, `OmkUi`. | You write `createUiClient()` in your client code. The SDK is bundled into your script. Every call returns the same client. |
| The form answer | `onSubmit(values)` returns the `FormResult` directly. It runs in its own thread, so it can wait for the server. | `onSubmit(values)` returns a promise of the `FormResult`. |
| Confirmation | `OmkUi.confirm(request)` waits for the answer and returns a boolean. It works only inside a thread. | `ui.confirm(request)` returns a `Promise<boolean>`. |
| Text length | Counted by `utf8.len`. | Counted by `length`. |
| Global names | The only global created by the SDK is `OmkUi`. The example creates only `NotesExample`. | Modules: no global name. |

About the text length: the kit counts text in UTF-16 units, as JavaScript does. `utf8.len` counts code points. They differ for characters outside the basic plane, such as most emoji: one emoji is 2 units for the kit and 1 for `utf8.len`. A title of one emoji and one letter passes the kit's rule "at least 3 characters" (2 + 1 units), but the Lua server counts 2 and refuses it. The server's answer wins, and the example shows the server's message under the field. The other way round, 40 emoji pass the Lua server (40 code points) but count 80 units for the kit, more than the 64 that the label of a list line can hold: the kit then refuses the list of that player. Only a forged request can send this, because the form stops at 40 units. The spec `accepts 40 emoji` in `notes_store_spec.lua` keeps this difference on purpose.

**One SDK per resource.** Never load the Lua SDK and the TypeScript SDK in the same resource: both register the `omk_ui_reply` export (the one the kit calls to send replies), and the last one silently wins.

## Files of the example, by step

| Step | Lua (`omk_example_lua/`) | TypeScript (`src/omk_example_ts/`) |
|---|---|---|
| 2 | `fxmanifest.lua`, `shared/notes_shared.lua` | `fxmanifest.lua` (in `omk_example_ts/`), `shared/notes-shared.ts`, `package.json`, `tools/build.mjs` |
| 3 | `client/notes_radial.lua` | `client/notes-radial.ts` |
| 4 | `client/notes_server_link.lua`, `server/notes_store.lua`, `server/main.lua`, `client/notes_list.lua` | `client/notes-server-link.ts`, `server/notes-store.ts`, `server/main.ts`, `client/notes-list.ts` |
| 5 | `client/note_detail.lua` | `client/note-detail.ts` |
| 6 | `client/notes_form.lua` | `client/notes-form.ts` |
| 8 | `client/notes_notify.lua` | `client/notes-notify.ts` |
| 9 | `client/notes_prompt.lua`, `client/main.lua` | `client/notes-prompt.ts`, `client/main.ts` |

The files call each other, so the resource starts working only when all of them exist, at the end of step 9. Create the files as you read, and start the resource at the end of step 9. Check each file as soon as you write it: the end of step 2 gives the command. Steps 10 to 12 explain behaviour that is already in the code.

## Step 1: Install `omk_ui`

1. Download `omk_ui-<version>.zip` from the [releases of `omk_ui`](https://github.com/openmemorykit/omk_ui/releases). Take version 0.4.0 or later: it is the first one that ships the Lua SDK (`lib/client.lua`).
2. Unzip it into the `resources/` folder of your server. You get one `omk_ui/` folder. Keep this name: it is the name of the resource.
3. Add `ensure omk_ui` to your `server.cfg`, above the lines that start your own resources. To read the kit's messages in English, add `setr omk_ui_locale en`.
4. To use the console commands in game, add `add_ace group.admin omk_ui.admin allow`. From the server console they work without it.
5. Start the server and run `omk_ui version` in the server console. It prints the version of the kit, of the contract (the data format) and of the server artifact.

The [README of `omk_ui`](https://github.com/openmemorykit/omk_ui#readme) has the full installation notes (minimum server artifact, updates, settings).

## Step 2: Create the resource

In Lua, create a folder in `resources/`. The examples use the name `omk_example_lua` for Lua and `omk_example_ts` for TypeScript. If you choose another name, change `resource_name` (Lua) or `RESOURCE_NAME` (TypeScript) in the shared file below: it only builds the names of the network events between your client and your server, so they must be unique among your resources.

**TypeScript**: the npm project is not the resource. Create the project outside `resources/` (for example `~/projects/omk_example_ts_project/`). Inside the project, the `omk_example_ts/` folder (the manifest and `dist/`) is the resource: after each build, copy it into `resources/` (or make a symbolic link). If you create the whole project in `resources/omk_example_ts/`, the build writes `resources/omk_example_ts/omk_example_ts/dist/` and FiveM does not find your resource.

The manifest (`fxmanifest.lua`) tells FiveM what your resource is made of. Two lines matter for OMK:

- `dependency 'omk_ui'` makes FiveM start the kit before your resource, and refuse to start yours without it.
- The kit's SDK file is loaded from the kit itself (Lua) or bundled (TypeScript).

### Lua

`omk_example_lua/fxmanifest.lua`:

```lua
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'omk_example_lua'
description 'OMK example: a notes menu written in Lua with the omk_ui SDK'
version '0.1.1'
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

`'@omk_ui/lib/client.lua'` is the first client script: the `@omk_ui/` prefix means "a file of the resource `omk_ui`". It defines the `OmkUi` table before any of your files runs. Your files are listed one by one, in the order they must load: each file reads the tables that the previous ones created, so the order matters. Do not write `client/*.lua`: FiveM loads wildcard matches in alphabetical order, and `note_detail.lua` would load before `notes_notify.lua`, which it needs.

The shared file runs on both sides (`shared_script`). It creates the only global table of the example, `NotesExample`, and holds the ids, the event names and the limits that the client and the server both use.

`omk_example_lua/shared/notes_shared.lua`:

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

A TypeScript resource is a small npm project. The SDK is a dependency, installed from a Git tag (it is not published on npm). This is the layout of the example's project, with the names of the example. The project folder is not the resource: the resource is its `omk_example_ts/` folder.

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

Create `package.json`. The three blocks below are extracts of the example's `package.json`. The first and the third go at the root of the JSON object, the second goes inside its `"scripts"` object. Also write a `"name"`, a `"version"` and `"private": true`, and separate the parts with commas. The whole file is `package.json` in this repository; it also has scripts for the example's own checks, which you do not need. To build and type-check a client-only resource, the smallest set of dev dependencies is `@citizenfx/client`, `esbuild` and `typescript` (add `@citizenfx/server` for a server side, and `vitest` to run tests); the other ones are for the example's own linting and coverage.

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

`omk_example_ts/fxmanifest.lua` lists the two scripts that the build writes into `dist/`:

```lua
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'omk_example_ts'
description 'OMK example: a notes menu written in TypeScript with the omk_ui SDK'
version '0.1.1'
repository 'https://github.com/openmemorykit/omk-examples'
license 'MIT'

dependency 'omk_ui'

client_script 'dist/client.js'
server_script 'dist/server.js'
```

The build uses esbuild with settings that FiveM needs. `tools/build.mjs` holds them:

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

- `format: 'iife'`: a FiveM script is not an ES module. The code is wrapped in a function that runs at once. Do not use `cjs`: the minified names collide with names the game defines.
- `platform: 'neutral'` for the client and `'node'` for the server: the client script runs in the game's own JavaScript engine, not in Node.
- `target: 'es2020'`: the oldest JavaScript that all the game's engines run.
- Any warning from esbuild fails the build, so that a problem is not hidden in the output.

If you chose another resource name, change the folder names in `DIST_FOLDER` and in `SIDES`. If your resource has no server side, keep only the first line of `SIDES` (the client one), leave the `server_script` line out of the manifest, and skip `tsconfig.server.json` below.

`tools/build.mjs` imports a small helper that tells whether the file is run directly (`tools/main-module.mjs`). Copy it as it is:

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

esbuild does not check types, so add three files for that. `tsconfig.base.json` holds the settings that the two others share:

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

`tsconfig.client.json` checks the client files and the shared ones:

```json
{
  "extends": "./tsconfig.base.json",
  "compilerOptions": { "types": ["@citizenfx/client"] },
  "include": ["src/omk_example_ts/client", "src/omk_example_ts/shared"]
}
```

`tsconfig.server.json` does the same for the server files (skip it if you have no server side):

```json
{
  "extends": "./tsconfig.base.json",
  "compilerOptions": { "types": ["@citizenfx/server"] },
  "include": ["src/omk_example_ts/server", "src/omk_example_ts/shared"]
}
```

The shared file holds the ids, event names and limits, and the types of the server's answers. The client and the server bundles both import it.

`src/omk_example_ts/shared/notes-shared.ts`:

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

Run these commands in your project folder. Node does not need to be installed on your machine: Docker runs it. The image `node:22` has `git`, which npm needs to fetch the SDK. The first time, `install` writes `package-lock.json`; keep that file, and use `ci` afterwards. Run the build when all the files that your `main.ts` imports exist: for the example, at the end of step 9; for a menu of your own, as soon as your files are written.

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 install'
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npm run build'
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx tsc --noEmit -p tsconfig.client.json'
```

The first command installs, the second installs from the lock file and builds `omk_example_ts/dist/client.js` and `server.js`, the third type-checks the client.

`install` prints warnings: `gitignore-fallback`, and `install-scripts` about `esbuild` (a script that npm does not run unless you allow it). They are normal. The build works without that script, and you have nothing to approve.

### Check as you go

Do not wait for the end of step 9 to run something: after each file you write, run the check of your language. In Lua, the syntax check reads every `.lua` file of the folder, so it covers the files written so far. It runs in Docker, as root inside the container, because it installs the Lua package; it only reads your files. Replace `omk_example_lua` with the name of your folder.

```sh
docker run --rm -v "$PWD":/w:ro -w /w node:22-alpine sh -c 'apk add --no-cache lua5.4 > /dev/null && find omk_example_lua -name "*.lua" -print0 | xargs -0 -n1 luac5.4 -p'
```

In TypeScript, the build and the type check (the second and third commands above) have to wait for the end of step 9: the files import each other, so `tsc` reports the files of the next steps as missing until they all exist. The Lua check prints nothing when the files are correct.

## Step 3: Add an entry to the radial menu

The radial menu is the entry point of every OMK menu: the player opens it with F1 (on a gamepad, by holding View) and picks an entry. A resource adds its entries with `addRadialEntry(entry, onSelect)`.

An entry has a `version` (always the contract version, `V1`), an `id`, a `label` (the title shown), a `description` and an `icon` chosen in a fixed list (`IconName`, see the reference). The handler `onSelect(childId)` runs when the player picks the entry. A radial entry can have child entries; this one has none, so `childId` is absent (`nil` in Lua, `undefined` in TypeScript).

A resource can add 2 entries. A wheel holds 8 in total, shared by all resources: beyond that the call is refused (`RadialFull`). When the player picks an entry, the kit first closes everything that is open. Then it waits up to one second, with nothing on screen, for your resource to open something. So answer quickly: open a panel at once, even with little data, and fill it later with `updatePanel` (step 10).

The SDK keeps the entry. Your resource declares the dependency (step 2), so it stops with the kit: after a restart of `omk_ui`, type `ensure <your resource>` and the entry is back (step 11). A resource without the dependency keeps running, and the SDK registers the entry again by itself.

Lua, `omk_example_lua/client/notes_radial.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-radial.ts`:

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

In TypeScript, a menu in a single file does not need the wiring of step 9: `import { createUiClient } from '@openmemorykit/ui/sdk'`, then `const ui = createUiClient()`, and call `ui.addRadialEntry(...)` and `ui.openMenu(...)` yourself. The types and vocabularies (`ContractVersion`, `PanelKind`, `ItemKind`, `MenuPanel`...) come from `@openmemorykit/ui/contract`, as in the block above; `UiClient`, the type of `ui`, comes from `@openmemorykit/ui/sdk/core`.

`openList` is the function that opens the list (step 4). The wrapper `function() open_list() end` (`() => openList()`) drops the `childId`, which the list does not need.

## Step 4: Open the list

The list needs data, and the data lives on the server. So there are two parts: a way to ask the server, and the list.

### 4.1: Ask the server

The client sends a network event with a request number, and waits for the server's answer with the same number. If nothing valid comes in 5 seconds, the link gives up and returns `nil` (`undefined` in TypeScript), and the screen tells the player. This part is plain FiveM code, with nothing specific to OMK. In Lua, `request` waits for the answer, so it must run inside a thread: the handlers of the SDK all do. The link also checks the shape of what it receives, because a network message can contain anything.

Lua, `omk_example_lua/client/notes_server_link.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-server-link.ts`:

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

On the server, the store keeps each player's notes, and `main` answers the three events. The player is always `source` (the player that sent the event, given by FiveM), never a value in the message: a player must not be able to read or change another player's notes.

Lua, `omk_example_lua/server/notes_store.lua`:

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

Lua, `omk_example_lua/server/main.lua`:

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

TypeScript, `src/omk_example_ts/server/notes-store.ts`:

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

TypeScript, `src/omk_example_ts/server/main.ts`:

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

### 4.2: Show the list

`openMenu(panel, handlers)` asks the kit to show a menu. It returns a `CallResult` at once. If the result is `done`, the panel is on screen, and what the player does comes back through the handlers:

- `onSelect(itemId)`: the player chose an action line or a link line. `itemId` is the `id` of the item.
- `onChange(itemId, value)`: the player changed a switch (`value` is `true` or `false`), a choice list or a text field.
- `onClose(reason)`: the panel is gone. `reason` says why (`CloseReason`: `Back` when the player went back, `CloseAll` when they closed everything, `ClosedByOwner` when your resource closed it, `RadialSelection` when the player picked a radial entry, `Discarded` when the kit dropped it, `KitStopped` when the kit stopped).

All handlers are optional. A panel needs `version`, `kind`, `id`, `title` and `items`. Every item has a `kind` and an `id` that is unique inside the panel, and a `label`. The list uses three kinds of item: a `Toggle` (a switch, with a `value` that is `true` or `false`), an `Action` (a button, with a `variant` that sets its look) and `Link` lines (a label with a `value` on the right, here the note's number; the `value` is optional). A link leads somewhere: it is what the player chooses to open a note. Choosing a line does not close the panel: to close it, call `closePanel(panelId)` in `onSelect`, as step 7 does.

Field values are text or `true`/`false`. The Lua SDK's own check lets a number through (NaN excepted), but the contract refuses it, so never rely on a number as a field value. Lengths differ a little too: in Lua the SDK counts a text in characters (code points), the kit in UTF-16 units, so a text of 500 emojis passes in Lua and is then refused by the kit (`callRefused`).

The functions that build the panel only read data and return a table, so the panel is easy to test. The notes and the current page are kept in one value, `view`, which is replaced as a whole.

Lua, `omk_example_lua/client/notes_list.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-list.ts`:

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

Read the code from the bottom. `open` asks the server, stores the answer in `view`, then calls `reopen`, which calls `openMenu`. `select_item` (`select`) runs for each `onSelect`: an id of the "Add" action, of a page link, or of a note. `change_item` (`changeItem`) runs for `onChange` and reacts only to the prompt switch. The example asks the server before it opens the list, because the answer usually comes back well within the second the kit waits. If your data can be slow, open the panel at once with what you have, then call `updatePanel` when the answer arrives (step 10).

The list calls files that you write in the next steps: the form (step 6), the detail (step 5) and the prompt (step 9).

## Step 5: Open a sub-menu

A sub-menu is a second panel that sits on top of the first. The player goes back to the list with the Back key. You open it with `pushMenu(panel, parentId, handlers)`. `parentId` is the id of your panel that must be on top of the stack right now (here, the list). If it is not, the kit refuses with `NotOwner`. If the panel's id is already open, it refuses with `AlreadyOpen`.

The sub-menu here shows the note's title and a single "Delete" action. The `danger` variant makes the button red.

Lua, `omk_example_lua/client/note_detail.lua`:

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

TypeScript, `src/omk_example_ts/client/note-detail.ts`:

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

Choosing "Delete" asks for a confirmation (step 7).

## Step 6: A form, with rules and the server's answer

A form is a panel of kind `Form`: its items are fields, and it has a `submitLabel` (the text of the submit button). You open it with `openForm(panel, handlers)`. The title field is a `Text` item, with a `maxLength` (the player cannot type more) and `rules`: `Required` and `MinLength` are checked by the kit in the page, before anything is sent to you. Another rule, `Format`, checks a shape such as `Digits` or `Slug` (see `TextFormat`).

When the player submits, `onSubmit(values)` runs. `values` is a table of the field values, indexed by the item id. You return a `FormResult`:

- `{ outcome = Accepted }`: the kit closes the form and your `onClose` receives `ClosedByOwner`. Add `keepOpen = true` to keep the form open.
- `{ outcome = Rejected, fieldErrors = { title = 'text' } }`: the form stays open and shows each text under its field. You can also give a `message` for the whole form.

While your function works, the form shows that it is waiting. The kit waits 10 seconds for the answer, and then lets the player try again. The example's link gives up after 5 seconds, so the player always sees an answer. If it gives up, the form shows "Server did not answer".

The rules in the page are for the player's comfort, not for security: anyone can send anything (section 3.8 of the specification describes the threat model). So the server checks everything again, and answers `Rejected` with a message when something is wrong. The lines below are the checks: the title must be a string of 3 to 40 characters, not already used, and the player must have fewer than 50 notes.

Lua, `omk_example_lua/client/notes_form.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-form.ts`:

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

The server's checks (the files from step 4), Lua:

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

TypeScript:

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

In the form, `onClose` brings the list back after a successful add: only `ClosedByOwner` (the close that follows an accepted form) does it. If the player pressed Back, the menu stays closed. The kit also sends `ClosedByOwner` after a reload of its page (step 11), which reopens the list too.

## Step 7: Ask for a confirmation

`confirm(request)` shows a question with two buttons and gives you the player's choice as a boolean. `danger = true` makes the confirm button red. The request has an `id`, a `title`, a `text`, a `confirmLabel` and an optional `cancelLabel`.

In Lua, `OmkUi.confirm` waits for the answer, so it must run inside a thread. The handlers of the SDK (`onSelect`, `onSubmit`...) already run in their own thread, so you can call `confirm` in them. At the top level of a script, wrap the call in `CreateThread`. Otherwise it fails with the message `OmkUi.confirm must run inside a thread (CreateThread)`. In TypeScript, `ui.confirm` returns a promise: use `await`.

`confirm` returns `false` when the player declines, but also when the kit refuses to show it (for example because another resource's panel is open: `Occupied`) or when the kit stops while the question is on screen. A resource can have one confirmation at a time.

These are the parts of the detail file that use it. Lua, `omk_example_lua/client/note_detail.lua`:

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

TypeScript, `src/omk_example_ts/client/note-detail.ts`:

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

After the server deleted the note, the code closes the sub-menu with `closePanel(panelId)`, refreshes the list (step 10) and shows a notification (step 8). If the note no longer exists, the server answers `deleted = false`, and the player is told "Note not found".

## Step 8: Show a notification

`notify(notification)` shows a short message in a corner of the screen. It needs a `version`, a `tone` (`Success`, `Info`, `Warning` or `Error`: it sets the colour) and a `title`. It can also have a `text`, a `durationMs` (2000 to 15000) and a `key`. A notification does not open a panel, so other resources' panels never refuse it. The kit accepts 5 notifications per second per resource.

The example keeps the call in one small file because several screens use it.

Lua, `omk_example_lua/client/notes_notify.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-notify.ts`:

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

## Step 9: A "Hold [E]" prompt

`showPrompt(prompt, onComplete)` shows a prompt at the bottom of the screen, in mode `Idle`: it is visible when the menu is closed, and the player keeps moving. The prompt has an `id`, a `label` and a `mode`: `Hold` (the player holds the key for 1.2 seconds by default; set `holdMs` between 500 and 5000 to change it) or `Press`. The key is E on a keyboard and right on the D-pad on a gamepad. Releasing early cancels. When the player holds long enough, `onComplete()` runs.

Only one prompt is visible at a time: the last one shown. A resource can have 4. `hidePrompt(promptId)` removes it.

`onComplete` runs each time the player completes the prompt, as long as the prompt is shown. Call `hidePrompt` to stop it. In the example, switching "Show prompt" off does this. The example keeps the switch on only when the kit accepted the prompt: if `showPrompt` is refused (`QuotaExceeded`, for example), the switch stays off.

Lua, `omk_example_lua/client/notes_prompt.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-prompt.ts`:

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

### Put it together and start

The last file wires everything. In Lua it only registers the entry, because the other files already added their tables to `NotesExample`; it is loaded last. In TypeScript it builds each part and gives it what it needs.

Lua, `omk_example_lua/client/main.lua`:

```lua
-- Loaded last: every other file has added its table to NotesExample.
NotesExample.notes_radial.add_notes_radial_entry(NotesExample.notes_list.open)
```

TypeScript, `src/omk_example_ts/client/main.ts`:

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

Check the syntax of the Lua files, or build the TypeScript project. The Lua check runs in Docker, as root inside the container, because it installs the Lua package; it only reads your files. Replace `omk_example_lua` with the name of your folder.

```sh
docker run --rm -v "$PWD":/w:ro -w /w node:22-alpine sh -c 'apk add --no-cache lua5.4 > /dev/null && find omk_example_lua -name "*.lua" -print0 | xargs -0 -n1 luac5.4 -p'
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/w -w /w node:22 sh -c 'npx -y npm@11.21.3 ci && npm run build'
```

In TypeScript, first copy the `omk_example_ts/` folder of your project into `resources/`, after the build, so that it holds `dist/`. Add `ensure omk_example_lua` (or `ensure omk_example_ts`) to `server.cfg`, after `ensure omk_ui`, and start the server. Then, in game:

1. Press F1 and pick "Notes". The list opens.
2. Pick "Add a note", type a title of at least 3 characters and submit. The list comes back with your note.
3. Pick the note, then "Delete", and confirm.
4. Switch "Show prompt" on, close the menu and hold E. A notification tells you how many notes you have. Hold E again: it counts again.

From the server console, `omk_ui owners <id>` (with the player's server id) lists what your resource holds in the kit: its radial entries, panels, prompts and confirmations, with the quotas.

```console
[omk_ui] omk_example_lua: radial entries 1/2 · panels 0 · prompts 1/4 · confirmations 0/1
```

## Step 10: A long list, page by page

A panel can hold 1000 items, but a long list is hard to use. The examples show ten notes per page. The kit has nothing special for pages: it is a use of `Link` items and of `updatePanel(panel)`.

- The panel always has the same `id`. A "Previous page" or "Next page" link is added when needed, with a `value` such as `2/5`. The `subtitle` shows "Page 2 of 5, 42 notes".
- When the player picks a page link, `onSelect` receives its id. The code sets the new page and calls `updatePanel` with the new panel. The kit replaces the content and keeps the focus on the line with the same id, so the player can press Next again and again.
- After an add or a delete, the same function refreshes the list. If the last page disappeared, the code goes back to the last page that still exists.

`updatePanel` returns `UnknownPanel` when the panel is not open any more (the player closed it while you were working). Ignore it, or reopen the panel if the player should see it.

Lua, `omk_example_lua/client/notes_list.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-list.ts`:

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

## Step 11: When `omk_ui` restarts or your resource stops

Three cases are possible: a resource with `dependency 'omk_ui'`, a resource without it, and a reload of the kit's page. Here is what the kit and the SDK do, and what you must do.

### A resource that follows this guide

Step 2 asks for `dependency 'omk_ui'`. With it, FiveM stops your resource before the kit when you run `stop omk_ui`, `restart omk_ui` or `ensure omk_ui`, and it does not start your resource again. The server console shows `Stopping resource <your resource>`, then `Stopping resource omk_ui`, then `Started resource omk_ui` alone.

| Event | Kit | SDK | Your resource |
|---|---|---|---|
| `omk_ui` stops or restarts | Your resource is already stopped, so the kit removes everything it held: radial entries, panels, confirmations and prompts. The panels close. | It is stopped with your resource. | Your `onClose` is not called. After a `restart omk_ui`, type `ensure <your resource>` in the server console. A server restart also works, because FiveM then starts the resources in the order of their dependencies. |
| Your resource stops | The kit removes everything your resource held. If no panel is left, the game gets the focus back. | It is stopped with your resource. | Your `onClose` is not called. |

The radial entry comes back when your resource starts again, not before.

### A resource without the dependency

If a resource does not declare `dependency 'omk_ui'`, FiveM leaves it running when the kit stops. Then the SDK and the kit do the following.

| Event | Kit | SDK | Your resource |
|---|---|---|---|
| `omk_ui` stops (`stop omk_ui`, `restart omk_ui`) | Everything on screen is gone. | Each waiting `confirm` returns `false`. Each open panel's `onClose` receives `KitStopped`. The panels, prompts and handlers are forgotten. | Nothing is reopened for you. Open your panels again when the player asks. |
| `omk_ui` is back | It triggers the event `omk_ui:ready`, once, after its page is loaded. | It registers your radial entries again. | Prompts are not registered again: show them again. |

### A reload of the kit's page

A reload of the kit's page (after an error, for example) is not a restart of the kit. The panels that were open are closed, and your `onClose` receives `ClosedByOwner` for each of them. Nothing else changes.

### What the examples do

The examples declare the dependency, so they stop with the kit. No `onClose` is called. Start them again with `ensure`.

The code below also handles a resource without the dependency, where the kit stops alone. Then the list has no `onClose`, so nothing happens. The form's `onClose` brings the list back only for `ClosedByOwner`, so after `KitStopped` it does not reopen anything. A deletion that was waiting for its confirmation simply stops, because `confirm` returned `false`. The prompt is gone after the restart of `omk_ui`, but the example still remembers that it was shown: switch it off and on again in the list.

Lua, `omk_example_lua/client/notes_form.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-form.ts`:

```ts
const REASONS_THAT_REOPEN_THE_LIST: ReadonlySet<CloseReason> = new Set([CloseReason.ClosedByOwner])
```

```ts
      function showListAgain(reason: CloseReason): void {
        if (REASONS_THAT_REOPEN_THE_LIST.has(reason)) onClosed()
      }
```

Lua, `omk_example_lua/client/notes_prompt.lua`:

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

TypeScript, `src/omk_example_ts/client/notes-prompt.ts`:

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

When you restart *your own* resource, it runs from the top again and registers its entry again; the notes of the example are lost, because they only live in the server's memory.

## Step 12: Debug

### Commands

The `omk_ui` command works in the server console, and in game with the `omk_ui.admin` permission (step 1). `<id>` is the player's server id.

```console
omk_ui trace on <id>
omk_ui owners <id>
omk_ui debug <id>
omk_ui close <id>
```

- `omk_ui trace on <id>` turns the trace on for one player. The kit then writes what happens on that player's screen into the server console: the panels opened and closed, the refusals and the reasons for waiting, with the resource that caused them. Turn it off with `omk_ui trace off <id>`. `trace on all` covers only the players connected at that time.
- `omk_ui owners <id>` lists what each resource holds for this player, with the quotas. For example:

  ```console
  omk_example_lua: radial entries 1/2 · panels 0 · prompts 0/4 · confirmations 0/1
  ```

  Read `1/2` as "1 used out of 2 allowed". Panels show only a count.
- `omk_ui debug <id>` prints the whole state of the kit for this player: mode, the stack of panels, the radial entries, the prompt, the keys.
- `omk_ui close <id>` closes everything for this player, the radial menu included.

The README of `omk_ui` lists every command. Where to look for messages:

- Your resource's client console (F8 in game) shows the lines of the SDK, starting with `[omk_ui sdk]`, and the lines the kit prints when it refuses a call from your resource.
- The server console shows the trace, once it is on.

### Read a refusal

Every call returns a `CallResult`. In Lua, the SDK also prints a line for each refusal: `[omk_ui sdk] refused openPanel: ...` with the path and the code of each error. In TypeScript nothing is printed: read the result yourself (`result.status === CallStatus.Refused`, then `result.errors`). Opening a panel with `openMenu` or `openForm` is the `openPanel` export of the kit; `pushMenu` is `pushPanel`.

| Code | Cause | What the player sees | What your resource does |
|---|---|---|---|
| `Occupied` | You open a panel or a confirmation while another resource has a panel on screen, or a confirmation waiting. | Nothing from you. | Do not retry in a loop. Use `notify`, which is never refused for that reason, or wait for the player to ask again. |
| `OpenBlocked` | The kit does not want to open anything right now. The reason is in the error's `detail`, a value of `OpenBlocker` (below). | Nothing opens. | Wait for the player's next action. The reason may be temporary. |
| `QuotaExceeded` | Too many things at once: more than 2 radial entries, 4 prompts or 1 confirmation per resource. | The thing is not shown. | Remove what you no longer need (`removeRadialEntry`, `hidePrompt`) or wait for the answer to the pending confirmation. |
| `RateLimited` | Too many calls: more than 30 per second (60 in a burst), 5 notifications per second, or too much data. The `detail` says which one. | The call is lost. | Slow down. Group several changes into one `updatePanel`. |
| `NotOwner` | `pushMenu` when the panel on top is not yours, or is not the `parentId` you gave. | Nothing. | Open with `openMenu` instead, or check the `parentId`. |
| `AlreadyOpen` | `pushMenu` with the id of a panel that is already open. | Nothing. | Use `updatePanel`, or close the first one. |
| `UnknownPanel` | `updatePanel` on a panel that is not open. | Nothing. | Ignore it, or reopen. |
| `RadialFull` | The wheel already has 8 entries. The `detail` lists the resources that hold them. | The entry is missing. | Free an entry, or ask the server owner. |
| `StackFull` | 8 panels are already stacked. | Nothing. | Close one first. |
| `BadIdentifier`, `DuplicateId`, `TooLong`, `WrongType`, `Missing`, `UnknownValue`, `UnsupportedVersion`... | The data does not fit the contract. The `path` says where, for example `items.2.id`. The numbers start at 0, as in JavaScript, even in Lua: `items.0` is the first item. | Nothing opens. | Fix the data. The kit prints a line in the client console (F8), at most one per second. |

The kit does not print `QuotaExceeded` and `RateLimited` refusals by itself: read the result, or turn the trace on (it writes "Call limited").

`OpenBlocker` values (the `detail` of `OpenBlocked`):

| Reason | Cause | Wait? |
|---|---|---|
| `Cooldown` | The player has just closed the menu (Back at the root, or close everything). For 2 seconds, resources cannot open anything. The delay ends as soon as the player opens the radial menu again. | Yes |
| `PauseMenu` | The game's pause menu is open. | Yes |
| `ScreenFaded` | The screen is faded out. | Yes |
| `OtherNuiFocus` | Another resource holds the NUI focus (the mouse and keyboard of the page). | Until it gives it back |
| `VehicleMoving` | The player drives faster than `input.vehicleSpeedLimit` of `config.lua`. | Until the vehicle slows down |
| `Reserved` | The player has just picked a radial entry of another resource: for up to one second the screen is reserved for that resource. | Yes |
| `NoRadialEntry` | The player pressed F1 and no resource has a radial entry. You never get this one from a call: it only appears in the trace. | No (not returned to a resource) |

In Lua the printed line does not show the reason: it shows the path and the code, so for `OpenBlocked` you read `: openBlocked`. Read `result.errors[1].detail` for the reason, or turn the trace on: it prints "Opening refused" with the reason.

Two more cases:

- The kit is not started, or is too old: the export call fails. The SDK returns a refusal with the code `WrongType` and prints `[omk_ui sdk] invalidCallResult: callResult`. Check `ensure omk_ui` and the kit version (`omk_ui version`).
- A handler that raises an error. In Lua, the SDK catches it and prints `[omk_ui sdk] handlerFailed: ...`, and the next replies still run. In TypeScript, the error is a script error in your client console (F8).

### Warnings of the SDK

The SDK prints `[omk_ui sdk] <kind>: <detail>` (in English) when something is wrong, but never stops your resource.

| Kind | Meaning |
|---|---|
| `invalidReply` | The kit sent a reply the SDK could not read. It is ignored. |
| `unknownTarget` | A reply arrived for a handler that does not exist any more (a panel closed, a prompt that was hidden). It is ignored. |
| `submitFailed` | `onSubmit` failed or returned something that is not a `FormResult`. The player sees a generic refusal. |
| `callRefused` | A call the SDK made for you was refused: a confirmation, the answer to a form, or a radial entry registered again. |
| `invalidCallResult` | The kit's answer to a call could not be read. |
| `handlerFailed` | Lua only. A handler raised an error: the SDK caught it and the next replies still run. |
| `refused` | Lua only. A call you made was refused: the line gives the call, then the path and the code of each error (`[omk_ui sdk] refused openPanel: ...`). |

### One SDK per resource

If a resource loads both SDKs, both register `omk_ui_reply`, and the last one wins: the other one never receives a reply, so its handlers never run and nothing says why. Keep one SDK in a resource. Two resources can use different SDKs without trouble.

A line `forgedCall` means that another resource tried to call your SDK's export, `omk_ui:ready` or `onResourceStop` as if it were the kit: the call is ignored, and printed at most once a minute.

## Test your own resource

Both examples have fake kits so that your code can be tested without the game. They check what you send, like the kit does (the TypeScript one with the kit's own schemas; the Lua one with `test/support/contract_check.lua`), and let a test play what the kit sends back: a selection, a form submit, a close. They do not decide a refusal by themselves (`Occupied` depends on what is on screen): you tell the fake which refusal to answer, `result_by_call_name` in Lua and `resultByCallName` in TypeScript, and test what your code does with it. Read a real kit's refusals in step 12.

Lua: a spec for your resource needs five files, with this layout. Start `busted` from the project folder: `require('test.support.fivem_fake')` finds the files from there, so keep these paths.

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

Copy `fake_omk_ui.lua`, `contract_check.lua` and `fivem_fake.lua` from `test/support/` of the examples into `test/support/` of your project. The three stay together: `fake_omk_ui.lua` requires `test.support.contract_check`. They need no other library. The fake world replaces the FiveM functions (`CreateThread`, `Citizen.Await`, network events) with a scheduler that you run by hand with `world.run_threads()`.

Then copy `test/omk_example_lua/helpers.lua` of the examples to `test/my_resource/helpers.lua`. It creates the fake world and the fake `OmkUi`, puts `OmkUi` where `'@omk_ui/lib/client.lua'` would, and loads your files:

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

Change three things for your resource:

- In `load_client`, replace `world.load_resource('client')` with one `world.load_file('my_resource/client/my_menu.lua')` for each client file, in the order of your manifest. The path starts from the folder where you start busted. Do not use `load_resource`: it reads the manifest of the example.
- In the `return` of `load_client`, remove `world.environment.NotesExample`. After `world.forbid_new_globals()`, reading a global that does not exist raises an error. If your files create globals on purpose, remove the `forbid_new_globals` line too, and return your own table.
- Delete what you do not use: `load_server`, `item_ids`, `titles_of`, `make_notes`, `open_list`, `item_ids_of` and `find_item`. Keep `reply_to_last_request` only if your client asks a server (it needs a `shared` table with `event_names.reply`).

The fake `OmkUi` records every call and checks it as the kit would: a call that the kit would refuse raises an error in your test. The `control` table that `load_client` returns reads the calls and plays what the kit sends back:

| `control` | What it does |
|---|---|
| `calls_named(name)` | The calls to `OmkUi.<name>` so far, in order. Each one is `{ name = ..., arguments = ... }`: `call.arguments[1]` is the first argument. |
| `last_call(name)` | The last of these calls, or `nil`. |
| `clear_calls()` | Forgets the calls so far. |
| `select_radial(entryId, childId)` | The player picks your radial entry: runs the `onSelect` you gave to `addRadialEntry`. `childId` is optional. |
| `select(panelId, itemId)` | The player chooses a line: runs the `onSelect` of the panel. |
| `change(panelId, itemId, value)` | The player changes a switch, a choice or a text field: runs `onChange`. |
| `submit(panelId, values)` | The player submits a form: runs `onSubmit(values)`. It returns a table; its field `result` holds the `FormResult` once the thread has run. |
| `close(panelId, reason)` | The kit closes the panel: runs `onClose(reason)` (a `CloseReason`), then forgets the handlers of the panel. |
| `complete_prompt(promptId)` | The player holds the prompt long enough: runs `onComplete`. |
| `confirm_answer` | The answer that `OmkUi.confirm` returns. It starts as `false`: write `control.confirm_answer = true` before the call you test. |
| `version_answer` | The table that `OmkUi.version()` returns. |
| `result_by_call_name` | For a name such as `openMenu`, the `CallResult` that every later call of that name returns, instead of `{ status = 'done' }`. Use it to test what your code does with a refusal. |

Each simulation starts a thread, as the real SDK does for a reply. Call `world.run_threads()` after it, then read the calls. The ids you give (a panel, an entry, a prompt) must be the ones your code registered: if not, the fake raises an error that says what is missing.

Here is `test/omk_example_lua/notes_radial_spec.lua`, the spec of the example. A spec for your resource has the same shape: `load_client` in `before_each`, `control.select_radial('my.menu')` then `world.run_threads()`, then a look at `control.last_call('openMenu').arguments[1]`, the panel your code opened. Its third test answers a request to the server: keep it only if you have one.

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

The image that runs busted is built from `tools/lua-test.Dockerfile`. From your project folder, with `EXAMPLES` set to the folder where you cloned the examples (`git clone https://github.com/openmemorykit/omk-examples`):

```sh
docker build -q -t omk-lua-test -f "$EXAMPLES/tools/lua-test.Dockerfile" "$EXAMPLES/tools"
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":"$PWD":ro -w "$PWD" omk-lua-test busted --lpath='./?.lua' --pattern=_spec test
```

TypeScript: copy `test/support/fake-ui-client.ts` into your project and install `vitest`. `createFakeUiClient()` returns a client that records every call (`callsNamed('addRadialEntry')`) and lets a test play the kit: `selectRadial`, `select`, `change`, `submit`, `closeFromKit`, `completePrompt`. To test a refusal, write `ui.resultByCallName.set('openMenu', refusedCall([{ path: 'panel', code: ContractErrorCode.Occupied }]))`: every later call of that name returns this result (`refusedCall` and `ContractErrorCode` come from `@openmemorykit/ui/contract`). `ui.versionAnswer` is what `ui.version()` returns: the kit's answer by default, `null` for a kit that does not answer. A test, `test/omk_example_ts/notes-radial.test.ts`:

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

## Reference

Every function of the SDK, in Lua and in TypeScript. They have the same names.

### Entry points

| Name | Lua | TypeScript |
|---|---|---|
| `createUiClient` | Not used: the table exists once the manifest line is loaded. | `import { createUiClient } from '@openmemorykit/ui/sdk'`, then `const ui = createUiClient()`. Returns the client. Calling it again returns the same client. |
| `OmkUi` | The global table created by `'@omk_ui/lib/client.lua'`, listed first in `client_scripts`. It holds every function and every vocabulary below. | Not used. |
| `@omk_ui/lib/client.lua` | The manifest entry that loads the SDK. | Not used. |

### Functions

| Function | What it does | Returns | Handlers |
|---|---|---|---|
| `openMenu(panel, handlers)` | Shows a menu. In Lua: `OmkUi.openMenu(...)`; in TypeScript: `ui.openMenu(...)`. | `CallResult` | `onSelect(itemId)`, `onChange(itemId, value)`, `onClose(reason)` |
| `pushMenu(panel, parentId, handlers)` | Shows a menu on top of your menu `parentId`. | `CallResult` | the same |
| `openForm(panel, handlers)` | Shows a form. | `CallResult` | `onSubmit(values)` returns a `FormResult` (a promise in TypeScript), `onClose(reason)` |
| `updatePanel(panel)` | Replaces the content of an open panel with the same id. | `CallResult` | none |
| `closePanel(panelId)` | Closes a panel of yours, and the panels above it. Your `onClose` gets `ClosedByOwner`. | `CallResult` | none |
| `confirm(request)` | Asks a yes or no question. | Lua: `boolean`, waits (in a thread). TypeScript: `Promise<boolean>`. | none |
| `notify(notification)` | Shows a notification. | `CallResult` | none |
| `addRadialEntry(entry, onSelect)` | Adds an entry to the radial menu. | `CallResult` | `onSelect(childId)` |
| `removeRadialEntry(entryId)` | Removes your radial entry. | `CallResult` | none |
| `showPrompt(prompt, onComplete)` | Shows a prompt. | `CallResult` | `onComplete()`, at each completion |
| `hidePrompt(promptId)` | Hides your prompt. | `CallResult` | none |
| `version()` | Asks the kit for its versions. | `{ kit, contract }`, or `nil` / `null` when the kit does not answer. `contract` is a list of the contract versions the kit knows. | none |

### Item kinds

| Kind | A line that... | Main fields | Handler |
|---|---|---|---|
| `Action` | does something when chosen | `variant` (`Primary`, `Secondary`, `Danger`), `icon` | `onSelect` |
| `Link` | leads somewhere | `value` shown on the right (optional), `badge` (optional) | `onSelect` |
| `Info` | only shows a value | `value` | none |
| `Toggle` | is a switch | `value` (boolean) | `onChange` |
| `Cycle` | is a choice among a few options | `options`, `value` (an option id) | `onChange` |
| `Text` | is a text field | `value`, `maxLength`, `placeholder`, `rules` | `onSubmit` (in a form), `onChange` (in a menu) |
| `Section` | is a title between lines | `label` | none |

### Vocabularies

A vocabulary is a closed list of values. In Lua they are tables of `OmkUi` (`OmkUi.CloseReason.Back`); in TypeScript they are imported from `@openmemorykit/ui/contract` (`CloseReason.Back`), except `SdkWarningKind`, which comes from `@openmemorykit/ui/sdk`.

| Vocabulary | Members | Used for |
|---|---|---|
| `ActionVariant` | `Danger`, `Primary`, `Secondary` | the look of an `Action` item |
| `BadgeTone` | `Error`, `Info`, `Neutral`, `Success`, `Warning` | the colour of a badge on a `Link` or `Info` item |
| `CallStatus` | `Done`, `Refused` | the `status` of a `CallResult` |
| `CloseReason` | `Back`, `CloseAll`, `ClosedByOwner`, `Discarded`, `KitStopped`, `RadialSelection` | the argument of `onClose` |
| `ContractErrorCode` | `AlreadyOpen`, `BadIdentifier`, `DuplicateId`, `FunctionNotAllowed`, `Missing`, `NotOwner`, `Occupied`, `OpenBlocked`, `OutOfRange`, `QuotaExceeded`, `RadialFull`, `RateLimited`, `SparseList`, `StackFull`, `TooLarge`, `TooLong`, `TooMany`, `UnknownPanel`, `UnknownValue`, `UnsupportedVersion`, `WrongType` | the `code` of a refusal (the values are the names with a small first letter: `occupied`) |
| `ContractVersion` | `V1` | the `version` of every panel, notification, entry, confirmation and prompt |
| `FormOutcome` | `Accepted`, `Rejected` | the `outcome` of a `FormResult` |
| `IconName` | `Check`, `Close`, `Info`, `List`, `Plus`, `Power`, `Settings`, `Shield`, `Trash`, `User`, `Users`, `Warning` | the `icon` of an item or an entry |
| `ItemKind` | `Action`, `Cycle`, `Info`, `Link`, `Section`, `Text`, `Toggle` | the `kind` of an item |
| `NotificationTone` | `Error`, `Info`, `Success`, `Warning` | the `tone` of a notification |
| `OpenBlocker` | `Cooldown`, `NoRadialEntry`, `OtherNuiFocus`, `PauseMenu`, `Reserved`, `ScreenFaded`, `VehicleMoving` | the `detail` of an `OpenBlocked` refusal |
| `PanelKind` | `Form`, `Menu` | the `kind` of a panel |
| `PromptMode` | `Hold`, `Press` | the `mode` of a prompt |
| `ReplyKind` | `ConfirmAnswered`, `FormSubmitted`, `ItemSelected`, `PanelClosed`, `PromptCompleted`, `RadialSelected`, `ValueChanged` | the kinds of reply the kit sends; you do not handle them yourself with the SDK |
| `RuleKind` | `Format`, `MinLength`, `Required` | the `kind` of a rule on a `Text` item |
| `SdkWarningKind` | `CallRefused`, `InvalidCallResult`, `InvalidReply`, `SubmitFailed`, `UnknownTarget` | the kinds of SDK warning (step 12) |
| `TextFormat` | `Digits`, `Hex`, `PlayerIdentifier`, `Slug` | the `format` of a `Format` rule |

## Where to go next

- [The specification](https://github.com/openmemorykit/omk/blob/main/docs/specs/2026-11-25-kit-nui-design.md): the full contract (4.2), the checks (4.4), the API (4.5) and the SDK (4.6), the keys (5), the console commands (7.3).
- [`omk_ui`](https://github.com/openmemorykit/omk_ui#readme): installation, settings, console commands and the Lua SDK.
- [`omk-ui-sdk`](https://github.com/openmemorykit/omk-ui-sdk#readme): the contract, the validation and the TypeScript SDK.

When your resource outgrows these flat examples, read [`omk_access`](https://github.com/openmemorykit/omk_access), OMK's whitelist and queue resource. It is the reference example of a real-size resource, written in layers: the rules in one folder, the use cases in another, the adapters to FiveM and to the kit in a third, and one file that wires them together.
