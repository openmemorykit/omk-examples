import { readdirSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { readSource } from './support/read-source'

const TS_ROOT = 'src/omk_example_ts'
const LUA_ROOT = 'omk_example_lua'
const TS_MANIFEST = 'omk_example_ts/fxmanifest.lua'
const LUA_MANIFEST = 'omk_example_lua/fxmanifest.lua'
const CODE_SIDES = ['client', 'server'] as const
const OPENING_BRACE = new Set(['{'])

type Table = Readonly<Record<string, string>>

const snakeCase = (name: string): string => name.replace(/([a-z0-9])([A-Z])/g, '$1_$2').replaceAll('-', '_').toLowerCase()
const kebabCase = (name: string): string => snakeCase(name).replaceAll('_', '-')
const pascalCase = (kebab: string): string => kebab.split('-').map((word) => word.charAt(0).toUpperCase() + word.slice(1)).join('')

function fileNames(directory: string, extension: string): string[] {
  return readdirSync(directory)
    .filter((file) => file.endsWith(extension))
    .map((file) => file.slice(0, -extension.length))
    .sort()
}

const tsFileNames = (side: string): string[] => fileNames(`${TS_ROOT}/${side}`, '.ts')
const luaFileNames = (side: string): string[] => fileNames(`${LUA_ROOT}/${side}`, '.lua').map(kebabCase)

const tsSource = (side: string, file: string): string => readSource(`${TS_ROOT}/${side}/${file}.ts`)
const luaSource = (side: string, file: string): string => readSource(`${LUA_ROOT}/${side}/${file.replaceAll('-', '_')}.lua`)

function blockAfter(source: string, opening: RegExp): string {
  const match = opening.exec(source)
  if (match === null) throw new Error(`not found: ${opening.source}`)
  return blockFrom(source, match.index + match[0].length)
}

function blockFrom(source: string, start: number): string {
  let depth = 1
  for (const brace of source.slice(start).matchAll(/[{}]/g)) {
    depth += OPENING_BRACE.has(brace[0]) ? 1 : -1
    if (depth === 0) return source.slice(start, start + brace.index)
  }
  throw new Error('unbalanced braces')
}

function entriesOf(text: string, entry: RegExp): Table {
  return Object.fromEntries([...text.matchAll(entry)].map((match) => [snakeCase(match[1] ?? ''), match[2] ?? '']))
}

function tablesNamed(source: string, declaration: RegExp, entry: RegExp): Record<string, Table> {
  const tables: Record<string, Table> = {}
  for (const match of source.matchAll(declaration)) {
    tables[snakeCase(match[1] ?? '')] = entriesOf(blockFrom(source, match.index + match[0].length), entry)
  }
  return tables
}

function luaPublicNames(source: string, file: string): string[] {
  const opening = new RegExp(`NotesExample\\.${file.replaceAll('-', '_')} = \\{`)
  if (!opening.test(source)) return []
  const block = blockAfter(source, opening)
  return [...block.matchAll(/^ {2}(\w+) = /gm)].map((match) => match[1] ?? '').sort()
}

function tsPublicNames(source: string, file: string): string[] {
  const interfaceName = pascalCase(file)
  const members = new RegExp(`export interface ${interfaceName} \\{`).test(source)
    ? [...blockAfter(source, new RegExp(`export interface ${interfaceName} \\{`)).matchAll(/^ {2}(?:readonly )?(\w+)\s*[(:]/gm)].map((match) => match[1] ?? '')
    : []
  const functions = [...source.matchAll(/^export function (\w+)/gm)].map((match) => match[1] ?? '').filter((name) => !name.startsWith('create'))
  return [...members, ...functions].map(snakeCase).sort()
}

const TEXT_LITERAL = /'((?:[^'\\\n]|\\.)*)'|`((?:[^`\\]|\\.)*)`/g
const PLACEHOLDER = /\$\{[^}]*\}|%[ds]/g
const isEnglishText = (literal: string): boolean => /[A-Za-z]/.test(literal) && /[\sA-Z]/.test(literal)

function textsIn(code: string): string[] {
  const found = new Set<string>()
  for (const match of code.matchAll(TEXT_LITERAL)) {
    const literal = (match[1] ?? match[2] ?? '').replace(PLACEHOLDER, '#')
    if (isEnglishText(literal)) found.add(literal)
  }
  return [...found].sort()
}

const VOCABULARY_MEMBER = /\b(?:ActionVariant|CallStatus|CloseReason|ContractVersion|IconName|ItemKind|NotificationTone|PanelKind|PromptMode)\.\w+/g
const VALUE_SHAPES: ReadonlySet<string> = new Set(['note.', '#', '/'])

const vocabularyMembersIn = (code: string): string[] => [...code.matchAll(VOCABULARY_MEMBER)].map((match) => match[0]).sort()

function valueShapesIn(code: string): string[] {
  const literals = [...code.matchAll(TEXT_LITERAL)].map((match) => (match[1] ?? match[2] ?? '').replace(PLACEHOLDER, ''))
  return literals.filter((literal) => VALUE_SHAPES.has(literal)).sort()
}

const withoutLuaComments = (code: string): string => code.replace(/--[^\n]*/g, '')

function manifestFields(source: string): Table {
  return Object.fromEntries([...source.matchAll(/^(\w+) '([^']*)'$/gm)].map((match) => [match[1] ?? '', match[2] ?? '']))
}

describe('alignment of the TypeScript and Lua examples: files', () => {
  it.each([...CODE_SIDES, 'shared'])('has the same %s files, kebab-case against snake_case', (side) => {
    expect(luaFileNames(side)).toEqual(tsFileNames(side))
  })
})

describe('alignment: shared file', () => {
  const tsShared = readSource(`${TS_ROOT}/shared/notes-shared.ts`)
  const luaShared = readSource(`${LUA_ROOT}/shared/notes_shared.lua`)

  it('names each resource after its folder', () => {
    expect(/const RESOURCE_NAME = '([^']*)'/.exec(tsShared)?.[1]).toBe('omk_example_ts')
    expect(/local resource_name = '([^']*)'/.exec(luaShared)?.[1]).toBe('omk_example_lua')
  })

  it('has the same screen identifiers under the same names', () => {
    const tsIds = entriesOf(blockAfter(tsShared, /export const NotesId = \{/), /(\w+): '([^']*)'/g)
    const luaIds = entriesOf(blockAfter(luaShared, /screen_ids = \{/), /(\w+) = '([^']*)'/g)
    expect(luaIds).toEqual(tsIds)
    expect(Object.keys(tsIds).length).toBeGreaterThan(0)
  })

  it('has the same network events: same names, same suffixes after the resource name', () => {
    const tsEvents = entriesOf(blockAfter(tsShared, /export const NotesEvent = \{/), /(\w+): `\$\{RESOURCE_NAME\}(:\w+)`/g)
    const luaEvents = entriesOf(blockAfter(luaShared, /event_names = \{/), /(\w+) = resource_name \.\. '(:\w+)'/g)
    expect(luaEvents).toEqual(tsEvents)
    expect(Object.keys(tsEvents).length).toBeGreaterThan(0)
  })

  it('has the same limits under the same names', () => {
    const tsLimits = entriesOf(tsShared, /export const ([A-Z_]+) = (\d+)/g)
    const luaLimits = entriesOf(blockAfter(luaShared, /limits = \{/), /(\w+) = (\d+)/g)
    expect(luaLimits).toEqual(tsLimits)
    expect(Object.keys(tsLimits).length).toBeGreaterThan(0)
  })

  it('has the same shared texts under the same names', () => {
    const tsTexts = entriesOf(tsShared, /export const ([A-Z_]+) = '([^']*)'/g)
    const luaTexts = entriesOf(blockAfter(luaShared, /texts = \{/), /(\w+) = '([^']*)'/g)
    expect(luaTexts).toEqual(tsTexts)
    expect(Object.keys(tsTexts).length).toBeGreaterThan(0)
  })
})

const CODE_FILES = CODE_SIDES.flatMap((side) => tsFileNames(side).map((file) => ({ side, file })))

describe.each(CODE_FILES)('alignment: $side/$file', ({ side, file }) => {
  const tsCode = tsSource(side, file)
  const luaCode = luaSource(side, file)

  it('has the same element identifiers under the same table and key names', () => {
    const tsTables = tablesNamed(tsCode, /(?:export )?const ([A-Za-z]+ItemId) = \{/g, /(\w+): '([^']*)'/g)
    const luaTables = tablesNamed(luaCode, /local ([a-z]+_item_id) = \{/g, /(\w+) = '([^']*)'/g)
    expect(luaTables).toEqual(tsTables)
  })

  it('has the same texts, placeholders aside', () => {
    expect(textsIn(withoutLuaComments(luaCode))).toEqual(textsIn(tsCode))
  })

  it('uses the same members of the kit vocabularies, as many times', () => {
    expect(vocabularyMembersIn(withoutLuaComments(luaCode))).toEqual(vocabularyMembersIn(tsCode))
  })

  it('writes the values of the lines the same way: the note.<id> ids, the #<id> values, the <page>/<count> values', () => {
    expect(valueShapesIn(withoutLuaComments(luaCode))).toEqual(valueShapesIn(tsCode))
  })

  it('has the same public names, camelCase against snake_case', () => {
    expect(luaPublicNames(luaCode, file)).toEqual(tsPublicNames(tsCode, file))
  })
})

describe('alignment: what the comparisons look for', () => {
  it('finds the value shapes and the vocabulary members of the list, so that no comparison is empty', () => {
    const listCode = tsSource('client', 'notes-list')
    expect(valueShapesIn(listCode)).toEqual(['#', '/', 'note.'])
    expect(vocabularyMembersIn(listCode)).toContain('ItemKind.Link')
  })
})

describe('alignment: manifests', () => {
  const tsFields = manifestFields(readSource(TS_MANIFEST))
  const luaFields = manifestFields(readSource(LUA_MANIFEST))

  it.each(['fx_version', 'game', 'lua54', 'version', 'repository', 'license', 'dependency'])('has the same %s', (field) => {
    expect(luaFields[field]).toBeDefined()
    expect(luaFields[field]).toBe(tsFields[field])
  })

  it('names each resource after its folder and describes both alike', () => {
    expect(tsFields['name']).toBe('omk_example_ts')
    expect(luaFields['name']).toBe('omk_example_lua')
    const languageNeutral = (description: string | undefined): string | undefined => description?.replace(/TypeScript|Lua/, 'LANGUAGE')
    expect(languageNeutral(luaFields['description'])).toBe(languageNeutral(tsFields['description']))
  })
})
