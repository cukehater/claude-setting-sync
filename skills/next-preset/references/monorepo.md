# 모노레포 (Turborepo)

공용 설정은 루트에 한 벌, 앱은 `apps/web`. `packages/`는 공유할 코드가 생길 때 만든다.

```
apps/web/            # Next.js 앱: app/, src/, e2e/, vitest.*, playwright.config.ts, tsconfig.json, next.config.ts
turbo.json  pnpm-workspace.yaml  package.json
eslint.config.mjs  prettier.config.mjs  commitlint.config.mjs  lint-staged.config.mjs
steiger.config.ts  knip.json  .husky/  .gitignore  .gitattributes  .prettierignore
```

본문 5절의 tsconfig 엄격 옵션은 앱마다 넣는다. 앱들이 공용 base tsconfig를 `extends`하면 base에 둔다.

## 생성

1. 루트 `package.json`(`private`, `type: module`, `packageManager`)과 `pnpm-workspace.yaml`을 만든다.

   ```yaml
   packages:
     - apps/*
   allowBuilds:
     sharp: false
     unrs-resolver: false
     agent-browser: false
   permissions:
     agent-browser:
       skills: true
   ```
2. `create-next-app`을 `apps/web`에 실행한 뒤 앱의 `pnpm-workspace.yaml`, `pnpm-lock.yaml`, `eslint.config.mjs`와 `package.json`의 `packageManager`, `eslint`, `eslint-config-next`, `lint` 스크립트를 지운다. 앱에도 `type=module`을 설정한다.
3. 패키지를 나눠 설치한다.
   - 루트(`pnpm add -wD`): turbo, typescript, ESLint 전체, prettier, husky, lint-staged, knip, steiger, `@feature-sliced/steiger-plugin`, `@commitlint/cli`, agent-browser(설치 후 `pnpm exec agent-browser install`)
   - 앱(`pnpm --filter ./apps/web add`): next, react, react-dom / `-D` typescript, `@types/*`, vitest, `@vitejs/plugin-react`, jsdom, `@testing-library/*`, `@playwright/test`(설치 후 `pnpm --filter ./apps/web exec playwright install chromium`), Tailwind(선택)
4. 루트 `.gitignore`를 만든다. 앱의 것은 루트 `node_modules`와 `.turbo`를 막지 못한다.

   ```
   node_modules
   .turbo
   .next
   out
   build
   dist
   coverage
   test-results
   playwright-report
   *.tsbuildinfo
   next-env.d.ts
   .env*
   !.env.example
   .DS_Store
   *.pem
   ```

## 기존 모노레포 (변환)

앱과 패키지의 배치는 유지한다. `pnpm import` 전에 처리한다.

1. 루트 `package.json`의 `workspaces`를 지우고 같은 목록을 `pnpm-workspace.yaml`에 적는다.

   ```yaml
   packages:
     - apps/*
     - packages/*
   allowBuilds:
     sharp: false
     unrs-resolver: false
     agent-browser: false
   permissions:
     agent-browser:
       skills: true
   ```
2. 내부 패키지를 가리키는 버전(`*`, `^0.0.0` 등)을 모두 `workspace:*`로 바꾼다. 그대로 두면 레지스트리에서 찾다가 `pnpm import`가 실패한다.
3. 앱의 `eslint`, `eslint-config-next`, `lint` 스크립트, ESLint 설정을 지우고 루트 설정을 쓴다. 앱마다 `type=module`을 설정하고 FSD 이동을 한다.
4. npm에서 상위 `node_modules`에 기대던 의존성은 pnpm에서 보이지 않는다. 쓰는 패키지에 직접 선언한다.

## 조정값

| 파일 | 값 |
|---|---|
| `eslint.config.mjs` | `const ROOT = 'apps/*/'` |
| `steiger.config.ts` | `files: ['./apps/*/src/{_app,_pages}/**']` |
| `knip.json` | 아래로 교체 |

```json
{
  "$schema": "https://unpkg.com/knip@6/schema.json",
  "workspaces": {
    ".": { "entry": ["steiger.config.ts"] },
    "apps/*": {}
  }
}
```

`packages/`에 React 패키지가 있으면 `workspaces`에 추가한다. JSX 타입에 필요한 `@types/react`를 knip이 미사용으로 오판하며, 지우면 typecheck와 build가 깨진다.

```json
"packages/*": { "ignoreDependencies": ["@types/react"] }
```

`$schema`의 메이저는 설치한 knip에 맞춘다. 앱 폴더가 `apps/`가 아니면 실제 경로로 바꾼다. ESLint 팀 규칙은 `packages/*/src`에도 적용되며, FSD 구조와 steiger는 앱에만 적용한다.

## 스크립트

루트:

| 이름 | 값 |
|---|---|
| dev / build / typecheck / test / test:e2e / steiger | `turbo run <이름>` |
| lint / lint:fix / format / format:check / knip / prepare / browser / check / verify | 단일 앱과 동일 |

앱:

| 이름 | 값 |
|---|---|
| typecheck | `next typegen && tsc --noEmit` |
| test / test:watch | `vitest run` / `vitest` |
| test:e2e | `playwright test` |
| steiger | `steiger ./src --fail-on-warnings --config ../../steiger.config.ts` |
