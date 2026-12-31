'use strict';
const $=s=>document.querySelector(s),main=$('main'),aside=$('aside');
const post=(action,args={})=>window.webkit.messageHandlers.branch.postMessage({action,...args});

const kinds={codex:['Codex 会话','C'],shortcut:['终端入口','>_'],root:['工作台','⌘'],task:['步骤','◇'],session:['终端会话','>_'],note:['笔记','≡'],idea:['想法','✧'],bookmark:['终端快照','☆'],file:['本地文件','▧'],chrome:['网页','◎'],search:['搜索','⌕'],vscode:['代码目录','〈〉'],notion:['Notion','N']};
const states={starting:'启动中',working:'进行中',done:'待查看',idle:'空闲',blocked:'等你确认',offline:'离线',error:'启动异常',unknown:'状态未知'};
let followFit=true,tree,ctx,active,layout=[],scale=1,x=0,y=0,drag=null,timer,side='',shape='',showExamples=false;
const node=id=>tree.nodes.find(n=>n.id===id);
function chain(id){const a=[];while(node(id)&&!a.includes(node(id))){a.unshift(node(id));id=node(id).parent}return a}
const visible=n=>!chain(n.id).some(p=>p.archived);
function el(tag,text='',cls=''){const a=document.createElement(tag);a.className=cls;a.textContent=text;return a}
function button(title,handler,cls=''){const b=el('button',title,cls);b.onclick=e=>{e.stopPropagation();handler(e)};return b}
function toast(t,duration=4200){clearTimeout(timer);$('#toast').textContent=t;$('#toast').hidden=false;timer=setTimeout(()=>$('#toast').hidden=true,duration)}
function icon(kind,fallback){
  if(!ctx.icons?.[kind])return el('span',fallback||kind.slice(0,1).toUpperCase(),'glyph');
  const img=el('img','','appicon');img.alt='';img.src=ctx.icons[kind];return img
}
const application=(target,id=active)=>post('app',{text:target,id});
function isExample(n) {
 return !showExamples && tree.nodes.some(k=>k.kind==='session'&&visible(k)) &&
   chain(n.id).some(k=>k.title==='示例 · 探索一篇论文' && !k.customTitle && !chain(active).includes(k))
}
function arrange(nodes){
 const example=nodes.find(n=>n.title==='示例 · 探索一篇论文'&&n.parent==='root'&&isExample(n));
 return arrangeCards(nodes,example?.id)
}
function transform(){
 $('#world').style.transform='translate('+x+'px,'+y+'px) scale('+scale+')';
 $('#scale').textContent=Math.round(scale*100)+'%'
}
function fit(){
 if(!layout.length)return;
 followFit=true;
 const minX=Math.min(...layout.map(p=>p.x)),minY=Math.min(...layout.map(p=>p.y));
 const w=Math.max(...layout.map(p=>p.x+p.w))-minX,h=Math.max(...layout.map(p=>p.y))+68-minY;
 const top=main.offsetTop?50:82,bottom=94;
 const target=Math.min(1.12,(main.clientWidth-100)/w,(main.clientHeight-top-bottom)/h);
 scale=Math.max(.18,target);
 x=(main.clientWidth-w*scale)/2-minX*scale;
 y=top+(main.clientHeight-top-bottom-h*scale)/2-minY*scale;
 transform();if(target<.18)center(active)
}
function zoom(newScale,px=main.clientWidth/2,py=main.clientHeight/2){
 followFit=false;const next=Math.max(.18,Math.min(2,newScale));x=px-(px-x)*next/scale;y=py-(py-y)*next/scale;scale=next;transform()
}
function center(id){
 const p=layout.find(p=>p.n.id===id);if(!p)return;
 const edge=main.clientWidth-(aside.hidden?0:aside.clientWidth+22);
 if(x+p.x*scale<18||x+(p.x+p.w)*scale>edge-15)x=edge/2-(p.x+p.w/2)*scale;
 if(y+p.y*scale<50||y+(p.y+68)*scale>main.clientHeight-79)y=main.clientHeight/2-(p.y+34)*scale;
 transform()
}
function subtext(n,total){
 if(n.kind==='root')return '适应画布';
 if(n.kind==='task'&&n.workspace){
   const sessions=tree.nodes.filter(s=>s.kind==='session'&&visible(s)&&chain(s.id).includes(n));
   const live=sessions.filter(s=>!['offline','error','starting'].includes(s.status));
   if(!live.length)return sessions.length?'会话离线 · 查看详情':'查看项目';
   return live.length+' 个会话 · 返回终端'
 }
 if(n.kind==='task')return total?total+' 个分支':'查看步骤';
 if(n.kind==='session')return 'Terminal';
 if(n.kind==='shortcut')return 'herdr · '+(node(n.targetID)?.title||'重新选择会话');
 if(n.kind==='codex')return n.status==='starting'?'正在恢复会话':[n.openWith==='herdr'?'Codex · herdr':'Codex · GUI',n.codexProject].filter(Boolean).join(' · ');
 if(n.kind==='notion'||n.destination==='notion')return n.link?'Notion · 页面':'Notion';
 if(n.kind==='vscode')return 'VS Code · 项目';
 if(n.kind==='file')return 'Chrome · 本地文件';
 if(n.link){try{return 'Chrome · '+new URL(n.link).hostname}catch{}}
 return kinds[n.kind]?.[0]||'查看内容'
}
function draw(reset,follow){
 layout=arrange(tree.nodes);
 $('#trail').textContent=chain(active).map(n=>n.title).join('   /   ');
 const sessions=tree.nodes.filter(n=>n.kind==='session'&&visible(n));
 $('#summary').replaceChildren(...[sessions.length+' 个会话',sessions.filter(n=>n.status==='working').length+' 进行中',sessions.filter(n=>['blocked','done'].includes(n.status)).length+' 待处理'].map(s=>el('span',s)));
 $('#leaves').replaceChildren();$('#edges').replaceChildren();
 const empty=tree.nodes.filter(visible).length===1;
 $('#first').hidden=!empty;$('#world').hidden=empty;
 const route=chain(active);
 renderEdges();
 for(const p of layout){
   const {n,x:X,y:Y,w,total}=p;
   const [,symbol]=kinds[n.kind]||kinds.task;
   const destination=n.destination||n.kind;
   const b=el('div','','node '+destination+(active===n.id?' selected':'')+(route.includes(n)?' route':''));
   b.dataset.id=n.id;p.element=b;
   if(linkFrom===n.id)b.classList.add('link-source');
   Object.assign(b.style,{left:X+'px',top:Y+'px',width:w+'px'});
   const action=subtext(n,total);
   const body=button('',e=>activateCard(n,e),'nodebody');
   body.onpointerdown=e=>startDrag(e,p,body);
   if(active===n.id)body.setAttribute('aria-current','true');
   body.title=n.title+'\n'+action+' · 拖动移动 · 右键编辑';
   const text=el('span','','content'),meta=el('span','','meta');
   meta.append(el('span',action,'type'));
   if(n.kind==='session'||n.finished){
     const status=el('span',n.finished?'已完成':states[n.status]||'','status '+n.status);meta.append(status)
   }
   text.append(el('strong',n.title),meta);
   if(n.kind==='root'){
     const img=el('img','','mascot');img.src='fish.svg';img.alt='';body.append(img)
   }else if(n.kind==='task'&&n.workspace){body.append(el('span','','folder'))}
   else body.append(icon(destination,symbol));
   body.append(text);
   b.append(body);
   if(n.kind==='task'&&n.project){
     const editor=button('',()=>application('vscode',n.id),'editor');
     editor.title='在 VS Code 打开此目录';editor.setAttribute('aria-label',editor.title+' '+n.title);editor.append(icon('vscode'));b.append(editor)
   }
   if(n.kind==='codex'){
     const other=n.openWith==='herdr'?'gui':'herdr';
     const open=button('',()=>post('openWith',{id:n.id,text:other}),'editor');
     open.title=other==='gui'?'这次在 Codex GUI 打开':'这次在 herdr 中恢复';
     open.setAttribute('aria-label',open.title);
     open.append(icon(other==='gui'?'codex':'terminal'));b.append(open)
   }
   b.append(toolsFor(n));
   if(total){
     const fold=button(n.collapsed?'+'+total:'−',()=>post('collapse',{id:n.id}),n.collapsed?'fold closed':'fold');
     fold.title=n.collapsed?'展开分支':'折叠分支';b.append(fold)
   }
   b.oncontextmenu=e=>{e.preventDefault();editor(n.id)};
   $('#leaves').append(b)
 }
 if(reset)fit();else if(follow)center(active)
}
function closeSide(){aside.hidden=true;side=''}
function openSide(name,title){
 cancelLink();closeComposer();side=name;aside.hidden=false;aside.replaceChildren(button('×',closeSide,'close'),el('h2',title))
}
function row(...items){const r=el('div','','row');r.append(...items);aside.append(r)}
function detail(id){
 const n=node(id);if(!n)return;
 if(['notion','chrome','search','vscode','file','shortcut','codex'].includes(n.kind))return editor(id);
 openSide('detail',kinds[n.kind][0]);
 const title=el('input'),body=el('textarea');title.value=n.title;body.rows=n.kind==='bookmark'?14:4;body.value=n.body;
 aside.append(el('label','名称'),title,el('label',n.kind==='bookmark'?'终端快照 · 仅本地保存':'内容'),body);
 if(n.link)aside.append(el('p',n.link));

 if(n.pane)aside.append(el('p','herdr · '+n.pane));
 title.setAttribute('aria-label','卡片名称');body.setAttribute('aria-label','卡片备注');
 if(n.kind==='bookmark'){
   const search=el('input');search.placeholder='查找命令或输出，回车定位';
   search.onkeydown=e=>{if(e.key==='Enter'){const i=body.value.indexOf(search.value);if(i>=0){body.focus();body.setSelectionRange(i,i+search.value.length);body.scrollTop=body.value.slice(0,i).split('\n').length*21-70}else toast('快照中未找到')}};
   aside.append(search);
 }
 row(button('保存',()=>{if(!title.value.trim())return;post('edit',{id,text:title.value,body:body.value});closeSide()},'primary'),button('添加子卡片',()=>composer(id)),button('关联',()=>startLink(id)));
 if(n.project && n.kind!=='vscode')row(button('在 VS Code 打开',()=>application('vscode',id)),button('固定代码目录',()=>{post('pin',{id,text:'vscode'});closeSide()}));
 if(n.kind==='session'&&n.status==='offline'&&n.session)row(button('恢复 Codex 会话',()=>{closeSide();post('resume',{id})}));
 if(id!=='root'){
   const menu=el('select');parentOptions(menu,n.parent,id);
   menu.value=n.parent;menu.onchange=()=>{post('move',{id,text:menu.value});closeSide()};
   aside.append(el('label','移动到'),menu);
   row(button(n.finished?'重新打开':'标为完成',()=>{post('done',{id});closeSide()}),button('归档分支',()=>{post('archive',{id});closeSide()}),button('删除卡片',()=>removeCard(id),'warn'));
 }
 aside.append(el('label','工作目录 · 子节点继承'),el('p',n.path||'使用上级目录'));
 row(button('选择文件夹',()=>{closeSide();post('directory',{id})}));
}
function settings(){
 openSide('settings','工作台设置');
 const boards=el('select');
 for(const b of ctx.boards||[])boards.add(new Option(b.name,b.key));
 boards.value=ctx.board;boards.onchange=()=>post('switchBoard',{text:boards.value});
 aside.append(el('label','当前画布'),boards);
 row(button('导入画布副本',()=>post('importBoard')));
 const terminal=el('select');
 for(const [name,bundle] of [['iTerm2','com.googlecode.iterm2'],['Terminal','com.apple.Terminal'],['Ghostty','com.mitchellh.ghostty'],['WezTerm','com.github.wez.wezterm'],['Warp','dev.warp.Warp-Stable']])terminal.add(new Option(name,bundle));
 terminal.value=tree.terminal;terminal.onchange=()=>post('terminal',{text:terminal.value});
 aside.append(el('label','运行 herdr 的终端'),terminal,el('label','当前工作目录'),el('p',ctx.path||'首次启动 Codex 时选择'));
 row(button('选择目录',()=>{closeSide();post('directory')}));
 aside.append(el('label','键盘'),el('p','⌃⌥ B　快捷输入\n⌃⌥ ← / →　后退 / 前进\n⌃⌥ ↑　返回父节点\n⌥ 单击　只选中，不切换应用'));
 aside.lastChild.style.whiteSpace='pre-line';
 if(ctx.conflicts.length)aside.append(el('p','快捷键冲突　'+ctx.conflicts.join('、'),'warn'));
 aside.append(el('label','已删除和归档 · 点击恢复'));
 const items=tree.nodes.filter(n=>n.archived);
 if(tree.nodes.some(n=>n.title==='示例 · 探索一篇论文'))row(button(showExamples?'隐藏示例':'显示示例',()=>{showExamples=!showExamples;closeSide();draw(true,true)}));
 if(!items.length)aside.append(el('p','暂无已删除的卡片'));
 for(const n of items)aside.append(button(n.title,()=>{post('restore',{id:n.id});closeSide()},'item'));
}
function sessionList(){
 openSide('connect','herdr 自动同步');
 aside.append(el('p',ctx.connected==='已连接'?'每 3 秒同步一次。点击会话可在画布上定位。':'等待 herdr 启动，连接后自动同步。'));
 for(const n of tree.nodes.filter(n=>n.kind==='session'&&visible(n))){
   const b=button(n.title,()=>{post('select',{id:n.id});closeSide();center(n.id)},'item');
   b.append(el('small',n.pane+' · '+(states[n.status]||n.status)));aside.append(b)
 }
 row(button('立即刷新',()=>post('connect')))
}
function jump(){
 openSide('jump','查找节点');
 const input=el('input'),list=el('div');aside.append(input,list);input.placeholder='输入名称、笔记或命令';
 input.oninput=()=>{list.replaceChildren();for(const n of tree.nodes.filter(n=>visible(n)&&(n.title+' '+n.body).toLowerCase().includes(input.value.toLowerCase()))){
   const b=button(n.title,()=>{post('open',{id:n.id});closeSide()},'item');b.append(el('small',chain(n.id).map(a=>a.title).join(' / ')));list.append(b)
 }};
 input.onkeydown=e=>{if(e.key==='Enter')list.firstChild?.click()};input.oninput();input.focus()
}
window.receive=(event,p)=>{
 if(event==='switched'){
   closeSide();closeComposer();cancelLink();lastRemoved='';shape='';showExamples=false;$('#toast').hidden=true;return
 }
 if(cardEvent(event,p))return;
 if(event==='state'&&moving){pendingState={base:ctx,payload:p};return}
 if(event==='joined'){
   if(!side&&!draft&&!moving&&p.ids.length>0){
     if(p.ids.length===1)center(p.ids[0]);
     toast(p.ids.length===1?'已添加会话 · '+(node(p.ids[0])?.title||'herdr'):'已添加 '+p.ids.length+' 个会话',2000)
   }
   return
 }
 if(event==='arrived')return toast(p.text,1800);
 if(event==='progress'){
    document.querySelectorAll('.node').forEach(el=>el.classList.toggle('pending',el.dataset.id===p.id));return
 }
 if(event==='fit')return fit();if(event==='toast')return toast(p.text);
 if(event==='detail')return detail(p.id);
 if(event==='journal'){
   openSide('journal','今日日志');const area=el('textarea');area.rows=15;area.value=p.text;aside.append(area);
   row(button('复制到剪贴板',()=>post('copy',{text:area.value}),'primary'),button('导出 Markdown',()=>post('export',{text:area.value})));
   aside.append(el('p','可直接粘贴到 Notion。导出前请检查网址和内容，终端快照正文不进入日志。'));return
 }
 if(event!=='state')return;
 const previousAgents=JSON.stringify(ctx?.agents);
 const previousConnection=ctx?.connected;
 const prev=active,first=!tree,iconsChanged=ctx?.tree.terminal!==p.tree.terminal;ctx=p;tree=p.tree;active=tree.history[tree.cursor];

 const next=JSON.stringify(tree.nodes.map(n=>[n.id,n.parent,n.collapsed,n.archived,n.title,n.status,n.finished,n.path,n.destination,n.posX,n.posY,n.links,n.link,n.targetID,n.openWith,n.session]));
 const reset=first||(!drag&&followFit&&layout.length!==arrange(tree.nodes).length);
 $('#connect').textContent='●  '+(p.connected==='已连接'?'herdr':'连接 herdr');$('#connect').className=p.connected==='已连接'?'on':'';
 if(next!==shape||active!==prev||iconsChanged)draw(reset,active!==prev);
 if(draft?.kind==='shortcut'&&(previousAgents!==JSON.stringify(p.agents)||next!==shape))draft.refresh()
 if(first&&p.conflicts.length)toast('快捷键已被占用：'+p.conflicts.join('、')+'，也可用菜单栏快捷输入');
 shape=next;if(side==='connect'&&(previousConnection!==p.connected||previousAgents!==JSON.stringify(p.agents)))sessionList()
};
$('#connect').onclick=()=>{sessionList();post('connect')};
$('#settings').onclick=settings;$('#day').onclick=()=>post('journal');$('#create').onclick=()=>post('capture');$('#jump').onclick=jump;
$('#fish').onclick=()=>post('capture');
initCanvas();
$('#sample').onclick=()=>post('sample');
$('#start').onsubmit=e=>{e.preventDefault();post('create',{id:'root',kind:'task',text:$('#goal').value});$('#goal').value=''};
document.querySelectorAll('[data-nav]').forEach(b=>b.onclick=()=>post(b.dataset.nav));
$('#fit').onclick=fit;$('#minus').onclick=()=>zoom(scale/1.16);$('#plus').onclick=()=>zoom(scale*1.16);$('#scale').onclick=()=>zoom(1);
main.onpointerdown=e=>{if(e.target!==main&&e.target!==$('#world'))return;closeSide();closeComposer();cancelLink();drag=[e.clientX-x,e.clientY-y];main.setPointerCapture(e.pointerId)};
main.onpointermove=e=>{if(drag){followFit=false;x=e.clientX-drag[0];y=e.clientY-drag[1];transform()}};
main.onpointerup=main.onpointercancel=()=>drag=null;
main.onwheel=e=>{if(e.target.closest('aside,#composer'))return;e.preventDefault();if(e.ctrlKey||e.metaKey)zoom(scale*Math.exp(-e.deltaY/130),e.clientX,e.clientY-main.offsetTop);else{followFit=false;x-=e.deltaX;y-=e.deltaY;transform()}};
function zen(){
 document.body.classList.toggle('zen');
 $('#zen').textContent=document.body.classList.contains('zen')?'退出 Zen':'Zen';
 fit()
}
$('#zen').onclick=zen;
window.onkeydown=e=>{
 if(e.ctrlKey&&e.altKey&&!e.metaKey&&!e.shiftKey&&e.code==='KeyB'&&!e.isComposing){
   e.preventDefault();if(!e.repeat)post('capture');return
 }
 if(!e.isComposing&&!e.metaKey&&!e.ctrlKey&&!e.altKey&&e.key.toLowerCase()==='z'&&!e.target.closest('input,textarea,select'))zen();
 if(e.key==='Escape'){endDrag(true);cancelLink();closeComposer();closeSide()}
 if(!e.target.closest('input,textarea,select') && !e.isComposing){
   if(e.metaKey&&e.key.toLowerCase()==='z'&&lastRemoved){e.preventDefault();undoRemoval(lastRemoved)}
   if(!draft&&!side&&!linkFrom&&e.key.toLowerCase()==='a'&&!e.ctrlKey&&!e.metaKey&&!e.altKey){e.preventDefault();composer()}
 }
 if(e.metaKey&&e.key==='f'){e.preventDefault();jump()}};
window.onresize=()=>{if(tree)fit()};
post('ready');
