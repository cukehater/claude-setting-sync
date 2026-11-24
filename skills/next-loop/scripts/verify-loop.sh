#!/usr/bin/env bash
# 루프 설정이 실제로 동작하는지 훅에 가짜 입력을 넣어 확인한다. 통과는 한 줄, 실패는 사유만 출력한다.
# 사용법 (저장소 루트에서): verify-loop.sh
set -uo pipefail
[ -f package.json ] || { echo "ERROR: package.json이 없다. 저장소 루트에서 실행한다." >&2; exit 2; }
export CLAUDE_PROJECT_DIR="$PWD"
H=.claude/hooks
fail=0
ok()  { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }
json() { printf '{"tool_input":{"file_path":"%s"}}' "$1"; }

# 파일
for f in $H/protect-files.sh $H/lint-changed.sh $H/quality-gate.sh; do
  [ -x "$f" ] || bad "$f 없음 또는 실행 권한 없음"
done
node -e 'const h=require("./.claude/settings.json").hooks||{};for(const k of ["PreToolUse","PostToolUse","Stop"])if(!h[k])process.exit(1)' 2>/dev/null \
  && ok ".claude/settings.json 훅 3종" || bad ".claude/settings.json 훅 누락"
for f in .claude/agents/reviewer.md docs/progress.md .mcp.json; do [ -f "$f" ] || bad "$f 없음"; done
grep -q '^@AGENTS.md' CLAUDE.md 2>/dev/null && ok "CLAUDE.md → @AGENTS.md" || bad "CLAUDE.md에 @AGENTS.md 없음"
grep -q 'BEGIN:team-loop-rules' AGENTS.md 2>/dev/null && ok "AGENTS.md 팀 규칙" || bad "AGENTS.md에 팀 규칙 블록 없음"
node -e 'const s=require("./package.json").scripts||{};for(const k of ["check","verify","test:e2e"])if(!s[k])process.exit(1)' \
  && ok "check·verify·test:e2e 스크립트" || bad "check·verify·test:e2e 스크립트 누락"

# protect-files: 막을 것은 exit 2, 허용할 것은 exit 0
p() { json "$2" | "$H/protect-files.sh" >/dev/null 2>&1; [ $? -eq "$1" ] || wrong="$wrong $2"; }
wrong=""
p 2 "$PWD/.env"; p 2 "$PWD/.env.local"; p 2 "$PWD/pnpm-lock.yaml"; p 2 "$PWD/.git/config"
p 0 "$PWD/.env.example"; p 0 "$PWD/package.json"; p 0 "$PWD/src/env.ts"
[ -z "$wrong" ] && ok "protect-files 7건" || bad "protect-files 판정이 다르다:$wrong"

# lint-changed: 위반 파일은 exit 2, 정상 파일과 ignore 대상은 exit 0
app=$(ls -d apps/*/ 2>/dev/null | head -1)   # 모노레포면 첫 앱, 단일이면 빈 값
tmp="${app}src/shared/loop-check-tmp.ts"
mkdir -p "${app}src/shared"
printf 'export const value: any = 1\n' > "$tmp"
json "$PWD/$tmp" | "$H/lint-changed.sh" >/dev/null 2>&1; c1=$?
printf 'export const value = 1\n' > "$tmp"
json "$PWD/$tmp" | "$H/lint-changed.sh" >/dev/null 2>&1; c2=$?
rm -f "$tmp"
json "$PWD/${app}next-env.d.ts" | "$H/lint-changed.sh" >/dev/null 2>&1; c3=$?
[ "$c1" -eq 2 ] && [ "$c2" -eq 0 ] && [ "$c3" -eq 0 ] && ok "lint-changed (위반 2, 정상 0, ignore 0)" \
  || bad "lint-changed 종료 코드 위반=$c1 정상=$c2 ignore=$c3 (기대 2 0 0)"

# quality-gate: stop_hook_active면 검사 없이 통과
echo '{"stop_hook_active": true}' | "$H/quality-gate.sh" >/dev/null 2>&1 && ok "quality-gate 재진입 통과" || bad "quality-gate가 stop_hook_active에서 막는다"

[ "$fail" -eq 0 ] && echo "전체 통과" || echo "실패 있음"
exit "$fail"
