import fs from '@ohos.file.fs';
import fileUri from '@ohos.file.fileuri';
import { Episode } from '../model/Models';
import { JsonFile } from './JsonFile';
import { L } from '../util/L';

export interface MusicLine {
  time: number;
  words: string;
}

export class LocalMusic {
  static dir(): string { return JsonFile.root() + '/PrivateMusic'; }

  static audio(name: string): boolean {
    return !name.startsWith('.') && !/[\/\\\0]/.test(name) && /\.(mp3|m4a|aac|flac|wav|ogg|opus)$/i.test(name);
  }

  static path(e: Episode): string | null {
    const name = e.id.substring(12);
    if (e.id !== e.audioUrl || !LocalMusic.audio(name)) return null;
    const path = LocalMusic.dir() + '/' + name;
    try { return fs.accessSync(path) ? path : null; } catch (_) { return null; }
  }

  static lyrics(name: string): string { return name.substring(0, name.lastIndexOf('.')) + '.lrc'; }

  static async scan(): Promise<string[]> {
    try { return (await fs.listFile(LocalMusic.dir())).filter((n: string) => LocalMusic.audio(n)).sort(); }
    catch (_) { return []; }
  }

  static episode(name: string): Episode {
    const stem = name.substring(0, name.lastIndexOf('.'));
    const sep = stem.indexOf(' - ');
    const id = 'local-music:' + name;
    return { id: id, audioUrl: id, title: sep < 0 ? stem : stem.substring(sep + 3),
      podcastTitle: sep < 0 ? L.s('lib_music') : stem.substring(0, sep),
      description: '', artworkUrl: '', feedUrl: '', durationSec: 0, pubDate: '',
      transcriptUrl: '', transcriptType: '', chaptersUrl: '', chaptersType: '' };
  }

  static async copy(uri: string): Promise<boolean> {
    const dir = LocalMusic.dir();
    const tmp = dir + '/.import-' + Date.now() + '-' + Math.random();
    try {
      const name = new fileUri.FileUri(uri).name;
      const lyric = /\.lrc$/i.test(name);
      if (name.startsWith('.') || /[\/\\\0]/.test(name) || (!lyric && !LocalMusic.audio(name))) return false;
      if (!fs.accessSync(dir)) fs.mkdirSync(dir);
      const target = dir + '/' + (lyric ? LocalMusic.lyrics(name) : name);
      if (fs.accessSync(target)) return false;
      const src = await fs.open(uri, fs.OpenMode.READ_ONLY);
      try {
        const size = fs.statSync(src.fd).size;
        if (size < 1 || (lyric && size > 1048576)) return false;
        await fs.copyFile(src.fd, tmp);
        if (fs.statSync(tmp).size !== size || fs.accessSync(target)) return false;
        fs.renameSync(tmp, target);
        return true;
      } finally { fs.closeSync(src); }
    } catch (_) { return false; }
    finally { try { if (fs.accessSync(tmp)) fs.unlinkSync(tmp); } catch (_) {} }
  }

  static parse(text: string): MusicLine[] {
    const result: MusicLine[] = [];
    for (const line of text.split(/\r?\n/)) {
      const parts = line.split(']');
      for (let i = 0; i < parts.length - 1; i++) {
        if (!/^\[\d{1,3}:\d{1,2}(\.\d+)?$/.test(parts[i])) continue;
        const pair = parts[i].substring(1).split(':');
        const sec = Number(pair[1]);
        if (sec < 60) result.push({ time: Number(pair[0]) * 60000 + Math.round(sec * 1000), words: parts[parts.length - 1] });
      }
    }
    return result.sort((a: MusicLine, b: MusicLine) => a.time - b.time);
  }
}
