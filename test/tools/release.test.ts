import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { spawnSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { archiveName, buildArchive, isDelivered, LUA, RESOURCES, TYPESCRIPT } from '../../tools/release.mjs'
import type { Resource } from '../../tools/release.mjs'
import { manifestFileEntries } from '../../tools/manifest-files.mjs'
import { readSource } from '../support/read-source'

interface Case {
  readonly resource: Resource
  readonly delivered: readonly string[]
  readonly stray: readonly string[]
  readonly entryInManifest: string
}

const CASES: readonly Case[] = [
  {
    resource: TYPESCRIPT,
    delivered: ['fxmanifest.lua', 'dist/client.js', 'dist/server.js'],
    stray: ['notes.txt', 'dist/client.js.map', 'client/main.lua', 'src/main.ts'],
    entryInManifest: 'dist/client.js',
  },
  {
    resource: LUA,
    delivered: ['fxmanifest.lua', 'client/main.lua', 'server/main.lua', 'shared/notes_shared.lua'],
    stray: ['notes.txt', 'client/notes.md', 'dist/client.js', 'test/main_spec.lua'],
    entryInManifest: 'client/main.lua',
  },
]
const MANIFEST = 'fxmanifest.lua'
const VERSION_LINE = "version '0.1.0'\n"

function writeIn(root: string, folder: string, path: string, content: string): void {
  mkdirSync(dirname(join(root, folder, path)), { recursive: true })
  writeFileSync(join(root, folder, path), content)
}

function project(options: { missing?: string; manifest?: string; onDisk?: readonly string[]; only?: Resource } = {}): string {
  const { missing = '', manifest = VERSION_LINE, onDisk = [], only } = options
  const root = mkdtempSync(join(tmpdir(), 'omk-release-'))
  for (const { resource, delivered } of CASES.filter((candidate) => only === undefined || candidate.resource === only)) {
    for (const path of delivered.filter((entry) => entry !== missing)) writeIn(root, resource.folder, path, path === MANIFEST ? manifest : 'x')
    for (const path of onDisk) writeIn(root, resource.folder, path, 'x')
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

describe('tools/release: one archive per resource', () => {
  it('lists both resources', () => {
    expect(RESOURCES.map((resource) => resource.folder)).toEqual(['omk_example_ts', 'omk_example_lua'])
  })

  it.each(CASES)('names the archive of $resource.folder after the resource and the version', ({ resource }) => {
    expect(archiveName(resource, '0.1.0')).toBe(`${resource.folder}-0.1.0.zip`)
  })

  it('needs unzip to read the archive back', () => {
    expect(spawnSync('unzip', ['-v']).error).toBeUndefined()
  })

  describe.each(CASES)('$resource.folder', ({ resource, delivered, stray }) => {
    const { folder } = resource

    it('lists the delivered folder with the licence at its root', () => {
      const listing = names(buildArchive(project(), resource))
      for (const name of [...delivered.map((path) => `${folder}/${path}`), `${folder}/LICENSE`]) expect(listing).toContain(name)
    })

    it.each(stray)('leaves %s out of the archive', (path) => {
      const root = project()
      writeIn(root, folder, path, 'x')
      expect(names(buildArchive(root, resource))).not.toContain(path)
    })

    it('does not touch the working tree to add the licence', () => {
      const root = project()
      buildArchive(root, resource)
      expect(spawnSync('ls', [join(root, folder)], { encoding: 'utf8' }).stdout).not.toContain('LICENSE')
    })

    it('does not carry the other resource', () => {
      expect(names(buildArchive(project(), resource))).not.toContain(CASES.find((other) => other.resource !== resource)?.resource.folder)
    })

    it.each(resource.required)('refuses a delivered folder without %s', (path) => {
      expect(() => buildArchive(project({ missing: path }), resource)).toThrow(path)
    })

    it('requires the entry file of each side that the resource has, like the TypeScript archive requires both scripts', () => {
      const entryFiles = resource.required.filter((path) => path !== MANIFEST)
      expect(entryFiles.length).toBeGreaterThan(1)
      expect(entryFiles.some((path) => path.includes('client'))).toBe(true)
      expect(entryFiles.some((path) => path.includes('server'))).toBe(true)
    })

    it('delivers every file the real manifest names', () => {
      const entries = manifestFileEntries(readSource(`${folder}/fxmanifest.lua`))
      expect(entries.length).toBeGreaterThan(0)
      entries.forEach((entry) => expect(isDelivered(resource, entry), entry).toBe(true))
    })

    it('declares the dependency on the kit', () => {
      expect(readSource(`${folder}/fxmanifest.lua`)).toContain("dependency 'omk_ui'")
    })
  })
})

describe('tools/release: the command line', () => {
  const script = join(process.cwd(), 'tools/release.mjs')

  it('writes release/<resource>-<version>.zip for both resources', () => {
    const root = project()
    const run = spawnSync('node', [script], { cwd: root, encoding: 'utf8' })
    expect(run.status).toBe(0)
    expect(names(readFileSync(join(root, 'release', 'omk_example_ts-0.1.0.zip')))).toContain('omk_example_ts/dist/client.js')
    expect(names(readFileSync(join(root, 'release', 'omk_example_lua-0.1.0.zip')))).toContain('omk_example_lua/client/main.lua')
  })

  it('fails when a script of the TypeScript resource is missing', () => {
    expect(spawnSync('node', [script], { cwd: project({ missing: 'dist/client.js' }) }).status).toBe(1)
  })

  it('fails and writes nothing when the Lua resource is missing', () => {
    const root = project({ only: TYPESCRIPT })
    expect(spawnSync('node', [script], { cwd: root }).status).toBe(1)
    expect(spawnSync('ls', [join(root, 'release')]).status).not.toBe(0)
  })
})

describe('tools/release: the files the manifest names', () => {
  describe.each(CASES)('$resource.folder', ({ resource, entryInManifest }) => {
    it.each([
      ['shared_script', "shared_script 'lib/shared.lua'\n"],
      ['client_script', "client_script 'lib/client.lua'\n"],
      ['server_scripts', "server_scripts {\n  'lib/server.lua',\n}\n"],
      ['files', "files {\n  'web/extra.js',\n}\n"],
    ])('refuses an archive that lacks the file named by %s', (_directive, lines) => {
      expect(() => buildArchive(project({ manifest: `${VERSION_LINE}${lines}` }), resource)).toThrow(/lib\/|web\/extra/)
    })

    it('refuses a file the manifest names that exists on disk but that the archive would not carry', () => {
      const manifest = `${VERSION_LINE}client_scripts { 'lib/client.js' }\n`
      expect(() => buildArchive(project({ manifest, onDisk: ['lib/client.js'] }), resource)).toThrow('lib/client.js')
    })

    it('refuses a pattern of the manifest that matches a file the archive would not carry', () => {
      const manifest = `${VERSION_LINE}files { 'extras/*' }\n`
      expect(() => buildArchive(project({ manifest, onDisk: ['extras/a.txt'] }), resource)).toThrow('extras/a.txt')
    })

    it('accepts a pattern that matches nothing and a manifest whose every named file is delivered', () => {
      const manifest = `${VERSION_LINE}client_script '${entryInManifest}'\nfiles { 'locales/*.json' }\n`
      expect(() => buildArchive(project({ manifest }), resource)).not.toThrow()
    })

    it('ignores a file of another resource and a directive that is commented out', () => {
      const manifest = `${VERSION_LINE}-- client_script 'ghost.lua'\nclient_script '@other_resource/lib.lua'\n`
      expect(() => buildArchive(project({ manifest }), resource)).not.toThrow()
    })
  })
})
