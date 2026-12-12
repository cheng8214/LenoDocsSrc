// community.js —— 论坛贴图：选择文件 / 粘贴截图 → POST /media/upload（multipart）→
//   把返回的 Markdown 插到同一表单正文 textarea 的光标处。没有这个脚本也能发帖，只是要手写图片地址。
(function () {
  'use strict';

  var MAX_BYTES = 4 * 1024 * 1024; // 与 SiteConfig.max_upload_bytes 默认一致
  var TYPES = ['image/png', 'image/jpeg', 'image/gif', 'image/webp'];

  function setStatus(el, text, isError) {
    if (!el) return;
    el.textContent = text || '';
    el.classList.toggle('error', !!isError);
  }

  function insertAt(textarea, text) {
    var start = typeof textarea.selectionStart === 'number' ? textarea.selectionStart : textarea.value.length;
    var end = typeof textarea.selectionEnd === 'number' ? textarea.selectionEnd : textarea.value.length;
    textarea.value = textarea.value.slice(0, start) + text + textarea.value.slice(end);
    var pos = start + text.length;
    textarea.focus();
    try { textarea.setSelectionRange(pos, pos); } catch (e) { /* 老浏览器忽略 */ }
  }

  function uploadOne(file, csrf) {
    var fd = new FormData();
    fd.append('_csrf', csrf);
    fd.append('image', file);
    return fetch('/media/upload', {
      method: 'POST',
      body: fd,
      credentials: 'same-origin',
      headers: { 'Accept': 'application/json' }
    }).then(function (res) {
      return res.text().then(function (raw) {
        var data = null;
        try { data = JSON.parse(raw); } catch (e) { data = null; }
        if (!res.ok || !data || !data.ok) {
          var msg = (data && (data.error || data.msg)) || raw || ('上传失败（' + res.status + '）');
          throw new Error(String(msg).slice(0, 200));
        }
        return data;
      });
    });
  }

  function bind(box) {
    var form = box.closest('form');
    if (!form) return;
    var textarea = form.querySelector('textarea[name="body"]');
    var csrfInput = form.querySelector('input[name="_csrf"]');
    var fileInput = box.querySelector('[data-media-file]');
    var status = box.querySelector('.media-status');
    if (!textarea || !csrfInput) return;

    function uploadFiles(files) {
      var list = Array.prototype.slice.call(files || []);
      if (list.length === 0) return;
      var chain = Promise.resolve();
      list.forEach(function (file) {
        chain = chain.then(function () {
          if (TYPES.indexOf(file.type) < 0) {
            throw new Error('只支持 PNG / JPEG / GIF / WEBP');
          }
          if (file.size > MAX_BYTES) {
            throw new Error('图片超过 4 MB 上限');
          }
          setStatus(status, '上传中…', false);
          return uploadOne(file, csrfInput.value).then(function (data) {
            insertAt(textarea, '\n' + data.markdown + '\n');
            setStatus(status, '已插入 1 张图片', false);
          });
        });
      });
      chain.catch(function (err) {
        setStatus(status, err && err.message ? err.message : '上传失败', true);
      });
    }

    if (fileInput) {
      fileInput.addEventListener('change', function () {
        uploadFiles(fileInput.files);
        fileInput.value = '';
      });
    }

    // 截图直接粘贴到正文
    textarea.addEventListener('paste', function (ev) {
      var items = (ev.clipboardData && ev.clipboardData.items) || [];
      var picked = [];
      for (var i = 0; i < items.length; i++) {
        if (items[i].kind === 'file' && items[i].type.indexOf('image/') === 0) {
          var f = items[i].getAsFile();
          if (f) picked.push(f);
        }
      }
      if (picked.length === 0) return;
      ev.preventDefault();
      uploadFiles(picked);
    });
  }

  function init() {
    var boxes = document.querySelectorAll('.media-input');
    for (var i = 0; i < boxes.length; i++) bind(boxes[i]);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
