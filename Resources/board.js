'use strict';
const $=s=>document.querySelector(s),main=$('main'),aside=$('aside');
const post=(action,args={})=>window.webkit.messageHandlers.branch.postMessage({action,...args});
const kinds={root:['WORKSPACE','⌘'],task:['步骤','◇'],session:['Codex','>_'],note:['笔记','≡'],idea:['想法','✧'],bookmark:['快照','☆'],file:['文件','▧'],chrome:['Chrome','◎'],search:['搜索','⌕']};
const states={starting:'启动中',working:'进行中',done:'待查看',idle:'空闲',blocked:'等你确认',offline:'离线',error:'启动异常',unknown:'未知'};
let followFit=true,tree,ctx,active,layout=[],scale=1,x=0,y=0,drag=null,timer,side='',shape='';
const node=id=>tree.nodes.find(n=>n.id===id);
function chain(id){const a=[];while(node(id)&&!a.includes(node(id))){a.unshift(node(id));id=node(id).parent}return a}
const visible=n=>!chain(n.id).some(p=>p.archived);
function el(tag,text='',cls=''){const a=document.createElement(tag);a.className=cls;a.textContent=text;return a}
function button(title,handler,cls=''){const b=el('button',title,cls);b.onclick=e=>{e.stopPropagation();handler(e)};return b}
function toast(t){clearTimeout(timer);$('#toast').textContent=t;$('#toast').hidden=false;timer=setTimeout(()=>$('#toast').hidden=true,5200)}
function arrange(nodes){
  const children=new Map(),result=[];
  for(const n of nodes){if(n.archived)continue;if(!children.has(n.parent))children.set(n.parent,[]);children.get(n.parent).push(n)}
  let row=0;
  function visit(n,level,parent){
    const kids=children.get(n.id)||[];
    const p={n,x:level*292,y:0,parent,total:kids.length};result.push(p);
    if(kids.length&&!n.collapsed){
      const positions=kids.map(k=>visit(k,level+1,p));
      p.y=(positions[0]+positions.at(-1))/2;
    }else p.y=row++*107;
    return p.y
  }
  visit(nodes[0],0,null);return result
}
function transform(){ $('#world').style.transform='translate('+x+'px,'+y+'px) scale('+scale+')';$('#scale').textContent=Math.round(scale*100)+'%' }
function fit(){
 followFit=true;
 const w=Math.max(...layout.map(p=>p.x))+218,h=Math.max(...layout.map(p=>p.y))+76;
 scale=Math.max(.24,Math.min(1.12,(main.clientWidth-110)/w,(main.clientHeight-155)/h));
 x=(main.clientWidth-w*scale)/2;y=(main.clientHeight-h*scale)/2-10;transform()
}
function zoom(newScale,px=main.clientWidth/2,py=main.clientHeight/2){
 followFit=false;const next=Math.max(.18,Math.min(2,newScale));x=px-(px-x)*next/scale;y=py-(py-y)*next/scale;scale=next;transform()
}
function center(id){
 const p=layout.find(p=>p.n.id===id);if(!p)return;
 const edge=main.clientWidth-(aside.hidden?0:aside.clientWidth+22);
 if(x+p.x*scale<20||x+(p.x+218)*scale>edge-20||y+p.y*scale<45||y+(p.y+76)*scale>main.clientHeight-72){
   x=edge/2-(p.x+109)*scale;y=main.clientHeight/2-(p.y+38)*scale;transform()
 }
}
function draw(reset,follow){
 layout=arrange(tree.nodes);
 $('#trail').textContent=chain(active).map(n=>n.title).join('   /   ');
 const count=tree.nodes.filter(visible),sessions=count.filter(n=>n.kind==='session');
 $('#summary').replaceChildren(...[count.length-1+' 个节点',sessions.filter(n=>n.status==='working').length+' 进行中',sessions.filter(n=>['blocked','done'].includes(n.status)).length+' 待处理'].map(s=>el('span',s)));
 $('#leaves').replaceChildren();$('#edges').replaceChildren();
 $('#first').hidden=count.length>1;
 $('#world').hidden=count.length<=1;
 for(const {n,x:X,y:Y,parent,total} of layout){
   const [label,icon]=kinds[n.kind]||kinds.task;
   if(parent){
     const xp=parent.x+218,yp=parent.y+38;
     const line=document.createElementNS('http://www.w3.org/2000/svg','path');
     line.setAttribute('d','M'+xp+' '+yp+' C'+(xp+42)+' '+yp+' '+(X-42)+' '+(Y+38)+' '+X+' '+(Y+38));
     line.setAttribute('fill','none');line.setAttribute('stroke',chain(active).includes(n)?'#151515':'#c4c4c4');line.setAttribute('stroke-width','1.8');
     if(['idea','note','bookmark'].includes(n.kind))line.setAttribute('stroke-dasharray','4 4');
     $('#edges').append(line)
   }
   const b=el('div','','node '+n.kind+(active===n.id?' selected':''));
   b.style.left=X+'px';b.style.top=Y+'px';
   b.title=n.title+'\n单击打开 · 右键编辑';b.tabIndex=0;
   const meta=el('small');meta.append(el('span',icon,'glyph'),el('span',label,'type'));
   const status=el('em',n.finished?'✓ 已完成':states[n.status]||'');
   if(n.status==='blocked'||n.status==='error')status.className='attention';
   meta.append(status);
   b.append(meta,el('b',n.title),button('•••',()=>detail(n.id),'more'),button('+',()=>{post('select',{id:n.id});post('capture')},'add'));
   if(total)b.append(button(n.collapsed?'+'+total:'−',()=>post('collapse',{id:n.id}),n.collapsed?'fold closed':'fold'));
   b.onclick=e=>{closeSide();post(e.altKey?'select':'open',{id:n.id})};
   b.onkeydown=e=>{if(e.key==='Enter'&&e.target===b)b.click()};
   b.oncontextmenu=e=>{e.preventDefault();detail(n.id)};
   $('#leaves').append(b)
 }
 if(reset)fit();else if(follow)center(active)
}
function closeSide(){aside.hidden=true;side=''}
function openSide(name,title){
 side=name;aside.hidden=false;aside.replaceChildren(button('×',closeSide,'close'),el('h2',title))
}
function row(...items){const r=el('div','','row');r.append(...items);aside.append(r)}
function detail(id){
 const n=node(id);if(!n)return;openSide('detail',kinds[n.kind][0]);
 const title=el('input'),body=el('textarea');title.value=n.title;body.rows=n.kind==='bookmark'?14:6;body.value=n.body;
 aside.append(el('label','名称'),title,el('label',n.kind==='bookmark'?'终端快照 · 仅本地保存':'内容'),body);
 if(n.link)aside.append(el('p',n.link));
 if(n.pane)aside.append(el('p','herdr · '+n.pane+' '+(n.session||'')));
 if(n.kind==='bookmark'){
   const search=el('input');search.placeholder='查找命令或输出，回车定位';
   search.onkeydown=e=>{if(e.key==='Enter'){const i=body.value.indexOf(search.value);if(i>=0){body.focus();body.setSelectionRange(i,i+search.value.length);body.scrollTop=body.value.slice(0,i).split('\n').length*21-70}else toast('快照中未找到')}};
   aside.append(search);
 }
 row(button('保存',()=>{if(!title.value.trim())return;post('edit',{id,text:title.value,body:body.value});closeSide()},'primary'),button('新建分支',()=>{post('select',{id});post('capture');closeSide()}),button('打开',()=>post('open',{id})));
 if(n.kind==='session'&&n.status==='offline'&&n.session)row(button('恢复 Codex 会话',()=>{closeSide();post('resume',{id})}));
 if(id!=='root'){
   const menu=el('select');for(const p of tree.nodes.filter(n=>visible(n)&&!chain(n.id).some(k=>k.id===id)))menu.add(new Option(p.title,p.id));
   menu.value=n.parent;menu.onchange=()=>{post('move',{id,text:menu.value});closeSide()};
   aside.append(el('label','移动到'),menu);
   row(button(n.finished?'重新打开':'标为完成',()=>{post('done',{id});closeSide()}),button('归档整条分支',()=>{post('archive',{id});closeSide()},'warn'));
 }
 aside.append(el('label','工作目录 · 子节点继承'),el('p',n.path||'使用上级目录'));
 row(button('选择文件夹',()=>{closeSide();post('directory',{id})}));
}
function settings(){
 openSide('settings','工作台设置');
 const terminal=el('select');
 for(const [name,bundle] of [['iTerm2','com.googlecode.iterm2'],['Terminal','com.apple.Terminal'],['Ghostty','com.mitchellh.ghostty'],['WezTerm','com.github.wez.wezterm'],['Warp','dev.warp.Warp-Stable']])terminal.add(new Option(name,bundle));
 terminal.value=tree.terminal;terminal.onchange=()=>post('terminal',{text:terminal.value});
 aside.append(el('label','运行 herdr 的终端'),terminal,el('label','当前工作目录'),el('p',ctx.path||'首次启动 Codex 时选择'));
 row(button('选择目录',()=>{closeSide();post('directory')}));
 aside.append(el('label','键盘'),el('p','⌃⌥ B　快捷输入\n⌃⌥ ← / →　后退 / 前进\n⌃⌥ ↑　返回父节点\n⌥ 单击　只选中，不切换应用'));
 aside.lastChild.style.whiteSpace='pre-line';
 if(ctx.conflicts.length)aside.append(el('p','快捷键冲突　'+ctx.conflicts.join('、'),'warn'));
 aside.append(el('label','归档 · 点击恢复'));
 const items=tree.nodes.filter(n=>n.archived);
 if(!items.length)aside.append(el('p','暂无归档'));
 for(const n of items)aside.append(button(n.title,()=>{post('archive',{id:n.id});closeSide()},'item'));
}
function sessionList(){
 openSide('connect','关联已有会话');
 aside.append(el('p','先在终端启动 herdr。点击会话，把它关联到当前节点下。只在你主动创建书签时读取终端输出。'));
 if(!ctx.agents.length)aside.append(el('p',ctx.connected==='已连接'?'暂无活跃的 Agent':'等待连接 herdr…'));
 if(ctx.agents.length)row(button('按工作区关联全部',()=>{post('groupAll');closeSide()},'primary'));
 const groups=new Set(ctx.agents.map(a=>a.group));
 for(const group of groups){
   aside.append(el('label',group));
   for(const a of ctx.agents.filter(a=>a.group===group)){
     const b=button(a.name,()=>{post('bind',{text:a.pane});closeSide()},'item');
     b.append(el('small',a.pane+' · '+(states[a.status]||a.status)));aside.append(b)
   }
 }
 row(button('重新连接',()=>post('connect')))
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
 const prev=active,first=!tree;ctx=p;tree=p.tree;active=tree.history[tree.cursor];
 const next=JSON.stringify(tree.nodes.map(n=>[n.id,n.parent,n.collapsed,n.archived,n.title,n.status,n.finished]));
 const reset=first||tree.nodes.length<=2&&shape!==next||(!drag&&followFit&&layout.length!==arrange(tree.nodes).length);
 $('#connect').textContent='●  '+(p.connected==='已连接'?'herdr':'连接 herdr');$('#connect').className=p.connected==='已连接'?'on':'';
 if(next!==shape||active!==prev)draw(reset,active!==prev);
 if(first&&p.conflicts.length)toast('快捷键已被占用：'+p.conflicts.join('、')+'，也可用菜单栏快捷输入');
 shape=next;if(side==='connect'&&(previousConnection!==p.connected||previousAgents!==JSON.stringify(p.agents)))sessionList()
};
$('#connect').onclick=()=>{sessionList();post('connect')};
$('#settings').onclick=settings;$('#day').onclick=()=>post('journal');$('#create').onclick=()=>post('capture');$('#jump').onclick=jump;
$('#fish').onclick=()=>post('capture');
$('#sample').onclick=()=>post('sample');
$('#start').onsubmit=e=>{e.preventDefault();post('create',{id:'root',kind:'task',text:$('#goal').value});$('#goal').value=''};
document.querySelectorAll('[data-nav]').forEach(b=>b.onclick=()=>post(b.dataset.nav));
$('#fit').onclick=fit;$('#minus').onclick=()=>zoom(scale/1.16);$('#plus').onclick=()=>zoom(scale*1.16);$('#scale').onclick=()=>zoom(1);
main.onpointerdown=e=>{if(e.target!==main&&e.target!==$('#world'))return;closeSide();drag=[e.clientX-x,e.clientY-y];main.setPointerCapture(e.pointerId)};
main.onpointermove=e=>{if(drag){followFit=false;x=e.clientX-drag[0];y=e.clientY-drag[1];transform()}};
main.onpointerup=main.onpointercancel=()=>drag=null;
main.onwheel=e=>{if(e.target.closest('aside'))return;e.preventDefault();if(e.ctrlKey||e.metaKey)zoom(scale*Math.exp(-e.deltaY/130),e.clientX,e.clientY-main.offsetTop);else{followFit=false;x-=e.deltaX;y-=e.deltaY;transform()}};
function zen(){
 document.body.classList.toggle('zen');
 $('#zen').textContent=document.body.classList.contains('zen')?'退出 Zen':'Zen';
 fit()
}
$('#zen').onclick=zen;
window.onkeydown=e=>{
 if(!e.metaKey&&!e.ctrlKey&&!e.altKey&&e.key.toLowerCase()==='z'&&!e.target.closest('input,textarea,select'))zen();
 if(e.key==='Escape')closeSide();if(e.metaKey&&e.key==='f'){e.preventDefault();jump()}};
window.onresize=()=>{if(tree)fit()};
post('ready');
