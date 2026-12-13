# Lint setup for Escape Hatches

Prefer **Oxlint** for new setups. Keep **ESLint** in projects that already use it unless a migration is requested. Merge these examples into the existing config; don't install another linter just for this skill. Add the unnecessary-Effect plugin only when the user wants enforcement.

## Oxlint (preferred)

Choose one config format below. Use Oxlint's native `react` plugin for the Hooks baseline; no `eslint-plugin-react-hooks` dependency is needed for these two rules. To also use the unnecessary-Effect rules, add the JS plugin:

```sh
npm install -D eslint-plugin-react-you-might-not-need-an-effect
```

### TypeScript config with the warning preset

```ts
// oxlint.config.ts
import effects from 'eslint-plugin-react-you-might-not-need-an-effect'
import { defineConfig } from 'oxlint'

export default defineConfig({
  plugins: ['react'],
  jsPlugins: ['eslint-plugin-react-you-might-not-need-an-effect'],
  rules: {
    'react/rules-of-hooks': 'error',
    'react/exhaustive-deps': 'warn',
    ...effects.configs.recommended.rules,
  },
})
```

Spread only the preset's `rules`, not the whole ESLint config. Swap `recommended` for `strict` to make those rules errors. TypeScript configs require a [compatible Node.js runtime](https://oxc.rs/docs/guide/usage/linter/config.html).

### JSON config with selected rules

`.oxlintrc.json`:

```json
{
  "plugins": ["react"],
  "jsPlugins": ["eslint-plugin-react-you-might-not-need-an-effect"],
  "rules": {
    "react/rules-of-hooks": "error",
    "react/exhaustive-deps": "warn",
    "react-you-might-not-need-an-effect/no-derived-state": "warn",
    "react-you-might-not-need-an-effect/no-event-handler": "warn"
  }
}
```

For the baseline alone, omit `jsPlugins` and the unnecessary-Effect rule entries or preset spread.

## ESLint

```sh
npm install -D eslint-plugin-react-hooks eslint-plugin-react-you-might-not-need-an-effect
```

### Flat config

```js
// eslint.config.mjs
import reactHooks from 'eslint-plugin-react-hooks'
import effects from 'eslint-plugin-react-you-might-not-need-an-effect'

export default [
  reactHooks.configs.flat.recommended,
  effects.configs.recommended,
  {
    files: ['**/*.{js,mjs,cjs,jsx}'],
    languageOptions: { parserOptions: { ecmaFeatures: { jsx: true } } },
    rules: {
      'react-hooks/rules-of-hooks': 'error',
      'react-hooks/exhaustive-deps': 'warn',
      // Optional: promote one pattern before the whole preset.
      // 'react-you-might-not-need-an-effect/no-derived-state': 'error',
    },
  },
]
```

The Hooks preset already enables both baseline rules; the explicit entries show their IDs and severities. For the baseline alone, omit the Effect plugin import and preset. Keep the project's existing TS/TSX parser configuration and file globs. On older plugin versions without `configs.flat.recommended`, check the installed version's docs or register `reactHooks` under `plugins: { 'react-hooks': reactHooks }` and enable the baseline rules directly.

### Legacy `.eslintrc` (existing projects only)

```json
{
  "extends": [
    "plugin:react-hooks/recommended",
    "plugin:react-you-might-not-need-an-effect/legacy-recommended"
  ],
  "parserOptions": {
    "ecmaVersion": 2022,
    "sourceType": "module",
    "ecmaFeatures": { "jsx": true }
  }
}
```

Use `legacy-strict` only after triaging warnings. This format requires an ESLint version that still supports legacy config.

## Unnecessary Effect rules

| Rule | Catches |
|------|---------|
| `no-derived-state` | `setState` in Effect to mirror props/state |
| `no-chain-state-updates` | cascading `setState` chains in Effects |
| `no-event-handler` | “submit flag” / prop-change as fake events |
| `no-adjust-state-on-prop-change` | partial state adjust on prop change |
| `no-reset-all-state-on-prop-change` | full reset → should use `key` |
| `no-pass-live-state-to-parent` | `onChange(state)` from Effect |
| `no-pass-data-to-parent` | fetch-then-callback-to-parent via Effect |
| `no-external-store-subscription` | store subscribe → use `useSyncExternalStore` |
| `no-initialize-state` | `useEffect(() => setState(...), [])` init |

## Optional companion rules

| Purpose | Oxlint | ESLint |
|---|---|---|
| Flag synchronous state updates in Effects | `react/set-state-in-effect` (where available) | `react-hooks/set-state-in-effect` (in current Hooks recommended presets) |
| Flag unhandled Promises in typed projects | `typescript/no-floating-promises` with type-aware linting enabled | `@typescript-eslint/no-floating-promises` with typed linting configured |

Check support on the installed versions, especially `useEffectEvent` checks for React 19.2+ projects. Don't assume native Oxlint and the ESLint Hooks plugin catch identical patterns.

## Rollout

1. Start with the unnecessary-Effect lint at `recommended` severity (warnings), or warn on a small subset.
2. Fix the root cause where possible; keep suppressions narrow and explain which external system the Effect synchronizes with. Don't suppress exhaustive dependencies to control when an Effect runs.
3. Promote the preset to `strict` (errors) after triage.

## Sources

- [Oxlint JS plugins](https://oxc.rs/docs/guide/usage/linter/js-plugins.html) and [type-aware linting](https://oxc.rs/docs/guide/usage/linter/type-aware.html)
- [React Hooks ESLint plugin](https://github.com/facebook/react/tree/main/packages/eslint-plugin-react-hooks#readme)
- [Unnecessary-Effect plugin setup](https://github.com/NickvanDyke/eslint-plugin-react-you-might-not-need-an-effect#configuration)
