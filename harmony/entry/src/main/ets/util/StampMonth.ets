import { Stamp } from '../store/StampStore';

export class StampMonth {
  months: string[] = [];
  byDay: Map<string, Stamp[]> = new Map<string, Stamp[]>();

  constructor(rows: Stamp[]) {
    const seen = new Set<string>();
    for (const s of rows) {
      if (seen.has(s.episodeId)) continue;
      seen.add(s.episodeId);
      let month = '';
      let day = 0;
      if (s.createdAt > 0 && s.createdAt < 253402300800000) {
        const date = new Date(s.createdAt < 100000000000 ? s.createdAt * 1000 : s.createdAt);
        month = date.getFullYear().toString() + '-' + (date.getMonth()+1).toString().padStart(2, '0');
        day = date.getDate();
      }
      if (!this.months.includes(month)) this.months.push(month);
      const key = month + '/' + day.toString();
      const items = this.byDay.get(key) ?? [];
      items.push(s);
      this.byDay.set(key, items);
    }
    this.months.sort().reverse();
  }

  items(month: string, day: number): Stamp[] {
    return this.byDay.get(month + '/' + day.toString()) ?? [];
  }

  lastDay(month: string): number {
    for (let day = 31; day > 0; day--) {
      if (this.items(month, day).length > 0) return day;
    }
    return 0;
  }

  days(month: string): number[] {
    if (!month) return [];
    const parts = month.split('-');
    const start = new Date(Number(parts[0]), Number(parts[1])-1, 1);
    const end = new Date(Number(parts[0]), Number(parts[1]), 0);
    const result: number[] = [];
    for (let n = 0; n < (start.getDay()+6)%7; n++) result.push(0);
    for (let n = 1; n <= end.getDate(); n++) result.push(n);
    return result;
  }

  marker(month: string, day: number): string {
    const rows = this.items(month, day);
    if (!rows.length) return '';
    return rows[0].seal.substring(0, 1) + (rows.length > 1 ? ' ×' + rows.length.toString() : '');
  }
}
