import js from '@eslint/js'
import { defineConfig } from 'eslint/config'
import tseslint from 'typescript-eslint'

const noComments = {
  meta: { type: 'suggestion', schema: [], messages: { comment: 'Pas de commentaire : renomme plutôt.' } },
  create(context) {
    return {
      Program() {
        context.sourceCode.getAllComments().forEach((comment) => context.report({ loc: comment.loc, messageId: 'comment' }))
      },
    }
  },
}

const stringComparison = 'BinaryExpression[operator=/^[=!]==?$/]:not([left.operator="typeof"]) > Literal[raw=/^[\'"]/]'
const nativesMessage = 'Les natives restent dans client/main.ts et server/main.ts.'
const browserGlobals = ['structuredClone', 'queueMicrotask'].map((name) => ({ name, message: `${name} est absent du V8 du jeu côté client.` }))

const valibotActionsWithoutEncoder = ['bytes', 'minBytes', 'maxBytes', 'notBytes', 'graphemes', 'minGraphemes', 'maxGraphemes', 'notGraphemes', 'words', 'minWords', 'maxWords', 'notWords']
const valibotImport = {
  name: 'valibot',
  importNames: valibotActionsWithoutEncoder,
  message: 'Les actions par octets, graphèmes et mots comptent avec TextEncoder ou Intl.Segmenter, absents du V8 du jeu côté client : importe les autres actions par leur nom.',
}

const local = { rules: { 'no-comments': noComments } }

export default defineConfig(
  { ignores: ['**/node_modules/', '**/coverage/', 'tools/', 'eslint.config.js', 'vitest.config.ts', 'release/', '**/dist/'] },
  js.configs.recommended,
  ...tseslint.configs.recommendedTypeChecked,
  { plugins: { local } },
  {
    files: ['**/*.ts'],
    languageOptions: {
      parserOptions: {
        project: ['./tsconfig.client.json', './tsconfig.server.json', './tsconfig.test.json'],
        tsconfigRootDir: import.meta.dirname,
      },
    },
    rules: {
      'local/no-comments': 'error',
      '@typescript-eslint/no-magic-numbers': ['error', { ignore: [0, 1, -1], ignoreEnums: true, ignoreReadonlyClassProperties: true, ignoreTypeIndexes: true, detectObjects: false }],
      'no-restricted-syntax': ['error',
        { selector: stringComparison, message: 'Compare avec un membre de vocabulaire, pas une chaîne.' },
        { selector: 'SwitchCase > Literal[raw=/^[\'"]/]', message: 'Utilise un membre de vocabulaire dans les case.' },
      ],
      'id-length': ['error', { min: 3, properties: 'never', exceptions: ['x', 'y', 'z', 'id', 'ui', 'on', 'to', 'at', 'ok', 'v', '_'] }],
      'id-denylist': ['error', 'ctx', 'idx', 'msg', 'err', 'cb', 'evt', 'tmp', 'val', 'obj', 'arr', 'str', 'num', 'res', 'req', 'fn', 'm', 'e'],
      'max-lines': ['error', { max: 250, skipBlankLines: true }],
      'max-lines-per-function': ['error', { max: 40, skipBlankLines: true }],
      'prefer-const': 'error',
      'no-param-reassign': ['error', { props: true }],
      '@typescript-eslint/prefer-readonly': 'error',
      '@typescript-eslint/explicit-function-return-type': ['error', { allowExpressions: true, allowTypedFunctionExpressions: true }],
      'no-restricted-properties': ['error', { object: 'Date', property: 'now', message: 'Date.now n\'est jamais une horloge.' }, { object: 'performance', property: 'now', message: 'performance.now est absent du V8 du jeu côté client.' }],
    },
  },
  {
    files: ['src/**/*.ts'],
    ignores: ['src/**/main.ts'],
    rules: {
      'no-restricted-imports': ['error', { paths: [valibotImport], patterns: [{ group: ['@citizenfx/*'], message: nativesMessage }] }],
      'no-restricted-globals': ['error', ...browserGlobals],
    },
  },
  { files: ['src/**/main.ts'], rules: { 'no-restricted-imports': ['error', { paths: [valibotImport] }] } },
  { files: ['test/**/*.ts'], rules: { 'max-lines-per-function': 'off', '@typescript-eslint/no-magic-numbers': 'off', 'max-lines': 'off' } },
)
