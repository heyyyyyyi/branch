'use strict';
let moving=null,linkFrom='',pendingState=null,ignoreClick=false;
const glyphPaths={
 edit:'M4 16L16 4Q17 3 18 4L20 6Q21 7 20 8L8 20L3 21Z M14 6L18 10',
 add:'M12 4V20M4 12H20',
 link:'M10 14L14 10 M8 10L6 10L4 12A5 5 0 0 0 11 19L14 16 M10 8L13 5A5 5 0 0 1 20 12L17 15',
 remove:'M4 6H20 M9 6V3H15V6 M6 6L7 21H17L18 6 M10 10V17 M14 10V17'
};
function tool(action,label,fn){
 const b=button('',fn,action);b.title=label;b.setAttribute('aria-label',label);
 const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
 svg.setAttribute('viewBox','0 0 24 24');
 const path=document.createElementNS(svg.namespaceURI,'path');path.setAttribute('d',glyphPaths[action]);
 svg.append(path);b.append(svg);return b
}
function removeCard(id){
 if(id==='root')return;
 closeSide();closeComposer();cancelLink();post('remove',{id})
}
function toolsFor(n){
 const tools=el('div','','node-tools');
 tools.append(tool('add','添加子卡片',()=>composer(n.id)),tool('edit','编辑卡片',()=>editor(n.id)));
 if(n.id!=='root')tools.append(tool('link','关联另一张卡片',()=>startLink(n.id)),tool('remove','删除卡片，保留子卡片',()=>removeCard(n.id)));
 return tools;
}
function hint(text){
 const bar=$('#hintBar');bar.textContent=text;bar.hidden=!text
}
function cancelLink(){
 linkFrom='';main.classList.remove('linking');hint('');
 document.querySelectorAll('.link-source').forEach(b=>b.classList.remove('link-source'))
}
function startLink(id){
 if(linkFrom===id){cancelLink();return}
 closeSide();closeComposer();cancelLink();linkFrom=id;
 main.classList.add('linking');
 for(const b of $('#leaves').children)b.classList.toggle('link-source',b.dataset.id===id);
 hint('点另一张卡片关联，再点已有关系可解除 · Esc 取消')
}
function activateCard(n,event) {
 if(ignoreClick)return;
 if(linkFrom){
   if(n.id!==linkFrom)post('link',{id:linkFrom,text:n.id});
   cancelLink();return
 }
 closeSide();closeComposer();post(event.altKey?'select':'open',{id:n.id})
}
function renderEdges(){
 const edges=$('#edges'),route=chain(active);
 edges.replaceChildren();
 const byId=new Map(layout.map(p=>[p.n.id,p]));
 function line(a,b,cross=false){
   const path=document.createElementNS('http://www.w3.org/2000/svg','path');
   path.setAttribute('d',edgeCurve(a,b,cross));
   if(!cross)path.dataset.child=b.n.id;
   const onRoute=route.some(n=>n.id===b.n.id);
   path.setAttribute('fill','none');path.setAttribute('stroke',cross?'#7e78ac':onRoute?'#343a43':'#ced3d9');
   path.setAttribute('stroke-width',cross?'1.6':onRoute?'1.7':'1.3');
   if(cross||['idea','note','bookmark'].includes(b.n.kind))path.setAttribute('stroke-dasharray',cross?'5 4':'4 4');
   edges.append(path)
 }
 for(const p of layout){
   if(p.parent)line(p.parent,p);
   for(const target of p.n.links||[])if(byId.has(target))line(p,byId.get(target),true)
 }
}
function startDrag(e,p,body){
 if(e.button!==0||e.altKey||linkFrom||moving)return;
 const {clientX,clientY}=e;
 // Polling can replace the data objects without repainting the same layout.
 const group=branchMembers(layout,p.n.id).map(q=>({q,x:q.x,y:q.y}));
 moving={p,body,clientX,clientY,group,id:e.pointerId,started:false,viewX:x,viewY:y};
 body.setPointerCapture(e.pointerId)
}
function moveDrag(e){
 const m=moving;if(!m||e.pointerId!==m.id)return;
 const dx=e.clientX-m.clientX,dy=e.clientY-m.clientY;
 if(!m.started&&Math.hypot(dx,dy)<6)return;
 e.preventDefault();m.started=true;followFit=false;
 if(m.p.n.id==='root'){x=m.viewX+dx;y=m.viewY+dy;transform();return}
 main.classList.add('moving');
 for(const {q,x,y} of m.group) {
   q.x=x+dx/scale;q.y=y+dy/scale;
   q.element.classList.add('carried');
   q.element.style.left=q.x+'px';q.element.style.top=q.y+'px';
 }
 const px=(e.clientX-x)/scale,py=(e.clientY-main.offsetTop-y)/scale;
 m.over=layout.find(q=>!m.group.some(g=>g.q===q)&&px>=q.x&&px<=q.x+q.w&&py>=q.y&&py<=q.y+68);
 for(const q of layout)q.element.classList.toggle('drop-target',q===m.over);
 hint(m.over?'移到「'+m.over.n.title+'」下面':'拖到空白处自由摆放 · 拖到另一张卡片上改变上级');
 renderEdges()
}
function endDrag(cancel=false){
 const m=moving;if(!m)return;
 moving=null;
 if(m.started){
   ignoreClick=true;setTimeout(()=>ignoreClick=false,0);
   main.classList.remove('moving');hint('');
   for(const q of layout)q.element.classList.remove('drop-target','carried');
   if(cancel){x=m.viewX;y=m.viewY;transform();draw(false,false)}
   else if(m.p.n.id!=='root'){
     const id=m.p.n.id;
     if(m.over){
       draw(false,false);
       if(m.over.n.id!==m.p.n.parent)post('move',{id,text:m.over.n.id})
     }else{
       const points={};
       for(const {q} of m.group)points[q.n.id]=[Math.round(q.x),Math.round(q.y)];
       post('position',{id,points})
     }
   }
 }
 if(pendingState){const state=pendingState;pendingState=null;setTimeout(()=>{if(ctx!==state.base)return;window.receive('state',state.payload)},0)}
}
function initCanvas(){
 main.addEventListener('pointermove',moveDrag);
 main.addEventListener('pointerup',e=>{if(moving){moveDrag(e);endDrag()}});
 main.addEventListener('pointercancel',()=>endDrag(true));
 window.addEventListener('blur',()=>endDrag(true));
 $('#addCard').onclick=()=>draft?closeComposer():composer();
 $('#arrange').onclick=()=>post('arrange',{id:'root'});
 main.ondblclick=e=>{if(e.target===main||e.target===$('#world'))composer()};
}
