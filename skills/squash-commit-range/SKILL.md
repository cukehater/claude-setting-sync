---
name: squash-commit-range
description: 지정한 커밋 범위에서 서로 연관된(같은 파일을 건드린) 인접 커밋들을 묶어 커밋 개수를 최소화한다. 묶음 계획을 먼저 보여주고 승인받은 뒤에만 히스토리를 고친다. "커밋 합쳐줘", "커밋 정리해줘", "커밋 스쿼시", "커밋 개수 줄여줘", "히스토리 정리", "PR 올리기 전에 커밋 깔끔하게", "리뷰 수정 커밋들 원래 커밋에 넣어줘", "이 범위 커밋 하나로" 같은 요청이면 반드시 이 스킬을 쓸 것. 사용자가 "스쿼시"나 "rebase"라는 단어를 안 쓰고 그냥 "커밋이 너무 많다", "커밋 지저분하다"고만 해도 이 스킬을 제안한다. 커밋 하나를 새로 만드는 건 git-commit 스킬 소관이고, 이 스킬은 이미 있는 커밋들을 합치는 쪽이다.
---

# squash-commit-range

이미 만들어진 커밋들을 합쳐 히스토리를 읽기 좋게 만든다. 히스토리 재작성이므로 **계획을 보여주고 승인을 받은 뒤에만** 실행한다.

## 하는 일과 하지 않는 일

**한다:** 인접한 커밋을 묶어 개수를 줄인다. 최종 트리(코드 내용)는 한 글자도 바뀌지 않는다.

**하지 않는다:** 커밋 순서 변경. 연관돼 보여도 멀리 떨어진 커밋은 따로 남긴다. 재배치는 충돌을 부르고, 충돌을 기계적으로 풀면 "트리가 안 바뀐다"는 유일한 안전 보장이 깨진다. 재배치가 꼭 필요하면 사용자에게 알리고 직접 하게 한다.

**하지 않는다:** `git push`. force-push가 필요하면 무엇을 밀어야 하는지 알려주고 사용자가 직접 하게 한다.

## 1단계: 범위 확정

범위를 `<base>..<head>` 형태로 만든다. `<base>`는 **합치지 않고 그대로 둘 마지막 커밋**이며 범위에 포함되지 않는다.

- "마지막 3개" → `HEAD~3..HEAD`
- "이 브랜치에서 한 작업 전부" → `git merge-base <기준브랜치> HEAD`의 결과를 base로
- "abc123부터" → `abc123^..HEAD` (abc123도 합칠 대상이면 `^`가 필요하다)
- 범위를 안 줬으면 `git log --oneline -20`을 보여주고 어디까지인지 묻는다

범위가 모호하면 진행하지 않는다. base가 틀리면 남의 커밋까지 합친다.

## 2단계: 안전 점검

실행 전에 전부 확인한다. 하나라도 걸리면 멈추고 사용자에게 알린다.

```bash
git status --porcelain              # 비어 있어야 한다
git rev-parse --abbrev-ref HEAD     # 현재 브랜치
git log --oneline <base>..<head>    # 대상 커밋
git merge-base --is-ancestor <base> HEAD || echo "base가 HEAD의 조상이 아님"
git rev-list --merges <base>..HEAD  # 비어 있어야 한다
for s in rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD; do
  if [ -e "$(git rev-parse --git-path "$s")" ]; then echo "진행 중: $s"; fi
done
```

- **워킹트리가 더럽다** → 멈춘다. `reset --hard`가 커밋 안 된 변경을 지운다. 커밋하거나 `git stash -u` 하라고 안내한다.
- **rebase/merge/cherry-pick 진행 중** → 멈춘다.
- **base가 HEAD의 조상이 아니다** → 범위가 잘못됐다. 멈춘다.
- **머지 커밋이 있다** → 멈춘다. 합치면 병합 구조가 조용히 평탄화된다. 3단계 스크립트는 범위 안만 막으므로, 함께 다시 쌓는 범위 뒤 커밋까지 여기서 본다.

### 이미 푸시된 커밋이 범위에 있으면

```bash
OLDEST=$(git rev-list --reverse <base>..HEAD | head -1)
git branch -r --contains "$OLDEST"                  # 출력이 있으면 푸시된 커밋이 범위에 있다
git rev-list --count <base>..HEAD                   # 다시 쓰이는 커밋 수
git rev-list --count <base>..HEAD --not --remotes   # 그중 로컬 전용 커밋 수 (차이 = 푸시된 커밋 수)
```

upstream만 보면 `-u` 없이 푸시한 브랜치를 놓치므로 모든 원격 추적 브랜치를 본다.

푸시된 커밋이 있으면 **진행 전에 경고한다.** 다른 사람이 그 커밋 위에서 작업 중이면 충돌이 난다. 경고에 담을 것:

- 어느 원격 브랜치인지
- 몇 개 커밋이 다시 쓰이는지
- 반영하려면 `git push --force-with-lease`가 필요하고, 사용자가 직접 해야 한다는 것

사용자가 명시적으로 확인해야 진행한다. "알아서 해"나 침묵은 확인이 아니다.

## 3단계: 그룹 계산

```bash
bash "<SKILL_DIR>/scripts/group-commits.sh" <base>..<head>
```

`<SKILL_DIR>`는 이 스킬이 로드될 때 제시되는 base directory 절대경로다. 스크립트는 유저 레벨(`~/.claude/skills/`)에 있으므로 프로젝트 상대경로(`.claude/skills/...`)로 부르지 않는다.

인접한 커밋을 훑으며 파일 집합이 겹치면 같은 그룹으로 묶는다. 겹침은 전이적이다 — `c1(A)`, `c2(A,B)`, `c3(B)`는 한 그룹이다.

출력은 그룹마다 `GROUP<n>` / `COMMIT` 줄들 / `LAST`(그룹 마지막 커밋의 전체 SHA) / `FILES` 순이다. 5단계에서 `LAST`를 쓴다. 범위에 빈 커밋이 있으면 스크립트가 멈춘다. 사용자에게 알린다.

스크립트 결과는 출발점이다. 아래 경우엔 손으로 조정하고 **이유를 계획에 적는다**:
- 사용자가 "전부 하나로"라고 했다 → 전체를 한 그룹으로 본다(4단계 승인은 받는다).
- 명백히 다른 두 작업이 공용 파일(설정, 배럴 파일, 타입 정의) 하나 때문에 붙었다 → 쪼갤지 사용자에게 묻는다.
- 그룹이 커밋 하나짜리다 → 메시지까지 그대로 둔다.

## 4단계: 계획 제시 — 여기서 멈춘다

이 형식으로 보여주고 승인을 기다린다.

```
커밋 N개 → M개

[그룹 1] 3개 → 1개
  a1b2c3d feat(rop): 로그인 폼 추가
  e4f5g6h fix(rop): 로그인 폼 유효성 검사 누락 처리
  i7j8k9l style(rop): 로그인 폼 간격 조정
  파일: apps/rop/modules/auth/LoginForm.tsx, apps/rop/modules/auth/schema.ts
  새 메시지: feat(rop): 로그인 폼 추가

[그룹 2] 1개 → 1개 (그대로)
  m0n1o2p chore: prettier 설정 갱신

푸시 상태: 로컬 전용 (force-push 불필요)
백업: 실행 전 squash-backup-<타임스탬프> 브랜치를 만든다
```

범위가 HEAD에서 끝나지 않으면 **범위 뒤 커밋의 SHA도 전부 바뀐다.** 몇 개인지 계획에 반드시 적는다.

새 커밋 메시지는 `git-commit` 스킬 규칙을 따른다: `type(scope): 설명` 한 줄, 설명은 항상 한국어, 본문·마침표·워터마크·트레일러 없음.

- 그룹 안에서 타입이 섞이면(`feat` + `fix` + `style`) 작업의 **본질**을 고른다. 새 기능을 만들다 자기 버그를 고쳤으면 `feat`다.
- "무엇을 합쳤는가"가 아니라 "무엇을 했는가"를 쓴다. `feat: 로그인 폼 추가 및 수정 3건 반영`처럼 쓰지 않는다.

사용자가 그룹이나 메시지를 고치자고 하면 반영하고 다시 보여준다.

## 5단계: 실행

승인을 받은 뒤에만 실행한다. 셸 변수는 Bash 호출 사이에 유지되지 않는다. `ORIG`, `BACKUP`, `PAIRS`는 한 호출 안에서 쓰거나, 출력해 두고 다음 호출에서 실제 값으로 바꿔 넣는다.

되돌아갈 지점을 만들고 **실제로 생겼는지 확인한다.** 복구가 전부 이 백업에 의존한다.

```bash
ORIG=$(git rev-parse HEAD)
BACKUP="squash-backup-$(date +%Y%m%d-%H%M%S)"
git branch "$BACKUP"
git rev-parse --verify "$BACKUP^{commit}" >/dev/null || exit 1   # 실패하면 여기서 멈춘다
echo "ORIG=$ORIG BACKUP=$BACKUP"
```

그룹을 오래된 순서대로 쌓는다. **커밋할 때마다 새 SHA를 그룹의 `LAST`와 짝지어 적어 둔다** — 6단계의 경계 대조에 쓴다.

```bash
git branch -f _squash_tmp <base>
PAIRS=""

# 그룹마다 반복 (오래된 것부터):
git reset --hard <그룹의 LAST SHA>
git reset --soft _squash_tmp
git commit -m "<승인된 메시지>"
PAIRS="$PAIRS $(git rev-parse HEAD):<그룹의 LAST SHA>"
git branch -f _squash_tmp HEAD

# 모든 그룹이 끝난 뒤:
git branch -D _squash_tmp
echo "PAIRS=$PAIRS"
```

범위가 HEAD에서 끝나지 않으면 `_squash_tmp`를 지우기 전에, 범위 뒤 커밋을 각각 1개짜리 그룹으로 보고 원래 메시지로 같은 방식으로 쌓는다. 트리를 그대로 옮기므로 충돌은 나지 않는다.

`reset --hard`가 워킹트리를 그 커밋 상태로 옮기고 `reset --soft`가 브랜치 포인터만 그룹 시작점으로 되돌려, 차이 전체가 스테이징된다. `checkout <sha> -- .`는 파일 삭제를 놓치므로 쓰지 않는다.

## 6단계: 검증

```bash
bash "<SKILL_DIR>/scripts/verify-squash.sh" "$ORIG" "$BACKUP" $PAIRS
```

**종료 코드가 0이어야 한다.** 스크립트가 보는 것: 백업이 살아 있는가, 백업이 `ORIG`를 가리키는가, 최종 트리가 원본과 같은가, 그룹 경계마다 스냅샷이 원본과 같은가, 워킹트리가 깨끗한가.

비교는 `git diff`가 아니라 **트리 해시**(`git rev-parse <커밋>^{tree}`)로 한다:

- `git diff`는 **차이가 있어도 종료 코드가 0**이라 자동 판정에 쓸 수 없다. 사람이 읽을 요약이 필요하면 `git diff --exit-code --stat "$ORIG" HEAD`처럼 `--exit-code`를 붙인다.
- 트리 SHA는 모든 경로·파일 모드·blob 내용의 Merkle 해시라 같으면 바이트 단위로 같고, diff 관련 git 설정에 영향받지 않는다.
- 최종 HEAD만 보면 중간이 어긋나도 통과하므로 경계마다 대조한다.

**실패하면 추측해서 고치지 말고 즉시 되돌린다.** 스크립트가 복구 명령을 출력한다:

```bash
git reset --hard "$BACKUP"
```

백업까지 없으면 `git reflog`에서 `$ORIG`를 찾아 `git branch squash-backup-recovered $ORIG`로 먼저 고정한 뒤 되돌린다. 무엇이 어긋났는지 사용자에게 그대로 보여준다.

통과하면 결과를 보고한다:

```bash
git log --oneline <base>..HEAD
```

- 백업 브랜치 이름과, 확인 후 `git branch -D <백업>`으로 지우면 된다는 것을 안내한다. 지우는 건 사용자 몫이다.
- 푸시된 커밋이 섞여 있었다면 `git push --force-with-lease` 명령을 적어 주되 실행은 사용자가 한다. `--force`는 그 사이 원격에 올라온 남의 커밋을 덮어쓰므로 안내하지 않는다.

## 예시

**예시 1 — 리뷰 수정 커밋 흡수**

입력: "리뷰 받고 고친 커밋들 원래 커밋에 넣어줘, HEAD~4부터"

`HEAD~4..HEAD`의 4개가 전부 같은 컴포넌트 파일을 건드려 한 그룹. 계획을 보여주고 승인받아 `feat(rop): 자녀 정보 카드 추가` 하나로 합친다. `verify-squash.sh` 통과 확인, 백업 브랜치 안내.

**예시 2 — 섞인 범위**

입력: "이 브랜치 커밋 정리해줘"

`git merge-base develop HEAD`로 base를 잡으니 9개. 그룹 3개 중 하나는 커밋 1개짜리(설정 파일 단독 변경)라 그대로 둔다. 9개 → 3개 계획을 제시.

**예시 3 — 푸시된 범위**

입력: "마지막 5개 합쳐줘"

`git branch -r --contains`가 `origin/feature/x`를 출력하고 로컬 전용이 2개 — 5개 중 3개가 이미 푸시됐다. 계획을 보여주기 전에 경고하고, 사용자가 명시적으로 확인한 뒤 진행한다. 완료 후 force-push 명령을 안내하되 실행하지 않는다.
