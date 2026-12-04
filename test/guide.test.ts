import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { codeBlocksOf, firstCellsOfSection, isExtractOf, isTrivialBlock, lineNaturesOf, mentionsInCode, readGuide, repositoryFiles } from './support/guide-source'
import { readSource } from './support/read-source'

const GUIDES = [
  { name: 'English guide', path: 'docs/create-a-menu.md', referenceHeading: 'Reference', otherGuide: 'creer-un-menu.md', createHeading: '## Step 2:', radialHeading: '## Step 3:', listHeading: '## Step 4:', checkHeading: '## Step 9:', afterCheckHeading: '## Step 10:', checkReference: 'the end of step 2' },
  { name: 'French guide', path: 'docs/creer-un-menu.md', referenceHeading: 'Référence', otherGuide: 'create-a-menu.md', createHeading: '## Étape 2 :', radialHeading: '## Étape 3 :', listHeading: '## Étape 4 :', checkHeading: '## Étape 9 :', afterCheckHeading: '## Étape 10 :', checkReference: "la fin de l'étape 2" },
] as const

const SHELL_LANGUAGE = 'sh'
const FREE_BLOCK_LANGUAGES: ReadonlySet<string> = new Set([SHELL_LANGUAGE, 'console'])
const EXTRACT_BLOCK_LANGUAGES: ReadonlySet<string> = new Set(['lua', 'ts', 'js', 'json'])
const KIT_PACKAGE = 'node_modules/@openmemorykit/ui'
const KIT_ENTRY_POINTS = ['createUiClient', 'OmkUi', '@omk_ui/lib/client.lua']
const FIRST_LINES_SHOWN = 2
const EXAMPLES_REPOSITORY = 'https://github.com/openmemorykit/omk-examples'
const LAYERED_RESOURCE = 'https://github.com/openmemorykit/omk_access'
const LUA_SYNTAX_CHECK = 'luac5.4 -p'
const ENSURE_COMMAND = 'ensure <'

function uiClientMethods(): string[] {
  const source = readFileSync(`${KIT_PACKAGE}/src/sdk/core/ui-client.ts`, 'utf8')
  const declaration = /export interface UiClient \{\n([\s\S]*?)\n\}/.exec(source)
  if (declaration === null) throw new Error('UiClient not found in the kit')
  return [...(declaration[1] ?? '').matchAll(/^ {2}(\w+)\(/gm)].map((match) => match[1] ?? '')
}

function positionOfHeading(guide: string, heading: string): number {
  const position = guide.indexOf(heading)
  expect(position, `heading ${heading} is in the guide`).toBeGreaterThanOrEqual(0)
  return position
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

describe.each(GUIDES)('$name', ({ path, referenceHeading, otherGuide, createHeading, radialHeading, listHeading, checkHeading, afterCheckHeading, checkReference }) => {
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

  it('gives a command to check the files before step 3, not only at the end of step 9', () => {
    const beforeRadial = guide.slice(0, positionOfHeading(guide, radialHeading))

    expect(codeBlocksOf(beforeRadial).some((block) => block.language === SHELL_LANGUAGE && block.code.includes(LUA_SYNTAX_CHECK))).toBe(true)
  })

  it('gives the Lua syntax command once, in step 2, and sends the end of step 9 back to it', () => {
    const occurrences = codeBlocksOf(guide).filter((block) => block.code.includes(LUA_SYNTAX_CHECK))
    const step2 = guide.slice(positionOfHeading(guide, createHeading), positionOfHeading(guide, radialHeading))
    const step9 = guide.slice(positionOfHeading(guide, checkHeading), positionOfHeading(guide, afterCheckHeading))

    expect(occurrences).toHaveLength(1)
    expect(step2).toContain(LUA_SYNTAX_CHECK)
    expect(step9).toContain(checkReference)
  })

  it('tells in step 3 how the radial entry comes back after a restart of the kit: with ensure', () => {
    const step3 = guide.slice(positionOfHeading(guide, radialHeading), positionOfHeading(guide, listHeading))

    expect(step3).toContain(ENSURE_COMMAND)
  })

  it('gives the address of the repository in a sentence of its own, not inside parentheses', () => {
    const firstHeading = guide.indexOf('\n## ')
    expect(firstHeading).toBeGreaterThan(0)
    const intro = guide.slice(0, firstHeading)

    expect(intro).toContain(EXAMPLES_REPOSITORY)
    expect(intro).not.toMatch(/\([^)]*https:/)
  })

  it('ends by sending the reader of a bigger resource to omk_access', () => {
    const lastParagraph = guide.trim().split('\n\n').pop() ?? ''

    expect(lastParagraph).toContain(LAYERED_RESOURCE)
  })

  it('links to the other guide', () => {
    expect(guide).toContain(otherGuide)
  })

  it('uses only the languages of code blocks the guide allows', () => {
    const languages = new Set(codeBlocksOf(guide).map((block) => block.language))
    const allowed = new Set([...FREE_BLOCK_LANGUAGES, ...EXTRACT_BLOCK_LANGUAGES])

    expect([...languages].filter((language) => !allowed.has(language))).toEqual([])
  })

  it('shows only code that is an exact extract of a file of the repository, in the language of that file', () => {
    const files = repositoryFiles()
    const copied = codeBlocksOf(guide).filter((block) => EXTRACT_BLOCK_LANGUAGES.has(block.language))
    const notFound = copied.filter((block) => !isExtractOf(files, block))

    expect(notFound.map((block) => block.code.split('\n').slice(0, FIRST_LINES_SHOWN).join('\n'))).toEqual([])
    expect(copied.length).toBeGreaterThan(0)
  })

  it('shows no code block that any file would contain, such as a lone closing line', () => {
    const copied = codeBlocksOf(guide).filter((block) => EXTRACT_BLOCK_LANGUAGES.has(block.language))

    expect(copied.filter(isTrivialBlock).map((block) => block.code)).toEqual([])
  })
})

describe('the two guides', () => {
  it('hold the same nature on every line: headings, table rows, list items, paragraphs and code spans', () => {
    const [english, french] = GUIDES.map((guide) => lineNaturesOf(readGuide(guide.path)))

    expect(french).toEqual(english)
  })

  it('hold the same code blocks in the same order', () => {
    const [english, french] = GUIDES.map((guide) => codeBlocksOf(readGuide(guide.path)))

    expect(french).toEqual(english)
  })
})
