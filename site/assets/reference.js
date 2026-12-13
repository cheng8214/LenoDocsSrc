(function () {
  "use strict";
  var init = window.__API_INIT__ || { q: "", module: "", kind: "" };
  var counts = init.counts || {};
  var form = document.getElementById("api-search-form");
  var input = document.getElementById("api-q");
  var moduleSel = document.getElementById("api-module");
  var kindSel = document.getElementById("api-kind");
  var results = document.getElementById("api-results");
  var totalEl = document.getElementById("api-total");
  var pageEl = document.getElementById("api-page");
  var prev = document.getElementById("api-prev");
  var next = document.getElementById("api-next");
  var modNav = document.querySelector(".api-modnav");
  var page = 0;
  var total = 0;
  var pageSize = 20;
  var seq = 0;

  // 左栏高亮 + 右栏「当前模块」卡：服务端已渲染好，这里只改 class / hidden / 文字，
  //   不重新拼 HTML（避免两套模板漂移）。
  function syncPanels(mod) {
    if (modNav) {
      Array.prototype.forEach.call(modNav.querySelectorAll("a[data-module]"), function (a) {
        var on = (a.getAttribute("data-module") || "") === mod;
        a.classList.toggle("on", on);
      });
    }
    var cur = document.getElementById("api-side-cur");
    var how = document.getElementById("api-side-how");
    if (!cur) return;
    if (!mod) {
      cur.hidden = true;
      if (how) how.hidden = false;
      return;
    }
    cur.hidden = false;
    if (how) how.hidden = true;
    var nameEl = document.getElementById("api-side-name");
    var countEl = document.getElementById("api-side-count");
    if (nameEl) nameEl.textContent = mod;
    if (countEl) countEl.textContent = "共 " + (counts[mod] != null ? counts[mod] : "—") + " 条";
    var qs = "?module=" + encodeURIComponent(mod);
    var links = {
      "api-side-all": qs,
      "api-side-api": qs + "&kind=api",
      "api-side-docs": qs + "&kind=docs"
    };
    Object.keys(links).forEach(function (id) {
      var el = document.getElementById(id);
      if (el) el.setAttribute("href", "/api/reference" + links[id]);
    });
  }

  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }

  function apiLink(item) {
    if (item.kind === "api") return "/api/reference?id=" + item.api_id;
    return "/" + item.url;
  }

  function highlight(text, q) {
    var out = esc(text);
    var terms = q.trim().split(/\s+/).filter(function (x) { return x.length >= 2; });
    terms.slice(0, 4).forEach(function (term) {
      var safe = term.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      try {
        out = out.replace(new RegExp("(" + safe + ")", "ig"), "<mark>$1</mark>");
      } catch (_) {}
    });
    return out;
  }

  function renderItem(item, q) {
    var isApi = item.kind === "api";
    var badge = isApi ? "API" : (item.kind === "section" ? "章节" : "文档");
    var title = isApi ? item.signature || item.title : item.title;
    var meta = [item.module, item.kind === "api" ? item.kind : "", item.url]
      .filter(Boolean).map(esc).join(" · ");
    return '<article class="api-result">' +
      '<div class="api-result-top"><span class="api-badge">' + badge + '</span>' +
      '<a class="api-result-title" href="' + esc(apiLink(item)) + '">' + highlight(title, q) + '</a></div>' +
      '<div class="api-result-meta">' + meta + '</div>' +
      (item.body ? '<p class="api-result-body">' + highlight(item.body, q) + '</p>' : "") +
      (isApi ? '<a class="api-source" href="/' + esc(item.url) + '">原文锚点 ↗</a>' : '') +
      '</article>';
  }

  function load() {
    var my = ++seq;
    var params = new URLSearchParams({
      q: input.value.trim(), module: moduleSel.value, kind: kindSel.value,
      limit: String(pageSize), offset: String(page * pageSize)
    });
    totalEl.textContent = "搜索中…";
    results.classList.add("loading");
    fetch("/api/search?" + params.toString(), { headers: { Accept: "application/json" } })
      .then(function (r) { return r.json().then(function (j) { return { status: r.status, body: j }; }); })
      .then(function (r) {
        if (my !== seq) return;
        if (!r.body.ok) throw new Error(r.body.error || "搜索失败");
        total = r.body.total;
        totalEl.textContent = "共 " + total + " 条结果";
        if (!r.body.items.length) {
          results.innerHTML = '<div class="api-empty">没有找到匹配内容。试试更短的名称、去掉模块筛选，或直接搜索中文说明。</div>';
        } else {
          results.innerHTML = r.body.items.map(function (x) { return renderItem(x, r.body.q); }).join("");
        }
        var pages = Math.max(1, Math.ceil(total / pageSize));
        pageEl.textContent = (page + 1) + " / " + pages;
        prev.disabled = page <= 0;
        next.disabled = (page + 1) * pageSize >= total;
        var url = new URL(window.location.href);
        ["q", "module", "kind"].forEach(function (k) {
          var v = k === "q" ? input.value.trim() : (k === "module" ? moduleSel.value : kindSel.value);
          if (v) url.searchParams.set(k, v); else url.searchParams.delete(k);
        });
        url.searchParams.delete("id");
        window.history.replaceState(null, "", url.pathname + url.search);
        syncPanels(moduleSel.value);
      })
      .catch(function (e) {
        if (my !== seq) return;
        totalEl.textContent = "不可用";
        results.innerHTML = '<div class="api-empty error">' + esc(e.message) + "</div>";
      })
      .finally(function () { if (my === seq) results.classList.remove("loading"); });
  }

  function openDetail(id) {
    results.innerHTML = '<div class="api-empty">正在读取 API 详情…</div>';
    fetch("/api/docs/" + id).then(function (r) { return r.json(); }).then(function (data) {
      if (!data.ok) throw new Error(data.error || "详情不存在");
      var a = data.item;
      var params = data.params.length ? '<table class="api-param-table"><thead><tr><th>参数</th><th>类型</th><th>必填</th><th>说明</th></tr></thead><tbody>' +
        data.params.map(function (p) {
          return "<tr><td><code>" + esc(p.name) + "</code></td><td>" + esc(p.type || "—") +
            "</td><td>" + (p.required === "1" ? "是" : "否") + "</td><td>" + esc(p.description) + "</td></tr>";
        }).join("") + "</tbody></table>" : '<p class="api-muted">没有抽到参数记录（可能是无参函数，也可能是文档表格格式未覆盖）。</p>';
      var examples = data.examples.map(function (e) {
        return '<pre class="api-code"><code>' + esc(e.code) + "</code></pre>";
      }).join("");
      results.innerHTML = '<article class="api-detail">' +
        '<a class="api-back" href="/api/reference' + (input.value ? "?q=" + encodeURIComponent(input.value) : "") + '">← 返回搜索</a>' +
        '<div class="api-detail-head"><span class="api-badge">API</span><h2><code>' + esc(a.signature) + '</code></h2></div>' +
        '<div class="api-result-meta">' + esc(a.module) + ' · ' + esc(a.kind) + ' · 解析完整度 ' + esc(a.confidence) + '</div>' +
        '<p class="api-summary">' + esc(a.summary) + '</p>' +
        '<h3>参数</h3>' + params +
        (a.returns ? '<h3>返回</h3><p>' + esc(a.returns) + '</p>' : "") +
        (examples ? "<h3>示例</h3>" + examples : "") +
        '<p><a class="btn primary" href="/' + esc(a.source_url) + '">查看原文与完整说明 ↗</a></p>' +
        "</article>";
      totalEl.textContent = "API 详情 #" + id;
      pageEl.textContent = "";
      prev.disabled = next.disabled = true;
      window.scrollTo(0, 0);
    }).catch(function (e) {
      results.innerHTML = '<div class="api-empty error">' + esc(e.message) + '</div>';
    });
  }

  form.addEventListener("submit", function (e) { e.preventDefault(); page = 0; load(); });
  moduleSel.addEventListener("change", function () { page = 0; load(); });
  kindSel.addEventListener("change", function () { page = 0; load(); });
  // 左栏模块导航：普通链接（无 JS 也能用），这里拦下来走 SPA ——
  //   点模块 = 清空关键词 + 按模块列全部条目，和用户"点进去看这个模块所有 API"的预期一致。
  if (modNav) {
    modNav.addEventListener("click", function (e) {
      var a = e.target.closest("a[data-module]");
      if (!a || e.metaKey || e.ctrlKey || e.shiftKey || e.button !== 0) return;
      e.preventDefault();
      input.value = "";
      moduleSel.value = a.getAttribute("data-module") || "";
      page = 0;
      load();
      window.scrollTo(0, 0);
    });
  }
  prev.addEventListener("click", function () { if (page > 0) { page--; load(); window.scrollTo(0, 0); } });
  next.addEventListener("click", function () { if ((page + 1) * pageSize < total) { page++; load(); window.scrollTo(0, 0); } });
  results.addEventListener("click", function (e) {
    var a = e.target.closest('a[data-api-id], .api-result-title');
    if (!a) return;
    var href = a.getAttribute("href") || "";
    var m = href.match(/^\/api\/reference\?id=(\d+)/);
    if (m && a.closest(".api-result")) { e.preventDefault(); history.replaceState(null, "", href); openDetail(m[1]); }
  });
  window.addEventListener("popstate", function () {
    var id = new URLSearchParams(location.search).get("id");
    if (id) openDetail(id); else load();
  });

  input.value = init.q || "";
  moduleSel.value = init.module || "";
  kindSel.value = init.kind || "";
  syncPanels(moduleSel.value);
  var initialId = new URLSearchParams(location.search).get("id");
  if (initialId) openDetail(initialId); else load();
})();
