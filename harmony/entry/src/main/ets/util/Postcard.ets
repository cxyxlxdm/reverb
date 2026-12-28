import { Episode, Podcast } from '../model/Models';
import { ResumeContext } from './ResumeContext';

export function postcardText(raw: string): string {
  return raw.replace(/(?:[a-z][a-z0-9+.-]*:\/\/|www\.)\S+/ig, '').trim().replace(/\s+/g, ' ');
}

export function postcardLink(ep: Episode, subs: Podcast[], hasAuth: (url: string) => boolean): string {
  const show = subs.find((p: Podcast) => p.feedUrl === ep.feedUrl);
  if (!show || show.isPaid || !/^[1-9][0-9]{0,14}$/.test(show.id) || !ResumeContext.permits(ep, hasAuth)) return '';
  return 'https://podcasts.apple.com/podcast/id' + show.id;
}
