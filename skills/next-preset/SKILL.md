---
name: next-preset
description: 신규 웹 앱을 만들거나 기존 프로젝트를 표준 환경으로 변환하는 프로젝트 환경 프리셋. Next.js + React 19 + TypeScript + pnpm(Tailwind·Turborepo 모노레포는 선택)에 ESLint, Prettier, Vitest, Playwright, husky, lint-staged, knip, steiger, commitlint와 FSD(Feature-Sliced Design) 구조를 적용하고 전체 검사 통과까지 확인한다. 옵션 없이 쓰면 새 프로젝트를 생성하고, `migrate` 옵션이면 기존 프로젝트를 변환한다. "프로젝트 세팅해줘", "새 웹 앱 만들어줘", "Next 프로젝트 시작", "보일러플레이트", "환경 구성", "프리셋 적용", "FSD 구조로 바꿔줘", "FSD 적용", "린트·커밋 규칙 세팅", "husky·commitlint 붙여줘", "모노레포로 시작", "터보레포 구성", "기존 프로젝트 마이그레이션", "/next-preset", "/next-preset migrate" 같은 요청이면 반드시 이 스킬을 쓴다. 사용자가 도구 이름을 말하지 않고 "새 프로젝트 하나 파자", "이 레포도 우리 표준으로 맞춰줘"라고만 해도 쓴다. 이미 환경이 갖춰진 프로젝트에서 기능을 구현하거나 설정 하나만 고치는 일은 대상이 아니다.
argument-hint: "[migrate]"
---

# next-preset

신규·기존 프로젝트에 같은 환경을 적용하고 모든 검사가 통과하는 상태로 넘긴다. `assets/`의 설정 파일은 실제 설치·빌드로 검증한 것이므로 새로 쓰지 말고 복사해 조정한다.

## 1. 모드

| 인자 | 모드 | 대상 | 추가로 읽을 파일 |
|---|---|---|---|
| (없음) | **생성** | 새 프로젝트 | `references/fsd-nextjs.md` |
| `migrate` | **변환** | 현재 프로젝트 | `references/fsd-nextjs.md`, `references/migrate.md` |

인자 없이 말로 요청했으면 뜻으로 정한다. "새로 만들어줘"는 생성, "이 레포를 맞춰줘", "FSD로 바꿔줘"는 변환이다.

모드와 상태가 맞지 않으면 바꾸지 않고 멈춘다.

- 생성인데 대상 폴더에 `package.json`이 있음 → 기존 프로젝트이므로 `migrate`를 안내한다. 변환은 소스 전체를 옮기므로 임의로 전환하지 않는다.
- 변환인데 `package.json`이 없음 → 옵션 없이 쓰도록 안내한다.
- 변환인데 Next.js 프로젝트가 아님 → 대상이 아님을 알린다.

`pnpm-workspace.yaml`의 `packages`, `turbo.json`, `workspaces` 중 하나가 있거나 사용자가 모노레포를 선택하면 `references/monorepo.md`도 읽는다.

## 2. 질문

이미 답한 것은 묻지 않는다. AskUserQuestion으로 한 번에 묻는다.

- 생성: 프로젝트 이름, Tailwind 사용 여부, 모노레포 여부
- 변환: Tailwind가 없을 때만 사용 여부. 설정은 묻지 않고 전부 프리셋으로 바꾼다

## 3. 버전

**모든 패키지는 최신 stable을 쓴다.** 기억에 의존하지 말고 레지스트리에서 설치 시점에 확인한다.

- `pnpm add <패키지>@latest`로 설치한다. prerelease 태그(`next`, `rc`, `beta`, `canary`)는 쓰지 않는다.
- `pnpm peers check`로 충돌을 확인한다. 핵심 패키지의 latest를 다른 도구가 지원하지 않으면 **지원 범위 안의 최신 stable**로 내리고 사유를 보고한다.
- TypeScript는 typescript-eslint의 peer 범위가 상한이다. 범위를 넘으면 ESLint가 동작하지 않는다.

  ```bash
  npm view "typescript@$(npm view typescript-eslint@latest peerDependencies.typescript)" version --json   # 목록의 마지막 stable
  ```
- `@types/node`는 사용 중인 Node 메이저에 맞춘다.
- React는 19 메이저의 최신 stable을 쓴다.
- `eslint-plugin-import`·`eslint-plugin-jsx-a11y`·`eslint-plugin-react`·`tsconfck`의 peer 경고는 알려진 것이다. 앞의 셋은 `eslint-config-next`(16.4 이상)가 ESLint 10에서 동작하게 처리한다. 다른 경고는 확인한다.
- pnpm의 릴리스 유예 정책 때문에 latest보다 약간 낮은 버전이 설치될 수 있다. 우회하지 않고 보고에 적는다. `pnpm outdated`(`verify.sh`의 INFO)도 같은 유예를 적용해 이 패키지를 보여주지 않으므로 주요 패키지는 `npm view <패키지> version`과 직접 비교한다.
- `packageManager`를 최신 pnpm으로 바꾸면 메이저가 올라갈 수 있다(예: 10 → 12). pnpm 12의 `pnpm-lock.yaml`은 pnpm 10이 읽지 못한다(`ERR_PNPM_BROKEN_LOCKFILE`). 팀원과 CI의 pnpm 버전을 고정해 쓰고 있으면 보고에 적는다.

## 4. 설치

시작 전에 Node가 설치할 패키지의 `engines`를 만족하는지 확인한다(특히 lint-staged, jsdom, steiger, commitlint, agent-browser). 낮으면 멈추고 필요한 버전을 알린다.

### 생성 (단일)

```bash
pnpm dlx create-next-app@latest <이름> --ts --eslint --app --tailwind --no-src-dir --import-alias "@/*" \
  --use-pnpm --empty --disable-git --skip-install --no-react-compiler --cache-components --agents-md --no-agent-feedback --yes
```

Tailwind를 쓰지 않으면 `--no-tailwind`. 저장된 선호값에 결과가 좌우되지 않도록 옵션을 생략하지 않는다.

`pnpm add` 전에 `pnpm-workspace.yaml`을 아래 내용으로 바꾼다. create-next-app이 쓴 `ignoredBuiltDependencies`는 같은 의미의 `allowBuilds: false`로 옮긴다. pnpm 12는 결정이 없는 build script를 오류(`ERR_PNPM_IGNORED_BUILDS`)로 처리해 설치가 멈춘다. agent-browser의 build(postinstall)는 패키지에 없는 플랫폼용 바이너리 다운로드라 거부하고, 번들 스킬은 허용한다. 허용한 스킬은 설치할 때 `.claude/skills/agent-browser`에 링크되고 pnpm이 만든 `.gitignore`로 커밋에서 빠진다.

```yaml
allowBuilds:
  sharp: false
  unrs-resolver: false
  agent-browser: false
permissions:
  agent-browser:
    skills: true
```

```bash
cd <이름>
npm pkg set packageManager="pnpm@$(npm view pnpm version)" type=module
pnpm add next@latest react@latest react-dom@latest
pnpm add -D typescript@<3절에서 정한 버전> @types/node@<Node 메이저> @types/react@latest @types/react-dom@latest \
  eslint@latest @eslint/js@latest eslint-config-next@latest eslint-config-prettier@latest \
  eslint-plugin-check-file@latest eslint-plugin-react-refresh@latest \
  eslint-plugin-simple-import-sort@latest eslint-plugin-unused-imports@latest prettier@latest \
  vitest@latest @vitejs/plugin-react@latest jsdom@latest \
  @testing-library/react@latest @testing-library/dom@latest @testing-library/jest-dom@latest \
  husky@latest lint-staged@latest knip@latest steiger@latest @feature-sliced/steiger-plugin@latest \
  @commitlint/cli@latest agent-browser@latest @playwright/test@latest
pnpm exec agent-browser install   # Chrome을 ~/.agent-browser에 받는다
pnpm exec playwright install chromium
```

Tailwind를 쓰면 create-next-app이 넣은 Tailwind 패키지도 `@latest`로 올린다.

`eslint-plugin-react`, `eslint-plugin-react-hooks`, `eslint-plugin-jsx-a11y`, `typescript-eslint`, `globals`는 직접 설치하지 않는다. `eslint-config-next`가 등록한 플러그인을 쓰며, 중복 등록하면 ESLint가 실패한다.

## 5. FSD 구조

`references/fsd-nextjs.md`대로 만든다. 요약:

```
app/                 # Next.js 라우트. 페이지·레이아웃·라우트 핸들러는 재수출만
e2e/                 # Playwright spec
src/
  _app/  _pages/  widgets/  features/  entities/  shared/
```

레이어 6개는 쓸 파일이 없어도 만들고, **비어 있는 레이어에 `.gitkeep`** 을 둔다. 파일이 생긴 레이어의 `.gitkeep`은 지운다. 슬라이스·세그먼트는 실제 코드가 있을 때만 만든다.

`tsconfig.json`의 `compilerOptions`에 `paths`와 엄격 옵션을 넣는다. 나머지 create-next-app 기본값은 유지한다.

```json
"paths": { "@/*": ["./src/*"] },
"strict": true,
"noUncheckedIndexedAccess": true,
"noImplicitOverride": true,
"exactOptionalPropertyTypes": true
```

## 6. 설정 파일

| assets | 복사 위치 | 조정 |
|---|---|---|
| `eslint.config.mjs` | 루트 | 모노레포면 `ROOT` |
| `prettier.config.mjs`, `commitlint.config.mjs`, `lint-staged.config.mjs` | 루트 | 없음 |
| `prettierignore`, `gitattributes` | `.prettierignore`, `.gitattributes` | 없음 |
| `steiger.config.ts` | 루트 | 모노레포면 `files` 경로 |
| `knip.json` | 루트 | 모노레포면 교체 |
| `vitest.config.mts`, `vitest.setup.ts` | 앱 루트 | 없음 |
| `playwright.config.ts` | 앱 루트 | 없음 |
| `husky/*` | `.husky/` | 없음 |
| `turbo.json` | 루트 | 모노레포만 |

`.gitattributes`는 필수다. Windows에서 CRLF로 체크아웃되면 Prettier 검사와 hook이 깨진다. 모노레포의 조정값은 `references/monorepo.md`에 있다.

단일 앱 스크립트:

```bash
npm pkg set \
  scripts.dev="next dev" scripts.build="next build" scripts.start="next start" \
  scripts.lint="eslint . --max-warnings=0" scripts.lint:fix="eslint . --fix" \
  scripts.format="prettier --write ." scripts.format:check="prettier --check ." \
  scripts.typecheck="next typegen && tsc --noEmit" \
  scripts.test="vitest run" scripts.test:watch="vitest" scripts.test:e2e="playwright test" \
  scripts.steiger="steiger ./src --fail-on-warnings" scripts.knip="knip" scripts.prepare="husky" \
  scripts.browser="agent-browser" \
  scripts.check="pnpm typecheck && pnpm lint && pnpm test && pnpm steiger && pnpm knip" \
  scripts.verify="pnpm check && pnpm build && pnpm test:e2e"
```

`check`는 커밋 전 빠른 확인이다. pre-commit hook이 막는 검사를 모두 포함해야 `check` 통과 후 커밋에서 다시 막히지 않는다. `verify`는 빌드와 e2e까지 포함한 전체 확인이다. 8절의 `verify.sh`와는 별개다. `verify.sh`는 프리셋 적용 결과를 검사하고, `pnpm verify`는 개발 중에 쓴다.

`browser` 스크립트를 빼지 않는다. agent-browser는 코드에서 import하지 않아 스크립트가 없으면 knip이 unused devDependency로 판정한다.

ESLint 경고는 에디터에서는 경고로 보이지만 `lint`와 커밋에서는 막는다.

`.gitignore`에 Playwright 산출물을 추가한다.

```
/test-results/
/playwright-report/
```

## 7. git hook

| hook | 실행 |
|---|---|
| pre-commit | lint-staged(ESLint·Prettier) → typecheck → steiger → knip |
| commit-msg | commitlint |

테스트(`test`, `test:e2e`)는 hook에 넣지 않는다. 수동으로 실행한다.

git 저장소가 아니면 `git init -b main`. 이어서 `pnpm run prepare`를 **직접 실행**하고 `git config core.hooksPath`가 `.husky/_`인지 확인한다(`verify.sh`도 검사한다). 설치할 것이 없으면 `pnpm install`이 prepare를 건너뛰어 hook이 조용히 동작하지 않는다.

### 커밋 메시지 규칙

`type(scope): 설명` 또는 `type: 설명`, 한 줄.

- **type**: `build` 빌드·의존성·번들 변경 / `chore` 기타 작업 / `ci` CI 설정 / `design` 스타일 변경 / `docs` 문서만 변경 / `feat` 새 기능 / `fix` 버그 수정 / `perf` 성능 개선 / `refactor` 리팩토링 / `revert` 이전 커밋 되돌리기 / `style` 포맷·공백 / `test` 테스트 추가·수정
- **scope**: 선택. 변경이 한 곳에 국한될 때만 쓴다.
- **설명**: 한국어, 명사형 종결("~추가", "~수정", "~처리"), 마침표 없음. 코드 식별자와 라이브러리명은 원문 그대로.
- 본문, footer, 트레일러를 넣지 않는다.

commitlint는 명사형 종결을 제외한 규칙을 검사한다. 명사형 종결은 기계 판정이 부정확해 작성자가 지킨다.

## 8. 검증

검사 명령을 하나씩 실행하지 않고 번들 스크립트로 한 번에 실행한다. `<SKILL_DIR>`는 이 스킬이 로드될 때 제시되는 base directory 절대경로다.

```bash
pnpm lint:fix; pnpm format
bash "<SKILL_DIR>/scripts/verify.sh"              # 저장소 루트에서
bash "<SKILL_DIR>/scripts/verify.sh" lint steiger  # 수정 중에는 실패한 것만
```

format:check·lint·typecheck·test·steiger·knip·build, FSD 레이어와 `.gitkeep`, tsconfig 엄격 옵션, 프리셋 설정 일치와 옛 설정 잔존, git hook 연결, commitlint 판정을 확인한다. 통과는 한 줄, 실패는 로그 끝부분만 출력하므로 스크립트 내용이나 전체 로그를 읽을 필요가 없다. **마지막 전체 실행의 종료 코드가 0이어야 한다**(변환의 예외는 `references/migrate.md` 4절).

`test:e2e`는 `verify.sh`에 넣지 않는다. dev 서버와 브라우저가 필요해 느리다. 설치를 마치면 `pnpm test:e2e`를 한 번 따로 실행해 통과를 확인하고 결과를 보고에 적는다.

Vitest는 테스트 파일이 하나도 없으면 실패한다. 테스트가 없는 프로젝트에는 홈 페이지 테스트 하나를 둔다(`references/fsd-nextjs.md`).

실패는 원인을 고친다. 규칙을 끄거나 `ignore`에 넣어 통과시키지 않는다. 도구 오탐이 확실하면 범위를 가장 좁게 예외 처리하고 사유를 주석과 보고에 남긴다.

## 9. 보고

커밋하지 않는다. 다음을 보고한다.

- 설치 버전. latest가 아닌 패키지(`verify.sh`의 INFO와 3절의 유예 확인)는 사유와 함께
- 8절 검증 결과(명령별)와 `test:e2e` 결과
- 예외 처리한 규칙과 사유
- 변환: 이동·교체한 파일, 원래부터 실패하던 항목

보고 끝에 next-loop 스킬(에이전트 훅, 완료 기준, reviewer)을 이어서 적용할지 묻는다.
