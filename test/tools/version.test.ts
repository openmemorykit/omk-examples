import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'
import { describe, expect, it } from 'vitest'
import { checkVersions, manifestVersion, writeManifestVersion } from '../../tools/version.mjs'

const manifest = "fx_version 'cerulean'\nname 'omk_example_ts'\nversion '0.1.0'\n"
const script = join(process.cwd(), 'tools/version.mjs')

const FOLDERS = ['omk_example_ts', 'omk_example_lua']

function workspace(manifestText: string, packageVersion: string, otherManifestText = manifestText): string {
  const root = mkdtempSync(join(tmpdir(), 'omk-version-'))
  writeFileSync(join(root, 'package.json'), JSON.stringify({ version: packageVersion }))
  FOLDERS.forEach((folder, index) => {
    mkdirSync(join(root, folder))
    writeFileSync(join(root, folder, 'fxmanifest.lua'), index === 0 ? manifestText : otherManifestText)
  })
  return root
}

function manifestOf(root: string, folder: string): string {
  return readFileSync(join(root, folder, 'fxmanifest.lua'), 'utf8')
}

describe('tools/version', () => {
  it('reads the manifest version', () => {
    expect(manifestVersion(manifest)).toBe('0.1.0')
  })

  it('accepts matching versions', () => {
    expect(checkVersions(manifest, '{"version":"0.1.0"}', 'omk_example_ts/fxmanifest.lua')).toBeUndefined()
  })

  it('reports a mismatch', () => {
    const problem = checkVersions(manifest, '{"version":"0.2.0"}', 'omk_example_lua/fxmanifest.lua')
    expect(problem).toContain('0.2.0')
    expect(problem).toContain('omk_example_lua/fxmanifest.lua')
  })

  it('reports a missing manifest version', () => {
    expect(checkVersions("name 'omk_example_ts'\n", '{"version":"0.1.0"}', 'omk_example_ts/fxmanifest.lua')).toContain('undefined')
  })

  it('writes the package version into the manifest and keeps the other lines', () => {
    const written = writeManifestVersion(manifest, '0.2.0')
    expect(written).toBe("fx_version 'cerulean'\nname 'omk_example_ts'\nversion '0.2.0'\n")
    expect(checkVersions(written ?? '', '{"version":"0.2.0"}', 'omk_example_ts/fxmanifest.lua')).toBeUndefined()
  })

  it('refuses to write into a manifest without a version line', () => {
    expect(writeManifestVersion("name 'omk_example_ts'\n", '0.2.0')).toBeUndefined()
  })

  it('verifies when run directly, and fails on a mismatch', () => {
    const root = workspace(manifest, '0.2.0')
    const run = spawnSync('node', [script], { cwd: root, encoding: 'utf8' })
    expect(run.status).toBe(1)
    expect(run.stderr).toContain('0.2.0')
  })

  it('fails when only the Lua manifest is out of date, and names it', () => {
    const root = workspace(manifest, '0.1.0', manifest.replace('0.1.0', '0.0.9'))
    const run = spawnSync('node', [script], { cwd: root, encoding: 'utf8' })
    expect(run.status).toBe(1)
    expect(run.stderr).toContain('omk_example_lua/fxmanifest.lua')
    expect(run.stderr).not.toContain('omk_example_ts/fxmanifest.lua')
  })

  it('writes both manifests then verifies when run directly with --write', () => {
    const root = workspace(manifest, '0.2.0', manifest.replace('0.1.0', '0.0.9'))
    const write = spawnSync('node', [script, '--write'], { cwd: root, encoding: 'utf8' })
    expect(write.status).toBe(0)
    for (const folder of FOLDERS) expect(manifestOf(root, folder)).toContain("version '0.2.0'")
    expect(spawnSync('node', [script], { cwd: root }).status).toBe(0)
  })

  it('writes nothing when one manifest has no version line', () => {
    const root = workspace(manifest, '0.2.0', "name 'omk_example_lua'\n")
    expect(spawnSync('node', [script, '--write'], { cwd: root }).status).toBe(1)
    expect(manifestOf(root, 'omk_example_ts')).toContain("version '0.1.0'")
  })
})
