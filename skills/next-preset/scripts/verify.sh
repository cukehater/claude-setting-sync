#!/usr/bin/env bash
# 프로젝트 검사를 한 번에 실행한다. 통과는 한 줄, 실패는 로그 끝부분만 출력한다.
#
# 사용법 (저장소 루트에서):
#   verify.sh                  전체: 스크립트 7종 + FSD 구조 + tsconfig 엄격 옵션 + 설정 일치 + hook + commitlint + 버전
#   verify.sh lint steiger     지정한 스크립트만
#   verify.sh --baseline       적용 전 상태 기록: 있는 스크립트만 실행, 항상 0으로 종료
#
# 종료 코드: 실패가 하나라도 있으면 1
set -uo pipefail
export CI=1 NO_COLOR=1 FORCE_COLOR=0 NEXT_TELEMETRY_DISABLED=1

[ -f package.json ] || { echo "ERROR: package.json이 없다. 저장소 루트에서 실행한다." >&2; exit 2; }

ALL="format:check lint typecheck test steiger knip build"
baseline=0; full=0
if [ "${1:-}" = "--baseline" ]; then baseline=1; set -- $ALL
elif [ $# -eq 0 ]; then full=1; set -- $ALL
fi

if [ -f pnpm-lock.yaml ]; then pm=pnpm
elif [ -f yarn.lock ]; then pm=yarn
elif ls bun.lock* >/dev/null 2>&1; then pm=bun
else pm=npm
fi

LOG=$(mktemp -d)
fail=0
ok()  { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }
has() { node -e 'process.exit(require(process.cwd()+"/package.json").scripts?.[process.argv[1]]?0:1)' "$1"; }

for s in "$@"; do
  if ! has "$s"; then
    if [ "$baseline" -eq 1 ]; then printf 'SKIP  %s (스크립트 없음)\n' "$s"; else bad "$s (스크립트 없음)"; fi
    continue
  fi
  out="$LOG/${s//:/-}.log"; t=$SECONDS
  if "$pm" run "$s" >"$out" 2>&1 </dev/null; then
    ok "$s ($((SECONDS - t))s)"
  else
    bad "$s ($((SECONDS - t))s) 로그: $out"
    grep -v '^[[:space:]]*$' "$out" | tail -30 | sed 's/^/      /'
  fi
done

if [ "$full" -eq 1 ]; then
  # FSD: 레이어 6개가 있고, 비었으면 .gitkeep이 있고, 파일이 있으면 .gitkeep이 없다
  apps=$(find . -maxdepth 3 -name package.json -not -path '*/node_modules/*' -exec grep -lE '"next"[[:space:]]*:' {} +)
  [ -n "$apps" ] || bad "next 의존성이 있는 앱을 찾을 수 없다"
  for app in $apps; do
    app=$(dirname "$app")
    # next를 peer·dev 의존성으로만 둔 공유 패키지(packages/ui 등)는 앱이 아니다
    [ -d "$app/app" ] || [ -d "$app/pages" ] || continue
    issue=""
    for l in _app _pages widgets features entities shared; do
      d="$app/src/$l"
      if [ ! -d "$d" ]; then issue="$issue $l(없음)"; continue; fi
      n=$(find "$d" -type f ! -name .gitkeep | wc -l)
      if [ "$n" -eq 0 ] && [ ! -f "$d/.gitkeep" ]; then issue="$issue $l(.gitkeep 없음)"; fi
      if [ "$n" -gt 0 ] && [ -f "$d/.gitkeep" ]; then issue="$issue $l(.gitkeep 불필요)"; fi
    done
    if [ -z "$issue" ]; then ok "FSD 레이어 ($app)"; else bad "FSD 레이어 ($app):$issue"; fi

    # tsconfig: extends·주석까지 해석한 값으로 엄격 옵션을 본다
    missing=$("$pm" exec tsc -p "$app" --showConfig 2>/dev/null | node -e '
      let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
        let o = {}; try { o = JSON.parse(s).compilerOptions ?? {} } catch {}
        console.log(["strict", "noUncheckedIndexedAccess", "noImplicitOverride", "exactOptionalPropertyTypes"].filter((k) => o[k] !== true).join(" "))
      })')
    if [ -z "$missing" ]; then ok "tsconfig 엄격 옵션 ($app)"; else bad "tsconfig 엄격 옵션 ($app) 누락: $missing"; fi
  done

  # 설정: 조정할 일이 없는 파일은 프리셋과 같아야 하고, 프리셋보다 먼저 읽힐 수 있는 옛 설정이 없어야 한다
  A="$(cd "$(dirname "$0")/../assets" && pwd)"
  diffs=""
  for f in prettier.config.mjs commitlint.config.mjs lint-staged.config.mjs husky/pre-commit husky/commit-msg; do
    case "$f" in husky/*) t=".$f" ;; *) t="$f" ;; esac
    diff -q --strip-trailing-cr "$A/$f" "$t" >/dev/null 2>&1 || diffs="$diffs $t"
  done
  if [ -z "$diffs" ]; then ok "프리셋 설정 일치"; else bad "프리셋과 다르거나 없는 설정:$diffs"; fi

  old=$(find . -maxdepth 3 -not -path '*/node_modules/*' -type f \( \
    -name '.eslintrc*' -o -name '.prettierrc*' -o -name '.lintstagedrc*' -o -name '.commitlintrc*' -o -name '.huskyrc*' \
    -o -name 'jest.config.*' -o -name 'biome.json*' \
    -o \( -name 'eslint.config.*' ! -name '*.mjs' \) -o \( -name 'prettier.config.*' ! -name '*.mjs' \) \
    -o \( -name 'commitlint.config.*' ! -name '*.mjs' \) -o \( -name 'lint-staged.config.*' ! -name '*.mjs' \) \
    -o \( -name 'vitest.config.*' ! -name '*.mts' \) -o -name package-lock.json -o -name yarn.lock -o -name 'bun.lock*' \))
  keys=$(find . -maxdepth 3 -name package.json -not -path '*/node_modules/*' -exec node -e '
    for (const f of process.argv.slice(1)) { const p = JSON.parse(require("fs").readFileSync(f, "utf8"));
      for (const k of ["eslintConfig", "prettier", "lint-staged", "husky", "commitlint", "jest"]) if (p[k] !== undefined) console.log(f + "#" + k) }' {} +)
  old=$(printf '%s\n%s\n' "$old" "$keys" | sed '/^$/d')
  if [ -z "$old" ]; then ok "옛 설정 없음"; else bad "옛 설정이 남아 있다"; printf '%s\n' "$old" | sed 's/^/      /'; fi

  hp=$(git config core.hooksPath 2>/dev/null)
  if [ "$hp" = ".husky/_" ] && [ -f .husky/pre-commit ] && [ -f .husky/commit-msg ]; then
    ok "git hook"
  else
    bad "git hook (core.hooksPath='$hp'). pnpm run prepare를 실행한다"
  fi

  cl() { printf '%b' "$2" | pnpm exec commitlint >/dev/null 2>&1; c=$?; { [ "$1" = ok ] && [ $c -eq 0 ]; } || { [ "$1" = no ] && [ $c -eq 1 ]; } || wrong="$wrong [$2]"; }
  wrong=""
  cl ok 'feat(auth): 로그인 추가'
  cl ok 'design: 버튼 색상 수정'
  cl no 'feat: add login'
  cl no 'feature: 로그인 추가'
  cl no 'feat: 로그인 추가.'
  cl no 'feat: 로그인 추가\n\n본문'
  if [ -z "$wrong" ]; then ok "commitlint 6건"; else bad "commitlint 판정이 다르다:$wrong"; fi

  echo "INFO  latest가 아닌 패키지 (보고용):"
  if [ -f pnpm-workspace.yaml ] && grep -q '^packages:' pnpm-workspace.yaml; then r=-r; else r=""; fi
  pnpm outdated $r --format json 2>/dev/null | node -e '
    let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{
      const e=Object.entries(JSON.parse(s||"{}"));
      console.log(e.length?e.map(([k,v])=>"      "+k+" "+v.current+" (latest "+v.latest+")").join("\n"):"      없음")})'
fi

[ "$baseline" -eq 1 ] && exit 0
[ "$fail" -eq 0 ] && echo "전체 통과" || echo "실패 있음"
exit "$fail"
