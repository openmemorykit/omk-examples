import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { readSource } from './read-source'

export interface CodeBlock {
  readonly language: string
  readonly code: string
}

const FENCED_BLOCK = /^```(\S*)\n([\s\S]*?)\n```$/gm
const SECTION_START = '## '
const TABLE_ROW_START = '|'
const CELL_SEPARATOR = '|'
const SCANNED_FOLDERS = ['omk_example_lua', 'omk_example_ts', 'src', 'test', 'tools']
const SCANNED_ROOT_FILE = /\.(json|mjs|js|ts|lua)$/
const SKIPPED_FILES: ReadonlySet<string> = new Set(['package-lock.json'])
const BUILD_FOLDER = '/dist/'
const LINE_BREAK = '\n'

export const readGuide = readSource

export function codeBlocksOf(markdown: string): CodeBlock[] {
  return [...markdown.matchAll(FENCED_BLOCK)].map((match) => ({ language: match[1] ?? '', code: match[2] ?? '' }))
}

export function firstCellsOfSection(markdown: string, heading: string): string[] {
  const lines = markdown.split(LINE_BREAK)
  const start = lines.indexOf(`${SECTION_START}${heading}`)
  if (start < 0) throw new Error(`no section "${heading}"`)
  const rest = lines.slice(start + 1)
  const length = rest.findIndex((line) => line.startsWith(SECTION_START))
  const section = length < 0 ? rest : rest.slice(0, length)
  return section.filter((line) => line.startsWith(TABLE_ROW_START)).map((row) => row.split(CELL_SEPARATOR)[1] ?? '')
}

export function mentionsInCode(cells: readonly string[], name: string): boolean {
  const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
  const mention = new RegExp(`\`[^\`]*(?<!\\w)${escaped}(?!\\w)[^\`]*\``)
  return cells.some((cell) => mention.test(cell))
}

function trackedFilePaths(): string[] {
  const rootFiles = readdirSync('.').filter((name) => SCANNED_ROOT_FILE.test(name) && !SKIPPED_FILES.has(name))
  const nested = SCANNED_FOLDERS.flatMap((folder) =>
    readdirSync(folder, { recursive: true, withFileTypes: true })
      .filter((entry) => entry.isFile())
      .map((entry) => join(entry.parentPath, entry.name)),
  )
  return [...rootFiles, ...nested].filter((path) => !path.includes(BUILD_FOLDER))
}

export function repositoryTexts(): string[] {
  return trackedFilePaths().map((path) => `${LINE_BREAK}${readFileSync(path, 'utf8')}${LINE_BREAK}`)
}

export function isExtractOf(texts: readonly string[], code: string): boolean {
  const wanted = `${LINE_BREAK}${code}${LINE_BREAK}`
  return texts.some((text) => text.includes(wanted))
}
