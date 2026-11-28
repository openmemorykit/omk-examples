import { mkdirSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'
import { exportBuild } from '../../tools/export-build.mjs'

const FAILING_FILE = 'dist/server.js'
const DESTINATION_FOLDER = 'destination'
const DISK_FAILURE = 'disk failure'

vi.mock('node:fs', async (importOriginal) => {
  const original = await importOriginal<typeof import('node:fs')>()
  return {
    ...original,
    writeFileSync: (path: string, ...rest: unknown[]) => {
      if (String(path).includes(`/${DESTINATION_FOLDER}/`) && String(path).endsWith(FAILING_FILE)) throw new Error(DISK_FAILURE)
      return (original.writeFileSync as (...args: unknown[]) => void)(path, ...rest)
    },
  }
})

const delivered = ['fxmanifest.lua', 'dist/client.js', FAILING_FILE]

function project(): string {
  const root = mkdtempSync(join(tmpdir(), 'omk-export-failure-'))
  for (const path of delivered) {
    mkdirSync(dirname(join(root, 'omk_example_ts', path)), { recursive: true })
    writeFileSync(join(root, 'omk_example_ts', path), `new ${path}`)
  }
  mkdirSync(join(root, 'omk_example_lua'))
  writeFileSync(join(root, 'omk_example_lua', 'fxmanifest.lua'), 'new lua')
  writeFileSync(join(root, 'LICENSE'), 'MIT licence')
  return root
}

describe('tools/export-build: a write that fails', () => {
  it('keeps the previous export of every resource whole and leaves no temporary folder behind', () => {
    const root = mkdtempSync(join(tmpdir(), 'omk-export-failure-root-'))
    const target = join(root, DESTINATION_FOLDER)
    mkdirSync(join(target, 'omk_example_ts', 'dist'), { recursive: true })
    mkdirSync(join(target, 'omk_example_lua'), { recursive: true })
    writeFileSync(join(target, 'omk_example_ts', 'dist', 'old.js'), 'old')
    writeFileSync(join(target, 'omk_example_lua', 'old.lua'), 'old lua')
    expect(() => exportBuild(project(), target)).toThrow(DISK_FAILURE)
    expect(readFileSync(join(target, 'omk_example_ts', 'dist', 'old.js'), 'utf8')).toBe('old')
    expect(readFileSync(join(target, 'omk_example_lua', 'old.lua'), 'utf8')).toBe('old lua')
    expect(readdirSync(target).sort()).toEqual(['omk_example_lua', 'omk_example_ts'])
  })
})
