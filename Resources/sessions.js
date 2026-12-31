'use strict';
function routePicker(initial='gui'){
 const route=el('div','','route-picker');
 const setRoute=key=>{
   draft.route=key;
   for(const b of route.querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.route===key))
 };
 route.append(el('span','打开方式'));
 for(const [key,label] of [['gui','Codex GUI'],['herdr','herdr']]){
   const b=button(label,()=>setRoute(key));b.dataset.route=key;route.append(b)
 }
 setRoute(initial);return route
}
// The list is local to the open composer. Only the selected reference is saved.
function sessionPicker(kind,n,target){
 const gui=kind==='codex';
 const box=el('div','','session-picker');
 const search=field('input',gui?'查找 Codex 会话':'查找 herdr 会话','',gui?'搜索标题、项目，或粘贴会话链接 / ID':'搜索项目、会话标题或面板编号');
 const list=el('div','','session-results');
 const choice=el('div','','chosen-session');
 box.append(search,list,choice);
 const value={value:(gui?n?.session:n?.targetID)||'',focus:()=>search.focus()};
 let entries=null,index=0,results=[];
 if(gui)box.append(routePicker(n?.openWith||draft.route));
 function liveRows(){
   return tree.nodes.filter(a=>a.kind==='session'&&(a.status!=='offline'||a.id===value.value)).map(a=>{
     const path=(a.path||'').split('/').filter(Boolean).pop();
     const project=ctx.agents.find(item=>item.pane===a.pane)?.group;
     return {id:a.id,name:a.title,folder:[project||path,a.pane,states[a.status]].filter(Boolean).join(' · ')}
   })
 }
 function select(row){
   value.value=row.id;draft.warning.textContent='';search.value='';index=0;render()
 }
 function render(){
   if(!gui)entries=liveRows();
   const query=search.value.trim().toLowerCase();
   choice.replaceChildren();
   const selected=entries?.find(a=>a.id===value.value);
   if(value.value){
     choice.append(el('span','✓ '+(selected?.name||value.value)),button('更换',()=>{value.value='';search.value='';render();search.focus()}));
   }
   choice.hidden=!value.value;
   list.hidden=search.hidden=!!value.value;
   if(value.value)return;
   results=(entries||[]).filter(a=>(a.name+' '+a.folder+' '+a.id).toLowerCase().includes(query));
   list.replaceChildren();
   if(!results.length){
     list.append(el('p',entries===null?'正在读取本机会话…':query?'没有匹配的会话':gui?'粘贴 Codex 会话链接或 ID':'暂无在线会话，等待 herdr 同步…'));
   }
   for(const [i,a] of results.slice(0,100).entries()){
     const b=button('',()=>select(a),'session-option');
     b.append(el('span',a.name),el('small',gui?[a.folder,a.id.slice(-6)].filter(Boolean).join(' · '):a.folder));
     b.title=a.name+' · '+a.folder;b.tabIndex=-1;
     b.classList.toggle('marked',i===index);list.append(b)
   }
 }
 function refresh(data){
   if(gui)entries=data;
   render()
 }
 draft.refresh=refresh;
 search.oninput=()=>{
   index=0;draft.warning.textContent='';
   const q=search.value.trim();
   if(gui&&/^(codex:\/\/threads\/)?[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(q)){
     select({id:q.slice(-36).toLowerCase()});return
   }
   render()
 };
 search.onkeydown=e=>{
   if(e.isComposing||e.keyCode===229)return;
   if(e.key==='Enter'){e.preventDefault();e.stopPropagation();if(results[index])select(results[index]);return}
   if(['ArrowDown','ArrowUp'].includes(e.key)){
     e.preventDefault();index=Math.max(0,Math.min(99,results.length-1,index+(e.key==='ArrowDown'?1:-1)));
     [...list.children].forEach((b,i)=>b.classList.toggle('marked',i===index));
     list.children[index]?.scrollIntoView({block:'nearest'})
   }
 };
 target.append(box);render();
 post(gui?'threads':'connect');
 return value
}
