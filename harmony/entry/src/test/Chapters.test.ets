import { ChapterProgress } from '../main/ets/util/ChapterArc';
import { AudioMark, groupMarks, hitMark } from '../main/ets/playback/AudioMarks';
import { ResumeContext } from '../main/ets/util/ResumeContext';
import { pendingPreviewMs, seekPreviewX } from '../main/ets/playback/SeekPreview';
import { describe, it, expect } from '@ohos/hypium';
import { ChaptersFetcher } from '../main/ets/net/ChaptersFetcher';
import { Chapter, TranscribedSegment } from '../main/ets/model/Models';

/**
 * 章表解析(纯逻辑,不发请求)。与 Android `ChaptersFetcherTest` 同一组判据:
 * 两种时间写法、包装/裸数组、「失败」与「空」分开、以及数据出口必须保证的
 * **严格递增 + ≥0**(硬规矩 10 —— 界面靠这个不变式找当前章)。
 */
export default function chaptersTest(): void {
  describe('ChaptersFetcher', () => {
    it('加载时展示撤销进度，忽略无效和接近片尾的普通续播', 0, () => {
      expect(pendingPreviewMs(688000, 1177000, true)).assertEqual(688000);
      expect(pendingPreviewMs(688000, 0, true)).assertEqual(688000);
      expect(pendingPreviewMs(94000, 100000, false)).assertEqual(-1);
      expect(pendingPreviewMs(94000, 100000, true)).assertEqual(94000);
      expect(pendingPreviewMs(99000, 100000, true)).assertEqual(-1);
      expect(pendingPreviewMs(0, 100000, true)).assertEqual(-1);
    });
    it('showsCurrentSectionOnlyWithKnownBounds', 0, () => {
      const times = [0, 600000, 1200000, 1800000, 2100000, 2400000, 2700000, 3000000];
      const arc = ChapterProgress.at(1560000, 3400000, times);
      expect(arc?.fraction).assertEqual(0.6);
      expect(arc?.remaining).assertEqual(240000);
      expect(ChapterProgress.at(3100000, 0, times) === null).assertTrue();
      expect(ChapterProgress.at(0, 50, [0, 0]) === null).assertTrue();
    });

    it('两小时的进度条合并相隔两秒的三条批注，放大后逐条命中', 0, () => {
      const marks: AudioMark[] = [new AudioMark(3600000, 'A', true), new AudioMark(3602000, 'B', true),
        new AudioMark(3604000, 'C', true)];
      expect(groupMarks(marks, 7200000, 280).length).assertEqual(1);
      const fine = groupMarks(marks, 60000, 560);
      marks.forEach((m: AudioMark) => {
        expect(hitMark(fine, m.ms, 60000, 560)[0].title).assertEqual(m.title);
      });
    });

    it('续听摘句不越过暂停点', 0, () => {
      const lines: TranscribedSegment[] = [
        { text: '船到', startMs: 0, endMs: 1000, words: [] },
        { text: '岸了。', startMs: 1000, endMs: 2000, words: [] },
        { text: '未来。', startMs: 2000, endMs: 3000, words: [] }
      ];
      expect(ResumeContext.sentence(lines, 1500)).assertEqual('');
      expect(ResumeContext.sentence(lines, 2200)).assertEqual('船到岸了。');
      expect(ResumeContext.sentence(lines, 70000)).assertEqual('');
    });


    it('三小时进度条预览在两端和窄屏不越界', 0, () => {
      const total = 10800000;
      expect(seekPreviewX(360, 248, 0, total)).assertEqual(0);
      expect(seekPreviewX(360, 248, total / 2, total)).assertEqual(56);
      expect(seekPreviewX(360, 248, total, total)).assertEqual(112);
      expect(seekPreviewX(360, 116, total + 1, total)).assertEqual(244);
      expect(seekPreviewX(160, 160, total, total)).assertEqual(0);
      expect(seekPreviewX(160, 116, 0, 0)).assertEqual(0);
    });

    it('包装对象:startTime 秒、排序、去重、夹零、丢无标题', 0, () => {
      const text = '{ "version": "1.2.0", "chapters": ['
        + '{ "startTime": 120, "title": "B" },'
        + '{ "startTime": 30.5, "title": "A" },'
        + '{ "startTime": 120, "title": "B 重复" },'
        + '{ "startTime": -5, "title": "夹到零" },'
        + '{ "startTime": 240, "title": "   " }'
        + '] }';
      const list = ChaptersFetcher.parse(text);
      expect(list === null).assertFalse();
      const c = list as Chapter[];
      expect(c.length).assertEqual(3);
      expect(c[0].startMs).assertEqual(0);
      expect(c[0].title).assertEqual('夹到零');
      expect(c[1].startMs).assertEqual(30500);
      expect(c[1].title).assertEqual('A');
      expect(c[2].startMs).assertEqual(120000);
      expect(c[2].title).assertEqual('B');
    });

    it('裸数组:start 时间串与 img / image 两种封面键', 0, () => {
      const text = '['
        + '{ "start": "00:01:23.500", "title": "X", "img": "i" },'
        + '{ "start": "4:5", "title": "Y", "image": "j" }'
        + ']';
      const c = ChaptersFetcher.parse(text) as Chapter[];
      expect(c.length).assertEqual(2);
      expect(c[0].startMs).assertEqual(83500);
      expect(c[0].imageUrl).assertEqual('i');
      expect(c[1].startMs).assertEqual(245000);
      expect(c[1].imageUrl).assertEqual('j');
    });

    it('startTime 是数字串也认,纯秒数不带冒号', 0, () => {
      const c = ChaptersFetcher.parse('[{ "startTime": "12.25", "title": "A" }]') as Chapter[];
      expect(c.length).assertEqual(1);
      expect(c[0].startMs).assertEqual(12250);
    });

    it('失败与空分开:没有 chapters 键是空表,不是章表则 null', 0, () => {
      const empty = ChaptersFetcher.parse('{ "version": "1.2.0" }');
      expect(empty === null).assertFalse();
      expect((empty as Chapter[]).length).assertEqual(0);
      const bad = ChaptersFetcher.parse('这不是 JSON');
      expect(bad === null).assertTrue();
    });

    it('没有 start 的章被跳过;url 原样保留', 0, () => {
      const c = ChaptersFetcher.parse(
        '[{ "title": "无时间" }, { "startTime": 3, "title": "有", "url": "https://e/x" }]'
      ) as Chapter[];
      expect(c.length).assertEqual(1);
      expect(c[0].title).assertEqual('有');
      expect(c[0].url).assertEqual('https://e/x');
    });
  });
}
