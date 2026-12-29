// 保留原始链接，旧浏览器或禁用脚本时仍能打开二维码和主页。
document.querySelectorAll('.author-links a[aria-controls]').forEach(link => {
  const card = document.getElementById(link.getAttribute('aria-controls'));
  if (!card || typeof card.showModal !== 'function') return;
  link.setAttribute('aria-haspopup', 'dialog');
  link.addEventListener('click', event => {
    if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    card.showModal();
  });
  card.addEventListener('click', event => {
    if (event.target === card) card.close();
  });
});
