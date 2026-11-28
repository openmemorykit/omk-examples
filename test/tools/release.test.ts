import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { spawnSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { archiveName, buildArchive, isDelivered } from '../../tools/release.mjs'
import { manifestFileEntries } from '../../tools/manifest-files.mjs'
import { readSource } from '../support/read-source'

const delivered = ['fxmanifest.lua', 'dist/client.js', 'dist/server.js']
const stray = ['notes.txt', 'dist/client.js.map', 'client/main.lua', 'src/main.ts']
const VERSION_LINE = "version '0.1.0'\n"

function project(missing = '', manifest = VERSION_LINE, onDisk: readonly string[] = []): string {
  const root = mkdtempSync(join(tmpdir(), 'omk-release-'))
  for (const path of [...delivered.filter((entry) => entry !== missing), ...onDisk]) {
    mkdirSync(dirname(join(root, 'omk_example_ts', path)), { recursive: true })
    writeFileSync(join(root, 'omk_example_ts', path), path === 'fxmanifest.lua' ? manifest : 'x')
  }
  writeFileSync(join(root, 'LICENSE'), 'MIT licence')
  writeFileSync(join(root, 'package.json'), '{"version":"0.1.0"}')
  return root
}

function names(zip: Buffer): string {
  const dir = mkdtempSync(join(tmpdir(), 'omk-release-list-'))
  writeFileSync(join(dir, 'a.zip'), zip)
  return spawnSync('unzip', ['-l', join(dir, 'a.zip')], { encoding: 'utf8' }).stdout
}

describe('tools/release', () => {
  it('names the archive after the resource and the version', () => {
    expect(archiveName('0.1.0')).toBe('omk_example_ts-0.1.0.zip')
  })

  it('lists the delivered folder with the licence at its root', () => {
    const listing = names(buildArchive(project()))
    for (const name of [...delivered.map((path) => `omk_example_ts/${path}`), 'omk_example_ts/LICENSE']) expect(listing).toContain(name)
  })

  it('needs unzip to read the archive back', () => {
    expect(spawnSync('unzip', ['-v']).error).toBeUndefined()
  })

  it.each(stray)('leaves %s out of the archive', (path) => {
    const root = project()
    mkdirSync(dirname(join(root, 'omk_example_ts', path)), { recursive: true })
    writeFileSync(join(root, 'omk_example_ts', path), 'x')
    expect(names(buildArchive(root))).not.toContain(path)
  })

  it('does not touch the working tree to add the licence', () => {
    const root = project()
    buildArchive(root)
    expect(spawnSync('ls', [join(root, 'omk_example_ts')], { encoding: 'utf8' }).stdout).not.toContain('LICENSE')
  })

  it.each(delivered)('refuses a delivered folder without %s', (path) => {
    expect(() => buildArchive(project(path))).toThrow(path)
  })

  it('writes release/omk_example_ts-<version>.zip from the command line', () => {
    const root = project()
    const run = spawnSync('node', [join(process.cwd(), 'tools/release.mjs')], { cwd: root, encoding: 'utf8' })
    expect(run.status).toBe(0)
    expect(names(readFileSync(join(root, 'release', 'omk_example_ts-0.1.0.zip')))).toContain('omk_example_ts/dist/client.js')
  })

  it('fails from the command line when a script is missing', () => {
    expect(spawnSync('node', [join(process.cwd(), 'tools/release.mjs')], { cwd: project('dist/client.js') }).status).toBe(1)
  })
})

describe('tools/release: the files the manifest names', () => {
  it.each([
    ['shared_script', "shared_script 'lib/shared.lua'\n"],
    ['client_script', "client_script 'lib/client.lua'\n"],
    ['server_scripts', "server_scripts {\n  'dist/server.js',\n  'lib/server.lua',\n}\n"],
    ['files', "files {\n  'web/extra.js',\n}\n"],
  ])('refuses an archive that lacks the file named by %s', (_directive, lines) => {
    expect(() => buildArchive(project('', `${VERSION_LINE}${lines}`))).toThrow(/lib\/|web\/extra/)
  })

  it('refuses a file the manifest names that exists on disk but that the archive would not carry', () => {
    const manifest = `${VERSION_LINE}client_scripts { 'lib/client.lua' }\n`
    expect(() => buildArchive(project('', manifest, ['lib/client.lua']))).toThrow('lib/client.lua')
  })

  it('refuses a pattern of the manifest that matches a file the archive would not carry', () => {
    const manifest = `${VERSION_LINE}files { 'extras/*' }\n`
    expect(() => buildArchive(project('', manifest, ['extras/a.txt']))).toThrow('extras/a.txt')
  })

  it('accepts a pattern that matches nothing and a manifest whose every named file is delivered', () => {
    const manifest = `${VERSION_LINE}client_script 'dist/client.js'\nserver_script 'dist/server.js'\nfiles { 'locales/*.json' }\n`
    expect(() => buildArchive(project('', manifest))).not.toThrow()
  })

  it('ignores a file of another resource and a directive that is commented out', () => {
    const manifest = `${VERSION_LINE}-- client_script 'ghost.lua'\nclient_script '@other_resource/lib.lua'\n`
    expect(() => buildArchive(project('', manifest))).not.toThrow()
  })

  it('delivers every file the real manifest names', () => {
    const entries = manifestFileEntries(readSource('omk_example_ts/fxmanifest.lua'))
    expect(entries.length).toBeGreaterThan(0)
    entries.forEach((entry) => expect(isDelivered(entry), entry).toBe(true))
  })

  it('declares the dependency on the kit', () => {
    expect(readSource('omk_example_ts/fxmanifest.lua')).toContain("dependency 'omk_ui'")
  })
})
