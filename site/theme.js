// 仅在手动切换时保存明暗偏好，主页和博客共用。未设置时实时跟随系统。
(() => {
  const root = document.documentElement;
  const system = matchMedia('(prefers-color-scheme: dark)');
  function apply() {
    const pref = document.cookie.match(/(?:^|; *)cxyxl_theme=(dark|light)(?:;|$)/)?.[1];
    const dark = pref ? pref === 'dark' : system.matches;
    root.classList.toggle('dark', dark);
    const button = document.querySelector('.theme-toggle');
    if (button) {
      const label = dark ? '切换到浅色模式' : '切换到深色模式';
      button.setAttribute('aria-label', label);
      button.title = label;
    }
  }
  apply();
  system.addEventListener('change', apply);
  window.addEventListener('pageshow', apply);
  document.addEventListener('visibilitychange', apply);
  document.addEventListener('DOMContentLoaded', () => {
    const button = document.querySelector('.theme-toggle');
    apply();
    button?.addEventListener('click', () => {
      const next = root.classList.contains('dark') ? 'light' : 'dark';
      const domain = location.hostname.endsWith('cxyxl.cn') ? '; Domain=cxyxl.cn; Secure' : '';
      document.cookie = 'cxyxl_theme=' + next + '; Path=/; Max-Age=31536000; SameSite=Lax' + domain;
      apply();
    });
  });
})();
