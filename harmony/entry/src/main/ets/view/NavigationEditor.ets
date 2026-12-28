import { NavigationObjects } from '../store/NavigationObjects';
import { Scheme } from '../theme/Theme';
import { L } from '../util/L';
import { SettingsStore } from '../store/SettingsStore';
import { NavScene, NavStore, MODULES, SCENES, TEMPLATES, LANDINGS, scene, repair, allowed,
  moveTarget, addTarget, defaults, NAV_CHANGED } from '../store/NavigationLayout';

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
  @State editor: boolean = false;
  @State showAll: boolean = false;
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
      message: navLabel(key),
      primaryButton: { value: navLabel('cancel'), action: () => {} },
      secondaryButton: { value: navLabel(key), action: apply }
    });
  }
  private close(): void {
    if (this.history.length && JSON.stringify(this.draft) !== JSON.stringify(this.history[0])) {
      this.confirm('discard', () => { this.editor = false; });
    } else this.editor = false;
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

  @Builder
  chip(label: string, action: () => void, selected: boolean = false) {
    Button(label).fontSize(14).height(44).margin(2)
      .fontColor(selected ? this.scheme.background : this.scheme.primary)
      .backgroundColor(selected ? this.scheme.primary : this.scheme.surface)
      .onClick(action)
  }
  @Builder
  action(icon: string, key: string, id: string, enabled: boolean, run: () => void) {
    Button(icon).type(ButtonType.Circle).width(42).height(44).enabled(enabled)
      .accessibilityText(navLabel(key) + ' ' + navLabel(id))
      .fontColor(this.scheme.primary).backgroundColor(Color.Transparent).onClick(run)
  }
  @Builder
  row(id: string, index: number) {
    Row() {
      Text('☰').fontSize(20).width(40).height(48).fontColor(this.scheme.onSurfaceVariant)
        .accessibilityText(navLabel('drag'))
        .gesture(GestureGroup(GestureMode.Sequence,
          LongPressGesture({ duration: 300 }).onAction(() => { this.dragging = index; }),
          PanGesture().onActionUpdate((e: GestureEvent) => {
            this.dragging = Math.max(0, Math.min(this.draft.items.length - 1, index + Math.round(e.offsetY / 52)));
          }).onActionEnd(() => {
            this.change(moveTarget(this.draft, index, this.dragging));
            this.dragging = -1;
          })).onCancel(() => { this.dragging = -1; }))
      Text(navLabel(id)).layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(this.scheme.onBackground)
        .accessibilityText(navLabel(id) + ' ' + (index + 1) + '/' + this.draft.items.length +
          (id === this.draft.home ? ' ' + navLabel('home') : ''))
      this.action(id === this.draft.home ? '◆' : '◇', 'home', id, true,
        () => this.change(scene(this.draft.items, id, this.draft.musicLanding)))
      this.action('↑','up',id,index > 0, () => this.change(moveTarget(this.draft,index,index - 1)))
      this.action('↓','down',id,index + 1 < this.draft.items.length, () => this.change(moveTarget(this.draft,index,index + 1)))
      this.action('−','remove',id,this.draft.items.length > 1, () =>
        this.change(scene(this.draft.items.filter((item: string) => item !== id), this.draft.home, this.draft.musicLanding)))
    }.width('100%').height(52).backgroundColor(this.dragging === index ? this.scheme.surface : Color.Transparent)
  }
  @Builder
  panel() {
    Column() {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        this.chip(navLabel('cancel'), () => this.close())
        Button(navLabel('undo')).height(44).enabled(this.history.length > 0).backgroundColor(this.scheme.surface)
          .fontColor(this.scheme.primary).onClick(() => { if (this.history.length) this.draft = this.history.pop()!; })
        this.chip(navLabel(this.failed ? 'retry' : 'save'), () => this.save(), true)
      }
      if (this.failed) {
        Text(navLabel(this.revision === NavStore.value.revision ? 'fail' : 'conflict')).fontColor(this.scheme.onBackground)
      }
      Scroll() {
        Column({ space: 8 }) {
          if (this.adding) {
            Text(navLabel('replace')).fontColor(this.scheme.onBackground)
            ForEach(this.draft.items, (id: string) => {
              this.chip((id === this.draft.home ? navLabel('home') + ' · ' : '') + navLabel(id), () => {
                this.change(addTarget(this.draft,this.adding,id));
                this.adding = '';
              })
            })
            this.chip(navLabel('cancel'), () => { this.adding = ''; })
          } else {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.templates, (name: string, i: number) => {
                this.chip(navLabel(name), () => this.change(repair(scene(TEMPLATES[i],'', i === 0 ? 'mine' : 'last'),
                  NavStore.value.music, this.settings.bilibiliEnabled, this.settings.audiusEnabled)))
              })
            }
            Text(navLabel('home') + ' · ' + navLabel(this.draft.home)).fontColor(this.scheme.primary)
            Row() {
              ForEach(this.draft.items, (id: string) => {
                Text(navLabel(id)).layoutWeight(1).height(48).textAlign(TextAlign.Center).maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(13)
                  .fontColor(this.draft.home === id ? this.scheme.primary : this.scheme.onSurfaceVariant)
                  .fontWeight(this.draft.home === id ? FontWeight.Bold : FontWeight.Normal)
                  .onClick(() => this.change(scene(this.draft.items,id,this.draft.musicLanding)))
              })
            }.backgroundColor(this.scheme.surface).borderRadius(20)
            ForEach(this.draft.items, (id: string, i: number) => { this.row(id,i) }, (id: string,i: number) => id + i)
            if (NavStore.value.music) {
              Text(navLabel('landing')).fontColor(this.scheme.onBackground)
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(LANDINGS, (id: string) => {
                  if (id !== 'online' || this.settings.audiusEnabled) {
                    this.chip(navLabel(id), () => this.change(scene(this.draft.items,this.draft.home,id)), this.draft.musicLanding === id)
                  }
                })
              }
            }
            Text(navLabel('add')).fontColor(this.scheme.onBackground)
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.available(), (id: string) => {
                if (!this.draft.items.includes(id)) {
                  this.chip('+ ' + navLabel(id), () => {
                    if (this.draft.items.length === 5) this.adding = id;
                    else this.change(addTarget(this.draft,id));
                  })
                }
              })
            }
          }
        }.width('100%').padding({ bottom: 48 })
      }.layoutWeight(1)
    }.height('100%').width('100%').padding(14).backgroundColor(this.scheme.background)
  }
  build() {
    Column() {
      if (this.version >= 0) {
        Row() {
          ForEach(SCENES, (key: string) => {
            Text(navLabel(key)).layoutWeight(1).height(48).textAlign(TextAlign.Center)
              .fontColor(NavStore.value.activeScene === key ? this.scheme.primary : this.scheme.onSurfaceVariant)
              .fontWeight(NavStore.value.activeScene === key ? FontWeight.Bold : FontWeight.Normal)
              .onClick(() => {
                const next = NavStore.copy();
                next.activeScene = key;
                this.failed = !NavStore.commit(next,this.settings.bilibiliEnabled,this.settings.audiusEnabled);
              })
          })
        }
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
          this.chip(navLabel('edit'), () => this.open())
          this.chip(navLabel('all'), () => { this.showAll = !this.showAll; })
        }
        if (this.showAll) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.available(), (id: string) => { this.chip(navLabel(id), () => this.onOpen(id)) })
          }
        }
        if (this.failed || NavStore.recovery) {
          Text(navLabel(this.failed ? 'fail' : 'recover')).fontColor(this.scheme.onBackground)
          this.chip(navLabel('reload'), () => {
            NavStore.read(this.settings.bilibiliEnabled,this.settings.audiusEnabled);
            this.failed = false;
          })
        }
        if (this.showAll || NavStore.recovery) {
          this.chip(navLabel('reset'), () => this.confirm('reset', () => {
            const next = defaults();
            next.music = NavStore.value.music;
            next.revision = NavStore.value.revision;
            this.failed = !NavStore.commit(next,this.settings.bilibiliEnabled,this.settings.audiusEnabled,true);
          }))
        }
      }
    }.padding(8).width('100%')
      .bindSheet($$this.editor, this.panel(), { height: SheetSize.LARGE, showClose: false,
        backgroundColor: this.scheme.background, shouldDismiss: () => this.close() })
  }
}
