import util from '@ohos.util';
import cryptoFramework from '@ohos.security.cryptoFramework';
import { Episode, TranscribedSegment } from '../model/Models';

export class ResumeContext {
  static version(e: Episode): string {
    try {
      const md = cryptoFramework.createMd('SHA256');
      const text = [e.id, e.audioUrl, e.pubDate, e.durationSec.toString()].join('\n');
      md.updateSync({ data: new util.TextEncoder().encodeInto(text) } as cryptoFramework.DataBlob);
      const bytes = md.digestSync().data;
      let result = '';
      for (let i = 0; i < bytes.length; i++) {
        result += bytes[i].toString(16).padStart(2, '0');
      }
      return result;
    } catch (_) {
      return '';
    }
  }

  static permits(e: Episode, hasAuth: (raw: string) => boolean): boolean {
    if (e.isLive || !e.feedUrl || !e.audioUrl) return false;
    const urls = [e.feedUrl, e.audioUrl, e.transcriptUrl, e.chaptersUrl];
    for (let i = 0; i < urls.length; i++) {
      const raw = urls[i];
      if (!raw) continue;
      if (!/^https?:\/\/[^/]+/i.test(raw) || /private|^https?:\/\/[^/]*@|[?&][^&]*(key|auth|token|signature|password|secret)/i.test(raw)
        || hasAuth(raw)) return false;
    }
    return true;
  }

  static sentence(lines: TranscribedSegment[], at: number): string {
    let buffer = '';
    let last = '';
    let previous = 0;
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      if (line.startMs < previous || line.endMs <= line.startMs) return '';
      previous = line.startMs;
      if (line.endMs > at) break;
      if (at - line.endMs > 60000) continue;
      const text = line.text.trim();
      if (buffer && text.charCodeAt(0) < 128) buffer += ' ';
      buffer += text;
      let cut = 0;
      for (let j = 0; j < buffer.length; j++) {
        if ('。！？.!?'.includes(buffer.charAt(j))) {
          const candidate = buffer.substring(cut, j + 1).trim();
          if (candidate.length > 1) last = candidate.length <= 160 ? candidate : '';
          cut = j + 1;
        }
      }
      buffer = buffer.substring(cut);
      if (buffer.length > 160) buffer = '';
    }
    return last;
  }
}
