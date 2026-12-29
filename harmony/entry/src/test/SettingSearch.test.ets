import { describe, it, expect } from '@ohos/hypium';
import { settingMatches } from '../main/ets/util/SettingSearch';

export default function settingSearchTest(): void {
  const lookup = (key: string): string => {
    if (key === 'set_clear_cache') return '清除缓存';
    if (key === 'set_radio_mode') return '电台模式';
    if (key === 'pref_model_alias') return '识别 转写 语音模型 翻译模型';
    if (key === 'pref_opml') return '交换订阅 · OPML';
    if (key === 'set_lan_sync') return '局域网同步';
    return '';
  };
  describe('SettingSearch', () => {
    it('storeSections', 0, () => {
      expect(settingMatches('电台', lookup, false).length).assertEqual(0);
      expect(settingMatches('电台', lookup, true)[0]).assertEqual('pref_content');
      expect(settingMatches('  B站 ', lookup, false)[0]).assertEqual('pref_content');
      expect(settingMatches('Audius', lookup, false)[0]).assertEqual('pref_content');
    });
    it('directDestinations', 0, () => {
      expect(settingMatches('缓存', lookup, false)[0]).assertEqual('pref_storage');
      expect(settingMatches('翻译模型', lookup, false)[0]).assertEqual('pref_models');
      expect(settingMatches('opML', lookup, false)[0]).assertEqual('pref_opml');
      expect(settingMatches('同步', lookup, false)[0]).assertEqual('set_lan_sync');
      expect(settingMatches('不会匹配', lookup, false).length).assertEqual(0);
    });
  });
}
