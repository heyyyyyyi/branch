'use strict';
// Exercise the real capture keyboard handlers without a live board or session.
const assert = require('node:assert/strict');
const messages = [];
function element(){
  return {
    children:[],value:'',style:{},classList:{toggle(){}},
    focus(){},setAttribute(){},removeAttribute(){},scrollIntoView(){},
    replaceChildren(){this.children=[]},append(el){this.children.push(el)}
  }
}
const elements = new Map();
global.document={
  createElement:element,
  querySelector(s){if(!elements.has(s))elements.set(s,element());return elements.get(s)}
};
global.window={webkit:{messageHandlers:{branch:{postMessage:m=>messages.push(m)}}}};
require('../Resources/capture.js');
const q=document.querySelector('#query');
const type=value=>{q.value=value;q.oninput({})};
const press=(key,options={})=>document.onkeydown({key,shiftKey:false,preventDefault(){},...options});
const last=()=>messages.at(-1);
const submits=()=>messages.filter(m=>m.action==='newProjectSession');
const projects=[
  {id:'offline',name:'离线',root:'/missing',available:false},
  {id:'tools',name:'工具',root:'/one',available:true},
  {id:'tools',name:'工具',root:'/two',available:true}
];
window.receive('open',{id:'parent',maxRows:8});
type('/p 回归检查');
press('Enter',{isComposing:true});
assert.equal(q.value,'回归检查');
press('Enter');
assert.equal(last().action,'projects');
window.receive('projects',{rows:projects});
press('Enter',{repeat:true});
assert.equal(submits().length,0);
press('Escape');
assert.equal(q.value,'回归检查');
press('Enter');
window.receive('projects',{rows:projects});
type('工具');
press('ArrowDown');
press('Tab');
press('Enter',{shiftKey:true});
const first=last();
assert.deepEqual(first,{
  action:'newProjectSession',token:first.token,parent:'parent',name:'回归检查',
  project:'tools',root:'/two',route:'herdr',background:true
});
press('Enter');
assert.equal(submits().length,1);
window.receive('creationFailed',{token:first.token,text:'请重新选择'});
type('/one');
press('Tab');
press('Enter');
assert.equal(last().root,'/one');
assert.equal(last().route,'gui');
assert.equal(last().background,false);
window.receive('created',{token:last().token,id:'card'});
assert.equal(last().action,'hide');
assert.equal(messages.some(m=>m.action==='create'),false);
console.log('Named session keyboard tests passed');
