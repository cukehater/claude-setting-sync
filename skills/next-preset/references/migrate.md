# 변환 (migrate)

## 1. 점검

1. `git status --porcelain`이 비어 있지 않으면 멈춘다. 소스를 대량으로 옮기므로 되돌릴 기준이 필요하다. 커밋하거나 `git stash -u` 하라고 안내한다.
2. 적용 전 상태를 `verify.sh --baseline`으로 기록한다(있는 스크립트만 실행). 원래 실패하던 항목을 이후 결과와 구분하는 기준이다.
3. 현재 버전, 패키지 매니저, 라우터 종류, 설정 파일, 기존 hook, 경로 alias를 확인한다.

## 2. 설정 교체

**설정은 예외 없이 프리셋을 따른다.** 유지·병합을 묻지 않는다. 바꿀 항목을 한 번 출력하고 진행한다.

| 대상 | 처리 |
|---|---|
| ESLint, Prettier, commitlint, lint-staged, husky, Vitest, Playwright, knip, steiger, Turborepo | 프리셋 파일과 스크립트로 교체. 단 기존 `turbo.json`의 `env`·`globalEnv`·`passThroughEnv`·`globalPassThroughEnv`·`globalDependencies`와 프리셋에 없는 task는 옮겨 넣는다. Turbo strict 모드는 선언하지 않은 환경 변수를 task에서 지워, 빠지면 CI·배포 빌드가 깨진다 |
| 기존 Playwright spec | `e2e/`로 옮긴다. 다른 `playwright.config.*`는 지운다 |
| Jest, Biome 등 역할이 겹치는 도구 | 제거하고 프리셋 도구로 전환. 테스트 코드는 Vitest API로 변환 |
| npm, yarn, bun | pnpm으로 전환. CI, Dockerfile, 문서의 명령과 lockfile 이름, Node 버전도 변경. Dockerfile의 `COPY`는 실제 있는 파일만 적는다 |
| Next.js, React, TypeScript, ESLint, Tailwind | 본문 3절 버전으로 업그레이드. 공식 codemod를 먼저 쓴다 |
| 커밋 type | 프리셋 목록만. 기존 히스토리의 다른 type은 추가하지 않는다 |
| `tsconfig.json` | 본문 5절의 엄격 옵션을 넣는다. `paths`를 맞추고 `baseUrl`을 지운다(TypeScript 6에서 오류). `baseUrl`에 기댄 import(`components/x`)는 `@/` 경로로 바꾼다. 나머지는 유지 |
| `next.config`, 환경 변수, 배포 설정 | 프리셋 대상이 아니므로 값은 유지. 업그레이드로 폐기된 옵션만 바꾼다(예: `images.domains` → `remotePatterns`) |
| CommonJS `.js` 파일 | `type: module`에서 깨지므로 `module.exports`·`require`를 ESM으로 바꾼다. 바꿀 수 없으면 확장자를 `.cjs`로 한다 |

옛 설정은 **삭제한다.** 남아 있으면 프리셋보다 먼저 읽힐 수 있다: `.eslintrc*`, 다른 확장자의 `eslint.config.*`·`prettier.config.*`·`commitlint.config.*`·`lint-staged.config.*`·`vitest.config.*`, `.prettierrc*`, `.lintstagedrc*`, `.commitlintrc*`, `.huskyrc*`, `jest.config.*`, `biome.json*`, `package.json`의 `eslintConfig`·`prettier`·`lint-staged`·`husky`·`commitlint`·`jest` 키.

### 순서

모노레포면 먼저 `references/monorepo.md`의 "기존 모노레포"를 처리한다.

```bash
npm pkg set packageManager="pnpm@$(npm view pnpm version)" type=module
pnpm import                    # bun은 생략
rm -rf package-lock.json yarn.lock bun.lock bun.lockb node_modules
pnpm dlx @next/codemod@latest next-async-request-api . --force   # Next.js 15 미만에서 올릴 때
pnpm dlx @next/codemod@latest middleware-to-proxy . --force      # Next.js 16 미만에서 올릴 때
```

codemod의 `--force`는 git 상태 검사만 건너뛴다. 1절에서 작업 트리를 확인했으므로 쓴다.

이어서 본문 4절의 `pnpm-workspace.yaml` 권한(`allowBuilds`·`permissions`)을 넣고 `pnpm add` 명령으로 설치하고, 걷어낸 도구를 `pnpm remove`로 지운 뒤, 본문 6절대로 설정과 스크립트를 넣는다.

기존 테스트의 실행에 필요한 항목(setup 코드, alias, mock)만 프리셋의 `vitest.config.mts`·`vitest.setup.ts`에 덧붙인다.

## 3. FSD 이동

**런타임 소스 전체를 이동한다.** 로직은 바꾸지 않고 위치, import 경로, export 방식만 바꾼다. 동작 변경이 필요하면 이동과 섞지 않고 보고에 남긴다.

### 순서

1. 라우트 폴더를 루트로 맞춘다. `src/app` → `app`, `src/pages` → `pages`, `proxy`·`middleware`·`instrumentation`도 같은 위치로.
2. `tsconfig.json`의 `paths`를 `"@/*": ["./src/*"]`로 맞춘다. 다른 alias는 이동이 끝난 뒤 없앤다.
3. `git mv`로 아래 레이어부터 옮긴다: shared → entities → features → widgets → _pages → _app. 레이어 하나를 끝낼 때마다 import를 고치고 `verify.sh typecheck`를 실행한다.
4. 라우트 파일을 재수출로 바꾼다. 레이아웃 본문은 `_app/layouts`로 옮긴다.
5. 빈 레이어에 `.gitkeep`.

### 대응표

| 기존 | 이동 |
|---|---|
| 도메인을 모르는 UI(`Button`, `Modal`) | `shared/ui` |
| API 클라이언트, 공통 fetcher | `shared/api` |
| 범용 함수·훅(`formatDate`, `useDebounce`) | `shared/lib/<주제>` |
| 환경 변수·상수 | `shared/config` |
| DB 접근 | `shared/db` |
| 도메인 타입·모델·표시용 UI(`User`, `ProductCard`) | `entities/<도메인>/{model,api,ui}` |
| 사용자 동작(로그인, 장바구니 담기, 검색) | `features/<동작>/{ui,model,api}` |
| 여러 기능을 조합한 큰 블록(헤더, 사이드바) | `widgets/<블록>/ui` |
| 페이지 본문 | `_pages/<페이지>/ui` |
| 레이아웃, Provider, 전역 스타일, 전역 store | `_app/{layouts,providers,styles,store}` |
| 라우트 핸들러 구현 | `_app/api-routes` |
| `components/`, `hooks/`, `utils/`, `types/` 묶음 폴더 | 파일별로 위 기준에 따라 해체 |

- 한 페이지에서만 쓰는 코드는 그 페이지 슬라이스에 둔다. 슬라이스를 미리 쪼개면 steiger의 `insignificant-slice`에 걸린다.
- 같은 레이어 슬라이스끼리 참조하면: 공통부를 아래 레이어로 내리거나, 위 레이어에서 조합한다.
- 순환이 생기면 슬라이스를 합친다.
- 파일을 나눌 때 hook, context, 이벤트 핸들러를 쓰는 파일마다 `'use client'`를 둔다. Server Component가 `index.ts`로 가져오면 지시어가 없는 파일에서 빌드가 깨진다.
- 테스트는 대상 파일 옆으로 옮긴다.
- 판단이 애매한 파일도 옮기고 보고에 위치와 사유를 적는다.
- 파일명이 kebab-case가 아니면 이동하면서 바꾼다. 대소문자만 다른 변경도 `git mv`로 한다.
- 문자열로 참조하는 경로(동적 import, `vi.mock`, 설정 파일의 glob, Tailwind `@source`, Storybook)도 찾아 고친다.

## 4. 검증

본문 8절의 `verify.sh`를 실행해 종료 코드 0을 만든다.

- 프리셋 규칙에 걸리는 코드는 설정이 아니라 **코드를 고친다.**
- 타입 이름 접미사, 핸들러 이름처럼 동작이 바뀌지 않는 위반은 바로 고친다.
- 엄격 옵션으로 새로 생긴 타입 오류도 옵션을 끄지 않고 코드로 고친다. 타입만 바꾸면 되는 것은 바로 고치고, 런타임 분기를 더해야 하는 것(`noUncheckedIndexedAccess`의 `undefined` 처리 등)은 아래 목록에 넣는다.
- 고치면 동작이 바뀌는 위반(`react-hooks`, 접근성 등)과 사용처가 없다고 나온 코드의 삭제는 목록을 보여주고 답을 받은 뒤 고친다.
- 1절에서 통과하던 항목이 실패하면 반드시 고친다.
- **유일한 예외:** 적용 전부터 실패하던 테스트·빌드의 로직 오류는 고치지 않고 보고한다. 이 실패만 남은 경우 종료 코드가 0이 아니어도 된다.
