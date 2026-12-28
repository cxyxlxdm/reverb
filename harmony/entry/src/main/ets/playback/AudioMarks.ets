import { Chapter, Episode } from '../model/Models';
import { EpisodeNote } from '../store/NoteStore';

export class AudioMark {
  ms: number;
  title: string;
  note: boolean;
  constructor(ms: number, title: string, note: boolean) {
    this.ms = ms;
    this.title = title;
    this.note = note;
  }
}

export function timelineMarks(ep: Episode | null, notes: EpisodeNote[], chapters: Chapter[], total: number): AudioMark[] {
  const marks: AudioMark[] = [];
  if (ep === null || total <= 0 || ep.isLive) return marks;
  notes.forEach((n: EpisodeNote) => {
    if (n.episode.id === ep.id && n.episode.audioUrl === ep.audioUrl && n.positionMs >= 0 && n.positionMs <= total) {
      marks.push(new AudioMark(n.positionMs, n.text, true));
    }
  });
  chapters.forEach((c: Chapter) => {
    if (c.startMs >= 0 && c.startMs <= total) marks.push(new AudioMark(c.startMs, c.title, false));
  });
  return marks.sort((a: AudioMark, b: AudioMark) => a.ms - b.ms);
}

export function groupMarks(marks: AudioMark[], span: number, width: number): AudioMark[][] {
  const groups: AudioMark[][] = [];
  const gap = 14 * span / Math.max(1, width);
  marks.forEach((item: AudioMark) => {
    const group = groups[groups.length - 1];
    if (group !== undefined && item.ms - group[0].ms < gap) group.push(item);
    else groups.push([item]);
  });
  return groups;
}

export function hitMark(groups: AudioMark[][], at: number, span: number, width: number): AudioMark[] {
  let closest: AudioMark[] = [];
  let distance = 10 * span / Math.max(1, width);
  for (let i = 0; i < groups.length; i++) {
    const diff = Math.abs(groups[i][0].ms - at);
    if (diff <= distance) {
      distance = diff;
      closest = groups[i];
    }
  }
  return closest;
}
