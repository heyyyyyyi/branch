'use strict';
const $=s=>document.querySelector(s), q=$('#query');
const post=(action,args={})=>window.webkit.messageHandlers.branch.postMessage({action,...args});
const modes=[
 ['t','步骤','task','添加一个工作步骤'],
 ['s','会话','session','在新 herdr 标签启动 Codex，发送输入的任务'],
 ['r','调研','research','新建 Codex 调研会话，提示只读 · 仍使用当前目录'],
 ['i','想法','idea','留下一个稍后再看的想法'],
 ['n','笔记','note','记录判断或结论'],
 ['g','搜索','search','在 Chrome 打开网址或用 Google 搜索'],
 ['c','收藏','chrome','保存 Chrome 前台页的标题和网址 · 可选填名称'],
 ['f','文件','file','选择本地 HTML、PDF、文本或图片'],
 ['b','书签','bookmark','保存当前会话最近的终端输出，可能包含敏感内容'],
 ['j','跳转','jump','查找节点']
];
let data,mode=0,id='root',matches=[],index=0;
function draw(){
 if(!data)return;
 const all=data.tree.nodes,node=k=>all.find(n=>n.id===k);
 let n=node(id),path=[];
 while(n){path.unshift(n.title);n=node(n.parent)}
 $('#path').textContent=path.join('   /   ');
 $('nav').replaceChildren(...modes.map(([key,name],i)=>{
   const b=document.createElement('button');b.textContent=name;b.title='/'+key;
   if(i===mode)b.className='active';
   b.onclick=()=>{mode=i;index=0;if(q.value==='/')q.value='';draw();q.focus()};return b
 }));
 const [key,name,kind,tip]=modes[mode];
 $('#mode').textContent=name+' ﹀';
 $('nav').classList.toggle('expanded',q.value==='/');
 q.placeholder='/'+key+'　'+tip;
 $('#tip').textContent=tip;
 $('#hint').textContent=kind==='bookmark'?'快照可能含敏感输出，仅保存在本机':kind==='research'?'只读为提示词约定，未隔离目录':kind==='chrome'?'只在此时读取 Chrome 当前页':'Tab 切换　·　/ 查看指令　·　⇧ ↵ 后台添加';
 $('#go').textContent=(kind==='jump'?'跳转':kind==='session'||kind==='research'?'启动':'添加')+' ↵';
 if(kind==='jump'){
   matches=all.filter(n=>{let p=n;while(p){if(p.archived)return false;p=node(p.parent)}return (n.title+' '+n.body).toLowerCase().includes(q.value.toLowerCase())});
   index=Math.min(index,Math.max(0,matches.length-1));
   $('#tip').textContent=matches.length?(index+1)+' / '+matches.length+'　'+matches[index].title:'没有匹配的节点';
   $('#hint').textContent=$('#tip').textContent.slice(0,28)+'　↑ ↓'
 }
}
function submit(background){
 const kind=modes[mode][2],text=q.value.trim();
 if(text==='/')return;
 if(kind==='jump'){if(matches[index])post('open',{id:matches[index].id});return}
 if(!text&&!['chrome','file','bookmark'].includes(kind)){q.focus();return}
 post('create',{kind,id,text,background})
}
q.oninput=()=>{const m=q.value.match(/^\/([a-z])\s/);if(m){const i=modes.findIndex(a=>a[0]===m[1]);if(i>=0){mode=i;q.value=q.value.slice(3)}}index=0;draw()};
document.onkeydown=e=>{
 if(e.isComposing||e.keyCode===229)return;
 if(e.key==='Escape')post('hide');
 if(e.key==='Tab'){e.preventDefault();if(q.value==='/')q.value='';mode=(mode+(e.shiftKey?-1:1)+modes.length)%modes.length;index=0;draw();q.focus()}
 if(e.key==='Enter'){e.preventDefault();submit(e.shiftKey)}
 if(modes[mode][2]==='jump'&&['ArrowUp','ArrowDown'].includes(e.key)){e.preventDefault();index=Math.max(0,index+(e.key==='ArrowUp'?-1:1));draw()}
};
$('#mode').onclick=()=>{$('nav').classList.toggle('expanded')};
$('#go').onclick=e=>submit(e.shiftKey);$('#cancel').onclick=()=>post('hide');
window.receive=(event,p)=>{
 if(event==='state'){data=p;draw()}
 if(event==='open'){id=p.id;mode=0;index=0;q.value='';draw();q.focus()}
};
post('ready')
