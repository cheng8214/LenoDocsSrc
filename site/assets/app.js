
(function(){
  var LS='lenodocs_';
  function get(k,d){try{var v=localStorage.getItem(LS+k);return v===null?d:v}catch(e){return d}}
  function put(k,v){try{localStorage.setItem(LS+k,String(v))}catch(e){}}
  function esc(s){return String(s).replace(/[&<>"']/g,function(c){
    return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})}
  function reEsc(s){return s.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')}
  function base(){return /\/(archive|扩展模块|案例)\//.test(location.pathname)?'../':''}
  function toast(msg){
    var el=document.getElementById('toast'); if(!el)return;
    el.textContent=msg; el.className='toast on';
    clearTimeout(toast._t); toast._t=setTimeout(function(){el.className='toast'},1400);
  }
  function copyText(text,okMsg){
    function done(){toast(okMsg||'已复制')}
    if(navigator.clipboard&&window.isSecureContext){
      navigator.clipboard.writeText(text).then(done,fallback);
    }else fallback();
    function fallback(){
      var ta=document.createElement('textarea');ta.value=text;
      ta.style.cssText='position:fixed;left:-9999px;top:0';document.body.appendChild(ta);
      ta.select();try{document.execCommand('copy');done()}catch(e){toast('复制失败，请手动选择')}
      document.body.removeChild(ta);
    }
  }

  /* ---- 顶部阅读进度条（首页/案例页按纵向滚动，文档页按正文区滚动） ---- */
  (function(){
    var bar=document.createElement('div');bar.className='readbar';
    document.body.appendChild(bar);
    var target=null;
    function pick(){
      var c=document.querySelector('.content');
      target=c&&c.scrollHeight>c.clientHeight+40?c:null;
    }
    function upd(){
      var top,pct;
      var sc=target;
      if(sc){ top=sc.scrollTop; pct=top/(sc.scrollHeight-sc.clientHeight); }
      else { top=window.pageYOffset||document.documentElement.scrollTop;
             var h=document.documentElement.scrollHeight-window.innerHeight;
             pct=h>0?top/h:0; }
      bar.style.width=(Math.max(0,Math.min(1,pct))*100)+'%';
    }
    pick();upd();
    window.addEventListener('scroll',upd,{passive:true});
    window.addEventListener('resize',function(){pick();upd()});
    document.addEventListener('scroll',function(e){
      if(target&&e.target===target)upd();
    },{passive:true,capture:true});
  })();

  /* ---- 主题 / 字号 / 宽度 ---- */
  var root=document.documentElement;
  root.dataset.theme=get('theme','light');
  root.style.setProperty('--fs',get('fs','15')+'px');
  root.style.setProperty('--layout-max',get('wide','1')==='1'?'1500px':'1040px');
  root.style.setProperty('--text-max',get('wide','1')==='1'?'100ch':'70ch');
  var bt=document.getElementById('btn-theme'),bw=document.getElementById('btn-wide');
  if(bt){bt.title='当前：'+(root.dataset.theme==='dark'?'深色':'浅色')+'（点击切换）';
    bt.onclick=function(){
      root.dataset.theme=root.dataset.theme==='dark'?'light':'dark';
      put('theme',root.dataset.theme);bt.title='当前：'+(root.dataset.theme==='dark'?'深色':'浅色')+'（点击切换）';
    }}
  if(bw){bw.onclick=function(){
      var wide=get('wide','1')!=='1';put('wide',wide?'1':'0');
      root.style.setProperty('--layout-max',wide?'1500px':'1040px');
      root.style.setProperty('--text-max',wide?'100ch':'70ch');
      toast(wide?'宽屏阅读':'专注宽度');
    }}
  var fd=document.getElementById('btn-fs-down'),fu=document.getElementById('btn-fs-up');
  function setFs(v){root.style.setProperty('--fs',v+'px');put('fs',v);toast('字号 '+v+'px')}
  if(fd)fd.onclick=function(){setFs(Math.max(12,parseInt(get('fs','15'),10)-1))};
  if(fu)fu.onclick=function(){setFs(Math.min(22,parseInt(get('fs','15'),10)+1))};

  /* ---- 全站目录抽屉（窄屏） ---- */
  var nav=document.getElementById('nav'),bm=document.getElementById('btn-menu'),mask=null;
  if(nav&&bm){
    mask=document.createElement('div');mask.className='nav-mask';
    document.body.appendChild(mask);
    function closeNav(){nav.classList.remove('open');mask.classList.remove('on')}
    bm.onclick=function(){nav.classList.toggle('open');mask.classList.toggle('on',nav.classList.contains('open'))};
    mask.onclick=closeNav;
    nav.addEventListener('click',function(e){if(e.target.closest('a'))closeNav()});
  }

  /* ---- 离线代码高亮（leno / c / bash / json / powershell） ---- */
  var KW={
    leno:'func var const let if elif else for while return break continue struct enum import use from new true false null and or not switch case default is as async await try catch throw self this in do class module type param out ref defer'+
         ' int float bool string void Array Dict Ptr Result bytes any',
    c:'auto break case char const continue default do double else enum extern float for goto if inline int long register restrict return short signed sizeof static struct switch typedef union unsigned void volatile while include define typedef',
    bash:'if then else elif fi for while do done case esac function in return export local echo cd set source alias unset',
    json:'true false null',
    powershell:'param function if else elseif foreach while return begin process end $true $false $null Write-Host Get-Set-New-Remove'
  };
  function hl(code,lang){
    if(!(lang in KW))return null;
    var hash=(lang==='bash'||lang==='powershell');       // 只有 shell 系把 # 当注释
    var com=hash?'#[^\n]*':'//[^\n]*';
    var re=new RegExp('(\\/\\/[^\\n]*'+(hash?'|#[^\\n]*':'')+'|\\/\\*[\\s\\S]*?\\*\\/)'+
      '|("(?:\\\\.|[^"\\\\])*"|\'(?:\\\\.|[^\'\\\\])*\'|`(?:\\\\.|[^`\\\\])*`)'+
      '|(\\b(?:0x[0-9a-fA-F]+|\\d+(?:\\.\\d+)?)\\b)'+
      '|(\\b[A-Za-z_][A-Za-z0-9_]*\\b)','g');
    var kw=KW[lang].split(/\s+/).filter(Boolean);
    var kwRe=kw.length?new RegExp('^(?:'+kw.map(reEsc).join('|')+')$','i'):null;
    var out='',last=0,m;
    while((m=re.exec(code))!==null){
      out+=esc(code.slice(last,m.index));last=m.index+m[0].length;
      if(m[1])out+='<span class="tok-com">'+esc(m[1])+'</span>';
      else if(m[2])out+='<span class="tok-str">'+esc(m[2])+'</span>';
      else if(m[3])out+='<span class="tok-num">'+esc(m[3])+'</span>';
      else if(m[4]){
        var w=m[4],after=code.slice(m.index+m[0].length);
        if(kwRe&&kwRe.test(w))out+='<span class="tok-kw">'+esc(w)+'</span>';
        else if(/^\s*\(/.test(after))out+='<span class="tok-fn">'+esc(w)+'</span>';
        else out+=esc(w);
      }
    }
    out+=esc(code.slice(last));
    return out;
  }
  document.querySelectorAll('pre code').forEach(function(code){
    var m=(code.className||'').match(/language-([A-Za-z0-9+#-]+)/);
    var lang=m?m[1]:'leno';  // 无标注默认按 leno
    var html=hl(code.textContent,lang);
    if(html!==null)code.innerHTML=html;
  });

  /* ---- 快捷键帮助（?） ---- */
  var help=null;
  function toggleHelp(force){
    if(!help){
      help=document.createElement('div');help.className='help-mask';
      help.innerHTML='<div class="help" role="dialog" aria-label="快捷键帮助"><h3>快捷键</h3><dl>'+
        '<dt><kbd>/</kbd></dt><dd>聚焦搜索框</dd>'+
        '<dt><kbd>S</kbd></dt><dd>聚焦搜索框（同 /）</dd>'+
        '<dt><kbd>↑</kbd> <kbd>↓</kbd></dt><dd>在搜索结果间移动</dd>'+
        '<dt><kbd>Enter</kbd></dt><dd>打开当前选中的结果（未选则第一条）</dd>'+
        '<dt><kbd>Esc</kbd></dt><dd>清空搜索 / 关闭本面板</dd>'+
        '<dt><kbd>?</kbd></dt><dd>打开 / 关闭本面板</dd>'+
        '</dl><p class="tip">目录分组可点击展开；左侧全站目录在窄屏下由 ☰ 唤出。</p></div>';
      help.onclick=function(e){if(e.target===help)toggleHelp(false)};
      document.body.appendChild(help);
    }
    var on=typeof force==='boolean'?force:!help.classList.contains('on');
    help.classList.toggle('on',on);
    if(!on&&q){q.focus()}
  }

  /* ---- 代码复制 / 标题锚点 ---- */
  document.querySelectorAll('pre').forEach(function(pre){
    var b=document.createElement('button');b.className='copy-btn';b.type='button';b.textContent='复制';
    b.onclick=function(){copyText(pre.innerText,'代码已复制')};
    pre.appendChild(b);
  });
  document.querySelectorAll('.content h2[id],.content h3[id],.content h4[id]').forEach(function(h){
    var a=document.createElement('button');a.className='anchor';a.type='button';a.textContent='#';
    a.title='复制本节直达链接';
    a.onclick=function(){copyText(location.href.split('#')[0]+'#'+h.id,'直达链接已复制')};
    h.appendChild(a);
  });

  /* ---- 最近访问 ---- */
  var doc=document.body.getAttribute('data-doc');
  if(doc){
    var list;try{list=JSON.parse(get('recent','[]'))}catch(e){list=[]}
    list=[doc].concat(list.filter(function(x){return x&&x!==doc})).slice(0,12);
    put('recent',JSON.stringify(list));
  }
  var recentBox=document.getElementById('recent');
  if(recentBox){
    var rl;try{rl=JSON.parse(get('recent','[]'))}catch(e){rl=[]}
    if(rl.length){
      var byName={};
      if(typeof SEARCH_DOCS!=='undefined')SEARCH_DOCS.forEach(function(d){byName[d.f]=d});
      var html='<div class="grid">'+rl.map(function(f){
        var d=byName[f];
        var name=d?d.t:((typeof DOC_TITLES!=='undefined'&&DOC_TITLES[f])||f.replace(/\.html$/,''));
        return '<a class="card" href="'+esc(f)+'"><div class="f">'+esc(name)+'</div></a>';
      }).join('')+'</div>';
      recentBox.innerHTML='<h2>最近访问</h2>'+html;
    }else recentBox.style.display='none';
  }

  /* ---- 下载次数 + 网站访问量 ----
     ⚠ 必须放在「搜索」段之前：搜索段开头有 `if(!q)return`（详情页/下载页没有搜索框），
       放后面的话这些页面会**整段跳过**，计数永远显示 "—" */
  (function(){
    var els=document.querySelectorAll('[data-dl]');
    var pvEls=document.querySelectorAll('[data-pv]');
    // 访问量上报：只给 html 页面记一次，用 sessionStorage 去重（同一标签刷新不重复计），
    //   放在 /api/stats 之前，保证本次访问被统计后立即显示。
    try{
      if(!sessionStorage.getItem('lenodocs_hit')){
        sessionStorage.setItem('lenodocs_hit','1');
        fetch('/api/hit',{cache:'no-store'}).catch(function(){});
      }
    }catch(e){}
    if(!els.length && !pvEls.length)return;
    fetch('/api/stats',{cache:'no-store'}).then(function(r){return r.json()}).then(function(d){
      if(!d)return;
      if(d.counts){
        for(var i=0;i<els.length;i++){
          var n=d.counts[els[i].getAttribute('data-dl')]||0;
          els[i].textContent=n+' 次下载';
        }
      }
      for(var j=0;j<pvEls.length;j++){
        var kind=pvEls[j].getAttribute('data-pv');
        var n2=kind==='today'?d.today:d.pv;
        pvEls[j].textContent=(typeof n2==='number'?n2.toLocaleString('zh-CN'):'—');
      }
    }).catch(function(){});
  })();

  /* ---- 搜索 ---- */
  var q=document.getElementById('q'), box=document.getElementById('results');
  if(!q||!box)return;
  // 搜索逻辑整体放进 initSearch()：全文索引 4.3MB，**第一次用到搜索时才拉**
  //   （原来每页都 <script src=search-index.js>，公网隧道下点一篇文档就要多等 10 秒，
  //     还把别的请求挤到超时 —— 2026-11-30 实测的 400 读请求头超时就是这么来的）
  function initSearch(){
  var timer=null, items=[], current=-1;
  function mark(s,terms){
    var out=esc(s);
    try{out=out.replace(new RegExp('('+terms.map(reEsc).join('|')+')','gi'),'<mark>$1</mark>')}catch(e){}
    return out;
  }
  function render(){
    var raw=q.value.trim().toLowerCase();
    if(!raw){box.className='results';box.innerHTML='';items=[];return}
    var terms=raw.split(/\s+/).filter(Boolean),hits=[];
    for(var i=0;i<SEARCH_DOCS.length;i++){
      var d=SEARCH_DOCS[i],best=null;
      for(var j=0;j<d.s.length;j++){
        var s=d.s[j],hay=(s.h+' '+s.x).toLowerCase(),first=-1,ok=true;
        for(var k=0;k<terms.length;k++){
          var p=hay.indexOf(terms[k]);if(p<0){ok=false;break}
          if(first<0||p<first)first=p;
        }
        if(ok){var a=Math.max(0,first-55),b=Math.min(s.x.length,first+130);
          best={s:s,frag:(a>0?'…':'')+s.x.slice(a,b)+(b<s.x.length?'…':'')};break}
      }
      if(best){hits.push({d:d,best:best,score:(best.s.h.toLowerCase().indexOf(terms[0])>=0?0:1)});
        if(hits.length>=60)break}
    }
    hits.sort(function(a,b){return a.score-b.score});
    var totalHits=hits.length;
    var head=totalHits?'<div class="r-head">命中 '+totalHits+' 篇'+(totalHits>=60?'（仅显示前 60）':'')+
      ' · <kbd>Enter</kbd> 打开 · <kbd>↑↓</kbd> 选择</div>':'';
    box.innerHTML=hits.length?head+hits.map(function(h){
      var anchor=h.best.s.a?'#'+h.best.s.a:'';
      return '<a class="r-item" href="'+esc(base()+h.d.f+anchor)+'">'+
        '<div class="r-title">'+mark(h.d.t,terms)+'<span class="cat">'+esc(h.d.c)+
        (h.d.a?' · 已归档':'')+'</span></div>'+
        (h.best.s.h&&h.best.s.h!=='开头'?'<div class="r-frag">§ '+esc(h.best.s.h)+'</div>':'')+
        '<div class="r-frag">'+mark(h.best.frag,terms)+'</div></a>';
    }).join('')+''
      :'<div class="r-empty">没有命中，换个词试试（多词之间按 <kbd>空格</kbd> 间隔，需同时命中）</div>';
    box.className='results on';items=Array.prototype.slice.call(box.querySelectorAll('.r-item'));
    current=-1;                       // 未选择时 Enter 打开第一项
  }
  function move(delta){
    if(!items.length)return;
    items.forEach(function(a){a.classList.remove('sel')});
    current=(current+delta+items.length)%items.length;
    items[current].classList.add('sel');
    items[current].scrollIntoView&&items[current].scrollIntoView({block:'nearest'});
  }
  q.addEventListener('input',function(){clearTimeout(timer);timer=setTimeout(render,120)});
  q.addEventListener('keydown',function(e){
    if(e.key==='Escape'){q.value='';box.className='results';items=[];current=-1;q.blur();return}
    if(!items.length)return;
    if(e.key==='ArrowDown'){e.preventDefault();move(1)}
    else if(e.key==='ArrowUp'){e.preventDefault();move(-1)}
    else if(e.key==='Enter'){e.preventDefault();
      var target=items[current>=0?current:0];if(target)location.href=target.href}
  });
  document.addEventListener('keydown',function(e){
    var tag=(e.target.tagName||'').toLowerCase();
    var typing=(tag==='input'||tag==='textarea'||e.target.isContentEditable);
    if(e.key==='/'&&!typing){e.preventDefault();q.focus();q.select()}
    if((e.key==='?'||(e.key==='/'&&e.shiftKey))&&!typing){e.preventDefault();toggleHelp()}
    if(e.key.toLowerCase()==='s'&&!typing&&!e.ctrlKey&&!e.metaKey){e.preventDefault();q.focus();q.select()}
    if(e.key==='Escape'&&document.activeElement!==q){box.className='results';if(help)help.classList.remove('on')}
  });
  document.addEventListener('click',function(e){
    if(!e.target.closest('.searchbox'))box.className='results';
  });
  if(q.value)render();
  }

  // 索引按需加载：聚焦或输入时才拉；拉完接管搜索。已有索引（缓存的旧页面）直接初始化
  if(typeof SEARCH_DOCS==='undefined'){
    var _idxLoading=false;
    var _loadIndex=function(){
      if(_idxLoading)return;
      _idxLoading=true;
      toast('正在加载搜索索引…');
      var s=document.createElement('script');
      s.src=base()+'assets/search-index.js';
      s.onload=function(){s.onload=null;initSearch()};
      s.onerror=function(){_idxLoading=false;toast('搜索索引加载失败，请重试')};
      document.head.appendChild(s);
    };
    q.addEventListener('focus',_loadIndex);
    q.addEventListener('input',_loadIndex);
  } else {
    initSearch();
  }
  /* 侧边目录随滚动高亮当前小节 */
  var links=Array.prototype.slice.call(document.querySelectorAll('.side a[href^="#"]'));
  if(links.length&&typeof IntersectionObserver!=='undefined'){
    var obs=new IntersectionObserver(function(es){
      es.forEach(function(en){if(en.isIntersecting){
        links.forEach(function(a){a.classList.toggle('active',a.getAttribute('href')==='#'+en.target.id)});
      }})
    },{rootMargin:'-70px 0px -75% 0px'});
    links.forEach(function(a){var el=document.getElementById(a.getAttribute('href').slice(1));if(el)obs.observe(el)});
  }
})();
