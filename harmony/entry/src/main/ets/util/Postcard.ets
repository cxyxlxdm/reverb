import { Audius } from '../net/Audius';
import { Episode, Podcast } from '../model/Models';
import { ResumeContext } from './ResumeContext';

export function postcardText(raw: string): string {
  return raw.replace(/(?:[a-z][a-z0-9+.-]*:\/\/|www\.)\S+/ig, '').trim().replace(/\s+/g, ' ');
}

export class MusicShare {
  title: string = '';
  artist: string = '';
  caption: string = '';

  lyrics: string = '';

  constructor(ep: Episode | null, excerpt: string[] = []) {
    if (ep === null) return;
    this.title = postcardText(ep.title);
    this.artist = postcardText(ep.podcastTitle);
    this.lyrics = excerpt.map((s: string) => postcardText(s)).filter((s: string) => s.length > 0).join('\n');
    this.caption = [this.title, this.artist].filter((item: string) => item.length > 0).join(' — ');
    if (this.lyrics.length > 0) this.caption = this.lyrics + '\n' + this.caption;
    if (Audius.valid(ep.id) && ep.audioUrl === ep.id) {
      this.caption += '\nhttps://audius.co/embed/track/' + ep.id.substring('audius-track:'.length);
    }
  }
}

// 与 media/reverb_share_qr.png 内容一致，仅包含官网，不夹带来源参数。
export function shareCaption(caption: string, credit: string, branded: boolean): string {
  return branded ? caption + '\n\n' + credit + '\nhttps://cxyxl.cn/reverb/' : caption;
}

export function channelArtwork(feedUrl: string, subs: Podcast[]): string {
  if (feedUrl.trim().length === 0) return '';
  const show = subs.find((p: Podcast) => p.feedUrl === feedUrl);
  return show?.artworkUrl ?? '';
}

export function postcardLink(ep: Episode, subs: Podcast[], hasAuth: (url: string) => boolean): string {
  const show = subs.find((p: Podcast) => p.feedUrl === ep.feedUrl);
  if (!show || show.isPaid || !/^[1-9][0-9]{0,14}$/.test(show.id) || !ResumeContext.permits(ep, hasAuth)) return '';
  return 'https://podcasts.apple.com/podcast/id' + show.id;
}
