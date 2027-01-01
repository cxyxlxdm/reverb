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
const systemLocale = lang.startsWith('zh') ? (/hant|tw|mo|hk/.test(lang) ? 1 : 0)
  : lang.startsWith('fr') ? 3 : lang.startsWith('es') ? 4 : 2;
let locale = systemLocale;
Object.assign(messages, catalog.labels, {
  input:['搜索节目、单集或粘贴 RSS 地址','搜尋節目、單集或貼上 RSS 網址','Search podcasts, episodes or paste an RSS URL','Rechercher une émission, un épisode ou coller un flux RSS','Busca programas o episodios, o pega una URL RSS'],
  providerHelp:['按需搜索时，关键词会发给 Audius 或 Radio Browser。点播在线音乐会连接 Audius 与其音频服务。哔哩哔哩和网易云链接用系统浏览器打开。','搜尋時關鍵詞會傳給 Audius 或 Radio Browser。播放線上音樂會連接 Audius 與其音訊服務。嗶哩嗶哩和網易雲連結使用系統瀏覽器開啟。','Searches go to Audius or Radio Browser on request. Online tracks connect to Audius and its audio providers. Bilibili and NetEase links open in your browser.','Les recherches sont envoyées à Audius ou Radio Browser. Les titres en ligne contactent Audius et ses hébergeurs. Les liens Bilibili et NetEase ouvrent votre navigateur.','Las consultas se envían a Audius o Radio Browser. Las pistas en línea contactan con Audius y sus proveedores. Los enlaces de Bilibili y NetEase se abren en tu navegador.'],
  browser:['在浏览器打开','在瀏覽器開啟','Open in browser','Ouvrir dans le navigateur','Abrir en el navegador'],
  videoLink:['粘贴视频链接或 BV 号','貼上影片連結或 BV 號','Video URL or BV ID','Lien vidéo ou identifiant BV','Enlace de vídeo o ID BV'],
  searchSite:['在官网搜索','在官網搜尋','Search website','Rechercher sur le site','Buscar en la web'],
  onlineHelp:['开启在线目录后，搜索词和地区会发送至 Apple，封面由内容提供方加载。下载和导入的音频副本、收藏、待播、批注、印记和收听时长仅保存在本机。播放电台、查看章节或逐字稿会访问相应提供方。','開啟線上目錄後，搜尋詞和地區會傳給 Apple，封面由內容提供者載入。下載和匯入的音訊副本、收藏、待播、批註、印記和收聽時長只儲存在本機。播放電台、檢視章節或逐字稿會存取相關提供者。','Online searches send terms and region to Apple. Artwork, radio, chapters and transcripts contact their providers. Downloads, imported copies, favorites, queue, notes, stamps and listening time stay on this device.','Les recherches en ligne envoient les mots et la région à Apple. Pochettes, radio, chapitres et transcriptions contactent leurs fournisseurs. Téléchargements, copies importées, favoris, file, notes, empreintes et durée restent sur cet appareil.','Las búsquedas en línea envían los términos y la región a Apple. Portadas, radio, capítulos y transcripciones contactan con sus proveedores. Descargas, copias importadas, favoritos, cola, notas, huellas y tiempo se guardan en este dispositivo.'],
  guideLength:['30 秒 · 内置音频，不联网也能播','30 秒 · 內建音訊，離線也能播放','30 seconds · Available offline','30 secondes · Disponible hors ligne','30 segundos · Disponible sin conexión'],
  onlineCatalog:['在线榜单和搜索','線上排行榜和搜尋','Online charts and search','Classements et recherche en ligne','Listas y búsqueda en línea'],
  art:['显示网络封面','顯示網路封面','Load remote artwork','Charger les pochettes en ligne','Cargar portadas en línea'],
  saved:['已保存','已儲存','Saved','Enregistré','Guardado'],
  failCount:['未能更新','未能更新','Could not refresh','Échec de mise à jour','Error al actualizar'],
  volume:['音量','音量','Volume','Volume','Volumen'],
  restoreHelp:['合并订阅、收藏、播放记录等数据，不包含音频文件。新订阅需手动刷新。备份可能包含私人链接。','合併訂閱、收藏與播放紀錄等資料，不含音訊檔案。新訂閱需手動重新整理。備份可能含私人連結。','Merge subscriptions, favorites and listening records. Refresh imported feeds manually. Backups omit audio and may contain private links.','Fusion des abonnements, favoris et écoutes. Actualisez les flux importés. Sauvegarde sans audio, avec des liens potentiellement privés.','Se combinan suscripciones, favoritos e historial. Actualiza los canales importados. La copia no incluye audio y puede contener enlaces privados.'],
  importLrc:['导入 LRC 歌词','匯入 LRC 歌詞','Import LRC lyrics','Importer des paroles LRC','Importar letra LRC'],
  notesText:['导出批注为文本','匯出批註為文字','Export notes as text','Exporter les notes en texte','Exportar notas como texto'],
  unplayedOnly:['隐藏已播完','隱藏已播完','Hide finished','Masquer les épisodes terminés','Ocultar finalizados'],
  importText:['导入逐字稿','匯入逐字稿','Import transcript','Importer une transcription','Importar transcripción'],
  saveReading:['保存离线副本','儲存離線副本','Save offline','Enregistrer hors ligne','Guardar sin conexión'],
  deleteReading:['删除离线副本','刪除離線副本','Remove offline copy','Supprimer la copie hors ligne','Eliminar copia local'],
  clearReadings:['清除离线稿件和章节','清除離線稿件和章節','Clear offline transcripts and chapters','Effacer les transcriptions et chapitres hors ligne','Borrar transcripciones y capítulos locales'],
  readingHelp:['可导入 VTT、SRT、JSON 或 TXT 文件，最大 4 MiB。稿件只保存在本机。','可匯入 VTT、SRT、JSON 或 TXT 檔案，最大 4 MiB。文稿只儲存在本機。','Import a VTT, SRT, JSON or TXT file up to 4 MiB. Transcripts stay on this device.','Importez un fichier VTT, SRT, JSON ou TXT de 4 Mio maximum. Les textes restent sur cet appareil.','Importa VTT, SRT, JSON o TXT de hasta 4 MiB. Los textos se guardan solo en el dispositivo.'],
  byDay:['按日期','依日期','By date','Par date','Por fecha'],
  credit:['余音落款','餘音落款','Reverb credit','Signature Reverb','Firma de Reverb'],
  offlineText:['离线副本','離線副本','Offline copy','Copie hors ligne','Copia local'],
  replaceText:['替换已保存的逐字稿？','取代已儲存的逐字稿？','Replace the saved transcript?','Remplacer la transcription enregistrée ?','¿Reemplazar la transcripción guardada?'],
  badReading:['无法读取稿件，请检查格式或大小。','無法讀取文稿，請檢查格式或大小。','Check the transcript format and size.','Vérifiez le format et la taille du texte.','Comprueba el formato y el tamaño del texto.'],
  channelHelp:['按频道累计播放的内容时长，含导入的设备记录。','依頻道累計播放的內容時長，含匯入的裝置紀錄。','Podcast time played by channel, including imported device totals.','Durée des podcasts par chaîne, y compris les appareils importés.','Duración reproducida por canal, incluidos los dispositivos importados.'],
  dayHelp:['按日期统计实际收听时间，包含音乐。','依日期統計實際收聽時間，包含音樂。','Listening time by date, including music.','Temps d’écoute par date, musique comprise.','Tiempo de escucha por fecha, incluida la música.'],
  seconds:['秒','秒','s','s','s'], stationAdd:['添加电台','加入電台','Add station','Ajouter une station','Añadir emisora'],
  copied:['导入的是副本，删除不会影响原文件。','匯入的是副本，刪除不影響原始檔案。','Removing imported copies leaves the originals intact.','La suppression des copies conserve les originaux.','Eliminar las copias no afecta a los originales.'],
  budget:['剩余时间','剩餘時間','Time remaining','Temps restant','Tiempo restante'],
  closeHelp:['清除记录也会删除本机下载和导入的音频副本。','清除紀錄也會刪除本機下載和匯入的音訊副本。','Clearing data also removes downloads and imported copies.','Effacer les données supprime aussi les téléchargements et les copies importées.','Borrar los datos también elimina descargas y copias importadas.']
});
const t = key => messages[key][locale];
