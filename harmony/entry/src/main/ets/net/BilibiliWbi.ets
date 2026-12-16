/**
 * B 站 WBI 签名(纯逻辑)。与 Android `BilibiliWbi.kt` 同一算法、同一组向量。
 *
 * 2026-12-14 复测推翻了「UP 主投稿被风控挡住」那条旧结论:挡住的是**没带 WBI 签名**。
 * 带正确 `w_rid` 的 `x/space/wbi/arc/search` 匿名就回 `code=0` + 30 条,翻页也通;
 * 不带签名回 `-352` 或 HTTP 412。
 *
 * MD5 手写而不走 `cryptoFramework`:签名要同步算(整条签名链路是纯函数,单测要能
 * 不依赖系统能力直接跑),而 cryptoFramework 是异步 API。
 */
export class BilibiliWbi {
  private static readonly MIXIN_TAB: number[] = [
    46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
    27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13,
    37, 48, 7, 16, 24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4,
    22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36, 20, 34, 44, 52
  ];

  static keyOf(url: string): string {
    const slash = url.lastIndexOf('/');
    const name = slash >= 0 ? url.substring(slash + 1) : url;
    const dot = name.indexOf('.');
    return dot >= 0 ? name.substring(0, dot) : name;
  }

  static mixinKey(imgKey: string, subKey: string): string {
    const raw = imgKey + subKey;
    let out = '';
    for (let i = 0; i < BilibiliWbi.MIXIN_TAB.length && out.length < 32; i++) {
      const idx = BilibiliWbi.MIXIN_TAB[i];
      if (idx < raw.length) out += raw.charAt(idx);
    }
    return out;
  }

  /// 过滤 `!'()*` 五个字符(与 B 站 Web 端清洗口径一致)。
  static sanitize(value: string): string {
    let s = value;
    const bad = "!'()*";
    for (let i = 0; i < bad.length; i++) {
      s = s.split(bad.charAt(i)).join('');
    }
    return s;
  }

  /// 对齐 JS `encodeURIComponent`:不编码 `A-Za-z0-9-_.~`,空格编成 `%20`。
  static percentEncode(s: string): string {
    const bytes = BilibiliWbi.utf8(s);
    let out = '';
    for (let i = 0; i < bytes.length; i++) {
      const c = bytes[i];
      if ((c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a) || (c >= 0x30 && c <= 0x39) ||
        c === 0x2d || c === 0x5f || c === 0x2e || c === 0x7e) {
        out += String.fromCharCode(c);
      } else {
        out += '%' + BilibiliWbi.hex2(c);
      }
    }
    return out;
  }

  /// 生成带 `wts` 与 `w_rid` 的完整 query(不含前导 `?`)。
  static sign(params: Record<string, string>, mixinKey: string, wts: number): string {
    const keys: string[] = [];
    const map: Record<string, string> = {};
    const srcKeys = Object.keys(params);
    for (let i = 0; i < srcKeys.length; i++) {
      const k = srcKeys[i];
      map[k] = BilibiliWbi.sanitize(params[k]);
    }
    map['wts'] = `${wts}`;
    const allKeys = Object.keys(map).sort();
    for (let i = 0; i < allKeys.length; i++) keys.push(allKeys[i]);
    const parts: string[] = [];
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      parts.push(`${BilibiliWbi.percentEncode(k)}=${BilibiliWbi.percentEncode(map[k])}`);
    }
    const query = parts.join('&');
    return `${query}&w_rid=${BilibiliWbi.md5Hex(query + mixinKey)}`;
  }

  private static hex2(c: number): string {
    const hex = '0123456789ABCDEF';
    return hex.charAt((c >> 4) & 0xf) + hex.charAt(c & 0xf);
  }

  /// UTF-8 编码(含代理对)。
  private static utf8(s: string): number[] {
    const out: number[] = [];
    for (let i = 0; i < s.length; i++) {
      const c = s.charCodeAt(i);
      if (c < 0x80) {
        out.push(c);
      } else if (c < 0x800) {
        out.push(0xc0 | (c >> 6));
        out.push(0x80 | (c & 0x3f));
      } else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
        const c2 = s.charCodeAt(++i);
        const cp = 0x10000 + ((c - 0xd800) << 10) + (c2 - 0xdc00);
        out.push(0xf0 | (cp >> 18));
        out.push(0x80 | ((cp >> 12) & 0x3f));
        out.push(0x80 | ((cp >> 6) & 0x3f));
        out.push(0x80 | (cp & 0x3f));
      } else {
        out.push(0xe0 | (c >> 12));
        out.push(0x80 | ((c >> 6) & 0x3f));
        out.push(0x80 | (c & 0x3f));
      }
    }
    return out;
  }

  static md5Hex(s: string): string {
    const bytes = BilibiliWbi.utf8(s);
    const len = bytes.length;
    const bitLen = len * 8;
    const paddedLen = (((len + 8) >> 6) + 1) * 64;
    const msg: number[] = [];
    for (let i = 0; i < paddedLen; i++) msg.push(0);
    for (let i = 0; i < len; i++) msg[i] = bytes[i];
    msg[len] = 0x80;
    const lo = bitLen >>> 0;
    const hi = Math.floor(bitLen / 0x100000000);
    msg[paddedLen - 8] = lo & 0xff;
    msg[paddedLen - 7] = (lo >>> 8) & 0xff;
    msg[paddedLen - 6] = (lo >>> 16) & 0xff;
    msg[paddedLen - 5] = (lo >>> 24) & 0xff;
    msg[paddedLen - 4] = hi & 0xff;
    msg[paddedLen - 3] = (hi >>> 8) & 0xff;
    msg[paddedLen - 2] = (hi >>> 16) & 0xff;
    msg[paddedLen - 1] = (hi >>> 24) & 0xff;

    const S: number[] = [
      7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
      5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
      4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
      6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21
    ];
    const K: number[] = [];
    for (let i = 0; i < 64; i++) {
      K.push(Math.floor(Math.abs(Math.sin(i + 1)) * 0x100000000) >>> 0);
    }

    let a0 = 0x67452301;
    let b0 = 0xefcdab89;
    let c0 = 0x98badcfe;
    let d0 = 0x10325476;
    for (let chunk = 0; chunk < paddedLen; chunk += 64) {
      const M: number[] = [];
      for (let j = 0; j < 16; j++) {
        const o = chunk + j * 4;
        M.push((msg[o] | (msg[o + 1] << 8) | (msg[o + 2] << 16) | (msg[o + 3] << 24)) >>> 0);
      }
      let A = a0;
      let B = b0;
      let C = c0;
      let D = d0;
      for (let i = 0; i < 64; i++) {
        let F = 0;
        let g = 0;
        if (i < 16) {
          F = (B & C) | (~B & D);
          g = i;
        } else if (i < 32) {
          F = (D & B) | (~D & C);
          g = (5 * i + 1) % 16;
        } else if (i < 48) {
          F = B ^ C ^ D;
          g = (3 * i + 5) % 16;
        } else {
          F = C ^ (B | ~D);
          g = (7 * i) % 16;
        }
        const tmp = D;
        D = C;
        C = B;
        const sum = (A + F + K[i] + M[g]) >>> 0;
        const rot = ((sum << S[i]) | (sum >>> (32 - S[i]))) >>> 0;
        B = (B + rot) >>> 0;
        A = tmp;
      }
      a0 = (a0 + A) >>> 0;
      b0 = (b0 + B) >>> 0;
      c0 = (c0 + C) >>> 0;
      d0 = (d0 + D) >>> 0;
    }
    const words = [a0, b0, c0, d0];
    let out = '';
    for (let w = 0; w < 4; w++) {
      const v = words[w];
      for (let i = 0; i < 4; i++) {
        const b = (v >>> (i * 8)) & 0xff;
        out += '0123456789abcdef'.charAt((b >> 4) & 0xf) + '0123456789abcdef'.charAt(b & 0xf);
      }
    }
    return out;
  }
}
