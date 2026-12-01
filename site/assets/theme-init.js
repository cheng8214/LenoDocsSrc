/* theme-init.js —— 首帧之前就把主题/字号/宽度落到 <html> 上
   为什么必须是**同步**脚本（不能 defer）：defer 要等 HTML 解析完才跑，
   那时浏览器已经按默认浅色画了一帧 ⇒ 深色模式下点开任何文档都会"白闪一下"（用户实测）。
   这里的键与 app.js 一致：lenodocs_theme / lenodocs_fs / lenodocs_wide。 */
(function () {
  try {
    var L = window.localStorage, r = document.documentElement;
    var t = L.getItem('lenodocs_theme');
    if (t === 'dark' || t === 'light') { r.setAttribute('data-theme', t); }
    var f = L.getItem('lenodocs_fs');
    if (f) { r.style.setProperty('--fs', f + 'px'); }
    var w = L.getItem('lenodocs_wide');
    r.style.setProperty('--layout-max', w === '0' ? '1040px' : '1500px');
    r.style.setProperty('--text-max', w === '0' ? '70ch' : '100ch');
  } catch (e) { /* 隐私模式 / file:// 下 localStorage 可能抛错：忽略，退回默认主题 */ }
})();
