// community.js —— 论坛编辑器增强：
//   1) Markdown 工具栏（加粗/斜体/删除线/引用/代码/列表/链接/图片/表情），只往 textarea 插语法；
//   2) 贴图：选择文件 / 粘贴截图 → POST /media/upload → 把 ![](…) 插到光标处；
//   3) 字数提示（按 textarea 的 maxlength 算"还可输入 N 个字符"）。
// 没有这个脚本也能正常发帖，只是要手写语法/图片地址。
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

  // 用 before/after 包住选区；没有选区时把光标放进中间
  function wrap(textarea, before, after) {
    var start = textarea.selectionStart;
    var end = textarea.selectionEnd;
    var sel = textarea.value.slice(start, end);
    textarea.value = textarea.value.slice(0, start) + before + sel + after + textarea.value.slice(end);
    var pos = sel ? start + before.length + sel.length : start + before.length;
    textarea.focus();
    try { textarea.setSelectionRange(pos, pos); } catch (e) { }
  }

  // 每行加前缀（引用 / 列表）；没有选区时作用在当前行
  function prefixLines(textarea, prefix) {
    var start = textarea.selectionStart;
    var end = textarea.selectionEnd;
    var vs = textarea.value.lastIndexOf('\n', start - 1) + 1;
    var ve = textarea.value.indexOf('\n', end);
    if (ve < 0) ve = textarea.value.length;
    var block = textarea.value.slice(vs, ve);
    var lines = block.split('\n').map(function (l) { return prefix + l; });
    var next = lines.join('\n');
    textarea.value = textarea.value.slice(0, vs) + next + textarea.value.slice(ve);
    textarea.focus();
    try { textarea.setSelectionRange(vs + next.length, vs + next.length); } catch (e) { }
  }

  function updateCount(textarea, out) {
    if (!out) return;
    var max = parseInt(textarea.getAttribute('maxlength') || '0', 10);
    if (!max) { out.textContent = ''; return; }
    var left = max - textarea.value.length;
    out.textContent = left >= 0 ? ('还可输入 ' + left + ' 个字符') : ('已超出 ' + (-left) + ' 个字符');
    out.classList.toggle('error', left < 0);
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

  // ---------- 贴图 ----------
  function bindUpload(box) {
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
            updateCount(textarea, form.querySelector('.md-count'));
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

    box._uploadFiles = uploadFiles;
  }

  // ---------- 工具栏 ----------
  function bindToolbar(toolbar) {
    var form = toolbar.closest('form');
    if (!form) return;
    var textarea = form.querySelector('textarea[name="body"]');
    var csrfInput = form.querySelector('input[name="_csrf"]');
    if (!textarea) return;
    var counter = toolbar.querySelector('.md-count');
    var panel = toolbar.querySelector('.md-emoji-panel');
    var mediaBox = form.querySelector('.media-input');

    textarea.addEventListener('input', function () { updateCount(textarea, counter); });
    updateCount(textarea, counter);

    function uploadFiles(files) {
      if (mediaBox && mediaBox._uploadFiles) {
        mediaBox._uploadFiles(files);
        return;
      }
      // 没有贴图控件（理论上不会有）就直接提示
      printTip('这个表单没有贴图控件');
    }

    function printTip(text) {
      var st = mediaBox && mediaBox.querySelector('.media-status');
      if (st) setStatus(st, text, true);
    }

    toolbar.addEventListener('click', function (ev) {
      var target = ev.target.closest('[data-md],[data-emoji]');
      if (!target || !toolbar.contains(target)) return;

      var action = target.getAttribute('data-md');
      var emoji = target.getAttribute('data-emoji');
      if (emoji) {
        insertAt(textarea, emoji);
        updateCount(textarea, counter);
        if (panel) panel.hidden = true;
        return;
      }
      if (!action) return;
      ev.preventDefault();

      if (action === 'bold') { wrap(textarea, '**', '**'); }
      else if (action === 'italic') { wrap(textarea, '*', '*'); }
      else if (action === 'strike') { wrap(textarea, '~~', '~~'); }
      else if (action === 'quote') { prefixLines(textarea, '> '); }
      else if (action === 'list') { prefixLines(textarea, '- '); }
      else if (action === 'code') {
        var sel = textarea.value.slice(textarea.selectionStart, textarea.selectionEnd);
        if (sel.indexOf('\n') >= 0) { wrap(textarea, '```\n', '\n```'); }
        else { wrap(textarea, '`', '`'); }
      }
      else if (action === 'link') {
        var url = window.prompt('链接地址（https://… 或 /站内路径）', 'https://');
        if (url) {
          var text = textarea.value.slice(textarea.selectionStart, textarea.selectionEnd) || url;
          var start = textarea.selectionStart;
          var end = textarea.selectionEnd;
          textarea.value = textarea.value.slice(0, start) + '[' + text + '](' + url + ')' + textarea.value.slice(end);
          textarea.focus();
        }
      }
      else if (action === 'image') {
        var input = form.querySelector('[data-media-file]');
        if (input) input.click();
      }
      else if (action === 'emoji') {
        if (panel) panel.hidden = !panel.hidden;
      }
      updateCount(textarea, counter);
    });

    // 点空白关掉表情面板
    document.addEventListener('click', function (ev) {
      if (panel && !panel.hidden && !toolbar.contains(ev.target)) panel.hidden = true;
    });
  }

  function init() {
    var boxes = document.querySelectorAll('.media-input');
    for (var i = 0; i < boxes.length; i++) bindUpload(boxes[i]);
    var bars = document.querySelectorAll('.md-toolbar');
    for (var j = 0; j < bars.length; j++) bindToolbar(bars[j]);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
