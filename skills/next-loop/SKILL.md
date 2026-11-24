---
name: next-loop
description: next-preset으로 만든(또는 변환한) Next.js 프로젝트에 에이전트 루프 엔지니어링 환경을 얹는다. Claude Code 훅 3종(파일 보호, 편집 후 린트, Stop 품질 게이트), AGENTS.md 완료 기준·금지 사항, reviewer 서브에이전트, docs/progress.md 상태 파일, next-devtools MCP, next-dev-loop 연결을 구성하고 훅이 실제로 동작하는지 확인한다. "루프 엔지니어링", "에이전트 루프 세팅", "하네스 구성", "Stop 훅 품질 게이트", "에이전트가 완료라고 거짓말 못 하게", "AGENTS.md 완료 기준", "리뷰어 에이전트 붙여줘", "/next-loop" 같은 요청이면 반드시 이 스킬을 쓴다. next-preset 작업을 마친 직후 이어서 쓰고, 사용자가 "에이전트가 알아서 검증하게 만들어줘"라고만 해도 쓴다. 프로젝트 도구 세팅(ESLint, Vitest 등)은 next-preset 소관이고, 개별 기능 구현이나 일회성 런타임 확인(next-dev-loop)은 대상이 아니다.
---

# next-loop

에이전트가 스스로 틀렸다는 사실을 사람보다 먼저, 기계적으로 알게 만드는 환경을 프로젝트에 남긴다. 스킬이 끝나도 루프는 레포 파일(훅, AGENTS.md, 서브에이전트, 상태 파일)로 계속 돈다. 그래서 지시는 레포에 쓰고, 이 스킬은 그것을 설치하고 확인하는 일만 한다.

루프는 주기가 다른 세 겹이다.

| 루프 | 주기 | 이 스킬이 두는 것 |
|---|---|---|
| 내부 | 편집마다, 턴마다 | PostToolUse 린트, Stop `pnpm check`, next-devtools MCP |
| 검증 | 기능마다 | AGENTS.md 완료 기준(next-dev-loop, Playwright), reviewer 서브에이전트 |
| 외부 | PR마다 | husky pre-commit(프리셋), `pnpm verify` |

싼 검사는 자주, 비싼 검사는 드물게 둔다. `next build`와 e2e를 Stop 훅에 넣지 않는 이유다. 턴마다 몇 분씩 걸리면 루프가 멈춘다.

## 1. 점검

전제가 맞지 않으면 설치하지 않고 멈춘다. 훅이 부르는 명령이 없으면 모든 턴이 실패하기 때문이다.

- `package.json`에 `check`, `verify`, `test:e2e` 스크립트가 있고 `pnpm-lock.yaml`이 있다. 없으면 next-preset을 먼저 적용하라고 안내한다.
- `next` 16.3 이상. 미만이면 `/_next/mcp`와 `get_compilation_issues`가 없어 next-dev-loop가 동작하지 않는다. `pnpm next upgrade`를 안내한다.
- `agent-browser` 0.31.1 이상(`pnpm exec agent-browser --version`). next-dev-loop의 하한이다.
- `.claude/settings.json`, `AGENTS.md`, `CLAUDE.md`, `.mcp.json`이 이미 있으면 덮어쓰지 않고 병합한다(3절).

## 2. 설치

`<SKILL_DIR>`는 이 스킬의 base directory 절대경로다. 모노레포면 저장소 루트에 둔다.

| assets | 복사 위치 |
|---|---|
| `hooks/*.sh` | `.claude/hooks/` (실행 권한 `chmod +x`) |
| `settings.json` | `.claude/settings.json` |
| `agents/reviewer.md` | `.claude/agents/reviewer.md` |
| `progress.md` | `docs/progress.md` |
| `mcp.json` | `.mcp.json` |
| `agents-rules.md` | `AGENTS.md` 끝에 덧붙임 |

`CLAUDE.md`가 없으면 `@AGENTS.md` 한 줄로 만든다. 있으면 첫 줄에 `@AGENTS.md`가 있는지 보고 없으면 넣는다. Claude 외 에이전트(Codex, Cursor)도 같은 AGENTS.md를 읽으므로 규칙은 AGENTS.md에만 쓴다.

AGENTS.md의 `<!-- BEGIN:nextjs-agent-rules -->` 블록은 `next dev`가 관리한다. 건드리지 않고 그 아래에 팀 블록을 붙인다. 팀 블록이 이미 있으면(`BEGIN:team-loop-rules`) 교체한다.

next-dev-loop 스킬이 프로젝트(`.claude/skills/next-dev-loop`)나 사용자 전역(`~/.claude/skills/next-dev-loop`)에 없으면 설치를 안내한다. 팀원 모두가 쓰게 하려면 프로젝트 쪽에 둔다.

```bash
pnpm dlx skills add vercel/next.js --skill next-dev-loop
```

## 3. 병합 규칙

- `.claude/settings.json`: 기존 `hooks`의 같은 이벤트 배열에 항목을 추가한다. 같은 command가 이미 있으면 건너뛴다. 다른 키(permissions 등)는 그대로 둔다.
- `.mcp.json`: `mcpServers`에 `next-devtools`만 추가한다.
- `docs/progress.md`: 이미 있으면 건드리지 않는다. 사람이 쓴 상태 기록이다.
- `.claude/agents/reviewer.md`: 같은 이름이 있으면 덮어쓰지 않고 차이를 보고한다.

## 4. 훅의 역할

각 훅은 짧은 출력만 에이전트에게 넘긴다(`tail`). 긴 로그는 맥락만 소모한다.

| 훅 | 이벤트 | 동작 | 막을 때 |
|---|---|---|---|
| `protect-files.sh` | PreToolUse `Read\|Edit\|Write` | `.env*`(`.env.example` 제외), `pnpm-lock.yaml`, `.git/` 접근 차단 | exit 2 |
| `lint-changed.sh` | PostToolUse `Edit\|Write` | 고친 파일 하나만 Prettier + `eslint --fix` | 남은 ESLint 오류가 있으면 exit 2 |
| `quality-gate.sh` | Stop | 코드·루트 설정 변경이 있고 마지막 통과 이후 달라졌으면 `pnpm check`. 통과 상태는 `.git/quality-gate.pass`에 기록 | 실패하면 exit 2로 종료를 막음 |

`quality-gate.sh`는 `stop_hook_active`가 true면 바로 통과한다. 막은 뒤 다시 막으면 무한 루프가 되기 때문이다. 에이전트는 한 번 더 고칠 기회를 얻고, 그래도 실패하면 사람에게 넘어간다.

`protect-files.sh`는 Read·Edit·Write 도구만 막는다. Bash로 `cat .env`를 하는 것까지는 막지 못한다. 이건 AGENTS.md의 금지 규칙과 권한 설정 몫이다.

## 5. 검증

```bash
bash "<SKILL_DIR>/scripts/verify-loop.sh"   # 저장소 루트에서
pnpm check
```

`verify-loop.sh`는 훅 파일·설정·지침의 존재와 함께 훅에 가짜 입력을 넣어 판정을 확인한다. protect-files 7건, lint-changed(위반 파일은 exit 2, 정상 파일은 0, ignore 대상은 0), quality-gate 재진입 통과를 본다. **종료 코드가 0이어야 한다.** `pnpm check`가 실패하면 Stop 훅이 첫 턴부터 막으므로 먼저 통과시킨다.

훅 설정은 Claude Code를 재시작해야 적용된다. `.mcp.json`의 서버는 처음 열 때 승인을 묻는다.

## 6. 보고

커밋하지 않는다. 다음을 보고한다.

- 설치·병합한 파일과 병합 방식
- `verify-loop.sh`, `pnpm check` 결과
- next-dev-loop 설치 위치(프로젝트 또는 전역), next·agent-browser 버전
- 사용자가 할 일: Claude Code 재시작, `.mcp.json` 승인
