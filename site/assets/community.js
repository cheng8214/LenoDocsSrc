// community.js —— 论坛编辑器增强：
//   1) Markdown 工具栏（加粗/斜体/删除线/引用/代码/列表/链接/图片/附件/表情/预览），只往 textarea 插语法；
//   2) 贴图与附件：选择文件 / 粘贴截图 → POST /media/upload → 把 ![](...) 或 [名字](...) 插到光标处；
//   3) 字数提示（按 textarea 的 maxlength 算"还可输入 N 个字符"）；
//   4) 本地草稿：输入停顿后存 localStorage，提交时清掉，再次打开且内容为空时自动恢复；
//   5) 图片灯箱：正文里的图片点击放大，Esc / 点遮罩关闭。
// 没有这个脚本也能正常发帖，只是要手写语法/图片地址。
(function () {
  'use strict';

  var MAX_BYTES = 4 * 1024 * 1024; // 与 SiteConfig.max_upload_bytes 默认一致
  var IMG_TYPES = ['image/png', 'image/jpeg', 'image/gif', 'image/webp'];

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

  // kind 省略 = 图片；'attachment' = 附件（服务端按后缀白名单 + 下载回源）
  function uploadOne(file, csrf, kind) {
    var fd = new FormData();
    fd.append('_csrf', csrf);
    if (kind) fd.append('kind', kind);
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

  // ---------- 贴图 / 附件 ----------
  function bindUpload(box) {
    var form = box.closest('form');
    if (!form) return;
    var textarea = form.querySelector('textarea[name="body"]');
    var csrfInput = form.querySelector('input[name="_csrf"]');
    var fileInput = box.querySelector('[data-media-file]');
    var attachInput = box.querySelector('[data-media-attach]');
    var status = box.querySelector('.media-status');
    if (!textarea || !csrfInput) return;

    function uploadFiles(files, kind) {
      var list = Array.prototype.slice.call(files || []);
      if (list.length === 0) return;
      var chain = Promise.resolve();
      list.forEach(function (file) {
        chain = chain.then(function () {
          if (!kind && IMG_TYPES.indexOf(file.type) < 0) {
            throw new Error('只支持 PNG / JPEG / GIF / WEBP');
          }
          if (file.size > MAX_BYTES) {
            throw new Error('文件超过 4 MB 上限');
          }
          setStatus(status, '上传中…', false);
          return uploadOne(file, csrfInput.value, kind).then(function (data) {
            insertAt(textarea, '\n' + data.markdown + '\n');
            setStatus(status, kind ? '已插入 1 个附件' : '已插入 1 张图片', false);
            updateCount(textarea, form.querySelector('.md-count'));
            // 富文本模式下：textarea 是 Markdown 真相，上传后把新内容同步回所见即所得区域。
            if (form.getAttribute('data-editor-mode') === 'rich' && form._refreshRich) form._refreshRich();
          });
        });
      });
      chain.catch(function (err) {
        setStatus(status, err && err.message ? err.message : '上传失败', true);
      });
    }

    if (fileInput) {
      fileInput.addEventListener('change', function () {
        uploadFiles(fileInput.files, '');
        fileInput.value = '';
      });
    }
    if (attachInput) {
      attachInput.addEventListener('change', function () {
        uploadFiles(attachInput.files, 'attachment');
        attachInput.value = '';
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
      uploadFiles(picked, '');
    });

    box._uploadFiles = uploadFiles;
  }

  // ---------- 草稿：服务端优先（/forum/new），localStorage 兜底 ----------
  function bindDraft(form, textarea, toolbar) {
    var key = 'leno-draft:' + location.pathname + ':' + (form.getAttribute('action') || '');
    var title = form.querySelector('input[name="title"]');
    var tags = form.querySelector('input[name="tags"]');
    var cat = form.querySelector('select[name="category_id"]');
    var csrfInput = form.querySelector('input[name="_csrf"]');
    var serverMode = form.hasAttribute('data-draft-autosave') && !!csrfInput;
    var note = toolbar.querySelector('.md-draft');
    if (!note) {
      note = document.createElement('span');
      note.className = 'md-draft';
      toolbar.appendChild(note);
    }
    var timer = 0;

    function saveLocal() {
      try {
        localStorage.setItem(key, JSON.stringify({
          t: title ? title.value : '',
          b: textarea.value,
          g: tags ? tags.value : '',
          at: Date.now()
        }));
        note.textContent = '草稿已自动保存（本机）';
      } catch (e) { /* 隐私模式/配额满：静默 */ }
    }

    function save() {
      if (!serverMode) { saveLocal(); return; }
      var fd = new FormData();
      fd.append('_csrf', csrfInput.value);
      fd.append('body', textarea.value);
      if (title) fd.append('title', title.value);
      if (tags) fd.append('tags', tags.value);
      if (cat) fd.append('category_id', cat.value || '0');
      fetch('/forum/draft', {
        method: 'POST', body: fd, credentials: 'same-origin',
        headers: { 'Accept': 'application/json' }
      }).then(function (res) {
        if (!res.ok) throw new Error('save failed');
        note.textContent = '草稿已保存到服务器';
        // 同时留一份本地副本，断网/服务端不可用时还能恢复
        saveLocal();
        note.textContent = '草稿已保存';
      }).catch(function () {
        saveLocal();
      });
    }

    function schedule() {
      clearTimeout(timer);
      timer = setTimeout(save, 1200);
    }

    textarea.addEventListener('input', schedule);
    if (title) title.addEventListener('input', schedule);
    if (tags) tags.addEventListener('input', schedule);
    if (cat) cat.addEventListener('change', schedule);

    // 打开时：本地有草稿且当前是空的 ⇒ 恢复（避免覆盖服务端回填的内容）
    try {
      var raw = localStorage.getItem(key);
      if (raw && textarea.value.trim() === '' && (!title || title.value.trim() === '')) {
        var d = JSON.parse(raw);
        if (d && (d.b || d.t)) {
          if (title && d.t) title.value = d.t;
          if (tags && d.g) tags.value = d.g;
          if (d.b) textarea.value = d.b;
          note.textContent = '已恢复本地草稿';
          updateCount(textarea, toolbar.querySelector('.md-count'));
        }
      }
    } catch (e) { }

    form.addEventListener('submit', function () {
      try { localStorage.removeItem(key); } catch (e) { }
    });
  }

  // ---------- 富文本编辑器：所见即所得 ↔ Markdown 双向同步 ----------
  // 富文本只负责输入体验；提交给服务端的始终是 textarea 里的 Markdown，
  // 渲染继续走 /forum/preview（md.to_html_safe），避免富文本 HTML 直穿到帖子页。
  function safeUrl(u) {
    return /^(https?:\/\/|\/|#)/i.test(u || '');
  }

  function escapeMdText(s) {
    return (s || '')
      .replace(/\\/g, '\\\\')
      .replace(/([*_~`\[\]])/g, '\\$1')
      .replace(/(^|\n)(#{1,6}|>|[-+]\s|\d+\.\s)/g, '$1\\$2');
  }

  function escapeHtml(s) {
    return (s || '').replace(/&/g, '&amp;').replace(/</g, '&lt;')
      .replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  }

  function inlineMd(node) {
    if (node.nodeType === 3) return escapeMdText(node.nodeValue);
    if (node.nodeType !== 1) return '';
    var tag = node.tagName.toLowerCase();
    if (tag === 'script' || tag === 'style' || tag === 'iframe') return '';
    if (tag === 'br') return '\n';
    if (tag === 'img') {
      var src = node.getAttribute('src') || '';
      if (!safeUrl(src)) return '';
      return '![' + escapeMdText(node.getAttribute('alt') || '') + '](' + src + ')';
    }
    var inner = '';
    for (var i = 0; i < node.childNodes.length; i++) inner += inlineMd(node.childNodes[i]);
    if (tag === 'a') {
      var href = node.getAttribute('href') || '';
      return safeUrl(href) ? '[' + inner + '](' + href + ')' : inner;
    }
    if (tag === 'strong' || tag === 'b') return '**' + inner + '**';
    if (tag === 'em' || tag === 'i') return '*' + inner + '*';
    if (tag === 's' || tag === 'del' || tag === 'strike') return '~~' + inner + '~~';
    if (tag === 'code') return '`' + inner.replace(/`/g, '\\`') + '`';
    return inner;
  }

  function blockMd(node) {
    if (node.nodeType === 3) {
      var t = escapeMdText(node.nodeValue).trim();
      return t ? t + '\n' : '';
    }
    if (node.nodeType !== 1) return '';
    var tag = node.tagName.toLowerCase();
    if (tag === 'script' || tag === 'style' || tag === 'iframe') return '';
    if (tag === 'br') return '\n';
    if (tag === 'hr') return '---\n\n';
    if (tag === 'pre') return '```\n' + (node.textContent || '').replace(/\n+$/, '') + '\n```\n\n';
    if (/^h[1-6]$/.test(tag)) return Array(parseInt(tag.charAt(1), 10) + 1).join('#') + ' ' + inlineMd(node) + '\n\n';
    if (tag === 'blockquote') {
      return inlineMd(node).split('\n').map(function (l) { return '> ' + l; }).join('\n') + '\n\n';
    }
    if (tag === 'ul' || tag === 'ol') {
      var lines = [];
      for (var i = 0; i < node.children.length; i++) {
        if (node.children[i].tagName.toLowerCase() !== 'li') continue;
        lines.push((tag === 'ol' ? (i + 1) + '. ' : '- ') + inlineMd(node.children[i]));
      }
      return lines.join('\n') + '\n\n';
    }
    return inlineMd(node) + '\n\n';
  }

  function bindComposer(form) {
    var shell = form.querySelector('.editor-shell');
    var rich = form.querySelector('.md-rich');
    var textarea = form.querySelector('textarea[name="body"]');
    var toolbar = form.querySelector('.md-toolbar');
    if (!shell || !rich || !textarea || !toolbar) return;
    var csrfInput = form.querySelector('input[name="_csrf"]');
    var counter = toolbar.querySelector('.md-count');
    var previewBox = form.querySelector('.editor-preview');
    var editorBody = form.querySelector('.editor-body');
    var mediaBox = form.querySelector('.media-input');
    var panel = toolbar.querySelector('.md-emoji-panel');
    var timer = 0;

    // 预览默认收起：编辑区独占整行才是所见即所得；点"预览"才切成左右两栏。
    function setPreview(open) {
      if (previewBox) previewBox.hidden = !open;
      if (editorBody) editorBody.classList.toggle('show-preview', !!open);
    }

    function refreshPreview() {
      if (!previewBox || !csrfInput) return;
      var fd = new FormData();
      fd.append('_csrf', csrfInput.value);
      fd.append('body', textarea.value);
      fetch('/forum/preview', { method: 'POST', body: fd, credentials: 'same-origin' })
        .then(function (res) { return res.json(); })
        .then(function (data) {
          if (!data || !data.ok) return;
          previewBox.innerHTML = data.html || '<p class="community-muted">（空的正文）</p>';
        })
        .catch(function () { /* 预览失败不挡发帖 */ });
    }

    function schedulePreview() {
      clearTimeout(timer);
      timer = setTimeout(refreshPreview, 450);
    }

    function syncToTextarea() {
      var md = '';
      for (var i = 0; i < rich.childNodes.length; i++) md += blockMd(rich.childNodes[i]);
      md = md.replace(/\n{3,}/g, '\n\n').trim();
      textarea.value = md;
      updateCount(textarea, counter);
      // 让已有的草稿自动保存与字数逻辑照常工作。
      textarea.dispatchEvent(new Event('input', { bubbles: true }));
      schedulePreview();
    }

    form._refreshRich = function () {
      if (form.getAttribute('data-editor-mode') !== 'rich') return;
      if (!csrfInput || !textarea.value.trim()) { rich.innerHTML = ''; return; }
      var fd = new FormData();
      fd.append('_csrf', csrfInput.value);
      fd.append('body', textarea.value);
      fetch('/forum/preview', { method: 'POST', body: fd, credentials: 'same-origin' })
        .then(function (res) { return res.json(); })
        .then(function (data) {
          if (data && data.ok) rich.innerHTML = data.html || '';
        })
        .catch(function () { /* 保留原内容，不打断编辑 */ });
    };

    function setMode(mode) {
      form.setAttribute('data-editor-mode', mode);
      shell.setAttribute('data-mode', mode);
      var btns = shell.querySelectorAll('[data-mode]');
      for (var i = 0; i < btns.length; i++) {
        btns[i].classList.toggle('active', btns[i].getAttribute('data-mode') === mode);
      }
      if (mode === 'rich') { form._refreshRich(); }
      else { syncToTextarea(); }
      setPreview(false);
    }

    var modes = shell.querySelectorAll('[data-mode]');
    for (var m = 0; m < modes.length; m++) {
      modes[m].addEventListener('click', function () { setMode(this.getAttribute('data-mode')); });
    }

    rich.addEventListener('input', syncToTextarea);
    rich.addEventListener('paste', function (ev) {
      var items = (ev.clipboardData && ev.clipboardData.items) || [];
      var picked = [];
      for (var i = 0; i < items.length; i++) {
        if (items[i].kind === 'file' && items[i].type.indexOf('image/') === 0) {
          var f = items[i].getAsFile();
          if (f) picked.push(f);
        }
      }
      if (picked.length > 0) {
        ev.preventDefault();
        if (mediaBox && mediaBox._uploadFiles) mediaBox._uploadFiles(picked, '');
        return;
      }
      ev.preventDefault();
      var text = (ev.clipboardData && ev.clipboardData.getData('text/plain')) || '';
      document.execCommand('insertText', false, text);
      syncToTextarea();
    });

    form.addEventListener('submit', function () {
      if (form.getAttribute('data-editor-mode') === 'rich') syncToTextarea();
    }, true);

    // 捕获阶段先拦富文本命令，避免旧的 Markdown 语法处理器同时改 textarea。
    toolbar.addEventListener('click', function (ev) {
      if (form.getAttribute('data-editor-mode') !== 'rich') return;
      var target = ev.target.closest && ev.target.closest('[data-md],[data-emoji]');
      if (!target || !toolbar.contains(target)) return;
      var action = target.getAttribute('data-md');
      var emoji = target.getAttribute('data-emoji');
      if (!action && !emoji) return;
      ev.preventDefault();
      ev.stopPropagation();
      rich.focus();
      if (emoji) {
        document.execCommand('insertText', false, emoji);
      } else if (action === 'bold' || action === 'italic' || action === 'strike'
                 || action === 'undo' || action === 'redo') {
        document.execCommand(action, false, null);
      } else if (action === 'heading') {
        document.execCommand('formatBlock', false, 'h2');
      } else if (action === 'quote') {
        document.execCommand('formatBlock', false, 'blockquote');
      } else if (action === 'list') {
        document.execCommand('insertUnorderedList', false, null);
      } else if (action === 'olist') {
        document.execCommand('insertOrderedList', false, null);
      } else if (action === 'code') {
        var sel = (window.getSelection() || '').toString();
        document.execCommand('insertHTML', false, '<code>' + escapeHtml(sel) + '</code>');
      } else if (action === 'link') {
        var url = window.prompt('链接地址（https://… 或 /站内路径）', 'https://');
        if (url && safeUrl(url)) document.execCommand('createLink', false, url);
      } else if (action === 'image') {
        var input = form.querySelector('[data-media-file]');
        if (input) input.click();
        return;
      } else if (action === 'file') {
        var attach = form.querySelector('[data-media-attach]');
        if (attach) attach.click();
        return;
      } else if (action === 'emoji') {
        if (panel) panel.hidden = !panel.hidden;
        return;
      } else if (action === 'preview') {
        setPreview(previewBox ? previewBox.hidden : false);
        return;
      }
      if (panel) panel.hidden = true;
      syncToTextarea();
    }, true);

    form._refreshRich();
    setPreview(false);
    refreshPreview();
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
    var previewBtn = toolbar.querySelector('[data-md="preview"]');
    var previewBox = null;
    var editing = true;

    textarea.addEventListener('input', function () { updateCount(textarea, counter); });
    updateCount(textarea, counter);
    bindDraft(form, textarea, toolbar);

    function tip(text) {
      var st = mediaBox && mediaBox.querySelector('.media-status');
      if (st) setStatus(st, text, true);
    }

    function showPreview() {
      if (!previewBox) {
        previewBox = document.createElement('div');
        previewBox.className = 'md-preview markdown-body';
        previewBox.hidden = true;
        textarea.parentNode.insertBefore(previewBox, textarea.nextSibling);
      }
      if (!editing) {
        previewBox.hidden = true;
        textarea.style.display = '';
        editing = true;
        if (previewBtn) previewBtn.textContent = '预览';
        textarea.focus();
        return;
      }
      var fd = new FormData();
      fd.append('_csrf', csrfInput.value);
      fd.append('body', textarea.value);
      setStatus(mediaBox && mediaBox.querySelector('.media-status'), '渲染预览…', false);
      fetch('/forum/preview', { method: 'POST', body: fd, credentials: 'same-origin' })
        .then(function (res) { return res.json(); })
        .then(function (data) {
          if (!data || !data.ok) throw new Error((data && data.error) || '预览失败');
          previewBox.innerHTML = data.html || '<p class="community-muted">（空的正文）</p>';
          previewBox.hidden = false;
          textarea.style.display = 'none';
          editing = false;
          if (previewBtn) previewBtn.textContent = '编辑';
        })
        .catch(function (err) { tip(err && err.message ? err.message : '预览失败'); });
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
      else if (action === 'file') {
        var attach = form.querySelector('[data-media-attach]');
        if (attach) attach.click();
      }
      else if (action === 'emoji') {
        if (panel) panel.hidden = !panel.hidden;
      }
      else if (action === 'preview') {
        showPreview();
      }
      updateCount(textarea, counter);
    });

    document.addEventListener('click', function (ev) {
      if (panel && !panel.hidden && !toolbar.contains(ev.target)) panel.hidden = true;
    });
  }

  // ---------- 图片灯箱 ----------
  function initLightbox() {
    var box = null;
    function build() {
      box = document.createElement('div');
      box.className = 'img-lightbox';
      box.hidden = true;
      box.setAttribute('role', 'dialog');
      box.setAttribute('aria-label', '图片预览');
      var img = document.createElement('img');
      img.alt = '';
      box.appendChild(img);
      box.addEventListener('click', close);
      document.body.appendChild(box);
    }
    function open(src) {
      if (!box) build();
      box.querySelector('img').src = src;
      box.hidden = false;
      document.body.style.overflow = 'hidden';
    }
    function close() {
      if (!box || box.hidden) return;
      box.hidden = true;
      box.querySelector('img').src = '';
      document.body.style.overflow = '';
    }
    document.addEventListener('click', function (ev) {
      var img = ev.target.closest && ev.target.closest('.markdown-body img');
      if (!img) return;
      ev.preventDefault();
      open(img.getAttribute('src'));
    });
    document.addEventListener('keydown', function (ev) {
      if (ev.key === 'Escape') close();
    });
  }

  // ---------- 危险操作确认（删除等） ----------
  function initConfirm() {
    document.addEventListener('submit', function (ev) {
      var form = ev.target;
      var msg = form && form.getAttribute && form.getAttribute('data-confirm');
      if (msg && !window.confirm(msg)) {
        ev.preventDefault();
      }
    });
  }

  // ---------- 头像上传（/me/profile）：上传成功后直接填进 avatar 输入框并预览 ----------
  function bindAvatar(input) {
    input.addEventListener('change', function () {
      var file = input.files && input.files[0];
      var form = input.closest('form');
      if (!file || !form) return;
      var csrf = form.querySelector('input[name="_csrf"]');
      var target = form.querySelector('input[name="avatar"]');
      var status = form.querySelector('.avatar-status');
      var preview = form.querySelector('[data-avatar-preview]');
      if (!csrf || !target) return;
      if (IMG_TYPES.indexOf(file.type) < 0) { setStatus(status, '只支持 PNG / JPEG / GIF / WEBP', true); return; }
      if (file.size > MAX_BYTES) { setStatus(status, '文件超过 4 MB 上限', true); return; }
      setStatus(status, '上传中…', false);
      uploadOne(file, csrf.value).then(function (data) {
        target.value = data.url;
        if (preview) { preview.src = data.url; preview.hidden = false; }
        setStatus(status, '头像已上传，记得点「保存资料」', false);
      }).catch(function (err) {
        setStatus(status, err && err.message ? err.message : '上传失败', true);
      });
      input.value = '';
    });
  }

  function init() {
    var boxes = document.querySelectorAll('.media-input');
    for (var i = 0; i < boxes.length; i++) bindUpload(boxes[i]);
    var avatars = document.querySelectorAll('[data-avatar-upload]');
    for (var k = 0; k < avatars.length; k++) bindAvatar(avatars[k]);
    var bars = document.querySelectorAll('.md-toolbar');
    for (var j = 0; j < bars.length; j++) bindToolbar(bars[j]);
    var composers = document.querySelectorAll('.composer-form');
    for (var c = 0; c < composers.length; c++) bindComposer(composers[c]);
    initLightbox();
    initConfirm();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
