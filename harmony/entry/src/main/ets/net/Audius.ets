import { Episode } from '../model/Models';
import { Http, J } from './Http';

const PREFIX = 'audius-track:';
const TRACKS = 'https://api.audius.co/v1/tracks/';

export function isMusic(e: Episode | null): boolean {
  return e !== null && (e.id.startsWith('local-music:') || e.id.startsWith(PREFIX));
}

// 历史/歌单沿用本地文件名。在线键没有文件后缀，和本地曲目互不冲突。
export function musicKey(e: Episode | null): string {
  return e === null ? '' : e.id.startsWith('local-music:') ? e.id.substring(12) : e.id;
}

export class Audius {
  static readonly genres: string[] = ['Electronic', 'Hip-Hop/Rap', 'Jazz', 'Pop', 'R&B/Soul', 'Rock', 'Classical', 'Lo-Fi', 'Ambient', 'Folk', 'Reggae', 'Alternative', 'Latin', 'Blues', 'World', 'Country', 'Metal', 'Punk', 'Soundtrack', 'House', 'Techno', 'Deep House', 'Trap', 'Dubstep'];
  static valid(key: string): boolean { return /^audius-track:[A-Za-z0-9]{1,32}$/.test(key); }

  static allowed(e: Episode, enabled: boolean): boolean {
    if (!e.id.startsWith(PREFIX)) return true;
    return enabled && Audius.valid(e.id) && e.audioUrl === e.id;
  }

  static stream(key: string): string {
    return Audius.valid(key) ? TRACKS + key.substring(PREFIX.length) + '/stream' : '';
  }

  // 只存歌曲坐标，始终从固定来源构造播放地址。
  static episode(key: string, title: string, artist: string, duration: number): Episode {
    return { id: key, audioUrl: key, title: title.trim().slice(0, 256), podcastTitle: artist.trim().slice(0, 128) || 'Audius',
      description: '', artworkUrl: '', feedUrl: '', durationSec: Number.isFinite(duration) ? Math.max(0, Math.floor(duration)) : 0,
      pubDate: '', transcriptUrl: '', transcriptType: '', chaptersUrl: '', chaptersType: '' };
  }

  private static unrestricted(value: Object | null | undefined): boolean {
    return value === null || value === undefined || (Array.isArray(value) && value.length === 0);
  }

  static parse(body: Record<string, Object>, genre: string = ''): Episode[] {
    if (!Array.isArray(body['data'])) throw new Error('Invalid Audius response');
    const tracks = new Map<string, Episode>();
    for (const raw of J.arr(body, 'data')) {
      if (!raw || typeof raw !== 'object') continue;
      const row = raw as Record<string, Object>;
      if (genre && row['genre'] !== genre) continue;
      const key = PREFIX + J.asStr(row['id']);
      const title = J.asStr(row['title']).trim();
      const access = J.obj(row, 'access');
      if (!Audius.valid(key) || !title || row['is_available'] !== true || row['is_unlisted'] !== false ||
        row['is_streamable'] !== true || row['is_stream_gated'] !== false || access === null || access['stream'] !== true ||
        !Audius.unrestricted(row['access_authorities']) || !Audius.unrestricted(row['allowed_api_keys'])) continue;
      const user = J.obj(row, 'user');
      const artistId = J.str(user, 'id');
      const name = J.str(user, 'name').trim();
      const episode = Audius.episode(key, title, name, J.num(row, 'duration'));
      if (/^[a-zA-Z0-9_-]{1,64}$/.test(artistId) && name.length > 0) episode.musicArtistId = artistId;
      tracks.set(key, episode);
    }
    return Array.from(tracks.values());
  }

  static async search(query: string): Promise<Episode[]> {
    return Audius.fetchTracks('search?query=' + encodeURIComponent(query.trim()), '');
  }

  static async trending(genre: string = ''): Promise<Episode[]> {
    if (genre && !Audius.genres.includes(genre)) throw new Error('Unknown Audius genre');
    return Audius.fetchTracks('trending?time=week' + (genre ? '&genre=' + encodeURIComponent(genre) : ''), genre);
  }

  private static async fetchTracks(path: string, genre: string): Promise<Episode[]> {
    const text = await Http.text(TRACKS + path + '&limit=20', 15000);
    if (!text || text.length > 4 * 1024 * 1024) throw new Error('Audius search failed');
    return Audius.parse(JSON.parse(text) as Record<string, Object>, genre);
  }
}
