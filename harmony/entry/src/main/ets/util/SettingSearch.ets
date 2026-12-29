// 搜索结果只指向实际可见的设置。把本地化函数作为参数传进来，语言切换后重新查找。
export function settingMatches(query: string, text: (key: string) => string,
  catalog: boolean): string[] {
  const matches: string[] = [];
  const term = query.trim().toLowerCase();
  const add = (route: string, keys: string[], alias: string = ''): void => {
    if (term.length === 0 || alias.includes(term) ||
      [route].concat(keys).some((key: string) => text(key).toLowerCase().includes(term))) {
      matches.push(route);
    }
  };
  add('mod_edit', ['mod_all', 'mod_daily', 'mod_commute', 'mod_sleep']);
  add('pref_player', ['set_default_speed', 'pref_speed_alias', 'set_skip_back', 'set_skip_forward', 'a11y_cast']);
  add('pref_text', ['set_transcription', 'set_word_highlight']);
  add('pref_models', ['pref_model_alias',
    'translate_model_row_en_zh', 'translate_model_row_zh_en']);
  add('set_updates', ['set_updates_sub']);
  add('pref_look', ['set_theme', 'theme_system', 'theme_dark', 'theme_light', 'set_font', 'set_accent', 'set_language']);
  const features = ['set_features', 'set_bilibili', 'set_audius', 'lib_music'];
  if (catalog) features.push('set_region', 'set_radio_mode');
  add('pref_content', features, 'b站 bilibili audius');
  add('pref_storage', ['set_wifi_only','set_clear_cache','set_clear_downloads','set_clear_history']);
  add('pref_backup', []);
  add('pref_opml', ['set_export_opml', 'set_import_opml']);
  add('pref_move', ['set_full_backup', 'set_restore']);
  add('set_lan_sync', ['set_lan_sync_sub', 'pref_pair']);
  add('pref_log', ['set_share_log','set_mail_log','log_export','set_clear_log']);
  add('sec_about', ['set_about','set_privacy','set_licenses','set_version']);
  return matches;
}
