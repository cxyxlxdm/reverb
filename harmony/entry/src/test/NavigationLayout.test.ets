import { reconcileLists } from '../main/ets/store/NavigationObjects';
import { describe, it, expect } from '@ohos/hypium';
import { removalImpact, editorBack, addTarget, cleanLayout, defaults, moveTarget, scene } from '../main/ets/store/NavigationLayout';

export default function navigationLayoutTest(): void {
  describe('navigationLayout', () => {
    it('closingSourcePreviewsAllScenesWithoutMutation', 0, () => {
      const layout = defaults();
      layout.scenes['daily'] = scene(['bilibili']);
      layout.scenes['sleep'] = scene(['playlist:12345678-1234-1234-1234-123456789abc'], '', 'online');
      const before = JSON.stringify(layout);
      expect(removalImpact(layout, 'bilibili').count).assertEqual(1);
      expect(removalImpact(layout, 'bilibili').fallback).assertTrue();
      expect(removalImpact(layout, 'music').count).assertEqual(2);
      expect(removalImpact(layout, 'music').fallback).assertTrue();
      expect(removalImpact(layout, 'audius').count).assertEqual(1);
      expect(removalImpact(layout, 'audius').fallback).assertFalse();
      expect(JSON.stringify(layout)).assertEqual(before);
    });
    it('backCancelsReplacementBeforeCheckingDraft', 0, () => {
      const original = scene(['discover', 'inbox', 'music', 'library', 'downloads']);
      const moved = moveTarget(original, 2, 0);
      expect(editorBack('history', original, [])).assertEqual('cancelReplacement');
      expect(editorBack('history', moved, [original])).assertEqual('cancelReplacement');
      expect(editorBack('', moved, [original])).assertEqual('confirmDiscard');
      expect(editorBack('', original, [original])).assertEqual('close');
      expect(editorBack('', original, [])).assertEqual('close');
    });
    it('commuteUpgradesOnlyOriginalDefaultOnce', 0, () => {
      const raw = defaults();
      const expected = 'discover,inbox,music,library';
      expect(raw.scenes['commute'].items.join(',')).assertEqual(expected);
      const old = scene(['inbox','downloads','music','library']);
      raw.scenes['commute'] = old;
      expect(cleanLayout(raw, false, false).scenes['commute'].items.join(',')).assertEqual(old.items.join(','));
      raw.defaultsVersion = undefined;
      const migrated = cleanLayout(raw, false, false);
      expect(migrated.scenes['commute'].items.join(',')).assertEqual(expected);
      expect(migrated.scenes['commute'].home).assertEqual('discover');
      raw.music = false;
      expect(cleanLayout(raw, false, false).scenes['commute'].items.join(',')).assertEqual('discover,inbox,library');
      raw.music = true;
      raw.scenes['commute'] = scene(old.items, 'music');
      expect(cleanLayout(raw, false, false).scenes['commute'].home).assertEqual('music');
      raw.scenes['commute'] = scene(old.items, 'inbox', 'mine');
      expect(cleanLayout(raw, false, false).scenes['commute'].musicLanding).assertEqual('mine');
    });
    it('renameKeepsPlaylistIdentity', 0, () => {
      const tags: Record<string, string[]> = {};
      tags['a.mp3'] = ['*', 'A'];
      const old = reconcileLists(tags, []);
      expect(old.length).assertEqual(1);
      tags['a.mp3'] = ['B'];
      expect(reconcileLists(tags, old, 'A', 'B')[0].id).assertEqual(old[0].id);
      expect(reconcileLists({}, old).length).assertEqual(0);
    });
    it('filtersUnavailableBeforeCapacity', 0, () => {
      const raw = defaults();
      raw.scenes['daily'] = scene(['radio','music','bilibili','music','channel:https://a'], 'radio','online');
      const safe = cleanLayout(raw,false,false);
      expect(safe.scenes['daily'].items.join()).assertEqual('music');
      expect(safe.scenes['daily'].musicLanding).assertEqual('local');
      raw.music = false;
      expect(cleanLayout(raw,false,true).scenes['daily'].home).assertEqual('library');
      expect(cleanLayout(raw,true,false).scenes['daily'].home).assertEqual('bilibili');
    });
    it('preservesHomeUnlessReplaced', 0, () => {
      const old = scene(['music','inbox','history','queue','downloads']);
      expect(addTarget(old,'library').home).assertEqual('music');
      expect(addTarget(old,'library','music').home).assertEqual('library');
      expect(moveTarget(old,0,4).items[4]).assertEqual('music');
      expect(moveTarget(old,0,4).home).assertEqual('music');
    });
  });
}
