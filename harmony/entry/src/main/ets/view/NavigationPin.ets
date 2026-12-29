import { AppContainer } from '../AppContainer';
import { NavStore, NAV_CHANGED, scene, addTarget } from '../store/NavigationLayout';
import { NavigationObjects } from '../store/NavigationObjects';
import { L } from '../util/L';
import { Scheme } from '../theme/Theme';
import { navLabel } from './NavigationEditor';

@Component
export struct NavigationPin {
  @Prop target: string;
  @Prop scheme: Scheme;
  @StorageProp(NAV_CHANGED) version: number = 0;
  @State replace: boolean = false;
  private revision: number = 0;

  private pinned(): boolean { return this.version >= 0 && NavStore.current().items.includes(this.target); }
  private fail(): void { this.getUIContext().getPromptAction().showToast({ message: L.s('mod_fail') }); }
  private confirm(key: string, run: () => void): void {
    this.getUIContext().showAlertDialog({
      title: navLabel(this.target), message: L.s('mod_' + key),
      primaryButton: { value: L.s('mod_cancel'), action: () => {} },
      secondaryButton: { value: L.s('mod_' + key), action: run }
    });
  }
  private save(action: string, replacing: string = ''): void {
    const draft = NavStore.copy();
    const old = NavStore.current();
    if (this.revision !== draft.revision) { this.fail(); return; }
    const app = AppContainer.get();
    if (this.target.startsWith('playlist:') &&
      (!draft.music || !NavigationObjects.playlistName(this.target) || !NavigationObjects.save(app.player.musicTags))) {
      this.fail(); return;
    }
    if (action === 'remove') {
      if (old.items.length === 1) return;
      draft.scenes[draft.activeScene] = scene(old.items.filter((id: string) => this.target !== id),old.home,old.musicLanding);
    } else if (action === 'home') {
      draft.scenes[draft.activeScene].home = this.target;
    } else {
      draft.scenes[draft.activeScene] = addTarget(old,this.target,replacing);
    }
    if (!NavStore.commit(draft,app.settings.bilibiliEnabled,app.settings.audiusEnabled)) { this.fail(); return; }
    this.revision = NavStore.value.revision;
    if (action === 'pin' && NavStore.current().home !== this.target) {
      this.confirm('sethome', () => this.save('home'));
    }
  }
  private toggle(): void {
    this.revision = NavStore.value.revision;
    if (this.pinned()) this.confirm('remove', () => this.save('remove'));
    else if (NavStore.current().items.length === 5) this.replace = true;
    else this.save('pin');
  }
  @Builder
  choices() {
    Scroll() {
      Column({ space: 6 }) {
        Text(L.s('mod_replace')).fontSize(18).fontColor(this.scheme.onBackground)
        ForEach(NavStore.current().items, (id: string) => {
          Button((id === NavStore.current().home ? L.s('mod_home') + ' · ' : '') + navLabel(id))
            .height(48).width('95%').fontColor(this.scheme.primary).backgroundColor(this.scheme.surface)
            .onClick(() => { this.replace = false; this.save('pin',id); })
        })
        Button(L.s('mod_cancel')).height(44).onClick(() => { this.replace = false; })
      }.padding(20).width('100%')
    }.scrollBar(BarState.Off)
  }
  build() {
    Button(L.s(this.pinned() ? 'mod_pinned' : 'mod_pin'))
      .enabled(!this.pinned() || NavStore.current().items.length > 1)
      .fontColor(this.scheme.primary).backgroundColor(Color.Transparent).height(44)
      .onClick(() => this.toggle())
      .bindSheet($$this.replace, this.choices(), { height: SheetSize.LARGE, backgroundColor: this.scheme.background })
  }
}
