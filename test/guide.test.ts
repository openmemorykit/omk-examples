import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { codeBlocksOf, isExtractOf, mentionsInCode, readGuide, repositoryTexts, firstCellsOfSection } from './support/guide-source'
import { readSource } from './support/read-source'

const GUIDES = [
  { name: 'English guide', path: 'docs/create-a-menu.md', referenceHeading: 'Reference', otherGuide: 'creer-un-menu.md' },
  { name: 'French guide', path: 'docs/creer-un-menu.md', referenceHeading: 'Référence', otherGuide: 'create-a-menu.md' },
] as const

const FREE_BLOCK_LANGUAGES: ReadonlySet<string> = new Set(['sh', 'console'])
const EXTRACT_BLOCK_LANGUAGES: ReadonlySet<string> = new Set(['lua', 'ts', 'js', 'json'])
const KIT_PACKAGE = 'node_modules/@openmemorykit/ui'
const KIT_ENTRY_POINTS = ['createUiClient', 'OmkUi', '@omk_ui/lib/client.lua']
const FIRST_LINES_SHOWN = 2

function uiClientMethods(): string[] {
  const source = readFileSync(`${KIT_PACKAGE}/src/sdk/core/ui-client.ts`, 'utf8')
  const declaration = /export interface UiClient \{\n([\s\S]*?)\n\}/.exec(source)
  if (declaration === null) throw new Error('UiClient not found in the kit')
  return [...(declaration[1] ?? '').matchAll(/^ {2}(\w+)\(/gm)].map((match) => match[1] ?? '')
}

function vocabularyNames(): string[] {
  const fixture = JSON.parse(readFileSync(`${KIT_PACKAGE}/fixtures/vocabularies.json`, 'utf8')) as Record<string, unknown>
  return Object.keys(fixture)
}

describe('the list of functions the guide must cover', () => {
  it('is read from the kit and holds the whole facade', () => {
    expect(uiClientMethods()).toEqual(
      expect.arrayContaining(['openMenu', 'pushMenu', 'openForm', 'updatePanel', 'closePanel', 'confirm', 'notify', 'addRadialEntry', 'removeRadialEntry', 'showPrompt', 'hidePrompt', 'version']),
    )
  })

  it('is defined by the fake OmkUi of the Lua tests, under the same names', () => {
    const fake = readSource('test/support/fake_omk_ui.lua')

    for (const method of uiClientMethods()) expect(fake, method).toMatch(new RegExp(`function OmkUi\\.${method}\\(`))
  })
})

describe.each(GUIDES)('$name', ({ path, referenceHeading, otherGuide }) => {
  const guide = readGuide(path)
  const names = firstCellsOfSection(guide, referenceHeading)

  it.each(uiClientMethods())('lists the method %s in its reference table', (method) => {
    expect(mentionsInCode(names, method)).toBe(true)
  })

  it.each(KIT_ENTRY_POINTS)('lists %s in its reference table', (entryPoint) => {
    expect(mentionsInCode(names, entryPoint)).toBe(true)
  })

  it.each(vocabularyNames())('lists the vocabulary %s in its reference table', (vocabulary) => {
    expect(mentionsInCode(names, vocabulary)).toBe(true)
  })

  it('links to the other guide', () => {
    expect(guide).toContain(otherGuide)
  })

  it('uses only the languages of code blocks the guide allows', () => {
    const languages = new Set(codeBlocksOf(guide).map((block) => block.language))
    const allowed = new Set([...FREE_BLOCK_LANGUAGES, ...EXTRACT_BLOCK_LANGUAGES])

    expect([...languages].filter((language) => !allowed.has(language))).toEqual([])
  })

  it('shows only code that is an exact extract of a file of the repository', () => {
    const texts = repositoryTexts()
    const copied = codeBlocksOf(guide).filter((block) => EXTRACT_BLOCK_LANGUAGES.has(block.language))
    const notFound = copied.filter((block) => !isExtractOf(texts, block.code))

    expect(notFound.map((block) => block.code.split('\n').slice(0, FIRST_LINES_SHOWN).join('\n'))).toEqual([])
    expect(copied.length).toBeGreaterThan(0)
  })
})

describe('the two guides', () => {
  it('hold the same code blocks in the same order', () => {
    const [english, french] = GUIDES.map((guide) => codeBlocksOf(readGuide(guide.path)))

    expect(french).toEqual(english)
  })
})
