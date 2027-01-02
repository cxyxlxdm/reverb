"""对比 Desktop preview 与 SwiftUI-reference 的离线截图。

按工作流原图的 1 倍尺寸测量。Pillow 和 NumPy 仅供开发机使用。
不缩放、不按内容自动对齐，以免掩盖整页偏移。
"""
import argparse
import base64
import io
import json
from pathlib import Path

import numpy as np
from PIL import Image

SYSTEMS = ('ubuntu-24.04', 'ubuntu-24.04-arm', 'windows-2025', 'windows-11-arm')
SETTINGS = ('preferences', 'about', 'licenses')
PANELS = ('music-login', 'bili-login', 'bili-code', 'bili-sms', 'fit-time', 'music-queue', 'radio-edit', 'notes-pick', 'queue-sheet', 'queue-stop')
PAGES = ('privacy', *SETTINGS, 'bilibili', 'bili-login', 'bili-sms', 'bili-code', 'music-login', 'netease', 'music-home', 'stats-channel', 'fit-time',
         'bili-search', 'bili-uploads', 'music-recommended', 'music-cloud', 'music-genres', 'music-audius', 'music-search',
         'local-empty', 'music-history', 'music-mine', 'music-pin', 'music-pinned', 'music-queue',
         'modes', 'lyrics', 'playback-bar', 'notes-marks', 'radio-home', 'radio-search', 'radio-edit',
         'notes-list', 'notes-pick', 'queue-library', 'queue-sheet', 'queue-stop',
         'channel-detail', 'channel-pick', 'channel-empty', 'channel-unavailable',
         'list-inbox', 'list-favorites', 'list-downloads', 'list-recent',
         'inbox-empty', 'inbox-unavailable', 'subscriptions-empty', 'favorites-empty', 'downloads-empty',
         'recent-empty', 'notes-empty', 'stamps-empty', 'stats-empty')


def read(path):
    with Image.open(path) as image:
        return np.array(image.convert('RGB'), dtype=np.int16)


def contents(screen, reference, key, linux):
    # smoke.py 在 Xvfb 截取含 5 点边框的整屏，Windows 仅截窗口。独立设置窗另算标题栏。
    expected = (900, 1360) if linux else (659, 536) if key in SETTINGS else (690, 994)
    if screen.shape[:2] != expected:
        raise ValueError(f'unexpected screenshot size {screen.shape[:2]}, expected {expected}')
    h, w = reference.shape[:2]
    pad = 5 if linux else 0
    width, height = (1240, 860) if linux else (994, 690)
    if key in SETTINGS:
        if w != 520 or h != 680:
            raise ValueError('unexpected settings content dimensions')
        x, y = (365, 150) if linux else (8, 60)
        h = 620 if linux else 591
    elif key in ('playback-bar', 'notes-marks'):
        if (w, h) != (width, 88 if key == 'notes-marks' else 84):
            raise ValueError('unexpected playback bar dimensions')
        x, y = pad, pad + height - h
    elif key in ('modes', 'lyrics'):
        if (w, h) != (440, min(700, height-24)):
            raise ValueError('unexpected player dimensions')
        x, y = pad + (width-w)//2, pad + (height-h)//2
    elif key in ('queue-sheet', 'queue-stop'):
        # The platform's toolbar is outside the 484-point QueueList body.
        if (w, h) != (480, 484):
            raise ValueError('unexpected queue dimensions')
        x, y = pad + (width-w)//2, pad + (height-540)//2 + 56
    elif key in PANELS:
        if key in ('bili-login', 'bili-code', 'bili-sms') and (w, h) != (420, 440):
            raise ValueError('unexpected Bilibili login dimensions')
        if key == 'music-login' and (w, h) != (360, 400):
            raise ValueError('unexpected login dimensions')
        x, y = pad + (width-w)//2, pad + (height-h)//2
    else:
        # 歌单进入独立导航页。本地音乐的居中空状态按可见正文高度计算，扣除播放栏。
        if key in ('privacy', 'channel-detail', 'channel-pick', 'channel-empty', 'channel-unavailable', 'bili-uploads', 'netease', 'music-cloud', 'music-recommended', 'music-pinned') and w != width:
            raise ValueError('expected full-window content')
        if w not in (width, width-209) or h != height-52-(84 if key in ('local-empty', 'netease', 'radio-home', 'queue-library', 'channel-detail', 'channel-pick') else 0):
            raise ValueError('unexpected SwiftUI content dimensions')
        x, y = pad + width-w, pad + 52
    host = screen[y:y+h, x:x+w]
    if host.shape != reference[:h].shape:
        raise ValueError('incomplete capture')
    return reference[:h], host


def spans(mask):
    edges = np.flatnonzero(np.diff(np.r_[0, mask, 0]))
    return list(zip(edges[::2], edges[1::2]))


def measure(image, key):
    h, w = image.shape[:2]
    # 各自取背景色，减少窗口材质对字形边缘判定的影响。
    ink = np.abs(image-image[3, 11]).max(axis=2) > 40

    def top(y, bottom, left, right):
        return y + np.flatnonzero(ink[y:bottom, left:right].any(axis=1))[0]

    def cards(center, count):
        # Sample the straight sides, away from the rounded corners. The
        # caption and icon cannot cut a full-height hole through this band.
        edges = [(a, b) for a, b in spans(ink[center-12:center+12].any(axis=0)) if b-a > 80]
        if len(edges) != count:
            raise ValueError(f'expected {count} music cards, found {len(edges)}')
        return edges

    if key == 'privacy':
        # 正文针对各平台撰写。比较相同的页头、正文起点和两端操作，不计段落长度。
        mark = ink[54:77, 12:100]
        ys, xs = np.nonzero(mark)
        # 无焦点的 SwiftUI 窗口按钮为浅灰色，活动窗口为强调色。
        # 从底部往上找横贯按钮中段的色带，避开滚动区露出的末行。
        strip = np.abs(image[-66:-12, -86:-40]-image[3, 11]).max(axis=2) > 10
        buttons = [(a,b) for a,b in spans(strip.mean(axis=1) > .60) if b-a >= 14]
        if not buttons:
            raise ValueError('missing consent action')
        return dict(title=top(18, 53, 18, 300), left=xs.min()+12, top=ys.min()+54,
                    width=xs.max()-xs.min()+1, height=ys.max()-ys.min()+1,
                    firstLine=top(77, 116, 20, 240), policy=top(h-52, h-15, 20, 220),
                    accept=h-66+buttons[-1][0])
    if key == 'about':
        lines = [(a, b) for a, b in spans(ink[:301, 14:235].any(axis=1)) if b-a >= 6]
        # Check the gap before the first section as well. A missing version or
        # registration line must not pass by shifting later captions up a slot.
        # In the fixed Chinese capture the introduction wraps once. Check
        # actual line positions as well as gaps between the feature entries.
        if len(lines) < 13 or lines[0][1]-lines[0][0] < 16 or lines[4][0]-lines[3][1] < 14:
            raise ValueError('missing app or section heading')
        title, slogan, version, registration, intro = [a for a, b in lines[:5]]
        return dict(title=title, slogan=slogan, version=version, registration=registration,
                    intro=intro, firstLine=lines[5][0], introPitch=lines[6][0]-lines[5][0],
                    features=lines[7][0], searchFeature=lines[9][0], searchWrap=lines[10][0],
                    videoFeature=lines[11][0], videoWrap=lines[12][0])
    if key == 'licenses':
        # 说明和组件名按平台变化。依据实际行数定位首段后的分组间距。
        lines = [(a, b) for a, b in spans(ink[:210, 12:360].any(axis=1)) if b-a >= 5]
        section = next(i for i in range(1, len(lines)-2) if lines[i][0]-lines[i-1][1] >= 14)
        # Four component names have a separate license/framework caption on
        # the right. Text and glyph widths vary, but each row has its own detail.
        first = lines[section+1][0]
        details = [(a, b) for a, b in spans(ink[first-5:first+105, 410:501].any(axis=1)) if b-a >= 5]
        if len(details) != 4 or any(abs(a - 5 - i*28) > 6 for i, (a, b) in enumerate(details)):
            raise ValueError('missing or misplaced component caption')
        return dict(firstLine=lines[0][0], sectionGap=lines[section][0]-lines[section-1][1],
                    firstComponent=first, pitch=lines[section+2][0]-first, captionPitch=details[1][0]-details[0][0])
    if key == 'preferences':
        # 用深色字形判定标题位置，避开卡片浅色边缘。
        ink = image.max(axis=2) < 140
        return {name: top(y, y+36, 28, 119)
                for name, y in [('scenes', 10), ('appearance', 238), ('content', 500)]}
    if key in ('music-login', 'bili-login'):
        ink = np.abs(image-image[22, 200]).max(axis=2) > 40
        bili = key == 'bili-login'
        y0, y1 = (110, 355) if bili else (52, 312)
        x0 = w//2-124
        ys, xs = np.nonzero(image[y0:y1, x0:x0+248].max(axis=2) < 60)
        if not len(xs) or np.ptp(xs) < 143 or np.ptp(xs) != np.ptp(ys):
            raise ValueError('missing or clipped login QR')
        result = dict(loginTitle=top(12, 42, 14, 180),
                      qrX=x0+(xs.min()+xs.max()+1)/2, qrY=y0+(ys.min()+ys.max()+1)/2,
                      qrSize=np.ptp(xs)+1)
        if bili:
            # The empty SwiftUI picker label occupies space before both tabs.
            delta = np.abs(image-image[22, 200]).max(axis=2)
            tabs = np.flatnonzero((delta[53:60, 80:340] > 9).any(axis=0))
            if len(tabs) < 120:
                raise ValueError('incomplete login mode picker')
            return dict(result, pickerLeft=80+tabs[0], pickerWidth=tabs[-1]-tabs[0]+1,
                        hintTop=top(72, 110, 90, 330), statusTop=top(355, 392, 100, 320),
                        refreshTop=top(392, 435, 175, 245))
        return dict(result, hintTop=top(312, 349, 70, 290), statusTop=top(349, 389, 60, 300))
    if key == 'bili-code':
        delta = np.abs(image-image[22, 200]).max(axis=2)
        ink = delta > 40
        # Sample clear of both the placeholder and a blinking insertion caret.
        field = np.flatnonzero(delta[235:304, 324] > 7)
        if len(field) < 2 or field[-1]-field[0] < 20:
            raise ValueError('missing verification field')
        return dict(codeTitle=top(145, 220, 150, 270), sentTop=top(220, 249, 135, 285),
                    codeCenter=235+(field[0]+field[-1]+1)/2,
                    resendTop=top(285, 355, 130, 220))
    if key == 'netease':
        # The playlist opens outside the sidebar with seven two-line rows.
        x = (w-800)//2
        lines = spans(ink[:, x+38:x+180].any(axis=1))
        if len(lines) != 14:
            raise ValueError('expected seven songs with artist credits')
        a, b = lines[0]
        return dict(songLeft=x+30+np.nonzero(ink[a:b, x+30:x+180])[1].min(),
                    songTop=a, creditTop=lines[1][0], songStep=lines[2][0]-a,
                    lastSongTop=lines[-2][0], lastCreditTop=lines[-1][0])
    if key == 'bili-sms':
        # 圆角面板改在内部取色，避开边缘抗锯齿。
        ink = np.abs(image-image[22, 200]).max(axis=2) > 51
        # Look for both horizontal edges far from the blinking caret.
        # Compare centres so that the native focus ring may be thicker.
        delta = np.abs(image-image[22, 200]).max(axis=2)
        field = np.flatnonzero(delta[225:267, 310] > 7)
        button = np.flatnonzero(delta[268:312, 182:238].min(axis=1) > 7)
        if len(field) < 2 or field[-1]-field[0] < 20 or len(button) < 18:
            raise ValueError('incomplete SMS phone field or button')
        return dict(smsTitle=top(145, 225, 14, 380),
                    phoneCenter=225+(field[0]+field[-1]+1)/2,
                    nextCenter=268+(button[0]+button[-1]+1)/2)
    if key == 'bilibili':
        titles = [a+43 for a, b in spans(ink[43:208, 13:174].any(axis=1)) if b-a >= 6]
        if len(titles) != 5:
            raise ValueError(f'expected 5 video titles, found {len(titles)}')
        byline = ink[45:70, -180:].any(axis=0)
        return dict(firstTitle=titles[0], pitch=(titles[-1]-titles[0])/4,
                    authorInset=len(byline)-1-np.flatnonzero(byline)[-1])
    if key == 'bili-uploads':
        # A separate creator destination has no library rail or repeated heading.
        # Both the initial page and the automatically appended page must be visible.
        rows = [(a, b) for a, b in spans(ink[:100, 12:176].any(axis=1)) if b-a >= 6]
        if len(rows) != 2:
            raise ValueError('expected two creator uploads')
        result = dict(firstTitle=rows[0][0], pitch=rows[1][0]-rows[0][0])
        for i, (a, b) in enumerate(rows):
            author = np.flatnonzero(ink[a:b, -160:].any(axis=0))
            if not len(author):
                raise ValueError('missing upload author')
            result['authorInset'+str(i)] = 159-author[-1]
        return result
    if key == 'bili-search':
        first = top(85, 120, 16, 200)
        author = np.flatnonzero(ink[85:120, -180:].any(axis=0))
        return dict(firstTitle=first, authorInset=179-author[-1])
    if key == 'music-recommended':
        # 首张封面应位于整窗居中的列表，顶部保留 12+8 点。
        x = (w-800)//2 + 15
        covers = [(a, b) for a, b in spans(ink[:260, x]) if b-a >= 45]
        if len(covers) != 3:
            raise ValueError('expected three playlist covers')
        y, end = covers[0]
        left, right = next((a, b) for a, b in spans(ink[y+30]) if a < x < b)
        return dict(left=left, top=y, width=right-left, height=end-y, pitch=(covers[-1][0]-y)/2)
    if key == 'music-cloud':
        x = (w-800)//2 + 42
        first = top(12, 44, x, x+120)
        # The symbol sits in a 30 point column. A full-width glyph and a
        # body-sized glyph have identical text coordinates, so measure both.
        result = dict(firstTitle=first, subtitle=top(44, 68, x, x+120),
                      pitch=(top(132, 164, x, x+120)-first)/2)
        for name, y, start, end in [('heart', 12, -42, -12), ('note', 72, -42, -12),
                                    ('chevron', 12, 740, 758)]:
            ys, xs = np.nonzero(ink[y:y+60, x+start:x+end])
            if not len(xs):
                raise ValueError(f'missing {name} icon')
            result[name+'Left'] = start+xs.min()+42
            result[name+'Top'] = y+ys.min()
            result[name+'Width'] = xs.max()-xs.min()+1
            result[name+'Height'] = ys.max()-ys.min()+1
        lines = [191+a for a, b in spans(ink[191:257, x:x+270].any(axis=1)) if b-a >= 5]
        if len(lines) != 3:
            raise ValueError('expected a two-line playlist title and its subtitle')
        result.update(wrapFirst=lines[0], wrapSecond=lines[1], wrapSubtitle=lines[2])
        return result
    if key == 'local-empty':
        # 从中心竖带检测深色唱片，外层半透明光晕不计入直径。
        disc, end = next((a, b) for a, b in spans(ink[:, w//2-10:w//2+10].any(axis=1)) if b-a > 90)
        return dict(disc=disc, diameter=end-disc, title=top(end+15, end+65, w//2-70, w//2+70),
                    formats=top(end+150, end+190, w//2-70, w//2+70))
    if key in ('queue-library', 'queue-sheet', 'queue-stop', 'notes-list'):
        # These fixtures contain three high-contrast covers. Read straight
        # edges through their centres, avoiding rounded corners and text.
        notes = key == 'notes-list'
        mid = 58 if notes else 38
        start = 48 if notes else 135
        rows = [(a+start, b+start) for a,b in spans(ink[start:, mid]) if b-a >= 30]
        if len(rows) != 3:
            raise ValueError('expected three visible covers')
        first, second, third = (row[0] for row in rows)
        center = (first+rows[0][1])//2
        edges = [(a,b) for a,b in spans(ink[center, :mid+32]) if a<=mid<b]
        if not edges:
            raise ValueError('missing first artwork')
        left, right = edges[0]
        result = dict(left=left, artwork=first, size=right-left, height=rows[0][1]-first,
                      secondCover=second, lastCover=third)
        if not notes:
            continuation = ink[rows[-1][1]+15:440, 10:190].any()
            if continuation != (key != 'queue-stop'):
                raise ValueError('unexpected queue continuation')
            if not ink[64:92, 12:155].any():
                raise ValueError('missing stop-after-episode label')
            if not (np.abs(image[64:92, w-75:w-14]-image[46, w-90]).max(axis=2)>15).any():
                raise ValueError('missing stop-after-episode switch')
        return result
    if key == 'notes-pick':
        # A selected index is blue. The first and last rows point to the
        # local recording. The middle row must show its unavailable hint.
        selection = image[115:350, 20:48]
        indices = spans(((selection[:,:,2]-selection[:,:,0])>100).any(axis=1))
        if len(indices)!=3:
            raise ValueError('expected three replay order numbers')
        if not ink[87:113, 160:300].any() or not ink[242:263, 54:110].any():
            raise ValueError('missing local playback choice or unavailable hint')
        rules = np.abs(image[120:360, 22:438]-image[118, 230]).max(axis=2)>15
        dividers = [120+a for a,b in spans(rules.mean(axis=1)>.95) if b-a==1]
        if len(dividers)!=3:
            raise ValueError('expected three replay dividers')
        button = np.abs(image[445:490, 120:340]-image[440, 230]).max(axis=2)>10
        ys,xs = np.nonzero(button)
        if len(xs)<300:
            raise ValueError('missing start button')
        return dict(divider=dividers[0], secondDivider=dividers[1], lastDivider=dividers[2],
                    startTop=445+ys.min(), startLeft=120+xs.min(), startHeight=np.ptp(ys)+1, startWidth=np.ptp(xs)+1)
    if key == 'notes-marks':
        # The two chapter ticks and both note diamonds extend above the
        # horizontal bar. Require all four, including the grouped marker.
        # The keyboard focus outline can cover the first two columns.
        # Ticks have a six-point inset, so the entire first tick is retained.
        marks = [(a+3, b+3) for a, b in spans((image[1:6, 3:w-30].max(axis=2) < 180).any(axis=0))]
        if len(marks) != 4:
            raise ValueError(f'expected four marker groups, found {len(marks)}')
        xs = [(a+b+1)//2 for a,b in marks]
        track = 2 + np.flatnonzero(image[2:16, 20:w//20].mean(axis=(1,2)) < 180)
        return dict(progress=track.min(), thickness=np.ptp(track)+1, firstChapter=xs[0],
                    groupMark=xs[1], noteMark=xs[2], lastChapter=xs[3])
    if key == 'playback-bar':
        ink = np.abs(image-image[70, 12]).max(axis=2) > 40
        progress, length = np.nonzero(ink[:14])
        ys, xs = np.nonzero(ink[14:, :74])
        def button_center(start, stop):
            marks = np.flatnonzero(ink[23:74, w-start:w-stop].any(axis=0))
            return w-start + (marks.min()+marks.max()+1)//2
        return dict(progress=progress.min(), thickness=np.ptp(progress)+1, played=length.max()+1,
                    left=xs.min(), top=ys.min()+14, width=np.ptp(xs)+1, height=np.ptp(ys)+1,
                    title=top(22, 50, 78, 148), subtitle=top(50, 73, 78, 148),
                    previousX=button_center(223, 181), playX=button_center(178, 135),
                    nextX=button_center(131, 89), closeX=button_center(44, 5))

    if key in ('modes', 'lyrics'):
        # Measure the stationary controls separately from the animated background.
        contrast = np.abs(image-image[70, 12]).max(axis=2)
        ink = contrast > 40
        py, px = np.nonzero(ink[510:602, 164:262])
        # The thumb casts a shadow. Only the track spans half the content width.
        track = contrast[468:498] > 16
        bars = np.flatnonzero(track.sum(axis=1) > w/2)
        # Exclude the sheet's antialiased outer border. Keep the complete
        # track including the gap occupied by the white thumb.
        xs = 1 + np.flatnonzero(track[bars, 1:-1].any(axis=0))
        tabs = 1 + np.flatnonzero((contrast[386:398, 1:-1] > 10).any(axis=0))
        result = dict(heading=top(10, 48, 152, 288), tabLeft=tabs.min(), tabWidth=np.ptp(tabs)+1,
                      title=top(412, 442, 152, 288), artist=top(442, 468, 152, 288),
                      progress=468+bars.min(), thickness=np.ptp(bars)+1, seekLeft=xs.min(),
                      seekWidth=np.ptp(xs)+1, playX=164+(px.min()+px.max()+1)//2,
                      playTop=510+py.min(), playSize=np.ptp(py)+1, actions=top(602, 650, 118, 318))
        if key == 'modes':
            disc, end = next((a, b) for a, b in spans(ink[:, 205:227].any(axis=1)) if b-a > 100)
            result.update(disc=disc, diameter=end-disc)
        else:
            # Locate the active cue by chroma, independent of the system accent.
            colors = np.ptp(image[120:366, 120:300], axis=2)
            active = np.flatnonzero((colors > 45).any(axis=1))
            if not active.size or np.ptp(active) > 32:
                raise ValueError('expected one highlighted lyric')
            current = 120+active.min()
            following = top(current+22, current+72, 120, 300)
            result.update(highlight=current, pitch=following-top(current-5, current+22, 120, 300))
        return result
    if key in ('radio-home', 'radio-search'):
        # Measure the straight edges of the artwork independently of the
        # live dot. A station with a remote logo can have a blank placeholder.
        tiles = spans(ink[135:300, :60].sum(axis=1) > 28)
        first, end = tiles[0]
        mid = 135 + (first+end)//2
        left, right = spans(ink[mid, :60])[0]
        result = dict(heading=top(2, 26, 10, 120), savedTitle=top(40, 66, 65, 200),
                      section=top(104, 136, 10, 120), left=left, size=right-left,
                      artwork=first+135, height=end-first, pitch=tiles[1][0]-first,
                      title=top(140, 166, 65, 200), subtitle=top(166, 186, 65, 200))
        if key == 'radio-home':
            result['seed'] = top(305, 340, 10, 120)
        return result
    if key == 'radio-edit':
        ink = np.abs(image-image[10, 150]).max(axis=2) > 40
        name = top(55, 83, 25, 110)
        return dict(heading=top(10, 38, 180, 280), name=name,
                    fieldPitch=top(93, 119, 25, 110)-name,
                    group=top(164, 197, 25, 110), save=top(301, 332, 399, 438))
    if key == 'music-queue':
        ink = np.abs(image-image[8, 180]).max(axis=2) > 40
        title = top(60, 90, 50, 190)
        return dict(heading=top(14, 48, 12, 110), firstTitle=title, artist=top(title+16, title+32, 50, 190),
                    pitch=top(113, 143, 50, 190)-title)
    if key == 'music-pinned':
        # 独立歌单从窗口左侧开始。避开最左边的序号，以前后两行标题测量行距。
        title = top(4, 26, 38, 180)
        left = np.flatnonzero(ink[4:26, 30:180].any(axis=0))[0] + 30
        return dict(left=left, firstTitle=title, artist=top(27, 49, 38, 180),
                    pitch=top(57, 79, 38, 180)-title)
    if key in ('music-search', 'music-history', 'music-mine', 'music-pin', 'music-genres'):
        x = max(32, (w-800)//2)
        if key == 'music-genres':
            start, end = next((a+260, b+260) for a, b in spans(ink[260:410].sum(axis=1) > w//3) if b-a > 55)
            columns = cards((start+end)//2, 4)
            bounds = {f'genre{i}{edge}': value for i, pair in enumerate(columns, 1)
                      for edge, value in zip(('Left', 'Right'), pair)}
            return dict(genre=start, height=end-start, recent=top(400, 440, x, x+150),
                        firstTitle=top(440, 464, x+38, x+180), **bounds)
        if ink[130:160, x+30:x+180].mean() > .6:
            raise ValueError('music home cards visible instead of requested tab')
        title = top(135, 164, x+38, x+180)
        # 标题和右侧的图钉分别测量，避免图标改变时把它误判为文字偏移。
        end = x+160 if key in ('music-mine', 'music-pin') else w-x
        result = dict(heading=top(100, 130, x, end), firstTitle=title,
                      artist=top(164, 186, x+38, x+180))
        if key in ('music-mine', 'music-pin'):
            result['menu'] = top(99, 130, w-x-65, w-x)
            # 标签栏底色比文字浅。沿胶囊中线取起止位置，能发现累计的字体测量误差。
            strip = np.abs(image[71:74, x:w-x]-image[3, 11]).max(axis=2) > 10
            chips = [(a, b) for a, b in spans(strip.any(axis=0)) if b-a > 25]
            if len(chips) != 6:
                raise ValueError(f'expected six playlist chips, found {len(chips)}')
            result['chipLeft'] = chips[0][0]
            result['chipEnd'] = chips[-1][1]
        if key != 'music-mine':
            result['pitch'] = top(190, 219, x+38, x+180)-title
        return result
    if key == 'music-audius':
        # One full-width weekly chart, then a wrapping adaptive grid.
        chart, = cards(160, 1)
        columns = cards(308, 5 if w >= 900 else 4)
        bands = [(a+260, b+260) for a, b in spans(ink[260:].sum(axis=1) > w//3) if b-a > 55]
        if len(bands) < 2:
            raise ValueError('missing Audius genres')
        return dict(chartLeft=chart[0], chartRight=chart[1], firstLeft=columns[0][0],
                    firstRight=columns[0][1], lastRight=columns[-1][1], genre=bands[0][0],
                    height=bands[0][1]-bands[0][0], pitch=bands[1][0]-bands[0][0])
    if key == 'music-home':
        card, end = next((a, b) for a, b in spans(ink[:, 50:200].any(axis=1)) if b-a >= 60)
        first = top(295, 325, 50, 200)
        last = top(401, 431, 50, 200)
        daily, recommended = cards((card+end)//2, 2)
        return dict(card=card, height=end-card, firstTitle=first, pitch=(last-first)/2,
                    guestTip=top(454, 490, 50, 200), dailyLeft=daily[0], dailyRight=daily[1],
                    recommendedLeft=recommended[0], recommendedRight=recommended[1])
    if key == 'stats-channel':
        red, green, blue = image.transpose(2, 0, 1)
        accent = (green-red > 27) & (blue-red > 22) & (red < 155)
        bands = [(a, b) for a, b in spans(accent.sum(axis=1) > 100) if b-a > 5]
        if len(bands) != 3:
            raise ValueError('expected three long bars')
        widths = []
        for a, b in bands:
            widths.append(max(j-i for i, j in spans(accent[(a+b)//2])))
        start, end = bands[0]
        return dict(top=start, height=end-start, pitch=bands[1][0]-start,
                    full=widths[0], half=widths[1], quarter=widths[2])
    if key == 'fit-time':
        ink = np.abs(image-image[22, 250]).max(axis=2) > 55
        # 每行按标题、节目、预计时长排列。排除不同原生控件的分隔线。
        ys = [a+171 for a, b in spans(ink[171:550, 17:181].any(axis=1)) if b-a >= 5]
        if len(ys) != 15:
            raise ValueError(f'expected 15 lines, found {len(ys)}')
        # Ignore the digits to the left and the slider below the stepper.
        arrows, columns = np.nonzero(ink[50:86, 108:200])
        if not len(columns) or arrows.min() >= 16 or arrows.max() < 20:
            raise ValueError('expected paired minute arrows next to the time label')
        # Measure the actual rail, thumb cutout and tick band independently
        # of the native widget bounds. The sample starts at 18 minutes.
        slider = np.abs(image[94:115]-image[22, 250]).max(axis=2) > 16
        bands = spans(slider[:, 130:390].mean(axis=1) > .5)
        if len(bands) != 2:
            raise ValueError('expected minute rail and ticks')
        (rail, bottom), (ticks, end) = bands
        thumb = spans(~slider[(rail+bottom)//2, 36:110])
        if len(thumb) != 1 or thumb[0][1]-thumb[0][0] < 8:
            raise ValueError('expected minute thumb')
        left, right = thumb[0]
        # A single-pixel divider crosses the middle of the pane. A hover
        # background or a missing last row must not count as another rule.
        rules = np.abs(image[171:550, 60:402]-image[22, 250]).max(axis=2) > 18
        dividers = [a+171 for a, b in spans(rules.sum(axis=1)>315) if b-a <= 2]
        if len(dividers) != 4:
            raise ValueError(f'expected four visible dividers, found {len(dividers)}')
        return dict(title=ys[0], podcast=ys[1], estimate=ys[2],
                    pitch=(ys[12]-ys[0])/4, lastEstimate=ys[-1],
                    railTop=94+rail, railHeight=bottom-rail, tickTop=94+ticks, tickHeight=end-ticks,
                    thumbLeft=36+left, thumbWidth=right-left,
                    stepLeft=108+columns.min(), stepTop=50+arrows.min(),
                    stepWidth=columns.max()-columns.min()+1, stepHeight=arrows.max()-arrows.min()+1,
                    timeLabel=top(50, 86, 15, 102), summary=top(142, 168, 20, 110),
                    speed=top(142, 168, 390, 454), divider=dividers[0], lastDivider=dividers[-1])
    if key.startswith('channel-'):
        edge = max(32, (w-1080)//2)
        copy = edge+208
        covers = [(a, b) for a, b in spans(ink[:, edge+70]) if b-a > 140]
        if len(covers) != 1:
            raise ValueError('missing channel artwork')
        start, end = covers[0]
        left, right = next((a, b) for a, b in spans(ink[start+80]) if a < edge+70 < b)
        headers = [(a, b) for a, b in spans(ink[:230, copy:copy+180].any(axis=1)) if b-a > 6]
        result = dict(artLeft=left, artTop=start, artWidth=right-left, artHeight=end-start, title=headers[0][0])
        picking = key == 'channel-pick'
        if not picking:
            result['author'] = headers[1][0]
        if key == 'channel-detail':
            result.update(listened=headers[-2][0], description=headers[-1][0])
        if key in ('channel-empty', 'channel-unavailable'):
            # Read the state below the cover, independent of window height.
            region = ink[230:530, w//2-125:w//2+125]
            bands = [(a, b) for a, b in spans(region.any(axis=1)) if b-a > 6]
            if key == 'channel-unavailable':
                if len(bands) != 2:
                    raise ValueError('missing channel error or retry')
                return dict(result, message=230+bands[0][0], retry=230+bands[1][0])
            if len(bands) != 3:
                raise ValueError('missing channel status icon, message or retry')
            (a, b), (label, _), (retry, _) = bands
            cols = np.flatnonzero(region[a:b].any(axis=0))
            return dict(result, iconWidth=cols[-1]-cols[0]+1, iconHeight=b-a,
                        iconCenter=230+(a+b)/2, message=230+label, retry=230+retry)
        probe = edge+(54 if picking else 14)
        rows = [(a, b) for a, b in spans(ink[:, probe]) if a>230 and 49<=b-a<=55]
        if len(rows) < 2:
            raise ValueError('missing channel episodes')
        y, bottom = rows[0]
        col = next(a for a, b in spans(ink[y+25]) if a < probe < b)
        if not picking:
            # Include the light play disk, not just the inner triangle.
            origin = w-206
            band = np.abs(image[y+6:bottom-6, origin:w-24]-image[3, 11]).max(axis=2)>13
            controls = [(a, b) for a, b in spans(band.any(axis=0)) if b-a > 3]
            if len(controls) != 2:
                raise ValueError('missing channel play or download control')
            result.update(playCenter=origin+sum(controls[0])/2, downloadCenter=origin+sum(controls[1])/2)
        return dict(result, heading=top(226, y-10, edge, edge+40),
                    firstLeft=col, firstTop=y, rowPitch=rows[1][0]-y)
    if key.startswith('list-'):
        # 从圆角内侧找封面上下沿，再沿水平中线找左右沿。
        probe = max(32, (w-1080)//2) + 14
        covers = [(a, b) for a, b in spans(ink[:, probe]) if 49 <= b-a <= 55]
        y, end = covers[0]
        left, right = next((a, b) for a, b in spans(ink[y+25]) if a < probe < b)
        lines = spans(ink[y:end, left+68:left+185].any(axis=1))
        if len(lines) < 2:
            raise ValueError('missing title or subtitle')
        return dict(left=left, top=y, width=right-left, height=end-y, pitch=covers[1][0]-y,
                    title=y+lines[0][0], subtitle=y+lines[-1][0])
    y = h//2-100
    center = ink[y:y+200, w//2-45:w//2+45]
    groups = [(a, b) for a, b in spans(center.any(axis=1)) if b-a > 6]
    start, end = groups[0]
    xs = np.flatnonzero(center[start:end].any(axis=0))
    result = dict(iconWidth=xs[-1]-xs[0]+1, iconHeight=end-start,
                  iconCenter=y+(start+end)/2, title=y+groups[1][0])
    if key in ('inbox-empty', 'inbox-unavailable'):
        # The inactive Mac capture has a light button, the active desktop
        # capture has an accent fill. Measure the whole outline, not its text.
        left = w//2-130
        area = image[y:y+200, left:left+260]
        mask = np.abs(area-image[3, 11]).max(axis=2) > 7
        bands = [(a, b) for a, b in spans(mask.any(axis=1)) if b-a > 6]
        if len(bands) != (4 if key == 'inbox-empty' else 3):
            raise ValueError('missing inbox label or action')
        if key == 'inbox-empty':
            result['hintTop'] = y+groups[2][0]
        a, b = bands[-1]
        xs = np.flatnonzero(mask[a:b].any(axis=0))
        if b-a < 20 or xs.size < 40:
            raise ValueError('missing inbox button background')
        result.update(actionLeft=left+xs[0], actionTop=y+a, actionWidth=xs[-1]-xs[0]+1,
                      actionHeight=b-a)
    return result


def screenshot(array):
    buffer = io.BytesIO()
    Image.fromarray(array.astype(np.uint8)).save(buffer, format='PNG')
    return 'data:image/png;base64,' + base64.b64encode(buffer.getvalue()).decode('ascii')


def difference_points(diff, limit=8):
    """Find distinct areas with the largest total RGB differences for the 31x19 zoom view."""
    height, width = diff.shape
    rows, cols = np.arange(0, height, 19), np.arange(0, width, 31)
    scores = np.add.reduceat(np.add.reduceat(diff, rows, axis=0), cols, axis=1)
    points = []
    for index in np.argsort(-scores, axis=None, kind='stable'):
        row, col = np.unravel_index(index, scores.shape)
        if not scores[row, col] or len(points) == limit:
            break
        y, x = rows[row], cols[col]
        area = diff[y:y+19, x:x+31]
        dy, dx = np.unravel_index(area.argmax(), area.shape)
        # Center the magnifier on a genuinely different pixel, including the
        # last partial tile. Skip overlapping samples of a single edge.
        point = [int(x+dx), int(y+dy)]
        if all(abs(a-point[0]) >= 31 or abs(b-point[1]) >= 19 for a, b in points):
            points.append(point)
    return points


def report_entry(system, key, images, delta):
    entry = dict(system=system, page=key, shifts=delta)
    if images:
        reference, host = images
        # 保留内容区真实配色和焦点，不归一化调色，也不平移到最佳匹配位置。
        diff = np.abs(host-reference).max(axis=2)
        entry.update(reference=screenshot(reference), host=screenshot(host),
                     exact=int(np.count_nonzero(diff == 0)), total=diff.size,
                     visible=int(np.count_nonzero(diff > 40)), differences=difference_points(diff))
    return entry


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reference', type=Path, help='SwiftUI-reference directory')
    parser.add_argument('screenshots', type=Path, help='parent of Screenshots-<runner> directories')
    parser.add_argument('--tolerance', type=float, default=2, help='largest allowed offset in logical pixels')
    parser.add_argument('--exact-pixels', action='store_true',
                        help='also fail on any RGB difference, regardless of layout tolerance')
    parser.add_argument('--report', type=Path, help='write a self-contained offline comparison HTML file')
    args = parser.parse_args()
    if args.report and args.report.suffix.lower() != '.html':
        parser.error('report must be an HTML file')
    if not 0 <= args.tolerance < float('inf'):
        parser.error('invalid tolerance')
    failures = identical = compared = 0
    entries = []
    for system in SYSTEMS:
        linux = system.startswith('ubuntu')
        folder = args.screenshots / ('Screenshots-' + system)
        if not folder.exists():
            folder = args.screenshots / system / 'Screenshots'
        for key in PAGES:
            prefix = '' if key in (*SETTINGS, *PANELS) else 'linux-' if linux else 'windows-'
            images = delta = None
            try:
                ref = read(args.reference / (prefix+key+'.png'))
                # Compare the bottom 84 pt of the same window separately from the library.
                source = 'local-empty' if key == 'playback-bar' else key
                shot = read(folder / (source+'.png'))
                images = contents(shot, ref, key, linux)
                same = np.array_equal(*images)
                compared += 1
                identical += int(same)
                left, right = [measure(pic, key) for pic in images]
                delta = {k: float(right[k]-v) for k, v in left.items()}
                passed = max(map(abs, delta.values())) <= args.tolerance
                if args.exact_pixels and not same:
                    passed = False
                print('PASS' if passed else 'FAIL', system, key, 'RGB=equal' if same else 'RGB=different',
                      ' '.join(f'{k}={v:+g}' for k, v in delta.items()))
                failures += int(not passed)
            except (OSError, ValueError, IndexError, StopIteration) as error:
                failures += 1
                print('FAIL', system, key, 'missing image or landmark', repr(error))
            if args.report:
                entries.append(report_entry(system, key, images, delta))
    if args.report:
        template = Path(__file__).with_name('desktop-layout-report.html').read_text(encoding='utf-8')
        data = json.dumps(dict(entries=entries, tolerance=args.tolerance), separators=(',', ':'))
        args.report.write_text(template.replace('/*DATA*/null', data), encoding='utf-8')
    print(f'{identical} RGB-identical out of {compared} image pairs')
    print(f'{failures} failed out of {len(SYSTEMS)*len(PAGES)} comparisons')
    return int(failures != 0)


if __name__ == '__main__':
    raise SystemExit(main())
