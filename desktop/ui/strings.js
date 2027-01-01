'use strict';
// 顺序与 locales 一致。未使用浏览器的在线翻译，节目标题沿用原文。
const locales = ['zh-Hans','zh-Hant','en','fr','es'];
const messages = {
  brand:['余音','餘音','Reverb','Reverb','Reverb'],
  discover:['发现','探索','Discover','Découvrir','Descubrir'],
  recent:['最近收听','最近收聽','Recently played','Écoutes récentes','Recientes'],
  library:['我的订阅','我的訂閱','Subscriptions','Abonnements','Suscripciones'],
  about:['关于与隐私','關於與隱私','About & privacy','À propos et vie privée','Información y privacidad'],
  welcome:['欢迎使用余音','歡迎使用餘音','Welcome to Reverb','Bienvenue dans Reverb','Te damos la bienvenida a Reverb'],
  privacy:[
    '订阅、单集列表和播放进度保存在本机。浏览内置清单无需联网。订阅或刷新时直接请求节目源，播放时连接音频站点，站点可看到你的 IP 地址和请求信息。使用 HTTP 时内容未经加密。无需账号，无广告或统计上报。你可以随时在这里撤回同意并清除本地记录。',
    '訂閱、單集清單和播放進度儲存在本機。瀏覽內建清單無需連網。訂閱或重新整理時直接請求節目來源，播放時連接音訊網站，網站可看到你的 IP 位址和請求資訊。使用 HTTP 時內容未加密。無需帳號，無廣告或統計回報。你可以隨時在這裡撤回同意並清除本機紀錄。',
    'Subscriptions, episode lists and progress stay on this device. Browsing the built-in catalog works offline. Subscribing or refreshing contacts feed providers. Playing contacts audio hosts. They see your IP and request details. HTTP traffic is unencrypted. No account, ads or analytics. You can withdraw consent and clear local records here.',
    'Abonnements, épisodes et progression restent sur cet appareil. Le catalogue intégré est hors ligne. Les abonnements et actualisations contactent les fournisseurs de flux, la lecture contacte les hébergeurs audio. Ils voient votre IP et la requête. HTTP est non chiffré. Aucun compte, publicité ou suivi. Vous pouvez retirer votre accord et effacer vos données ici.',
    'Las suscripciones, los episodios y el progreso se guardan en este dispositivo. El catálogo funciona sin conexión. Al suscribirte o actualizar contactas al proveedor del canal y al reproducir contactas al servidor de audio. Ven tu IP y los datos de la solicitud. HTTP no está cifrado. Sin cuenta, anuncios ni seguimiento. Puedes retirar el consentimiento y borrar tus datos aquí.'
  ],
  agree:['同意并继续','同意並繼續','Agree and continue','Accepter et continuer','Aceptar y continuar'],
  decline:['暂不同意','暫不同意','Decline','Refuser','Rechazar'],
  clear:['撤回同意并清除记录','撤回同意並清除紀錄','Withdraw and clear data','Retirer mon accord et effacer','Retirar y borrar datos'],
  cancel:['取消','取消','Cancel','Annuler','Cancelar'],
  input:['搜索内置节目，或粘贴 RSS 地址','搜尋內建節目，或貼上 RSS 網址','Search the catalog or paste an RSS URL','Rechercher ou coller une URL RSS','Buscar o pegar una URL RSS'],
  add:['搜索或订阅','搜尋或訂閱','Search or add','Chercher ou ajouter','Buscar o añadir'],
  subscribe:['订阅','訂閱','Subscribe','S’abonner','Suscribirme'],
  remove:['取消订阅','取消訂閱','Unsubscribe','Se désabonner','Cancelar suscripción'],
  refresh:['刷新','重新整理','Refresh','Actualiser','Actualizar'],
  loading:['正在读取节目…','正在讀取節目…','Loading feed…','Chargement…','Cargando…'],
  catalog:['精选播客','精選播客','Featured podcasts','Sélection de podcasts','Pódcasts destacados'],
  cn:['中文','中文','Chinese','Chinois','Chino'],
  us:['英文','英文','English','Anglais','Inglés'],
  noMatch:['内置清单没有匹配的节目，可直接粘贴 RSS 地址。','內建清單沒有相符的節目，可直接貼上 RSS 網址。','No matches. Try pasting the RSS URL.','Aucun résultat. Collez une URL RSS.','Sin resultados. Pega la URL RSS.'],
  noHistory:['播放过的单集会显示在这里。','播放過的單集會顯示在這裡。','Episodes you play will appear here.','Vos écoutes apparaîtront ici.','Aquí aparecerán los episodios reproducidos.'],
  idle:['选择单集开始收听','選擇單集開始收聽','Choose an episode','Choisissez un épisode','Elige un episodio'],
  play:['播放','播放','Play','Lire','Reproducir'],
  pause:['暂停','暫停','Pause','Pause','Pausar'],
  seek:['播放进度','播放進度','Position','Position','Posición'],
  speed:['播放速度','播放速度','Speed','Vitesse','Velocidad'],
  back:['后退 15 秒','倒退 15 秒','Back 15 seconds','Reculer de 15 s','Retroceder 15 s'],
  next:['快进 15 秒','快轉 15 秒','Forward 15 seconds','Avancer de 15 s','Avanzar 15 s'],
  invalid:['请输入有效的 HTTP 或 HTTPS 播客源。','請輸入有效的 HTTP 或 HTTPS 播客來源。','Enter a valid HTTP or HTTPS feed.','Indiquez un flux HTTP ou HTTPS valide.','Introduce un canal HTTP o HTTPS válido.'],
  empty:['源中没有可播放的音频。','來源中沒有可播放的音訊。','No audio enclosures found.','Aucun fichier audio.','No se encontró audio.'],
  network:['读取失败，请检查订阅地址和网络后重试。','讀取失敗，請檢查訂閱網址和網路後重試。','Could not load the feed. Check the URL and connection.','Vérifiez le lien et la connexion.','Comprueba el enlace y la conexión.'],
  playback:['无法播放，请检查网络或系统解码器。','無法播放，請檢查網路或系統解碼器。','Playback failed. Check your network and codecs.','Vérifiez votre connexion et vos codecs audio.','Comprueba la conexión y los códecs de audio.'],
  storage:['无法读写本地数据，请检查磁盘空间和权限。','無法讀寫本機資料，請檢查磁碟空間和權限。','Check disk space and file permissions.','Vérifiez l’espace disque et les droits d’accès.','Revisa el espacio de disco y los permisos.']
};
const lang = navigator.language.toLowerCase();
const locale = lang.startsWith('zh') ? (/hant|tw|mo|hk/.test(lang) ? 1 : 0)
  : lang.startsWith('fr') ? 3 : lang.startsWith('es') ? 4 : 2;
const t = key => messages[key][locale];
