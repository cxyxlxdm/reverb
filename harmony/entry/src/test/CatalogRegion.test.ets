import { describe, it, expect } from '@ohos/hypium';
import { PodcastRepository } from '../main/ets/net/PodcastRepository';
import { SettingsStore } from '../main/ets/store/SettingsStore';

export default function catalogRegionTest(): void {
  describe('CatalogRegion', () => {
    it('目录地区显式覆盖或跟随设备', 0, () => {
      expect(PodcastRepository.catalogRegion(true, '', 'CN')).assertEqual('cn');
      expect(PodcastRepository.catalogRegion(true, 'HK', 'US')).assertEqual('hk');
      expect(PodcastRepository.catalogRegion(true, '', '')).assertEqual('us');
    });

    it('港澳台的显式选择也生效', 0, () => {
      ['hk', 'TW', 'mo'].forEach((selected: string) => {
        expect(PodcastRepository.catalogRegion(true, selected, 'CN')).assertEqual(selected.toLowerCase());
      });
      // 没有显式选择时跟随设备,不再是强制美国
      expect(PodcastRepository.catalogRegion(true, '', 'CN')).assertEqual('cn');
    });

    it('中国内地显式选择或设备地区都生效', 0, () => {
      expect(PodcastRepository.catalogRegion(true, 'CN', 'US')).assertEqual('cn');
      expect(PodcastRepository.catalogRegion(true, '', 'CN')).assertEqual('cn');
    });

    it('其它明确选择的非中文地区保留并归一大小写', 0, () => {
      expect(PodcastRepository.catalogRegion(true, 'JP', 'CN')).assertEqual('jp');
      expect(PodcastRepository.catalogRegion(true, 'gb', 'US')).assertEqual('gb');
    });

    it('备份里的未知地区码回落设备地区', 0, () => {
      ['zh', 'zh-CN', 'xx', ' unknown '].forEach((selected: string) => {
        expect(SettingsStore.normalizeRegionOverride(selected)).assertEqual('');
        expect(PodcastRepository.catalogRegion(true, selected, 'CN')).assertEqual('cn');
      });
      expect(SettingsStore.normalizeRegionOverride(' CN ')).assertEqual('cn');
    });

    it('enabled 参数不再影响地区结果', 0, () => {
      expect(PodcastRepository.catalogRegion(false, '', 'CN'))
        .assertEqual(PodcastRepository.catalogRegion(true, '', 'CN'));
      expect(PodcastRepository.catalogRegion(false, 'HK', 'US'))
        .assertEqual(PodcastRepository.catalogRegion(true, 'HK', 'US'));
    });
  });
}
