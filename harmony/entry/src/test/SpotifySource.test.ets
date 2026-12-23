import { describe, it, expect } from '@ohos/hypium';
import { SpotifySource } from '../main/ets/net/SpotifySource';

/**
 * Spotify OAuth PKCE 纯函数判据(1.1.9)。与 Android 侧同一组向量:
 *  - SHA-256("abc") 标准向量;
 *  - RFC 7636 附录 B 的 verifier → S256 challenge;
 *  - 回调地址解析与授权 URL 字段。
 */
export default function spotifySourceTest(): void {
  describe('SpotifySource', () => {
    it('SHA-256 与标准向量一致', 0, () => {
      const bytes: number[] = [];
      for (let i = 0; i < 'abc'.length; i++) bytes.push('abc'.charCodeAt(i));
      const hex = SpotifySource.sha256(bytes)
        .map((b: number): string => (b < 16 ? '0' : '') + b.toString(16))
        .join('');
      expect(hex).assertEqual('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    });

    it('PKCE S256 challenge 与 RFC 7636 向量一致', 0, () => {
      expect(SpotifySource.challenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'))
        .assertEqual('E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    });

    it('授权地址带齐 PKCE 与 state 参数', 0, () => {
      const req = SpotifySource.buildAuthUrl('my-client-id');
      expect(req.url.indexOf('https://accounts.spotify.com/authorize?') === 0).assertTrue();
      expect(req.url.indexOf('client_id=my-client-id') > 0).assertTrue();
      expect(req.url.indexOf('code_challenge_method=S256') > 0).assertTrue();
      expect(req.url.indexOf('code_challenge=') > 0).assertTrue();
      expect(req.url.indexOf('state=') > 0).assertTrue();
      expect(req.url.indexOf('redirect_uri=reverb-spotify%3A%2F%2Fcallback') > 0).assertTrue();
      expect(req.verifier.length).assertEqual(64);
      expect(req.state.length).assertEqual(32);
    });

    it('回调解析取 code / state / error', 0, () => {
      const cb = SpotifySource.parseCallback('reverb-spotify://callback?code=abc123&state=xyz');
      expect(cb.code).assertEqual('abc123');
      expect(cb.state).assertEqual('xyz');
      expect(cb.error).assertEqual('');
      const bad = SpotifySource.parseCallback('reverb-spotify://callback?error=access_denied');
      expect(bad.error).assertEqual('access_denied');
      expect(bad.code).assertEqual('');
    });
  });
}
