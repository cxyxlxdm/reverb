import { MusicRecord } from './MusicLibrary';
import { MusicShare, postcardText } from '../util/Postcard';
import image from '@ohos.multimedia.image';
import fs from '@ohos.file.fs';
import photoAccessHelper from '@ohos.file.photoAccessHelper';
import fileUri from '@ohos.file.fileuri';
import type common from '@ohos.app.ability.common';
import { Scheme, TypeScale, withAlpha } from '../theme/Theme';
import { Episode, Podcast } from '../model/Models';
import { Artwork } from './Widgets';
import { formatTime } from './Components';
import { Log } from '../util/Logger';
import { SettingsStore } from '../store/SettingsStore';
import { L } from '../util/L';

@Component
export struct ShareFooter {
  @Prop scheme: Scheme;

  build() {
    Row({ space: 10 }) {
      Image($r('app.media.share_mark')).syncLoad(true).width(44).height(44)
        .borderRadius(10).clip(true)
      Column({ space: 4 }) {
        Text('余音 · Reverb').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
        Text(L.s('share_scan')).fontSize(12).fontColor(this.scheme.onSurfaceVariant)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      // 固定官网码，四格白边已包含在资源中。离屏截图必须同步加载。
      Image($r('app.media.reverb_share_qr')).syncLoad(true).width(68).height(68)
        .objectFit(ImageFit.Contain).interpolation(ImageInterpolation.None)
    }.width('100%')
  }
}

/// 剪藏卡:封面 + 标题 + 频道 + 时间点 + 水墨底。
/// 用 componentSnapshot 把这个真实组件截成 PixelMap,再 ImagePacker 编码落盘。
/// 对应 Android `ShareCards.momentCard()`(Android 是纯 Canvas 位图合成)。
@Component
export struct MomentCard {
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  @Prop episode: Episode;
  @Prop channelUrl: string = '';
  @Prop positionMs: number;
  @Prop words: string = '';
  @Prop link: string = '';
  @Prop branded: boolean = true;

  build() {
    Column({ space: 14 }) {
      Artwork({ scheme: this.scheme, url: this.episode.artworkUrl, channelUrl: this.channelUrl,
        dim: 150, corner: 16, forSnapshot: true })
      if (this.words.length > 0) {
        Text(this.words).width('100%').fontSize(17 * this.fontScale).fontColor(this.scheme.primary)
        Row().width(40).height(2).backgroundColor(this.scheme.secondary).borderRadius(2)
      }
      Text(postcardText(this.episode.title))
        .fontSize(17 * this.fontScale)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme.onBackground)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
        .width('100%')
      Text(postcardText(this.episode.podcastTitle))
        .fontSize(13 * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant)
        .maxLines(1)
      Text(formatTime(this.positionMs)).fontSize(13 * this.fontScale).fontColor(this.scheme.primary)
      if (this.link.length > 0) {
        Text(this.link).fontSize(11).fontColor(this.scheme.primary)
      }
      if (this.branded) { ShareFooter({ scheme: this.scheme }) }
    }
    .width(320)
    .padding(26)
    .backgroundColor(this.scheme.surface)
    .border({ width: 1, color: withAlpha(this.scheme.primary, 0.18) })
    .borderRadius(20)
    .alignItems(HorizontalAlign.Center)
  }
}

/// 朋友圈海报:频道 Logo + 频道名 + 简介(最多四行,超出省略)+ App 落款,
/// 不携带可能含私有凭据的 RSS 地址。
///
/// 3:4(360×480 vp,3x 屏截图即 1080×1440):微信朋友圈的单图预览按 3:4 收,
/// 原来 320×500 的比例在信息流里会先被裁掉上下两头。
/// 字号**不乘 fontScale**:海报是拿出去的文件,不是界面;用户调大字号不该把
/// 固定高度的海报撑破(标题三行 + 简介四行的最坏情形已按 1.0 倍排好)。
@Component
export struct ChannelShareCard {
  @Prop scheme: Scheme;
  @Prop podcast: Podcast;
  @Prop branded: boolean = true;

  build() {
    Column({ space: this.branded ? 10 : 14 }) {
      Artwork({ scheme: this.scheme, url: this.podcast.artworkUrl,
        dim: this.branded ? 148 : 170, corner: 20, forSnapshot: true })
      Text(postcardText(this.podcast.title))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme.onBackground)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
        .width('100%')
      if (this.podcast.description.length > 0) {
        Text(postcardText(this.podcast.description))
          .fontSize(13)
          .fontColor(this.scheme.onSurfaceVariant)
          .lineHeight(19)
          .maxLines(4)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
          .width('100%')
      }
      Blank()
      if (this.branded) { ShareFooter({ scheme: this.scheme }) }
    }
    .width(360)
    .height(480)
    .padding(22)
    .backgroundColor(this.scheme.surface)
    .border({ width: 1, color: withAlpha(this.scheme.primary, 0.18) })
    .borderRadius(20)
    .alignItems(HorizontalAlign.Center)
  }
}

@Component
export struct MusicShareCard {
  @Prop scheme: Scheme;
  @Prop song: MusicShare;
  @Prop branded: boolean;

  build() {
    if (this.song.lyrics.length > 0) {
      Column() {
        Stack({ alignContent: Alignment.BottomStart }) {
          Image($r('app.media.mountain_echo')).syncLoad(true).objectFit(ImageFit.Cover).width(360).height(160)
          Row().width(360).height(100).linearGradient({ direction: GradientDirection.Bottom,
            colors: [[withAlpha(this.scheme.surface, 0), 0], [this.scheme.surface, 1]] })
        }
        Column() {
          Text('“').fontSize(60).height(42).fontColor('#E9C879')
          Text(this.song.lyrics).width('100%').constraintSize({ minHeight: 108 })
            .fontSize(this.song.lyrics.length > 72 ? 18 : 21).lineHeight(30).fontColor(this.scheme.onBackground)
          Row().width(28).height(2).backgroundColor('#E9C879').margin({ top: 14, bottom: 14 })
          Text(this.song.title).fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.scheme.primary)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.song.artist).fontSize(13).fontColor(this.scheme.onSurfaceVariant).margin({ top: 6 })
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.alignItems(HorizontalAlign.Start).width(360).padding({ left: 30, right: 30, bottom: 36 })
        if (this.branded) {
          ShareFooter({ scheme: this.scheme }).padding({ left: 20, right: 20, bottom: 20 })
        }
      }.width(360).constraintSize({ maxHeight: 1400 }).backgroundColor(this.scheme.surface)
    } else {
      this.album()
    }
  }

  @Builder
  album() {
    Column() {
      Blank()
      Stack({ alignContent: Alignment.Start }) {
        MusicRecord({ scheme: this.scheme }).scale({ x: 1.5, y: 1.5 }).translate({ x: 110 })
        Image($r('app.media.mountain_echo')).syncLoad(true).objectFit(ImageFit.Cover)
          .width(200).height(200).borderRadius(14).clip(true)
      }.width(292).height(218)
      Text(this.song.title).fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.scheme.onBackground)
        .margin({ top: 14 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).textAlign(TextAlign.Center)
      Text(this.song.artist).fontSize(15).fontColor(this.scheme.onSurfaceVariant)
        .margin({ top: 8 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).textAlign(TextAlign.Center)
      Blank()
      if (this.branded) { ShareFooter({ scheme: this.scheme }) }
    }.width(360).height(480).padding(20).backgroundColor(this.scheme.surface)
  }
}

/// 把某个组件(按 id)截图并存成 PNG。返回文件路径;失败返回 null。
export async function snapshotToPng(ui: UIContext, ctx: common.UIAbilityContext,
                                    componentId: string, name: string,
                                    artworkRequested: boolean = false): Promise<string | null> {
  let pm: image.PixelMap | null = null;
  try {
    // 旧的全局 componentSnapshot.get 已废弃,改用 UIContext 上的实例
    pm = await ui.getComponentSnapshot().get(componentId);
  } catch (e) {
    Log.e('Moment', `截图失败 ${(e as Error).message}`);
    return null;
  }
  const png = await packPng(pm, ctx, name);
  if (png !== null && artworkRequested &&
      AppStorage.get<boolean>(SettingsStore.THIRD_PARTY_KEY) !== true) {
    try {
      await fs.unlink(png);
    } catch (e) {
      // 文件没生成或已清掉都无所谓,关键是不要把它交给分享/相册。
    }
    return null;
  }
  return png;
}

/**
 * 把一个 `@Builder` **离屏**渲染成 PNG(足迹海报用)。
 *
 * 为什么不能沿用按 id 截屏:足迹网格是可滚动的,内容通常比视口高,截屏只能拿到可见那一屏。
 * Android 侧是用 Canvas 程序化合成整张海报(`ShareCards.footprintPoster`),
 * 鸿蒙的对等手段是 `createFromBuilder` —— 把一棵不在界面上的子树按其自然尺寸渲染出来。
 */
export async function builderToPng(ui: UIContext, ctx: common.UIAbilityContext,
                                   builder: CustomBuilder, name: string): Promise<string | null> {
  let pm: image.PixelMap | null = null;
  try {
    pm = await ui.getComponentSnapshot().createFromBuilder(builder, 320, true);
  } catch (e) {
    Log.e('Moment', `离屏渲染失败 ${(e as Error).message}`);
    return null;
  }
  return await packPng(pm, ctx, name);
}

/// PixelMap → cacheDir 下的 PNG。返回路径,失败 null。
async function packPng(pm: image.PixelMap, ctx: common.UIAbilityContext,
                       name: string): Promise<string | null> {
  const path = ctx.cacheDir + '/' + Date.now().toString() + '-' + name;
  let file: fs.File | null = null;
  const packer = image.createImagePacker();
  try {
    file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    await packer.packToFile(pm, file.fd, { format: 'image/png', quality: 100 });
    Log.i('Moment', `已生成 ${path}`);
    return path;
  } catch (e) {
    Log.e('Moment', `编码失败 ${(e as Error).message}`);
    return null;
  } finally {
    if (file !== null) {
      try {
        fs.closeSync(file);
      } catch (err) {
        // 忽略
      }
    }
    packer.release();
    if (pm !== null) {
      try {
        await pm.release();
      } catch (err) {
        // 忽略
      }
    }
  }
}

/// 把 PNG 存进系统相册。
/// 用 `showAssetsCreationDialog`(弹系统确认框、**免申请受限权限**);
/// 直接 `createAsset` 需要 ohos.permission.WRITE_IMAGEVIDEO 这类受限权限,普通应用拿不到。
export async function saveToGallery(ctx: common.UIAbilityContext, pngPath: string): Promise<boolean> {
  try {
    const helper = photoAccessHelper.getPhotoAccessHelper(ctx);
    // 源文件必须是沙箱 uri:手拼 "file://" + 路径不被接受,要用 fileUri 转换
    const srcUri = fileUri.getUriFromPath(pngPath);
    const cfg: photoAccessHelper.PhotoCreationConfig = {
      title: 'reverb-moment',
      fileNameExtension: 'png',
      photoType: photoAccessHelper.PhotoType.IMAGE,
      subtype: photoAccessHelper.PhotoSubtype.DEFAULT
    };
    const dstUris = await helper.showAssetsCreationDialog([srcUri], [cfg]);
    if (dstUris.length === 0) {
      Log.i('Moment', '用户取消保存');
      return false;
    }
    const dst = await fs.open(dstUris[0], fs.OpenMode.READ_WRITE);
    const src = fs.openSync(pngPath, fs.OpenMode.READ_ONLY);
    await fs.copyFile(src.fd, dst.fd);
    fs.closeSync(src);
    await fs.close(dst);
    Log.i('Moment', '已存入相册');
    return true;
  } catch (e) {
    Log.w('Moment', `存相册失败 ${(e as Error).message}`);
    return false;
  }
}
