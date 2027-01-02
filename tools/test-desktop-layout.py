"""离线布局检查的正反例。不依赖云机或真实用户截图。"""
import base64
import io
from pathlib import Path
import runpy
import unittest

import numpy as np
from PIL import Image

layout = runpy.run_path(str(Path(__file__).with_name('check-desktop-layout.py')))


class LayoutChecks(unittest.TestCase):
    def test_channel_state_follows_header_and_requires_retry(self):
        pic = np.full((638, 994, 3), 240, dtype=np.int16)
        pic[24:204, 32:212] = 32
        pic[29:54, 240:342] = 32
        pic[75:90, 240:320] = 112
        pic[311:351, 477:517] = 128
        pic[368:381, 457:537] = 128
        pic[449:461, 485:509] = 32
        m = layout['measure'](pic, 'channel-empty')
        self.assertEqual((m['artWidth'], m['author'], m['iconCenter'], m['retry']), (180, 75, 331, 449))
        pic[449:461] = 240
        with self.assertRaises(ValueError):
            layout['measure'](pic, 'channel-empty')
        pic[230:] = 240
        pic[236:251, 32:62] = 32
        pic[280:334, 72:126] = 32
        pic[366:420, 72:126] = 32
        m = layout['measure'](pic, 'channel-pick')
        self.assertEqual((m['heading'], m['firstLeft'], m['rowPitch']), (236, 72, 86))

    def test_channel_row_controls_move_independently(self):
        pic = np.full((554, 994, 3), 240, dtype=np.int16)
        pic[24:204, 32:212] = 32
        for y in (28, 69, 145, 179):
            pic[y:y+13, 240:342] = 90
        pic[236:251, 32:62] = 32
        pic[276:330, 32:86] = 32
        pic[362:416, 32:86] = 32
        pic[288:318, 872:902] = 219
        pic[293:313, 921:941] = 112
        before = layout['measure'](pic, 'channel-detail')
        self.assertEqual((before['playCenter'], before['downloadCenter']), (887, 931))
        pic[293:313, 921:941] = 240
        with self.assertRaises(ValueError):
            layout['measure'](pic, 'channel-detail')
        pic[293:313, 925:945] = 112
        after = layout['measure'](pic, 'channel-detail')
        self.assertEqual((after['playCenter'], after['downloadCenter']), (887, 935))

    def test_bili_qr_and_sms_code_have_distinct_content(self):
        panel = np.full((440, 420, 3), 255, dtype=np.int16)
        panel[18:30, 16:110] = 34
        panel[44:68, 141:287] = 235
        panel[85:97, 130:290] = 112
        panel[132:336, 108:312] = 0
        panel[371:381, 164:256] = 145
        panel[402:414, 177:243] = 34
        m = layout['measure'](panel, 'bili-login')
        self.assertEqual((m['qrX'], m['qrY'], m['qrSize'], m['refreshTop']), (210, 234, 204, 402))
        self.assertEqual((m['pickerLeft'], m['pickerWidth']), (141, 146))
        panel[44:68] = 255
        with self.assertRaises(ValueError):
            layout['measure'](panel, 'bili-login')
        panel[72:] = 255
        panel[193:206, 164:255] = 34
        panel[226:236, 150:270] = 142
        panel[[252, 277], 32:389] = 228
        panel[298:310, 131:215] = 95
        m = layout['measure'](panel, 'bili-code')
        self.assertEqual((m['codeTitle'], m['sentTop'], m['codeCenter'], m['resendTop']), (193, 226, 265, 298))
        panel[277] = 255
        with self.assertRaises(ValueError):
            layout['measure'](panel, 'bili-code')

    def test_login_code_and_independent_labels(self):
        panel = np.full((400, 360, 3), 255, dtype=np.int16)
        panel[26:39, 20:111] = 34
        panel[90:278, 86:274] = 0
        panel[324:336, 113:247] = 51
        panel[359:369, 130:229] = 145
        m = layout['measure'](panel, 'music-login')
        self.assertEqual((m['qrX'], m['qrY'], m['qrSize'], m['hintTop'], m['statusTop']),
                         (180, 184, 188, 324, 359))
        panel[265:278] = 255
        with self.assertRaises(ValueError):
            layout['measure'](panel, 'music-login')

    def test_search_playlist_needs_full_width_and_seven_credits(self):
        view = np.full((554, 994, 3), 255, dtype=np.int16)
        for i in range(7):
            y = 23+53*i
            view[y:y+13, 135:227] = 22
            view[y+20:y+31, 135:242] = 115
        screen = np.full((690, 994, 3), 255, dtype=np.int16)
        screen[52:-84] = view
        _, body = layout['contents'](screen, view, 'netease', False)
        m = layout['measure'](body, 'netease')
        self.assertEqual((m['songLeft'], m['songStep'], m['lastCreditTop']), (135, 53, 361))
        with self.assertRaises(ValueError):
            layout['contents'](screen, view[:, 209:], 'netease', False)
        body[361:] = 255
        with self.assertRaises(ValueError):
            layout['measure'](body, 'netease')


    def test_sms_phone_and_disabled_button_are_separate(self):
        panel = np.full((440, 420, 3), 255, dtype=np.int16)
        panel[208:220, 164:255] = 34
        panel[[235, 260], 68:382] = 232
        panel[274:298, 178:242] = 244
        read = lambda: layout['measure'](panel, 'bili-sms')
        self.assertEqual(read(), dict(smsTitle=208, phoneCenter=248, nextCenter=286))
        panel[275:298] = 255
        with self.assertRaisesRegex(ValueError, 'incomplete SMS'):
            read()

    def test_creator_has_a_full_width_destination_and_second_page(self):
        screen = np.full((690, 994, 3), 236, dtype=np.int16)
        rows = screen[52:]
        for y in (18, 49):
            rows[y:y+12, 16:143] = 31
            rows[y+1:y+11, -72:-16] = 120
        read = lambda: layout['measure'](rows, 'bili-uploads')
        self.assertEqual(read(), dict(firstTitle=18, pitch=31, authorInset0=16, authorInset1=16))
        with self.assertRaisesRegex(ValueError, 'full-window'):
            layout['contents'](screen, rows[:, 209:], 'bili-uploads', False)
        rows[48:, -160:] = 236
        with self.assertRaisesRegex(ValueError, 'missing upload author'):
            read()
        rows[48:] = 236
        with self.assertRaisesRegex(ValueError, 'two creator uploads'):
            read()

    def test_timeline_requires_the_grouped_note(self):
        ref = np.full((88, 994, 3), 240, dtype=np.int16)
        ref[:, :2] = 150  # Native focus halo on the active slider.
        ref[[0, 17], :] = 150
        ref[7:11, :352] = (36, 105, 94)
        for x in (70, 196, 419, 736):
            ref[3:15, x-2:x+2] = 30
        screen = np.zeros((690, 994, 3), dtype=np.int16)
        screen[-88:] = ref
        a, b = layout['contents'](screen, ref, 'notes-marks', False)
        read = lambda im: layout['measure'](im, 'notes-marks')
        self.assertEqual(read(a)['groupMark'], 196)
        self.assertEqual(read(b)['thickness'], 4)
        b[:6, 190:200] = 240
        with self.assertRaises(ValueError):
            read(b)

    def test_radio_sections_and_live_bar(self):
        screen = np.zeros((690, 994, 3), dtype=np.int16)
        ref = np.full((554, 785, 3), 255, dtype=np.int16)
        for y in (9, 119, 323):
            ref[y:y+10, 16:60] = 80
        for y in (44, 144, 196):
            ref[y:y+40, 16:56] = 30
            ref[y+6:y+18, 68:120] = 40
            ref[y+25:y+33, 68:110] = 80
        screen[52:-84, 209:] = ref
        a, b = layout['contents'](screen, ref, 'radio-home', False)
        read = lambda image: layout['measure'](image, 'radio-home')
        self.assertEqual(read(a), read(b))
        self.assertEqual(read(a)['pitch'], 52)
        b[190:250] = np.roll(b[190:250], 3, axis=0)
        self.assertEqual(read(b)['pitch'], 55)
        with self.assertRaises(ValueError):
            layout['contents'](screen, ref, 'radio-search', False)

    def test_station_editor_fields_and_footer(self):
        image = np.full((344, 460, 3), 255, dtype=np.int16)
        for x, y in ((204, 18), (30, 64), (30, 101), (30, 175), (406, 310)):
            image[y:y+12, x:x+26] = 45
        read = lambda: layout['measure'](image, 'radio-edit')
        self.assertEqual(read(), dict(heading=18, name=64, fieldPitch=37, group=175, save=310))
        image[300:] = np.roll(image[300:], 4, axis=0)
        self.assertEqual(read()['save'], 314)

    def test_player_cover_and_lyrics_use_same_controls(self):
        measure = layout['measure']
        for linux, h, w in [(True, 700, 368), (False, 666, 351)]:
            view = np.full((h, 440, 3), 255, dtype=np.int16)
            view[:, 0] = 215  # GDI+ antialiased sheet edge
            view[21:34, 192:244] = 30
            view[116:324, 116:324] = 32
            view[380:404, 173:267] = 235
            view[422:437, 190:250] = 0
            view[447:458, 160:280] = 112
            view[481:487, 36:36+w] = 227
            view[529:587, 191:249] = (23, 91, 85)
            view[621:638, 128:302] = 100
            screen = np.zeros((900, 1360, 3) if linux else (690, 994, 3), dtype=np.int16)
            x, y = (405, 85) if linux else (277, 12)
            screen[y:y+h, x:x+440] = view
            _, host = layout['contents'](screen, view, 'modes', linux)
            cover = measure(host, 'modes')
            self.assertEqual((cover.pop('disc'), cover.pop('diameter')), (116, 208))
            self.assertEqual((cover['seekWidth'], cover['playSize'], cover['tabWidth']), (w, 58, 94))
            view[116:324] = 255
            for top in (188, 236, 284):
                view[top:top+12, 164:276] = (0, 120, 210) if top == 236 else 110
            lyrics = measure(view, 'lyrics')
            self.assertEqual((lyrics.pop('pitch'), lyrics.pop('highlight')), (48, 236))
            self.assertEqual(cover, lyrics)
            view[284:296, 164:276] = (10, 130, 110)
            with self.assertRaises(ValueError):
                measure(view, 'lyrics')
            view[116:324] = 255
            with self.assertRaises(ValueError):
                measure(view, 'lyrics')

    def test_playback_bar_below_local_library(self):
        for linux, width, y, x in [(True, 1240, 781, 5), (False, 994, 606, 0)]:
            bar = np.full((84, width, 3), 235, dtype=np.int16)
            bar[6:8, :290] = 50
            bar[26:72, 20:66] = 20
            bar[36:47, 78:146] = 70
            bar[53:62, 78:115] = 115
            for center in (-201, -156, -111, -28):
                bar[41:58, center-7:center+7] = 0
            screen = np.zeros((900, 1360, 3) if linux else (690, 994, 3), dtype=np.int16)
            screen[y:y+84, x:x+width] = bar
            _, host = layout['contents'](screen, bar, 'playback-bar', linux)
            result = layout['measure'](host, 'playback-bar')
            self.assertEqual((result['progress'], result['played'], result['thickness']), (6, 290, 2))
            self.assertEqual((result['title'], result['subtitle'], result['playX']), (36, 53, width-156))
            with self.assertRaises(ValueError):
                layout['contents'](screen, bar[:80], 'playback-bar', linux)
            host[:14] = 235
            with self.assertRaises(ValueError):
                layout['measure'](host, 'playback-bar')

    def test_inbox_retry_and_discovery_use_distinct_layouts(self):
        view = np.full((638, 994, 3), 255, dtype=np.int16)
        view[268:302, 474:520] = 90
        view[319:332, 440:554] = 0
        view[345:373, 470:524] = 240
        view[353:366, 484:510] = 50
        measure = layout['measure']
        result = measure(view, 'inbox-unavailable')
        self.assertEqual((result['actionTop'], result['actionLeft'],
                          result['actionWidth'], result['actionHeight']), (345, 470, 54, 28))
        with self.assertRaises(ValueError):
            measure(view, 'inbox-empty')
        view[345:373] = 255
        view[347:359, 389:605] = 121
        view[375:403, 464:531] = 32
        self.assertEqual(measure(view, 'inbox-empty')['hintTop'], 347)
        with self.assertRaises(ValueError):
            measure(view, 'inbox-unavailable')
        view[375:403] = 255
        with self.assertRaises(ValueError):
            measure(view, 'inbox-unavailable')

    def test_consent_footer_stays_visible(self):
        # 标题、短线和首段不变时也要独立检查左右两边的操作。
        screen = np.full((690, 994, 3), 240, dtype=np.int16)
        view = screen[52:]
        view[30:47, 28:210] = 0
        view[61:64, 28:68] = 0
        view[87:101, 28:850] = 0
        view[-48:-35, 28:140] = 0
        view[-62:-54, -96:-50] = 0  # 末行文字
        view[-52:-28, -115:-28] = 220  # 未激活窗口
        ref, host = layout['contents'](screen, view.copy(), 'privacy', False)
        self.assertEqual(layout['measure'](host, 'privacy'),
                         dict(title=30, left=28, top=61, width=40, height=3,
                              firstLine=87, policy=590, accept=586))
        view[-60:, -160:] = np.roll(view[-60:, -160:], 8, axis=0)
        self.assertEqual(layout['measure'](host, 'privacy')['accept'] -
                         layout['measure'](ref, 'privacy')['accept'], 8)
        view[-60:] = 240
        with self.assertRaises(ValueError):
            layout['measure'](host, 'privacy')
        with self.assertRaises(ValueError):
            layout['contents'](screen, ref[:, 209:], 'privacy', False)

    def test_settings_articles(self):
        ref = np.full((680, 520, 3), 255, dtype=np.int16)
        screen = np.zeros((659, 536, 3), dtype=np.int16)
        for top, height in [(27, 20), (54, 12), (73, 10), (88, 10), (121, 13), (143, 12), (158, 12),
                            (193, 13), (215, 12), (236, 12), (251, 12), (272, 12), (287, 12)]:
            ref[top:top+height, 24:220] = 20
        screen[60:651, 8:528] = ref[:591]
        _, host = layout['contents'](screen, ref, 'about', False)
        self.assertEqual(layout['measure'](host, 'about'),
                         dict(title=27, slogan=54, version=73, registration=88, intro=121, firstLine=143,
                              introPitch=15, features=193, searchFeature=236, searchWrap=251,
                              videoFeature=272, videoWrap=287))
        host[250:266] = np.roll(host[250:266], 2, axis=0)
        self.assertEqual(layout['measure'](host, 'about')['searchWrap'], 253)
        self.assertEqual(layout['measure'](host, 'about')['videoFeature'], 272)
        with self.assertRaises(ValueError):
            layout['contents'](screen, ref[:620], 'licenses', False)
        host[88:98] = 255
        host[193:206, 24:220] = 20  # 下一节标题不能顶替缺少的备案号
        with self.assertRaises(ValueError):
            layout['measure'](host, 'about')
        for wrap in (1, 2):
            ref[:] = 255
            for n in range(wrap):
                ref[26+n*15:38+n*15, 24:320] = 30
            for y in (46, 72, 100):
                ref[y+wrap*15:y+wrap*15+12, 24:150] = 30
            with self.assertRaisesRegex(ValueError, 'component caption'):
                layout['measure'](ref, 'licenses')
            first = 72+wrap*15
            for y in range(first, first+112, 28):
                ref[y+2:y+11, 456:496] = 120
            self.assertEqual(layout['measure'](ref, 'licenses'),
                             dict(firstLine=26, sectionGap=23, firstComponent=first, pitch=28, captionPitch=28))
            ref[first+54:first+69, 456:496] = 255
            with self.assertRaisesRegex(ValueError, 'component caption'):
                layout['measure'](ref, 'licenses')

    def test_personal_playlist_symbols_and_wrapping(self):
        image = np.full((638, 994, 3), 255, dtype=np.int16)
        for y in (28, 48, 88, 108, 148, 168, 200, 216, 236):
            image[y:y+10, 139:300] = 0
        for y in (36, 96):
            image[y:y+12, 106:119] = 0
        image[37:48, 889:895] = 0
        read = lambda: layout['measure'](image, 'music-cloud')
        values = read()
        self.assertEqual((values['heartWidth'], values['noteTop'], values['chevronLeft']), (13, 96, 792))
        self.assertEqual((values['wrapFirst'], values['wrapSecond'], values['wrapSubtitle']), (200, 216, 236))
        image[29:56, 98:125] = 0
        self.assertEqual(read()['heartWidth'], 27)
        image[216:226] = 255
        with self.assertRaisesRegex(ValueError, 'two-line'):
            read()

    def test_manual_queue_wrap_and_stop(self):
        image = np.full((484, 480, 3), 255, dtype=np.int16)
        for y in (151, 212, 272):
            image[y:y+44, 16:60] = 32
        image[72:84, 16:145] = 60
        image[66:90, 410:464] = 225
        read = lambda key: layout['measure'](image, key)
        self.assertEqual(read('queue-stop')['secondCover'], 212)
        with self.assertRaisesRegex(ValueError, 'continuation'):
            read('queue-sheet')
        image[378:390, 16:165] = 32
        self.assertEqual(read('queue-sheet')['size'], 44)
        with self.assertRaisesRegex(ValueError, 'continuation'):
            read('queue-stop')
        image[66:90, 410:464] = 255
        with self.assertRaisesRegex(ValueError, 'switch'):
            read('queue-sheet')

    def test_replay_selection(self):
        image = np.full((500, 460, 3), 255, dtype=np.int16)
        for y in (150, 230, 302):
            image[y:y+9, 30:36] = (0, 122, 255)
        for y in (193, 274, 337):
            image[y, 20:440] = 230
        image[92:108, 176:192] = 80
        image[249:258, 54:120] = 128
        image[456:480, 192:268] = 235
        read = lambda: layout['measure'](image, 'notes-pick')
        self.assertEqual((read()['divider'], read()['startWidth']), (193, 76))
        image[193] = 255
        with self.assertRaisesRegex(ValueError, 'dividers'):
            read()
        image[92:108] = 255
        with self.assertRaisesRegex(ValueError, 'local playback'):
            read()

    def test_time_stepper_and_separators(self):
        image = np.full((570, 470, 3), 255, dtype=np.int16)
        for y in (63, 153):
            image[y:y+12, 20:98] = 0
        for y in (59, 72):
            image[y:y+7, 117:128] = 0
        image[99:105, 20:450] = 230
        image[99:105, 59:79] = 255
        image[108:110, 29:441] = 204
        image[154:163, 420:449] = 0
        for i in range(5):
            for y in (180, 200, 217):
                image[y+77*i:y+77*i+10, 20:120] = 0
        image[254:318, 22:430] = np.minimum(image[254:318, 22:430], 242)  # hovered
        for y in (242, 319, 396, 473):
            image[y, 20:433] = 230
        read = lambda: layout['measure'](image, 'fit-time')
        values = read()
        self.assertEqual((values['stepWidth'], values['stepHeight'], values['lastDivider']), (11, 20, 473))
        self.assertEqual((values['railTop'], values['railHeight'], values['tickTop'], values['tickHeight']), (99, 6, 108, 2))
        self.assertEqual((values['thumbLeft'], values['thumbWidth']), (59, 20))
        image[108:110] = 255
        with self.assertRaisesRegex(ValueError, 'ticks'):
            read()
        image[108:110, 29:441] = 204
        image[99:105, 59:79] = 230
        with self.assertRaisesRegex(ValueError, 'thumb'):
            read()
        image[99:105, 59:79] = 255
        image[548, 20:433] = 230
        with self.assertRaisesRegex(ValueError, 'dividers'):
            read()
        image[548] = 255
        image[72:79, 117:128] = 255
        with self.assertRaisesRegex(ValueError, 'minute arrows'):
            read()

    def test_full_width_playlist(self):
        # Windows 截图的标题栏为 52 点，列表正文在整窗居中。
        ref = np.full((638, 994, 3), 255, dtype=np.int16)
        for y in (20, 96, 172):
            ref[y:y+60, 97:157] = 0
        screen = np.pad(ref, ((52, 0), (0, 0), (0, 0)))
        key = 'music-recommended'
        _, view = layout['contents'](screen, ref, key, False)
        self.assertEqual(layout['measure'](view, key), dict(left=97, top=20, width=60, height=60, pitch=76))
        shifted = np.roll(view, 3, axis=0)
        self.assertEqual(layout['measure'](shifted, key)['top'], 23)
        with self.assertRaises(ValueError):
            layout['contents'](screen, ref[:, 209:], key, False)

    def test_pinned_playlist(self):
        ref = np.full((808, 1240, 3), 255, dtype=np.int16)
        for y in (11, 64):
            ref[y:y+12, 39:110] = 0
            ref[y+20:y+29, 39:80] = 0
        screen = np.pad(ref, ((57, 35), (5, 115), (0, 0)))
        key = 'music-pinned'
        _, view = layout['contents'](screen, ref, key, True)
        self.assertEqual(layout['measure'](view, key), dict(left=39, firstTitle=11, artist=31, pitch=53))
        with self.assertRaises(ValueError):
            layout['contents'](screen, ref[:, 209:], key, True)
        with self.assertRaises(IndexError):
            layout['measure'](np.roll(view, 209, axis=1), key)

    def test_queue_separates_title_from_artist(self):
        ref = np.full((540, 480, 3), 255, dtype=np.int16)
        ref[32:44, 16:68] = 0
        for y in (80, 133):
            ref[y:y+13, 54:100] = 0
            ref[y+20:y+29, 54:100] = 0
        screen = np.pad(ref, ((75, 75), (257, 257), (0, 0)))
        key = 'music-queue'
        _, view = layout['contents'](screen, ref, key, False)
        for shift in (0, -9):
            metrics = layout['measure'](np.roll(view, shift, axis=0), key)
            self.assertEqual(metrics, dict(heading=32+shift, firstTitle=80+shift, artist=100+shift, pitch=53))

    def test_playlist_strip(self):
        image = np.full((638, 785, 3), 255, dtype=np.int16)
        for start in (32, 94, 156, 218, 280, 342):
            image[56:88, start:start+54] = 236
        for start in (32, 721):
            image[106:119, start:start+25] = 20
        for y in (148, 168, 201):
            image[y:y+9, 70:120] = 20
        measured = layout['measure'](image, 'music-pin')
        self.assertEqual((measured['heading'], measured['chipLeft'], measured['chipEnd']), (106, 0, 364))
        image[56:88, 342:396] = 255
        with self.assertRaisesRegex(ValueError, 'six playlist chips'):
            layout['measure'](image, 'music-pin')

    def test_genre_cards_leave_unfilled_columns(self):
        image = np.full((808, 1031, 3), 255, dtype=np.int16)
        image[408:420, 116:170] = 30
        image[446:458, 154:240] = 30
        for a, b in [(116, 266), (278, 429), (441, 591), (603, 754)]:
            image[314:394, a:b] = 90
        ref = layout['measure'](image, 'music-genres')
        self.assertEqual(ref['genre4Right'], 754)
        image[314:394, 754:916] = 90
        self.assertEqual(layout['measure'](image, 'music-genres')['genre4Right'] - ref['genre4Right'], 162)
        image[314:394, 603:] = 255
        with self.assertRaisesRegex(ValueError, 'expected 4 music cards'):
            layout['measure'](image, 'music-genres')

    def test_audius_grid_separates_week_and_tags(self):
        for width, left, columns, card in [(785, 32, 4, 167), (1031, 116, 5, 150)]:
            image = np.full((638, width, 3), 255, dtype=np.int16)
            right = left + (card+12)*columns - 12
            image[120:200, left:right] = 75
            for y in (268, 360):
                for x in range(left, right, card+12):
                    image[y:y+80, x:x+card] = 75
            metrics = layout['measure'](image, 'music-audius')
            self.assertEqual(metrics, dict(chartLeft=left, chartRight=right, firstLeft=left,
                                           firstRight=left+card, lastRight=right, genre=268, height=80, pitch=92))
            image[360:] = 255
            with self.assertRaisesRegex(ValueError, 'missing Audius genres'):
                layout['measure'](image, 'music-audius')

    def test_wrong_music_tab(self):
        ref = np.full((808, 1031, 3), 255, dtype=np.int16)
        ref[120:200, 115:509] = 40
        for key in ('music-search', 'music-history', 'music-mine', 'music-pin'):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'music home cards'):
                layout['measure'](ref, key)

    def test_zoom_finds_mismatches_at_edges_and_includes_small_changes(self):
        diff = np.zeros((39, 63), dtype=np.int16)
        points = layout['difference_points']
        self.assertEqual(points(diff), [])
        diff[-1, -1] = 1
        self.assertEqual(points(diff), [[62, 38]])
        diff[:19, :31] = 255
        diff[19, 31] = 41
        self.assertEqual(points(diff), [[0, 0], [31, 19], [62, 38]])
        self.assertEqual(points(diff, limit=1), [[0, 0]])

    def test_report_keeps_unmodified_pixels(self):
        ref = np.full((2, 2, 3), 255, dtype=np.int16)
        host = ref.copy()
        host[0, 0, 0] -= 40
        host[0, 1, 1] -= 41
        host[1, 1] = 0
        entry = layout['report_entry']('ubuntu-24.04', 'music-home', (ref, host), {'pitch': 0})
        self.assertEqual((entry['exact'], entry['visible'], entry['total']), (1, 2, 4))
        self.assertEqual(entry['differences'], [[1, 1]])
        with Image.open(io.BytesIO(base64.b64decode(entry['host'].split(',')[1]))) as img:
            np.testing.assert_array_equal(np.asarray(img), host)
        absent = layout['report_entry']('windows-2025', 'preferences', None, None)
        self.assertNotIn('host', absent)
        self.assertIsNone(absent['shifts'])


if __name__ == '__main__':
    unittest.main()
