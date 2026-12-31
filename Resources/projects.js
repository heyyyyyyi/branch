'use strict';
function projectPicker(target){
 const box=el('div','','session-picker project-picker');
 const search=field('input','查找 Codex 项目','','搜索项目名或工作目录');
 const options=el('div','','session-results');
 const chosen=el('div','','chosen-session');
 const value={project:null,focus:()=>search.focus()};
 let projects=null,error='',rows=[],index=0;
 function choose(project){
   if(!project?.available)return;
   value.project=project;draft.warning.textContent='';
   render();draft.title.focus()
 }
 function render(){
   const selected=value.project;
   chosen.replaceChildren();
   chosen.hidden=!selected;search.hidden=options.hidden=!!selected;
   if(selected){
     const label=el('div','','project-name');
     label.append(el('strong',selected.name),el('small',selected.root));
     label.title=selected.root;
     chosen.append(label,button('更换',()=>{value.project=null;search.value='';index=0;render();search.focus()}));
     return
   }
   const q=search.value.trim().toLowerCase();
   rows=(projects||[]).filter(row=>(row.name+' '+row.root).toLowerCase().includes(q));
   options.replaceChildren();
   if(!rows.length){
     options.append(el('p',error||(projects===null?'正在读取 Codex 项目…':q?'没有匹配的项目':'请先在 Codex 添加本地项目。')));
     if(projects!==null&&!q)options.append(button('重新读取',()=>{projects=null;error='';render();post('projects')},'pick'));
     return
   }
   for(const [i,row] of rows.entries()){
     const b=button('',()=>choose(row),'session-option');
     const folder=el('small');
     folder.append(el('bdi',row.available?row.root:'目录不可用'));
     b.append(el('span',row.name),folder);
     b.title=row.root;b.disabled=!row.available;
     b.setAttribute('aria-label',row.name+' · '+row.root);
     b.classList.toggle('marked',index===i);options.append(b)
   }
 }
 search.oninput=()=>{index=0;render()};
 search.onkeydown=e=>{
   if(e.keyCode===229||e.isComposing)return;
   if(e.key==='Enter'){e.preventDefault();e.stopPropagation();choose(rows[index]);return}
   if(['ArrowDown','ArrowUp'].includes(e.key)){
     e.preventDefault();index=Math.max(0,Math.min(rows.length-1,index+(e.key==='ArrowDown'?1:-1)));
     [...options.children].forEach((b,i)=>b.classList.toggle('marked',i===index));
     options.children[index]?.scrollIntoView({block:'nearest'})
   }
 };
 draft.refreshProjects=p=>{projects=p.rows;error=p.error||'';render()};
 box.append(search,options,chosen,routePicker(draft.route));
 target.append(box);render();post('projects');
 return value
}
function setCreating(busy){
 const panel=$('#composer');
 panel.classList.toggle('creating',busy);
 panel.querySelectorAll('button,input,textarea,select').forEach(control=>{
   if(busy){if(!control.disabled){control.dataset.lock='yes';control.disabled=true}}
   else if(control.dataset.lock){control.disabled=false;delete control.dataset.lock}
 });
 draft.action.textContent=busy?'创建中…':'创建并打开'
}
function createNamedSession(){
 const {title,group,value,body,route,warning}=draft;
 if(draft.token)return;
 if(!value.project){warning.textContent='请选择一个 Codex 项目。';value.focus();return}
 if(!title.value.trim()){warning.textContent='请输入会话名称。';title.focus();return}
 draft.token='map-'+Date.now();
 setCreating(true);
 post('newProjectSession',{token:draft.token,parent:group.value,name:title.value.trim(),body:body.value,
   project:value.project.id,root:value.project.root,route})
}
