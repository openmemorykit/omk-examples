import { describe, expect, it } from 'vitest'
import { isExtractOf, isTrivialBlock, lineNaturesOf, type RepositoryFile } from './guide-source'

const FILES: readonly RepositoryFile[] = [
  { path: 'omk_example_lua/client/notes_list.lua', text: '\nlocal function open_list()\n  return true\nend\n' },
  { path: 'src/omk_example_ts/client/notes-list.ts', text: '\nexport function openList(): boolean {\n  return true\n}\n' },
  { path: 'tools/build.mjs', text: '\nexport const ENTRY = "main"\n' },
  { path: 'package.json', text: '\n{\n  "name": "omk-examples"\n}\n' },
]

describe('isExtractOf', () => {
  it('accepts a block of the language of the file that holds it', () => {
    expect(isExtractOf(FILES, { language: 'lua', code: 'local function open_list()\n  return true\nend' })).toBe(true)
    expect(isExtractOf(FILES, { language: 'ts', code: 'export function openList(): boolean {' })).toBe(true)
    expect(isExtractOf(FILES, { language: 'js', code: 'export const ENTRY = "main"' })).toBe(true)
    expect(isExtractOf(FILES, { language: 'json', code: '  "name": "omk-examples"' })).toBe(true)
  })

  it('refuses a block whose text is in a file of another language', () => {
    expect(isExtractOf(FILES, { language: 'ts', code: 'local function open_list()\n  return true\nend' })).toBe(false)
    expect(isExtractOf(FILES, { language: 'lua', code: 'export function openList(): boolean {' })).toBe(false)
    expect(isExtractOf(FILES, { language: 'json', code: 'export const ENTRY = "main"' })).toBe(false)
  })

  it('refuses a text that is in no file', () => {
    expect(isExtractOf(FILES, { language: 'lua', code: 'local function close_list()' })).toBe(false)
  })
})

describe('isTrivialBlock', () => {
  it.each(['end', '})', '  end)', '}\n}', 'end\nend'])('refuses %j, which any file holds', (code) => {
    expect(isTrivialBlock({ language: 'lua', code })).toBe(true)
  })

  it.each(['local function open_list()', '    "build": "node tools/build.mjs",', 'const REASONS: ReadonlySet<CloseReason> = new Set([])'])('accepts the one-line block %j', (code) => {
    expect(isTrivialBlock({ language: 'ts', code })).toBe(false)
  })
})

describe('lineNaturesOf', () => {
  const GUIDE = ['# Title', '', 'A paragraph with `code`.', '', '- one', '- two', '', '1. first', '', '| Name | What |', '|---|---|', '| `a` | b |', '', '```lua', 'local x = 1', '```'].join('\n')

  it('tells a heading, a paragraph, a list, a table row and a code block apart, with the level, the columns and the code spans', () => {
    expect(lineNaturesOf(GUIDE)).toEqual([
      'heading:1:code0',
      'blank',
      'paragraph:code1',
      'blank',
      'bullet:code0',
      'bullet:code0',
      'blank',
      'numbered:code0',
      'blank',
      'table:2:code0',
      'table:2:code0',
      'table:2:code1',
      'blank',
      'code:lua',
    ])
  })

  it('differs when a table row is missing, a heading changes level or a paragraph becomes a list item', () => {
    const withoutRow = GUIDE.replace('| `a` | b |\n', '')
    const deeperHeading = GUIDE.replace('# Title', '## Title')
    const listed = GUIDE.replace('A paragraph with `code`.', '- A paragraph with `code`.')
    for (const changed of [withoutRow, deeperHeading, listed]) expect(lineNaturesOf(changed)).not.toEqual(lineNaturesOf(GUIDE))
  })

  it('ignores the words of a line: a translation has the same natures', () => {
    expect(lineNaturesOf(GUIDE.replace('A paragraph with', 'Un paragraphe avec').replace('| Name | What |', '| Nom | Quoi |'))).toEqual(lineNaturesOf(GUIDE))
  })
})
