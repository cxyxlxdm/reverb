import { NavigationObjects } from '../store/NavigationObjects';
import { Glyph, Sym } from './Widgets';
import { Scheme } from '../theme/Theme';
import { L } from '../util/L';
import { SettingsStore } from '../store/SettingsStore';
import { NavScene, NavStore, MODULES, SCENES, TEMPLATES, LANDINGS, scene, repair, allowed,
  moveTarget, editorBack, addTarget, defaults, NAV_CHANGED } from '../store/NavigationLayout';

export function navLabel(id: string): string {
  if (id.startsWith('playlist:')) return NavigationObjects.playlistName(id) || L.s('mod_playlist');
  if (id.startsWith('channel:')) return NavigationObjects.channels.get(id)?.title || L.s('mod_channel');
  return L.s('mod_' + id);
}

@Component
export struct NavigationPreferences {
  @Prop scheme: Scheme;
  @ObjectLink settings: SettingsStore;
  onOpen: (id: string) => void = () => {};
  @StorageProp(NAV_CHANGED) version: number = 0;
  @State quick: boolean = false;
  private pendingTarget: string = '';
  @State editor: boolean = false;
  @State failed: boolean = false;
  @State history: NavScene[] = [];
  @State draft: NavScene = scene([]);
  @State adding: string = '';
  @State dragging: number = -1;
  private revision: number = 0;
  private templates: string[] = ['musicfirst','podfirst','minimal','classic'];

  private change(next: NavScene): void {
    if (JSON.stringify(next) === JSON.stringify(this.draft)) return;
    this.history.push(this.draft);
    this.draft = next;
    this.failed = false;
  }
  private confirm(key: string, apply: () => void): void {
    this.getUIContext().showAlertDialog({
      title: key === 'reset' ? navLabel('reset') : undefined,
      message: navLabel(key === 'reset' ? 'reset_hint' : key),
      primaryButton: { value: navLabel('cancel'), action: () => {} },
      secondaryButton: { value: navLabel(key), action: apply }
    });
  }
  private close(): void {
    const action = editorBack(this.adding, this.draft, this.history);
    if (action === 'cancelReplacement') {
      this.adding = '';
    } else if (action === 'confirmDiscard') {
      this.confirm('discard', () => { this.editor = false; });
    } else this.editor = false;
  }
  private resetAll(): void {
    this.confirm('reset', () => {
      const next = defaults();
      next.music = NavStore.value.music;
      next.revision = this.revision;
      this.failed = !NavStore.commit(next, this.settings.bilibiliEnabled, this.settings.audiusEnabled, true);
      if (!this.failed) this.editor = false;
    });
  }
  private save(): void {
    const next = NavStore.copy();
    next.scenes[next.activeScene] = this.draft;
    this.failed = this.revision !== next.revision || !NavStore.commit(next, this.settings.bilibiliEnabled, this.settings.audiusEnabled);
    if (!this.failed) this.editor = false;
  }
  private open(): void {
    this.draft = NavStore.current();
    this.revision = NavStore.value.revision;
    this.history = [];
    this.adding = '';
    this.failed = false;
    this.editor = true;
  }
  private available(): string[] {
    return MODULES.filter((id: string) => allowed(id, NavStore.value.music, this.settings.bilibiliEnabled));
  }

  private switchTo(key: string): void {
    const draft = NavStore.copy();
    if (key === draft.activeScene) return;
    const previous = draft.activeScene;
    draft.activeScene = key;
    const home = repair(draft.scenes[key], draft.music, this.settings.bilibiliEnabled, this.settings.audiusEnabled).home;
    this.getUIContext().showAlertDialog({
      title: navLabel('switch'),
      message: navLabel(previous) + '  →  ' + navLabel(key) + '\n' + navLabel('home') + ' · ' + navLabel(home),
      primaryButton: { value: navLabel('cancel'), action: () => {} },
      secondaryButton: { value: navLabel('applyscene'), action: () => {
        this.failed = !NavStore.commit(draft, this.settings.bilibiliEnabled, this.settings.audiusEnabled);
        if (!this.failed) this.onOpen(NavStore.current().home);
      } }
    });
  }
  private symbol(id: string): Resource {
    switch (id) {
      case 'discover': return Sym.discover;
      case 'inbox': return Sym.feed;
      case 'music': return Sym.library;
      case 'subscriptions': return Sym.subscribe;
      case 'history': return Sym.historyClock;
      case 'downloads': return Sym.download;
      case 'notes': return Sym.note;
      case 'queue': return Sym.queue;
      case 'bilibili': return Sym.biliVideo;
      default: return Sym.libraryFill;
    }
  }
  @Builder
  quickPanel() {
    Column() {
      Row() {
        Text(navLabel('all')).fontSize(18).fontWeight(FontWeight.Medium)
          .fontColor(this.scheme.onBackground).layoutWeight(1)
        Button() { Glyph({ symbol: Sym.close, dim: 18, color: this.scheme.onSurfaceVariant }) }
          .width(44).height(44).backgroundColor(Color.Transparent).accessibilityText(navLabel('cancel'))
          .onClick(() => { this.quick = false; })
      }.width('100%').margin({ bottom: 8 })
      Scroll() {
        GridRow({ columns: 2, gutter: 10 }) {
          ForEach(this.available(), (id: string) => {
            GridCol() {
              Row({ space: 10 }) {
                Glyph({ symbol: this.symbol(id), dim: 20, color: this.scheme.primary })
                Text(navLabel(id)).fontSize(15).fontColor(this.scheme.onSurface).layoutWeight(1)
                  .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              }.width('100%').height(60).padding({ left: 12, right: 12 }).borderRadius(14)
                .backgroundColor(this.scheme.surface).accessibilityGroup(true)
                .onClick(() => { this.pendingTarget = id; this.quick = false; })
            }
          })
        }.width('100%')
      }.scrollBar(BarState.Off).layoutWeight(1).align(Alignment.Top)
    }.height('100%').width('100%').padding(16).backgroundColor(this.scheme.background)
  }
  @Builder
  templateMenu() {
    Menu() {
      ForEach(this.templates, (name: string, i: number) => {
        MenuItem({ content: navLabel(name) }).enabled(i !== 0 || NavStore.value.music)
          .onClick(() => this.change(repair(scene(TEMPLATES[i], '', i === 0 ? 'mine' : 'last'),
            NavStore.value.music, this.settings.bilibiliEnabled, this.settings.audiusEnabled)))
      })
    }
  }
  @Builder
  landingMenu() {
    Menu() {
      ForEach(LANDINGS, (id: string) => {
        if (id !== 'online' || this.settings.audiusEnabled) {
          MenuItem({ content: navLabel(id) }).onClick(() => this.change(scene(this.draft.items,this.draft.home,id)))
        }
      })
    }
  }
  @Builder
  actions(id: string, index: number) {
    Menu() {
      MenuItem({ content: navLabel('up') }).enabled(index > 0)
        .onClick(() => this.change(moveTarget(this.draft, index, index - 1)))
      MenuItem({ content: navLabel('down') }).enabled(index < this.draft.items.length - 1)
        .onClick(() => this.change(moveTarget(this.draft, index, index + 1)))
      MenuItem({ content: navLabel('remove') }).enabled(this.draft.items.length > 1)
        .onClick(() => this.change(scene(this.draft.items.filter((item: string) => item !== id),
          this.draft.home, this.draft.musicLanding)))
    }
  }
  @Builder
  link(label: string, icon: Resource) {
    Row({ space: 12 }) {
      Glyph({ symbol: icon, dim: 20, color: this.scheme.primary })
      Column({ space: 3 }) {
        Text(navLabel(label)).fontSize(16).fontColor(this.scheme.onSurface)
        if (label === 'all') {
          Text(navLabel('quick_hint')).fontSize(13).fontColor(this.scheme.onSurfaceVariant)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).padding({ top: 6, bottom: 6 })
      Glyph({ symbol: Sym.chevronRight, dim: 14, color: this.scheme.onSurfaceVariant })
    }.width('100%').constraintSize({ minHeight: 52 }).padding({ left: 8, right: 8 })
  }
  @Builder
  row(id: string, index: number) {
    Row() {
      Row() {
        Glyph({ symbol: Sym.dragHandle, dim: 20, color: this.scheme.onSurfaceVariant })
      }.width(40).height(48).justifyContent(FlexAlign.Center)
        .accessibilityText(navLabel('drag'))
        .gesture(GestureGroup(GestureMode.Sequence,
          LongPressGesture({ duration: 300 }).onAction(() => { this.dragging = index; }),
          PanGesture().onActionUpdate((e: GestureEvent) => {
            this.dragging = Math.max(0, Math.min(this.draft.items.length - 1, index + Math.round(e.offsetY / 58)));
          }).onActionEnd(() => {
            this.change(moveTarget(this.draft, index, this.dragging));
            this.dragging = -1;
          })).onCancel(() => { this.dragging = -1; }))
      Text(navLabel(id)).layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(this.scheme.onBackground)
        .accessibilityText(navLabel(id) + ' ' + (index + 1) + '/' + this.draft.items.length +
          (id === this.draft.home ? ' ' + navLabel('home') : ''))
      Button() {
        Glyph({ symbol: id === this.draft.home ? $r('sys.symbol.house_fill') : $r('sys.symbol.house'),
          dim: 19, color: id === this.draft.home ? this.scheme.primary : this.scheme.onSurfaceVariant })
      }.width(44).height(44).padding(0)
        .accessibilityText(navLabel('sethome') + ' ' + navLabel(id)).backgroundColor(Color.Transparent)
        .onClick(() => this.change(scene(this.draft.items, id, this.draft.musicLanding)))
      Button() {
        Column({ space: 3 }) {
          Circle().width(3.5).height(3.5).fill(this.scheme.onSurfaceVariant)
          Circle().width(3.5).height(3.5).fill(this.scheme.onSurfaceVariant)
          Circle().width(3.5).height(3.5).fill(this.scheme.onSurfaceVariant)
        }
      }.padding(0).width(44).height(44)
        .backgroundColor(Color.Transparent).accessibilityText(navLabel('more') + ' ' + navLabel(id))
        .bindMenu(this.actions(id, index))
    }.width('100%').height(52).backgroundColor(this.dragging === index ? this.scheme.surface : Color.Transparent)
  }
  @Builder
  additions() {
    Text(navLabel('add')).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
      .width('100%').margin({ top: 10, bottom: 4 })
    GridRow({ columns: 2, gutter: 10 }) {
      ForEach(this.available().filter((id: string) => !this.draft.items.includes(id)), (id: string) => {
        GridCol() {
          Row({ space: 8 }) {
            Glyph({ symbol: this.symbol(id), dim: 18, color: this.scheme.primary })
            Text(navLabel(id)).fontSize(14).fontColor(this.scheme.onSurface).layoutWeight(1)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            Glyph({ symbol: Sym.plus, dim: 16, color: this.scheme.onSurfaceVariant })
          }.width('100%').height(52).padding({ left: 12, right: 12 }).borderRadius(14)
            .backgroundColor(this.scheme.surface).accessibilityGroup(true)
            .onClick(() => {
              if (this.draft.items.length === 5) this.adding = id;
              else this.change(addTarget(this.draft,id));
            })
        }
      })
    }
  }
  @Builder
  panel() {
    Column() {
      Row() {
        Button() {
          Glyph({ symbol: Sym.close, dim: 18, color: this.scheme.onSurfaceVariant })
        }.width(48).height(48).padding(0)
          .backgroundColor(Color.Transparent).accessibilityText(navLabel('cancel'))
          .onClick(() => this.close())
        Text(navLabel(this.adding ? 'replace' : 'edit')).fontSize(17).fontWeight(FontWeight.Medium)
          .layoutWeight(1).textAlign(TextAlign.Center).fontColor(this.scheme.onBackground)
        Button() {
          Text('↶').fontSize(22).fontColor(this.scheme.onSurfaceVariant)
        }.width(48).height(48).padding(0).accessibilityText(navLabel('undo'))
          .enabled(this.history.length > 0 && !this.adding).backgroundColor(Color.Transparent)
          .fontColor(this.scheme.onSurfaceVariant).onClick(() => { if (this.history.length) this.draft = this.history.pop()!; })
      }.width('100%')
      if (this.failed) {
        Text(navLabel(this.revision === NavStore.value.revision ? 'fail' : 'conflict')).fontColor(this.scheme.onBackground)
      }
      Scroll() {
        Column({ space: 6 }) {
          if (this.adding) {
            ForEach(this.draft.items, (id: string) => {
              Button((id === this.draft.home ? navLabel('home') + ' · ' : '') + navLabel(id))
                .width('100%').height(50).backgroundColor(this.scheme.surface).fontColor(this.scheme.onSurface)
                .onClick(() => {
                  this.change(addTarget(this.draft,this.adding,id));
                  this.adding = '';
                })
            })
          } else {
            Row() {
              Text(navLabel(NavStore.value.activeScene) + '  ·  ' + this.draft.items.length + ' / 5')
                .fontSize(14).fontColor(this.scheme.onSurfaceVariant).layoutWeight(1)
              Button(navLabel('presets') + '  ⌄').fontSize(14).height(44).backgroundColor(Color.Transparent)
                .fontColor(this.scheme.primary).bindMenu(this.templateMenu())
            }.width('100%')
            Row() {
              ForEach(this.draft.items, (id: string) => {
                Column({ space: 4 }) {
                  Glyph({ symbol: this.symbol(id), dim: 18,
                    color: this.draft.home === id ? this.scheme.primary : this.scheme.onSurfaceVariant })
                  Text(navLabel(id)).fontSize(12).maxLines(2).textAlign(TextAlign.Center)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor(this.draft.home === id ? this.scheme.primary : this.scheme.onSurfaceVariant)
                }.layoutWeight(1).height(58).justifyContent(FlexAlign.Center).borderRadius(14)
                  .backgroundColor(this.draft.home === id ? this.scheme.surfaceVariant : Color.Transparent)
                  .onClick(() => this.change(scene(this.draft.items,id,this.draft.musicLanding)))
              })
            }.width('100%').padding(3).backgroundColor(this.scheme.surface).borderRadius(17)
            ForEach(this.draft.items, (id: string, i: number) => { this.row(id,i) }, (id: string,i: number) => id + i)
            if (this.draft.items.includes('music')) {
              Divider().color(this.scheme.outline)
              Row() {
                Text(navLabel('landing')).fontSize(15).fontColor(this.scheme.onBackground).layoutWeight(1)
                Text(navLabel(this.draft.musicLanding) + '  ⌄').fontSize(15).fontColor(this.scheme.primary)
              }.width('100%').height(46).bindMenu(this.landingMenu())
            }
            if (this.available().length > this.draft.items.length ||
              this.draft.items.some((id: string) => !MODULES.includes(id))) { this.additions() }
            Button(navLabel('reset')).height(48).margin({ top: 12 }).backgroundColor(Color.Transparent)
              .fontColor(this.scheme.onSurfaceVariant).onClick(() => this.resetAll())
          }
        }.width('100%').padding({ bottom: 16 })
      }.scrollBar(BarState.Off).layoutWeight(1)
      if (!this.adding) {
        Divider().color(this.scheme.outline)
        Row({ space: 12 }) {
          Text(navLabel('home') + ' · ' + navLabel(this.draft.home)).fontColor(this.scheme.onSurfaceVariant)
            .layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          Button(navLabel(this.failed ? 'retry' : 'save')).height(46).fontColor(this.scheme.background)
            .backgroundColor(this.scheme.primary).onClick(() => this.save())
        }.width('100%').padding({ top: 10, bottom: 12 })
      }
    }.height('100%').width('100%').padding(16).backgroundColor(this.scheme.background)
  }
  build() {
    Column() {
      if (this.version >= 0) {
        Row() {
          ForEach(SCENES, (key: string) => {
            Text(navLabel(key)).layoutWeight(1).height(44).textAlign(TextAlign.Center).borderRadius(11)
              .backgroundColor(NavStore.value.activeScene === key ? this.scheme.surface : Color.Transparent)
              .fontColor(NavStore.value.activeScene === key ? this.scheme.primary : this.scheme.onSurfaceVariant)
              .fontWeight(NavStore.value.activeScene === key ? FontWeight.Bold : FontWeight.Normal)
              .onClick(() => this.switchTo(key))
          })
        }.width('100%').backgroundColor(this.scheme.surfaceVariant).borderRadius(14).padding(3).margin({ bottom: 6 })
        Column() { this.link('edit', Sym.speed) }.width('100%').onClick(() => this.open())
        Divider().color(this.scheme.outline).width('88%').alignSelf(ItemAlign.End)
        Column() { this.link('all', Sym.grid) }.width('100%')
          .onClick(() => { this.quick = true; })
          .bindSheet($$this.quick, this.quickPanel(), {
            height: 116 + Math.ceil(this.available().length / 2) * 70,
            showClose: false, backgroundColor: this.scheme.background,
            onDisappear: () => {
              const target = this.pendingTarget;
              this.pendingTarget = '';
              if (target.length > 0) this.onOpen(target);
            }
          })
        if (this.failed || NavStore.recovery) {
          Text(navLabel(this.failed ? 'fail' : 'recover')).fontColor(this.scheme.onBackground)
          Button(navLabel('reload')).fontColor(this.scheme.primary).backgroundColor(Color.Transparent).onClick(() => {
            NavStore.read(this.settings.bilibiliEnabled,this.settings.audiusEnabled);
            this.failed = false;
          })
        }
      }
    }.padding(12).width('100%').borderRadius(18).backgroundColor(this.scheme.surface)
      .bindSheet($$this.editor, this.panel(), { height: SheetSize.LARGE, showClose: false,
        backgroundColor: this.scheme.background, onWillDismiss: () => this.close() })
  }
}
