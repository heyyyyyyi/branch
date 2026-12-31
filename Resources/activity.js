'use strict';
// Only a session's first visible card contributes to totals. A Codex card
// is preferred to an automatically mirrored terminal tab for navigation.
const states={
  starting:'启动中', working:'运行中', blocked:'等你确认', done:'待查看',
  completed:'已完成', idle:'空闲', failed:'失败', interrupted:'已中断',
  offline:'离线', disconnected:'未连接', error:'启动失败', stale:'待核实', unknown:'未知'
};
const activityOrder=['blocked','failed','error','done','working','starting','stale','unknown','interrupted','idle','completed','disconnected','offline'];
function activityGroup(state){
  if(['blocked','failed','error','done'].includes(state))return 'attention';
  if(['starting','working'].includes(state))return 'running';
  return 'other'
}
function activityRows(nodes,info){
  const groups=new Map();
  for(const n of nodes){
    const signal=info[n.id];
    if(!signal?.key||!['codex','session'].includes(n.kind))continue;
    const item=groups.get(signal.key);
    if(!item)groups.set(signal.key,{n,...signal});
    else{
      if(n.kind==='codex'&&item.n.kind!=='codex')item.n=n;
      if(activityOrder.indexOf(signal.state)<activityOrder.indexOf(item.state)){
        item.state=signal.state;item.source=signal.source
      }
    }
  }
  return [...groups.values()].sort((a,b)=>activityOrder.indexOf(a.state)-activityOrder.indexOf(b.state))
}
function activitySummary(list){
  return {all:list.length,running:list.filter(a=>activityGroup(a.state)==='running').length,
    attention:list.filter(a=>activityGroup(a.state)==='attention').length}
}
function activityHint(signal){
  if(signal.state==='stale')return 'Codex 上一轮超过 15 分钟没有活动记录，运行状态有待核实';
  if(signal.state==='unknown')return '暂时无法读取 '+signal.source+' 的会话状态';
  if(signal.state==='disconnected')return 'herdr 未连接，正在自动重试';
  return signal.source+' · '+(states[signal.state]||states.unknown)
}
function statusBadge(signal){
  const state=Object.hasOwn(states,signal.state)?signal.state:'unknown';
  const badge=el('span',states[state],'status '+state);
  badge.title=activityHint(signal);return badge
}

let activityFilter='all',activityView=null,peekID='',activitySignature='';
function previewCard(id=''){
  peekID=id;
  const route=new Set(id?chain(id).map(n=>n.id):[]);
  // A hidden descendant previews its nearest visible ancestor. Only a click expands it.
  const target=layout.filter(p=>route.has(p.n.id)).at(-1);
  for(const p of layout)p.element?.classList.toggle('preview',p===target);
  for(const edge of $('#edges').children)edge.classList.toggle('preview',route.has(edge.dataset.child));
  const key=ctx?.activity?.[id]?.key;
  for(const row of aside.querySelectorAll('.agent-line'))row.classList.toggle('preview',!!key&&row.dataset.key===key)
}
function watchCard(element,id){
  element.onpointerenter=()=>{if(!moving&&!linkFrom)previewCard(id)};
  element.onpointerleave=()=>{if(peekID===id)previewCard()}
}
function leaveActivity(){
  previewCard();
  aside.classList.remove('activity');
  $('#connect').setAttribute('aria-expanded','false');
  if(activityView){
    if(activityView.followFit)fit();
    else{
      ({x,y,scale,followFit}=activityView);transform()
    }
  }
  activityView=null;activitySignature=''
}
function sessionList(){
  if(side==='connect'){closeSide();return}
  openSide('connect','会话状态');
  activityFilter='all';
  activityView={x,y,scale,followFit};
  $('#connect').setAttribute('aria-expanded','true');
  aside.classList.add('activity');
  const tabs=el('div','','agent-tabs');
  for(const [key,name] of [['all','全部'],['running','运行中'],['attention','待处理']]){
    const tab=button(name,()=>{activityFilter=key;updateActivity(true)});
    tab.dataset.filter=key;tab.dataset.label=name;tabs.append(tab)
  }
  const footer=el('div','','agent-footer');
  footer.append(el('span'),button('刷新',()=>post('connect')));
  aside.append(tabs,el('div','','agent-list'),footer);
  fit();updateActivity(true);post('connect')
}
function updateActivity(force=false){
  const signals=ctx.activity||{};
  const entries=activityRows(tree.nodes,signals);
  const counts=activitySummary(entries);
  const top=$('#connect');
  const parts=['会话 '+counts.all];
  if(counts.running)parts.push(counts.running+' 运行中');
  if(counts.attention)parts.push(counts.attention+' 待处理');
  top.textContent=parts.join('  ·  ');
  top.classList.toggle('attention',!!counts.attention);
  top.classList.toggle('running',!!counts.running);
  top.title='当前画布的 Agent 会话 · herdr '+ctx.connected;
  if(side!=='connect')return;
  const signature=JSON.stringify([ctx.connected,entries.map(a=>[a.n.id,a.n.title,a.n.openWith,a.n.pane,a.key,a.state,a.source,
    chain(a.n.id).map(n=>[n.title,n.collapsed])])]);
  if(!force&&signature===activitySignature)return;
  activitySignature=signature;
  const list=aside.querySelector('.agent-list'),scroll=list.scrollTop;
  for(const b of aside.querySelectorAll('.agent-tabs button')){
    b.textContent=b.dataset.label+' '+counts[b.dataset.filter];
    b.setAttribute('aria-pressed',String(activityFilter===b.dataset.filter))
  }
  list.replaceChildren();
  for(const a of entries){
    if(activityFilter!=='all'&&activityGroup(a.state)!==activityFilter)continue;
    const n=a.n, row=el('div','','agent-line');
    row.dataset.key=a.key;
    const path=chain(n.id).slice(1,-1),folded=path.some(p=>p.collapsed);
    const route=n.kind==='codex'&&n.openWith!=='herdr'?'Codex GUI':'herdr';
    const locate=button('',()=>{
      closeSide();post('select',{id:n.id});center(n.id)
    },'agent-locate');
    const line=el('span','','agent-title');
    line.append(el('strong',n.title),statusBadge(a));
    const meta=[route,path.at(-1)?.title,folded?'已折叠':''].filter(Boolean).join(' · ');
    locate.append(line,el('small',meta));
    locate.title='定位到卡片 · '+chain(n.id).map(p=>p.title).join(' / ');
    const open=button('↗',()=>{closeSide();post('open',{id:n.id})},'agent-open');
    open.title='打开 '+n.title;open.setAttribute('aria-label',open.title);
    row.append(locate,open);watchCard(row,n.id);
    row.onfocusin=()=>previewCard(n.id);
    row.onfocusout=()=>{if(peekID===n.id)previewCard()};
    list.append(row)
  }
  if(!list.children.length){
    list.append(el('p',!counts.all?'添加一张 Codex 会话卡片，或在 herdr 中启动 Agent。':
      activityFilter==='running'?'目前没有运行中的会话。':'目前没有需要处理的会话。','agent-empty'))
  }
  aside.querySelector('.agent-footer span').textContent='每 3 秒更新 · herdr '+ctx.connected;
  list.scrollTop=force?0:scroll;
  const hovered=list.querySelector('.agent-line:hover');
  if(hovered)hovered.onpointerenter();else if(!main.querySelector('.node:hover'))previewCard()
}
if(typeof module!=='undefined')module.exports={activityRows,activitySummary,activityGroup,activityHint};
