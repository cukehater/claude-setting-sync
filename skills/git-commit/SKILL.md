---
name: git-commit
description: >-
  Stage all changes and write a Korean commit message in the current repo's actual convention (type(scope): 설명, single line, no body — convention verified against `git log` each time, but the description is always Korean). Use whenever the user asks to commit, "커밋해줘", "커밋 메시지 작성해줘", "변경사항 커밋", or wants staged/unstaged changes turned into a commit — don't invent a generic Conventional Commits message, derive it from this repo's history per the rules below.
---

# git-commit

"커밋 메시지 작성해줘"를 포함해 모든 요청을 커밋 실행까지 처리한다.

## 커밋 전 확인

1. `git status`로 스테이징 안 된 파일, untracked 파일을 확인한다.
2. `git diff` / `git diff --staged`로 실제 변경 내용을 파악한다(타입·스코프 판단 근거).
3. 의심스러운 파일(.env, credentials, key 등)이 있으면 내용을 확인하고 사용자에게 경고한 뒤, 포함 여부를 답받을 때까지 스테이징하지 않는다.
4. 여러 논리적 변경이 섞여 있으면(예: 기능 추가 + 무관한 설정 변경) 분리 커밋할지 사용자에게 먼저 확인한다. 커밋 하나 = 변경 하나.
5. 스테이징 여부와 무관하게 의도된 변경 전체를 커밋한다. 전부 의도된 변경이면 `git add -A`, 아니면 관련 파일만 개별 add.

## 메시지 규칙

**먼저 `git log --oneline -20`으로 현재 레포의 관례를 확인한다.** 아래는 기본값이고, 히스토리가 다르면 히스토리를 따른다. 단, 설명의 언어와 한 줄 원칙은 히스토리보다 우선한다.

포맷: `type(scope): 설명`, 스코프가 없으면 `type: 설명`

- **type**: `feat`(새 기능) `fix`(버그 수정) `chore`(포맷팅/설정/제거 등 코드 동작과 무관) `refactor`(동작 유지한 채 구조 변경) 중 하나. 레포가 다른 type(docs, test, style 등)을 쓰면 그걸 따른다.
- **scope**: 히스토리에 실제로 나타나는 분류(디렉터리명, 패키지명, 모듈·기능명 등)를 쓴다. 변경이 한 곳에 국한될 때만 단다. 여러 곳에 걸치거나 레포 전역 변경(gitignore, 포매터 설정 등)이거나 히스토리에 스코프가 없으면 생략한다.
- **설명**: **항상 한국어.** 명사형 종결("~추가", "~처리", "~수정"), 마침표 없음. type·scope 키워드, 코드 식별자, 라이브러리명은 원문 그대로 둔다.
- **한 줄**: body, footer, 트레일러(`Co-Authored-By` 등)를 넣지 않는다.
- **히스토리가 없거나 너무 적은 레포**: `type: 설명` 형태에 한국어 설명을 쓴다.

패턴 예시(특정 레포의 로그가 아니다):
```
스코프 있음:   feat(auth): 소셜 로그인 연동 추가
스코프 없음:   fix: 목록 페이지 무한 스크롤 중복 호출 수정
스코프 있음:   refactor(api): 페이지네이션 헬퍼 분리
스코프 없음:   chore: eslint v9로 올림
```

## 실행

1. 위 규칙으로 메시지를 쓴다.
2. `git commit -m "type(scope): 설명"` — heredoc 없이 한 줄 그대로.
3. `git status`로 커밋 성공을 확인한다.
4. hook이 실패하면 원인을 고치고 새로 커밋한다. 레포 정책과 무관하게 amend는 금지한다.
