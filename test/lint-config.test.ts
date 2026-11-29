import { ESLint } from 'eslint'
import tseslint from 'typescript-eslint'
import { describe, expect, it } from 'vitest'

const CLIENT_FILE = 'src/omk_example_ts/client/notes-list.ts'
const MAIN_FILE = 'src/omk_example_ts/client/main.ts'
const IMPORT_RULE = 'no-restricted-imports'
const RULE_OFF = 'off'
const LINT_TIMEOUT = 30_000

async function configuredRule(file: string, ruleId: string): Promise<unknown> {
  const config = (await new ESLint().calculateConfigForFile(file)) as { rules?: Record<string, unknown> }
  return config.rules?.[ruleId]
}

async function importErrors(file: string, code: string): Promise<number> {
  const eslint = new ESLint({
    overrideConfigFile: true,
    overrideConfig: [{ files: ['**/*.ts'], languageOptions: { parser: tseslint.parser }, rules: { [IMPORT_RULE]: ((await configuredRule(file, IMPORT_RULE)) ?? RULE_OFF) as never } }],
  })
  const [result] = await eslint.lintText(code, { filePath: 'fixture.ts' })
  return result?.messages.filter((message) => message.ruleId === IMPORT_RULE).length ?? 0
}

describe('the lint covers the tests of the tools', () => {
  it('lints test/tools, and leaves out only the tools folder at the root', async () => {
    const eslint = new ESLint()

    expect(await eslint.isPathIgnored('test/tools/release.test.ts')).toBe(false)
    expect(await eslint.isPathIgnored('tools/release.mjs')).toBe(true)
  })
})

describe.each([CLIENT_FILE, MAIN_FILE])('the valibot rule on %s', (file) => {
  it.each([
    "import { maxBytes } from 'valibot'",
    "import { bytes as lengthInBytes } from 'valibot'",
    "import { maxGraphemes } from 'valibot'",
    "import { minWords } from 'valibot'",
    "import * as valibot from 'valibot'",
    "import * as v from 'valibot'",
  ])('refuses %s: it counts with TextEncoder or Intl.Segmenter, absent from the game', async (code) => {
    expect(await importErrors(file, code)).toBe(1)
  }, LINT_TIMEOUT)

  it('accepts the actions that do not need them, imported by name', async () => {
    expect(await importErrors(file, "import { object, string, maxLength } from 'valibot'")).toBe(0)
  }, LINT_TIMEOUT)
})

describe('the rule on the natives', () => {
  it('still refuses @citizenfx outside the main files', async () => {
    expect(await importErrors(CLIENT_FILE, "import '@citizenfx/client'")).toBe(1)
    expect(await importErrors(MAIN_FILE, "import '@citizenfx/client'")).toBe(0)
  }, LINT_TIMEOUT)
})
