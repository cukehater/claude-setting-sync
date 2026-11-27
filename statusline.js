const c = (code, text) => `\x1b[${code}m${text}\x1b[0m`;

let raw = '';
process.stdin.on('data', (chunk) => (raw += chunk));
process.stdin.on('end', () => {
  const d = JSON.parse(raw || '{}');
  const model = d.model?.display_name || '?';
  const used = Math.round(d.context_window?.used_percentage || 0);

  const parts = [];

  parts.push(c('90', `MODEL: ${model}`));

  const pct = (label, p) => c('90', `${label}: ${Math.round(p)}%`);
  parts.push(pct('CONTEXT', used));

  // rate_limits는 구버전 CLI 페이로드엔 없다. 값이 올 때만 붙인다.
  const fiveHour = d.rate_limits?.five_hour;
  const sevenDay = d.rate_limits?.seven_day?.used_percentage;
  if (fiveHour?.used_percentage != null) {
    // resets_at은 unix 초. 5H 리셋 시각을 한국시간 HH:MM으로 붙인다.
    let reset = '';
    if (fiveHour.resets_at != null) {
      const time = new Date(fiveHour.resets_at * 1000).toLocaleTimeString('en-GB', {
        timeZone: 'Asia/Seoul',
        hour: '2-digit',
        minute: '2-digit',
        hourCycle: 'h23',
      });
      reset = c('90', `(${time})`);
    }
    parts.push(pct('5H', fiveHour.used_percentage) + reset);
  }
  if (sevenDay != null) parts.push(pct('7D', sevenDay));

  const added = d.cost?.total_lines_added;
  const removed = d.cost?.total_lines_removed;
  if (added != null || removed != null) {
    parts.push(`${c('32', `+${added || 0}`)} ${c('31', `-${removed || 0}`)}`);
  }

  process.stdout.write(parts.join(c('90', ' | ')));
});
