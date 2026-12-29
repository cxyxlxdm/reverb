import fileUri from '@ohos.file.fileuri';
import type common from '@ohos.app.ability.common';
import { Scheme } from '../theme/Theme';
import { L } from '../util/L';
import { Files } from '../util/Files';
import { saveToGallery } from './MomentCard';

@Component
export struct ShareActions {
  @Prop scheme: Scheme;
  @Prop branded: boolean;
  @Prop busy: boolean;
  @Prop caption: string;
  onChange: (value: boolean) => void = () => {};
  onImage: (save: boolean) => void = () => {};
  @State sending: boolean = false;

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text(L.s('share_credit')).fontSize(14).fontColor(this.scheme.onBackground).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.branded }).selectedColor(this.scheme.primary)
          .accessibilityText(L.s('share_credit')).onChange((value: boolean) => this.onChange(value))
      }.width('100%')
      Row({ space: 6 }) {
        Button(L.s('moment_save_picture')).layoutWeight(1)
          .backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary)
          .onClick(() => this.onImage(true))
        if (this.caption.length > 0) {
          Button(L.s('share_caption')).layoutWeight(1)
            .backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary)
            .onClick(async () => {
              this.sending = true;
              const ui = this.getUIContext();
              const ctx = ui.getHostContext() as common.UIAbilityContext;
              const ok = await Files.shareCaption(ctx, this.caption, this.branded);
              this.sending = false;
              if (!ok) ui.getPromptAction().showToast({ message: L.s('share_failed') });
            })
        }
        Button(L.s('moment_share_image')).layoutWeight(1)
          .backgroundColor(this.scheme.primary).fontColor(this.scheme.onPrimary)
          .onClick(() => this.onImage(false))
      }.width('100%')
    }.width('100%').padding({ left: 16, right: 16 }).enabled(!this.busy && !this.sending)
  }
}

/// 在预览里显示最终 PNG，避免长图只分享了可见区域。
@Component
export struct SharePreview {
  @Prop scheme: Scheme;
  @Prop title: string;
  @Prop caption: string;
  render: (branded: boolean) => Promise<string | null> = async () => null;
  close: () => void = () => {};
  @State branded: boolean = true;
  @State file: string = '';
  @State busy: boolean = false;
  @State hint: string = '';

  aboutToAppear(): void {
    this.generate(true);
  }

  private async generate(value: boolean): Promise<void> {
    this.branded = value;
    this.busy = true;
    this.file = '';
    this.hint = '';
    try {
      this.file = await this.render(value) ?? '';
    } catch {
      this.file = '';
    } finally {
      if (!this.file) this.hint = L.s('share_failed');
      this.busy = false;
    }
  }

  private async send(save: boolean): Promise<void> {
    if (this.busy || !this.file) return;
    this.busy = true;
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      if (save) {
        const ok = await saveToGallery(ctx, this.file);
        this.hint = L.s(ok ? 'moment_saved' : 'moment_saved_partial');
      } else if (!await Files.shareImage(ctx, this.title, this.file)) {
        this.hint = L.s('share_failed');
      }
    } finally {
      this.busy = false;
    }
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        Text(this.title).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground).layoutWeight(1)
        Button(L.s('action_done')).backgroundColor(Color.Transparent).fontColor(this.scheme.primary)
          .onClick(() => this.close())
      }.width('100%').padding({ left: 16 })
      Scroll() {
        if (this.file.length > 0) {
          Image(fileUri.getUriFromPath(this.file)).width('100%').objectFit(ImageFit.Contain)
            .onError(() => { this.hint = L.s('share_failed'); this.file = ''; })
            .autoResize(false).borderRadius(12).accessibilityText(this.caption)
        } else if (this.busy) {
          LoadingProgress().width(44).height(44)
        }
      }.scrollBar(BarState.Off).width('90%').layoutWeight(1)
      if (this.hint.length > 0) {
        Text(this.hint).fontSize(13).fontColor(this.scheme.onSurfaceVariant)
      }
      ShareActions({ scheme: this.scheme, branded: this.branded, busy: this.busy || this.file.length === 0,
        caption: this.caption, onChange: (value: boolean) => { this.generate(value); },
        onImage: (save: boolean) => { this.send(save); } })
    }.width('100%').height('100%').padding({ top: 16, bottom: 24 })
  }
}
