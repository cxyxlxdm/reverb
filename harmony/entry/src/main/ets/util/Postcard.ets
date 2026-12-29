import { Episode, Podcast } from '../model/Models';
import { ResumeContext } from './ResumeContext';

export function postcardText(raw: string): string {
  return raw.replace(/(?:[a-z][a-z0-9+.-]*:\/\/|www\.)\S+/ig, '').trim().replace(/\s+/g, ' ');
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
