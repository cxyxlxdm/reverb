// 保留原图链接，旧浏览器和禁用脚本时仍可查看二维码。
const wechatCard = document.querySelector('.wechat-card');
if (typeof wechatCard.showModal === 'function') {
  const link = document.querySelector('.author-links a[href="wechat.png"]');
  link.setAttribute('aria-haspopup', 'dialog');
  link.addEventListener('click', event => {
    if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    wechatCard.showModal();
  });
  wechatCard.addEventListener('click', event => {
    if (event.target === wechatCard) wechatCard.close();
  });
}
