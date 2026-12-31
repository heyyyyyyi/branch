'use strict';
let draft=null;
const types=[
 ['task','步骤','◇'],['shortcut','herdr','>_'],['codex','Codex','C'],['chrome','Chrome','◎'],['notion','Notion','N'],
 ['vscode','VS Code','〈〉'],['file','本地文件','▧']
];
function field(tag,name,value,placeholder=''){
 const input=el(tag);input.setAttribute('aria-label',name);input.placeholder=placeholder;
 input.value=value||'';input.autocomplete='off';
 return input;
}
function parentOptions(menu,selected,exclude){
 for(const n of tree.nodes) {
   if(!visible(n)||chain(n.id).some(a=>a.id===exclude)||isExample(n))continue;
   menu.add(new Option(n.title,n.id))
 }
 menu.value=selected;
 if(!menu.value)menu.value='root'
}
function composer(parent=active,editing=null,initial='task'){
 cancelLink();closeSide();
 const panel=$('#composer');
 panel.hidden=false;panel.replaceChildren();
 const n=editing?node(editing):null;
 const current=n?.kind||initial;
 const title=field('input','卡片标题',n?.title,'输入标题');
 const body=field('textarea','备注',n?.body,'备注（可选）');body.rows=2;
 const group=field('select','上级卡片');parentOptions(group,parent,editing);
 const heading=el('div','','composer-heading');
 heading.append(el('strong',editing?'编辑卡片':'添加卡片'),button('×',closeComposer,'close'));
 panel.append(heading);
 const choices=el('div','','choices'),target=el('div','','target'),warning=el('div','','error');
 const action=button(editing?'保存':'添加',save,'primary');
 const footer=el('div','','composer-foot');
 const attach=el('div','','attach');
 attach.append(el('span','关联到'),group);
 footer.append(attach,action);
 draft={kind:current,editing:editing||'',title,body,group,target,warning,tab:n?.tab||''};
 if(!editing)panel.append(choices);
 panel.append(title,target,body,warning,footer);
 function chooseType(kind) {
   draft.kind=kind;warning.textContent='';target.replaceChildren();
   if(!editing)draft.tab='';
   for(const b of choices.children)b.setAttribute('aria-pressed',String(b.dataset.kind===kind));
   title.placeholder=['task','note','idea'].includes(kind)?'给这一步起个名字':'卡片标题（可选）';
   let value;
   if(['chrome','search','notion'].includes(kind)){
     value=field('input','页面链接',n?.link,kind==='notion'?'粘贴 Notion 页面链接':'粘贴网页地址 https://…');
     value.oninput=()=>{draft.tab='';warning.textContent=''};
     target.append(value);
     if(kind==='chrome')target.append(button('当前标签页',()=>post('pick',{text:'tab'}),'pick'));
   }else if(['vscode','file'].includes(kind)){
     let path=kind==='file'&&n?.link?decodeURIComponent(new URL(n.link).pathname):n?.path;
     if(!path&&kind==='vscode')path=chain(group.value).reverse().find(a=>a.project)?.path;
     value=field('input','文件路径',path,kind==='vscode'?'选择项目目录或文件':'选择 HTML、PDF 或图片');
     target.append(value,button('选择…',()=>post('pick',{text:kind}),'pick'))
   }else if(kind==='shortcut'||kind==='codex'){
     value=sessionPicker(kind,n,target)
   }
   draft.value=value;
   (value||title).focus();
 }
 function save(){
   if(!draft)return;
   const {kind,value,tab}=draft;
   warning.textContent='';
   post('card',{kind,editing:draft.editing,parent:group.value,name:title.value,body:body.value,value:value?.value||'',route:draft.route||'',tab})
 }
 for(const [kind,name,symbol] of types){
   const dest=kind==='shortcut'?'terminal':kind;
   const b=button('',()=>chooseType(kind),'choice '+dest);
   b.dataset.kind=kind;b.append(icon(dest,symbol),el('span',name));choices.append(b)
 }
 panel.onkeydown=e=>{
   if(e.isComposing||e.keyCode===229||e.key!=='Enter')return;
   if(e.target.tagName==='INPUT'||e.metaKey){e.preventDefault();save()}
 };
 chooseType(current)
}
function closeComposer(){draft=null;$('#composer').hidden=true;$('#composer').replaceChildren()}
function editor(id){
 const n=node(id);if(!n)return;
 if(['notion','chrome','search','vscode','file','shortcut','codex'].includes(n.kind))composer(n.parent,id);
 else detail(id)
}
function cardEvent(event,p){
 if(event==='threads'){
   if(draft?.kind==='codex')draft.refresh(p.entries);
   return true
 }
 if(event==='invalid'){if(draft)draft.warning.textContent=p.text;else toast(p.text);return true}
 if(event==='picked'){
   if(!draft?.value)return true;
   if(p.value.startsWith('file:')&&draft.kind==='chrome'){
     draft.warning.textContent='这是本地页面，请用「本地文件」选择。';return true
   }
   draft.value.value=p.value;draft.tab=p.tab||'';
   if(!draft.title.value)draft.title.value=p.name;
   draft.warning.textContent='';draft.title.focus();return true
 }
 if(event==='saved'){closeComposer();center(p.id);return true}
 if(event==='removed'){
   closeSide();lastRemoved=p.id;
   toast('已移除「'+p.name+'」',5500);
   const undo=button('撤销',()=>undoRemoval(p.id),'undo');
   $('#toast').append(undo);return true
 }
 return false
}
let lastRemoved='';
function undoRemoval(id){
 if(!id||!node(id)?.archived)return;
 lastRemoved='';$('#toast').hidden=true;post('restore',{id});
}
