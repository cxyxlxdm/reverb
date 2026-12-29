import { JsonFile } from './JsonFile';

export const NAV_CHANGED: string = 'navChanged';
export const SCENES: string[] = ['daily', 'commute', 'sleep'];
export const CLASSIC: string[] = ['discover', 'inbox', 'library'];
export const MODULES: string[] = CLASSIC.concat(['music', 'subscriptions', 'history', 'queue', 'downloads', 'notes', 'bilibili']);
export const TEMPLATES: string[][] = [['music','inbox','discover','library'], ['inbox','discover','library'], ['inbox','music'], CLASSIC];
export const LANDINGS: string[] = ['last', 'online', 'local', 'mine'];
export interface NavScene {
  items: string[];
  home: string;
  musicLanding: string;
}
export interface Layout {
  schemaVersion: number;
  defaultsVersion?: number;
  revision: number;
  activeScene: string;
  music: boolean;
  scenes: Record<string, NavScene>;
}
export function scene(items: string[], home: string = '', landing: string = 'last'): NavScene {
  const safe = items.length ? items.slice(0, 5) : ['library'];
  return { items: safe, home: safe.includes(home) ? home : safe[0],
    musicLanding: LANDINGS.includes(landing) ? landing : 'last' };
}
export function defaults(): Layout {
  const scenes: Record<string, NavScene> = {};
  scenes['daily'] = scene(CLASSIC);
  scenes['commute'] = scene(['discover','inbox','music','library']);
  scenes['sleep'] = scene(['downloads','music']);
  return { schemaVersion: 1, defaultsVersion: 2, revision: 0, activeScene: 'daily', music: true, scenes: scenes };
}
export function moduleId(id: string): string {
  if (/^playlist:[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(id)) return 'music';
  if (/^channel:[a-f0-9]{64}$/.test(id)) return 'subscriptions';
  return id;
}
export interface RemovalImpact {
  count: number;
  fallback: boolean;
}

// 只计算确认框里的影响范围，确认前不能改用户场景。歌单固定入口也属于音乐模块。
export function removalImpact(layout: Layout, source: string): RemovalImpact {
  const impact: RemovalImpact = { count: 0, fallback: false };
  Object.keys(layout.scenes).forEach((key: string) => {
    const item = layout.scenes[key];
    if (source === 'audius') {
      if (item.musicLanding === 'online') impact.count++;
    } else if (item.items.some((id: string) => moduleId(id) === source)) {
      impact.count++;
      if (item.items.every((id: string) => moduleId(id) === source)) impact.fallback = true;
    }
  });
  return impact;
}

// 本端只注册商店档允许的目标。导入、模板和页面跳转共用此检查。
export function allowed(id: string, music: boolean, bili: boolean): boolean {
  const key = moduleId(id);
  return MODULES.includes(key) && (music || key !== 'music') && (bili || key !== 'bilibili');
}
export function repair(raw: NavScene, music: boolean, bili: boolean, online: boolean): NavScene {
  const ids: string[] = [];
  if (Array.isArray(raw.items)) {
    raw.items.forEach((id: string) => {
      if (typeof id === 'string' && allowed(id, music, bili) && !ids.includes(id)) ids.push(id);
    });
  }
  return scene(ids, raw.home, !online && raw.musicLanding === 'online' ? 'local' : raw.musicLanding);
}
// 返回先退出候选选择，只有从编辑首页退出才判断是否丢弃草稿。
export function editorBack(adding: string, draft: NavScene, history: NavScene[]): string {
  if (adding.length > 0) return 'cancelReplacement';
  if (history.length > 0 && JSON.stringify(draft) !== JSON.stringify(history[0])) return 'confirmDiscard';
  return 'close';
}

export function addTarget(old: NavScene, id: string, replacing: string = ''): NavScene {
  if (old.items.includes(id) || !allowed(id, true, true)) return old;
  const ids = old.items.slice();
  if (ids.length < 5) ids.push(id);
  else if (ids.includes(replacing)) ids[ids.indexOf(replacing)] = id;
  else return old;
  return scene(ids, ids.includes(old.home) ? old.home : id, old.musicLanding);
}
export function moveTarget(old: NavScene, from: number, to: number): NavScene {
  const ids = old.items.slice();
  if (from < 0 || from >= ids.length || to < 0 || to >= ids.length) return old;
  ids.splice(to, 0, ids.splice(from, 1)[0]);
  return scene(ids, old.home, old.musicLanding);
}
export function cleanLayout(raw: Layout, bili: boolean, online: boolean): Layout {
  if (raw.schemaVersion !== 1 || !Number.isSafeInteger(raw.revision) || raw.revision < 0 ||
    !raw.scenes || typeof raw.scenes !== 'object' || Array.isArray(raw.scenes)) throw new Error('layout');
  const next = defaults();
  next.music = raw.music !== false;
  next.revision = raw.revision;
  if (SCENES.includes(raw.activeScene)) next.activeScene = raw.activeScene;
  SCENES.forEach((name: string) => {
    const saved = raw.scenes[name] ?? next.scenes[name];
    const oldDefault = name === 'commute' && (raw.defaultsVersion ?? 1) < 2 &&
      saved.home === 'inbox' && saved.musicLanding === 'last' && Array.isArray(saved.items) &&
      saved.items.length === 4 && saved.items[0] === 'inbox' && saved.items[1] === 'downloads' &&
      saved.items[2] === 'music' && saved.items[3] === 'library';
    next.scenes[name] = repair(oldDefault ? next.scenes[name] : saved, next.music, bili, online);
  });
  return next;
}

const CURRENT: string = 'navigation.json';
const PREVIOUS: string = 'navigation.previous.json';
export class NavStore {
  static value: Layout = defaults();
  static recovery: boolean = false;
  static loaded: boolean = false;
  private static future: boolean = false;
  static page: string = '';
  static current(): NavScene { return NavStore.value.scenes[NavStore.value.activeScene]; }
  static copy(): Layout { return JSON.parse(JSON.stringify(NavStore.value)) as Layout; }
  static read(bili: boolean, online: boolean): void {
    NavStore.loaded = true;
    NavStore.future = false;
    NavStore.recovery = false;
    NavStore.value = defaults();
    const files: string[] = [CURRENT, PREVIOUS];
    for (let i = 0; i < files.length; i++) {
      const text = JsonFile.readText(files[i]);
      if (text === null) continue;
      try {
        const raw = JSON.parse(text) as Layout;
        if (raw.schemaVersion > 1) {
          NavStore.future = true;
          NavStore.recovery = true;
          break;
        }
        NavStore.value = cleanLayout(raw, bili, online);
        NavStore.recovery = i > 0;
        break;
      } catch (_) { NavStore.recovery = true; }
    }
    NavStore.notify();
  }
  private static removals: string[] = [];
  static takeRemovals(): string[] {
    const result = NavStore.removals;
    NavStore.removals = [];
    return result;
  }
  static removeObjects(ids: string[]): void {
    if (!NavStore.loaded) return;
    const draft = NavStore.copy();
    const affected: string[] = [];
    SCENES.forEach((key: string) => {
      const target = draft.scenes[key];
      if (target.items.some((id: string) => ids.includes(id))) {
        affected.push(key);
        draft.scenes[key] = scene(target.items.filter((id: string) => !ids.includes(id)), target.home, target.musicLanding);
      }
    });
    if (!affected.length) return;
    NavStore.removals = affected;
    if (!NavStore.commit(draft, true, true)) {
      NavStore.removals = [];
      NavStore.recovery = true;
    }
  }
  static notify(): void {
    AppStorage.setOrCreate(NAV_CHANGED, (AppStorage.get<number>(NAV_CHANGED) ?? 0) + 1);
  }
  static commit(draft: Layout, bili: boolean, online: boolean, reset: boolean = false): boolean {
    const old = NavStore.value;
    if ((!reset && NavStore.future) || draft.revision !== old.revision || !JsonFile.root()) return false;
    try {
      const next = cleanLayout(draft, bili, online);
      next.revision++;
      if (!Number.isSafeInteger(next.revision)) return false;
      const backup = JSON.stringify(old);
      const text = JSON.stringify(next);
      JsonFile.writeText(PREVIOUS, backup);
      if (JsonFile.readText(PREVIOUS) !== backup) return false;
      JsonFile.writeText(CURRENT, text);
      if (JsonFile.readText(CURRENT) !== text) return false;
      if (old.activeScene !== next.activeScene ||
        NavStore.current().musicLanding !== next.scenes[next.activeScene].musicLanding) NavStore.page = '';
      NavStore.value = next;
      NavStore.recovery = false;
      NavStore.future = false;
      NavStore.notify();
      return true;
    } catch (_) { return false; }
  }
}
