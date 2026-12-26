// 收藏是独立标记。编辑器只替换当前歌曲的歌单，不改其他歌曲或播放历史。
export function assignPlaylists(tags: Record<string, string[]>, name: string, selected: string[]): Record<string, string[]> {
  const result: Record<string, string[]> = {};
  Object.keys(tags).forEach((key: string) => { if (key !== name) result[key] = tags[key]; });
  const keys = new Set<string>(selected.filter((key: string) => key !== '*' && key.trim().length > 0));
  if ((tags[name] ?? []).includes('*')) keys.add('*');
  if (keys.size) result[name] = Array.from(keys);
  return result;
}

export function indicatorCenter(centers: number[], progress: number): number {
  const page = Math.max(0, Math.min(centers.length - 1, progress));
  const index = Math.floor(page);
  const start = centers[index];
  return start + ((centers[index + 1] ?? start) - start) * (page - index);
}
