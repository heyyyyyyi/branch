'use strict';
const assert=require('node:assert/strict');
const {activityRows,activitySummary,activityHint}=require('../Resources/activity.js');
const cards=[
  {id:'a',kind:'session'},{id:'b',kind:'codex'},{id:'c',kind:'shortcut'},
  {id:'d',kind:'codex'},{id:'e',kind:'session'},{id:'f',kind:'codex'},
  {id:'g',kind:'codex'},{id:'h',kind:'task'}
];
const status={
  a:{key:'1',state:'working',source:'herdr'},b:{key:'1',state:'working',source:'herdr'},
  c:{key:'1',state:'working',source:'herdr'},d:{key:'2',state:'completed',source:'Codex'},
  e:{key:'3',state:'blocked',source:'herdr'},f:{key:'4',state:'done',source:'Codex'}
};
const list=activityRows(cards,status);
assert.deepEqual(list.map(r=>r.n.id),['e','f','b','d']);
assert.deepEqual(activitySummary(list),{all:4,attention:2,running:1});
assert.deepEqual(activitySummary(activityRows(cards,{})),{all:0,attention:0,running:0});
assert.match(activityHint({state:'stale'}),/15 分钟/);
console.log('Agent list grouping, deduplication, priority and counters passed');

// Hover runs entirely inside the web view. No post(), select() or app
// activation bridge is supplied to this fixture.
const vm=require('node:vm'),fs=require('node:fs');
function element(child){
  return {dataset:{child},classList:{toggle(name,active){this[name]=active}}}
}
const root=element(),folder=element(),leaf=element(),edge=element('folder'),other=element('other');
const row=element();
row.dataset.key='1';
const path=[{id:'root'},{id:'folder'},{id:'b'}];
const ctx={
  layout:[{n:path[0],element:root},{n:path[1],element:folder},{n:path[2],element:leaf}],
  ctx:{activity:status},moving:null,linkFrom:'',chain:()=>path,
  $:()=>({children:[edge,other]}),aside:{querySelectorAll:()=>[row]}
};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync('Resources/activity.js','utf8'),ctx);
ctx.watchCard(row,'b');
row.onpointerenter();
assert.ok(row.classList.preview && leaf.classList.preview && edge.classList.preview);
assert.ok(!other.classList.preview && !folder.classList.preview);
row.onpointerleave();
assert.ok(!leaf.classList.preview && !row.classList.preview && !edge.classList.preview);
ctx.watchCard(leaf,'b');
leaf.onpointerenter();
assert.ok(row.classList.preview);
leaf.onpointerleave();
ctx.layout.pop();
row.onpointerenter();
assert.ok(folder.classList.preview);
row.onpointerleave();
assert.ok(!folder.classList.preview);
console.log('Agent hover, path highlighting and folded branches passed');
