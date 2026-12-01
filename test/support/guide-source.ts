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
const EXTENSIONS_BY_LANGUAGE: Readonly<Record<string, readonly string[]>> = { lua: ['.lua'], ts: ['.ts'], js: ['.mjs', '.js'], json: ['.json'] }
const MIN_SUBSTANTIAL_LINE_LENGTH = 12
const HEADING = /^(#{1,6}) /
const BULLET = /^\s*[-*] /
const NUMBERED = /^\s*\d+\. /
const CODE_SPAN = /`[^`]*`/g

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

export interface RepositoryFile {
  readonly path: string
  readonly text: string
}

export function repositoryFiles(): RepositoryFile[] {
  return trackedFilePaths().map((path) => ({ path, text: `${LINE_BREAK}${readFileSync(path, 'utf8')}${LINE_BREAK}` }))
}

export function isExtractOf(files: readonly RepositoryFile[], block: CodeBlock): boolean {
  const wanted = `${LINE_BREAK}${block.code}${LINE_BREAK}`
  const extensions = EXTENSIONS_BY_LANGUAGE[block.language] ?? []
  return files.some((file) => extensions.some((extension) => file.path.endsWith(extension)) && file.text.includes(wanted))
}

export function isTrivialBlock(block: CodeBlock): boolean {
  return block.code.split(LINE_BREAK).every((line) => line.trim().length < MIN_SUBSTANTIAL_LINE_LENGTH)
}

function natureOfLine(line: string): string {
  const codeSpans = `code${(line.match(CODE_SPAN) ?? []).length}`
  const heading = HEADING.exec(line)
  if (heading !== null) return `heading:${heading[1]?.length}:${codeSpans}`
  if (line.startsWith(TABLE_ROW_START)) return `table:${line.split(CELL_SEPARATOR).length - 2}:${codeSpans}`
  if (BULLET.test(line)) return `bullet:${codeSpans}`
  if (NUMBERED.test(line)) return `numbered:${codeSpans}`
  return line.trim().length === 0 ? 'blank' : `paragraph:${codeSpans}`
}

interface BlockNeighbours {
  readonly followsBlock: boolean
  readonly precedesBlock: boolean
}

function proseLinesOf(segment: string, neighbours: BlockNeighbours): string[] {
  const lines = segment.split(LINE_BREAK)
  return lines.slice(neighbours.followsBlock ? 1 : 0, neighbours.precedesBlock ? -1 : undefined)
}

export function lineNaturesOf(markdown: string): string[] {
  const natures: string[] = []
  let segmentStart = 0
  let followsBlock = false
  for (const block of markdown.matchAll(FENCED_BLOCK)) {
    natures.push(...proseLinesOf(markdown.slice(segmentStart, block.index), { followsBlock, precedesBlock: true }).map(natureOfLine), `code:${block[1] ?? ''}`)
    segmentStart = block.index + block[0].length
    followsBlock = true
  }
  return [...natures, ...proseLinesOf(markdown.slice(segmentStart), { followsBlock, precedesBlock: false }).map(natureOfLine)]
}
