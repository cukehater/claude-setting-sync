# Next.js에서의 FSD

공식 가이드(feature-sliced.design의 "Usage with Next.js") 기준이다. 적용 전에 공식 문서를 확인하고, 이 문서와 다르면 공식 문서를 따르고 보고한다.

## 구조

Next.js의 `app`·`pages` 폴더와 이름이 겹치므로 FSD의 app·pages 레이어는 **라우터 종류와 무관하게 둘 다** `_app`·`_pages`로 쓴다. Next.js 라우트 폴더는 루트에 두고 `src`에는 FSD 코드만 둔다.

```
app/                        # Next.js App Router
  layout.tsx
  page.tsx
  api/example/route.ts
proxy.ts                    # 필요할 때. 라우트 폴더와 같은 위치
instrumentation.ts          # 필요할 때. 라우트 폴더와 같은 위치
src/
  _app/                     # 전역 설정. 세그먼트: layouts, providers, styles, api-routes 등 (ui 금지)
  _pages/                   # 슬라이스
  widgets/                  # 슬라이스
  features/                 # 슬라이스
  entities/                 # 슬라이스
  shared/                   # 세그먼트: api, config, lib, ui 등
```

- import는 아래 방향만: `_app → _pages → widgets → features → entities → shared`. 같은 레이어의 슬라이스끼리는 import하지 않는다.
- `processes` 레이어는 폐기됐으므로 만들지 않는다.
- `_app`과 `shared`는 슬라이스 없이 세그먼트로 나눈다.
- 슬라이스 안의 세그먼트는 목적으로 이름 짓는다(`ui`, `api`, `model`, `lib`, `config`). `components`, `hooks`, `types`, `utils`는 쓰지 않는다.
- 파일·폴더명은 kebab-case.
- 전역·모듈 타입 보강(`declare global`, `declare module`)은 `.d.ts`에 둔다. 외부가 정한 이름이라 명명 규칙에서 제외된다.

## Public API

- 슬라이스는 `index.ts`로만 노출한다. `shared`는 세그먼트마다 `index.ts`를 둔다(`ui`·`lib`은 그 안의 폴더마다).
- 레이어 루트(`src/features/index.ts`)에는 index를 두지 않는다.
- `export *` 대신 이름을 명시한다.
- 서버 전용 모듈이 `index.ts`를 거쳐 클라이언트 모듈 그래프로 새면 빌드가 깨진다. 이때 서버 전용 항목(Server Component, `server-only` 데이터 접근 함수)을 `index.server.ts`로 분리하고, `server-only`를 import하는 코드가 생기면 그때 `pnpm add server-only@latest`로 설치한다. 설치하지 않으면 Vitest와 knip이 실패하고, 쓰지 않으면서 설치하면 knip이 실패한다. Vitest용 mock은 `vitest.setup.ts`에 있다.

## 라우트

페이지와 레이아웃은 재수출만 한다.

```tsx
// app/example/page.tsx
export { ExamplePage as default, metadata } from '@/_pages/example'
```

```tsx
// app/layout.tsx
export { metadata, RootLayout as default } from '@/_app/layouts'
```

레이아웃 본문을 `app/`에 두지 않는다. steiger는 `src`만 보므로 `app/`에서만 쓰는 위젯을 참조 없는 슬라이스로 판정한다.

`metadata`는 슬라이스에서 export할 때만 함께 재수출한다. `dynamic`·`revalidate` 같은 라우트 세그먼트 설정은 Next.js가 정적으로 읽으므로 라우트 파일에 직접 쓴다.

라우트 핸들러는 `_app`의 `api-routes` 세그먼트에 둔다.

```ts
// app/api/example/route.ts
export { getExampleData as GET } from '@/_app/api-routes'
```

- DB 쿼리는 `shared/db`에 두고, 캐시·재검증 로직은 쿼리와 같은 곳에 둔다.
- 엔드포인트가 많으면 모노레포의 별도 패키지로 분리하는 것을 제안한다.
- `middleware`는 Next.js 16부터 `proxy`로 이름이 바뀌었다.

### Pages Router (기존 프로젝트)

라우트는 루트 `pages/`에 두고 같은 방식으로 재수출한다. Custom App은 `src/_app/custom-app/custom-app.tsx`에 두고 `pages/_app.tsx`에서 재수출한다. API 라우트는 `_app/api-routes`에서 `{ config, handler }`로 내보내고 `pages/api/`에서 `config`와 default export로 연결한다.

## 신규 프로젝트 초기 파일

| 파일 | 내용 |
|---|---|
| `src/_app/styles/globals.css` | Tailwind를 쓰면 create-next-app의 `app/globals.css`를 이동 |
| `src/_app/layouts/root-layout.tsx` | `app/layout.tsx`의 본문을 이동. `export const RootLayout`, `export const metadata`, 전역 CSS는 `../styles/globals.css`로 import |
| `src/_app/layouts/index.ts` | `export { metadata, RootLayout } from './root-layout'` |
| `app/layout.tsx` | `export { metadata, RootLayout as default } from '@/_app/layouts'` |
| `src/_pages/home/ui/home-page.tsx` | `export const HomePage = () => { ... }` |
| `src/_pages/home/index.ts` | `export { HomePage } from './ui/home-page'` |
| `src/_pages/home/ui/home-page.test.tsx` | 제목이 보이는지 확인하는 테스트 하나 |
| `e2e/home.spec.ts` | `/`에 접속해 제목이 보이는지 확인하는 Playwright 테스트 하나 |
| `app/page.tsx` | `export { HomePage as default } from '@/_pages/home'` |
| `src/{widgets,features,entities,shared}/.gitkeep` | 빈 파일 |

`<html lang>`은 서비스 언어에 맞춘다.

## steiger

- `fsd/typo-in-layer-name`이 `_app`·`_pages`를 오타로 잘못 판정한다. 설정에서 이 두 폴더만 제외한다.
- `fsd/insignificant-slice`는 참조가 없거나 하나뿐인 슬라이스를 오류로 본다. 참조하는 쪽이 하나면 그 슬라이스로 합치고, 재사용이 생길 때 분리한다. `_app`에서만 쓰는 것은 예외로 허용된다.
