'use strict';
const $ = selector => document.querySelector(selector);
const q = $('#query'), options = $('#options');
const post = (action,args={}) => window.webkit.messageHandlers.branch.postMessage({action,...args});
const modes = [
  ['t','步骤','task','添加一个工作步骤'],
  ['p','新会话','project','输入 Codex 会话名称，回车选择项目'],
  ['s','会话','session','在 herdr 中启动 Codex'],
  ['r','调研','research','启动 Codex 调研，沿用当前目录，只读为提示词约定'],
  ['i','想法','idea','记下一个想法'],
  ['n','笔记','note','补充笔记或结论'],
  ['g','搜索','search','在 Chrome 打开网址或用 Google 搜索'],
  ['v','VS Code','vscode','关联当前项目目录 · 没有目录时选择文件夹'],
  ['o','Notion','notion','粘贴链接和可选名称 · 留空关联应用'],
  ['c','收藏','chrome','收藏 Chrome 当前标签页，可选填名称'],
  ['f','文件','file','关联本地 HTML、PDF、文本或图片'],
  ['b','书签','bookmark','保存最近的终端输出，快照可能含敏感信息'],
  ['j','跳转','jump','查找并返回一个节点']
];
let nodes = new Map(), recent = [], mode = 0, parent = 'root', index = 0, items = [];
let sessionName='', projectRows=null, projectRoute='gui', projectError='', creating='';
let menu = '', maxRows = 10, previousHeight = 64, saved = '';
function path(id) {
  const parts = [];
  for(let n = nodes.get(id); n; n = nodes.get(n.parent)) {
    if(n.archived) return null;
    parts.unshift(n.title);
  }
  return parts.join('  /  ');
}
function select(i) {
  index = Math.max(0,Math.min(items.length-1,i));
  Array.from(options.children).forEach((row,k)=>row.setAttribute('aria-selected',String(index===k)));
  if(items.length) {
    q.setAttribute('aria-activedescendant','option-'+index);
    options.children[index].scrollIntoView({block:'nearest'});
  } else q.removeAttribute('aria-activedescendant');
}
function draw() {
  const [,name,kind,tip] = modes[mode];
  const help = /^[/／]([a-zA-Z]*)$/.exec(q.value);
  menu = sessionName ? 'projects' : help ? 'help' : kind==='jump' ? 'jump' : '';
  $('#mode').hidden = !sessionName&&(!mode || !!help);
  $('#mode').textContent = sessionName ? '选项目' : name;
  $('#mode').title = sessionName ? '返回修改会话名称' : '返回默认输入';
  q.placeholder = sessionName ? '搜索项目或目录' : mode ? tip : '下一步想做什么？';
  q.title = path(parent) || '';
  $('#help').textContent = sessionName ? (projectRoute==='gui'?'GUI':'herdr') : help ? '×' : '/';
  $('#help').title = sessionName?'切换打开方式 · Tab':'查看指令';
  $('#help').setAttribute('aria-label',sessionName?'打开方式 · '+$('#help').textContent:'指令帮助');
  $('#help').classList.toggle('route',!!sessionName);
  $('#sheet').hidden = !menu;
  q.setAttribute('aria-expanded',String(!!menu));
  items = [];
  if(sessionName) {
    const query=q.value.trim().toLowerCase();
    items=(projectRows||[]).filter(r=>r.available&&(r.name+' '+r.root).toLowerCase().includes(query))
       .map(r=>({label:r.name,detail:r.root,project:r}));
  } else if(help) {
    items = modes.flatMap(([key,label,,detail],i) =>
      key.startsWith(help[1].toLowerCase()) ? [{key:'/'+key,label,detail,i}] : []);
  } else if(menu==='jump') {
    const needle = q.value.toLowerCase().trim();
    for(const [key,label] of [['terminal','Terminal'],['vscode','VS Code'],['chrome','Chrome'],['notion','Notion']]) {
      if(needle && (key+' '+label).toLowerCase().includes(needle)) items.push({label,detail:'打开应用',app:key});
    }
    const names={terminal:'Terminal',vscode:'VS Code',chrome:'Chrome',notion:'Notion'};
    const ordered = new Set([...recent, ...nodes.keys()]);
    for(const id of ordered) {
      const n=nodes.get(id);
      if(!n || (!needle && (id===parent || id==='root')) || path(id)===null) continue;
      const app=names[n.destination]||'';
      if(!(n.title+' '+n.body+' '+n.destination+' '+app).toLowerCase().includes(needle))continue;
      const context=path(n.parent)?.split('  /  ').slice(1).join(' / ');
      items.push({label:n.title,detail:[app,context].filter(Boolean).join(' · '),id});
    }
  }
  options.replaceChildren();
  if(menu) {
    $('#location').textContent = path(parent) || '';
    $('#hint').textContent = help ? '↑ ↓ 选择　↵ 确认　⇧ ↵ 后台添加' : '↑ ↓ 选择　↵ 跳转';
    if(sessionName){
      $('#location').textContent=projectError||sessionName;
      $('#location').title=projectError||sessionName;
      $('#hint').textContent=creating?'正在创建…':'Tab 切换打开方式　↵ 创建';
    }else $('#location').title='';
    options.style.maxHeight = 36*maxRows+'px';
    items.forEach((item,i)=>{
      const b = document.createElement('button');
      b.id = 'option-'+i; b.className = 'entry'; b.tabIndex = -1;
      b.setAttribute('role','option');
      for(const [tag,text] of [['code',item.key],['strong',item.label],['small',item.detail]]) {
        if(!text) continue;
        const el = document.createElement(tag); el.textContent = text; b.append(el);
      }
      b.onmousedown = e=>e.preventDefault();
      b.onclick = ()=>{select(i);submit(false)};
      options.append(b);
    });
    if(!items.length) {
      const empty = document.createElement('div');
      empty.className = 'empty';
      empty.textContent = help ? '没有这条指令，按 Esc 返回' : '没有匹配的节点';
      if(sessionName) empty.textContent=projectError||(projectRows===null?'正在读取 Codex 项目…':'没有可用的匹配项目');
      options.append(empty);
    }
  }
  select(index);
  const height = 64 + (menu ? 48+36*Math.min(maxRows,Math.max(1,items.length)) : 0);
  if(height!==previousHeight) {previousHeight=height;post('resize',{height})}
}
function choose(i, value='') {
  sessionName='';projectError='';projectRows=null;projectRoute='gui';
  mode=i; index=0; q.value=value; saved=''; draw(); q.focus();
}
function dismissHelp() {
  q.value=saved; saved=''; index=0; draw(); q.focus();
}
function submit(background) {
  if(creating)return;
  if(menu==='projects'){
    const row=items[index]?.project;
    if(!row)return;
    creating='quick-'+Date.now();projectError='';q.readOnly=true;draw();
    post('newProjectSession',{token:creating,parent,name:sessionName,project:row.id,root:row.root,route:projectRoute,background});return
  }
  if(menu==='help') {
    if(items[index]) choose(items[index].i,saved);
    return;
  }
  if(menu==='jump') {
    if(items[index]?.app) post('app',{text:items[index].app,id:parent});
    else if(items[index]) post('open',{id:items[index].id});
    return;
  }
  const kind=modes[mode][2], text=q.value.trim();
  if(!text && !['chrome','file','bookmark','notion','vscode'].includes(kind)) return;
  if(kind==='project'){
    sessionName=text;q.value='';index=0;draw();post('projects');return
  }
  post('create',{kind,id:parent,text,background});
}
function parse() {
  if(sessionName){index=0;projectError='';draw();return}
  const cmd=q.value.match(/^[/／]([a-z])\s/i);
  if(cmd) {
    const i=modes.findIndex(m=>m[0]===cmd[1].toLowerCase());
    if(i>=0) {choose(i,q.value.slice(cmd[0].length));return}
  }
  index=0;
  draw();
}
q.oninput=e=>{if(!e.isComposing) parse()};
q.oncompositionend=parse;
document.onkeydown=e=>{
  if(e.isComposing || e.keyCode===229) return;
  if(e.ctrlKey&&e.altKey&&!e.metaKey&&!e.shiftKey&&e.code==='KeyB'){
    e.preventDefault();if(!e.repeat)post('hide');return
  }
  if(creating){if(e.key==='Escape')post('hide');e.preventDefault();return}
  if(e.key==='Escape') {
    e.preventDefault();
    if(sessionName) choose(mode,sessionName);else if(menu==='help') dismissHelp(); else post('hide');
  } else if(e.key==='Tab') {
    e.preventDefault();
    if(sessionName){toggleRoute();return}
    if(menu==='help'&&items.length===1) choose(items[0].i,saved);
    else if(menu) select((index+(e.shiftKey?-1:1)+items.length)%Math.max(1,items.length));
    else choose((mode+(e.shiftKey?-1:1)+modes.length)%modes.length,q.value);
  } else if(e.key==='Enter') {
    e.preventDefault();if(!e.repeat)submit(e.shiftKey);
  } else if(menu && ['ArrowUp','ArrowDown'].includes(e.key)) {
    e.preventDefault();select(index+(e.key==='ArrowUp'?-1:1));
  } else if(e.key==='Backspace' && !q.value && mode) {
    e.preventDefault();if(sessionName)choose(mode,sessionName);else choose(0);
  }
};
function toggleRoute(){if(!creating){projectRoute=projectRoute==='gui'?'herdr':'gui';draw();q.focus()}}
$('#mode').onclick=()=>{if(!creating)sessionName?choose(mode,sessionName):choose(0,q.value)};
$('#help').onclick=()=>{
  if(sessionName){toggleRoute();return}
  if(menu==='help') {dismissHelp();return}
  saved=q.value; q.value='/'; index=0;draw();q.focus();
};
window.receive=(event,p)=>{
  if(event==='projects'&&sessionName){projectRows=p.rows;projectError=p.error||'';index=0;draw();return}
  if((event==='created'||event==='creationFailed')&&p.token===creating){
    creating='';q.readOnly=false;
    if(event==='created')post('hide');else {projectError=p.text;draw()}
    return
  }
  if(event==='state') {
    nodes=new Map(p.tree.nodes.map(n=>[n.id,n]));
    recent=p.tree.history.slice(0,p.tree.cursor+1).reverse();
    if(menu==='jump') draw();
  }
  if(event==='open') {
    parent=p.id;maxRows=p.maxRows;previousHeight=64;
    if(creating){draw();return}
    choose(0);
  }
};
post('ready');
