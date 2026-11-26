const { execSync } = require('child_process');

const c = (code, text) => `\x1b[${code}m${text}\x1b[0m`;

let raw = '';
process.stdin.on('data', (chunk) => (raw += chunk));
process.stdin.on('end', () => {
  const d = JSON.parse(raw || '{}');
  const model = d.model?.display_name || '?';
  const used = Math.round(d.context_window?.used_percentage || 0);

  const parts = [];

  // git 저장소가 아니거나 git이 없으면 브랜치 표시를 생략한다.
  try {
    const git = (args) =>
      execSync(`git -C "${d.workspace?.current_dir || '.'}" ${args}`, {
        stdio: ['ignore', 'pipe', 'ignore'],
      })
        .toString()
        .trim();
    const branch = git('branch --show-current');
    if (branch)
      parts.push(c('1;36', `BRANCH: ${branch}${git('status --porcelain') ? '*' : ''}`));
  } catch {}

  parts.push(c('35', `MODEL: ${model}`));

  // 사용률 색: 평소 흰색, 70% 이상 노랑, 90% 이상 빨강
  const pct = (label, p) => {
    const n = Math.round(p);
    return c(n >= 90 ? '31' : n >= 70 ? '33' : '37', `${label}: ${n}%`);
  };
  parts.push(pct('CONTEXT', used));

  // rate_limits는 구버전 CLI 페이로드엔 없다. 값이 올 때만 붙인다.
  const fiveHour = d.rate_limits?.five_hour?.used_percentage;
  const sevenDay = d.rate_limits?.seven_day?.used_percentage;
  if (fiveHour != null) parts.push(pct('5H', fiveHour));
  if (sevenDay != null) parts.push(pct('7D', sevenDay));

  const added = d.cost?.total_lines_added;
  const removed = d.cost?.total_lines_removed;
  if (added != null || removed != null) parts.push(`${c('32', `+${added || 0}`)} ${c('31', `-${removed || 0}`)}`);

  process.stdout.write(parts.join(' | '));
});
