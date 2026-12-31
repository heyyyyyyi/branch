'use strict';
// Coordinates are in canvas units. Manual placement takes precedence over automatic rows.
function arrangeCards(nodes, hiddenId) {
  const children=new Map(), result=[];
  for(const n of nodes){
    if(n.archived || n.id===hiddenId)continue;
    if(!children.has(n.parent))children.set(n.parent,[]);
    children.get(n.parent).push(n);
  }
  let row=0;
  function visit(n,level,parent){
    const kids=children.get(n.id)||[];
    const p={n,x:parent?parent.x+parent.w+76:0,w:level===0?166:level===1?258:330,y:0,parent,total:kids.length};
    result.push(p);
    if(kids.length&&!n.collapsed){
      const positions=kids.map(k=>visit(k,level+1,p));
      p.y=(positions[0]+positions.at(-1))/2;
    }else p.y=row++*88;
    return p.y;
  }
  visit(nodes.find(n=>n.id==='root'),0,null);
  const fixed=p=>Number.isFinite(p.n.posX)&&Number.isFinite(p.n.posY);
  const placed=[];
  for(const p of result) {
    p.baseX=p.x;p.baseY=p.y;
    if(fixed(p)){p.x=p.n.posX;p.y=p.n.posY;placed.push(p)}
  }
  for(const p of result) {
    if(fixed(p))continue;
    if(p.parent) {
      p.x+=p.parent.x-p.parent.baseX;
      p.y+=p.parent.y-p.parent.baseY;
    }
    const base=p.y;
    for(let step=1; placed.some(r=>r.x<p.x+p.w+12 && r.x+r.w+12>p.x && Math.abs(p.y-r.y)<82);step++){
      p.y=base+Math.ceil(step/2)*(step%2?88:-88);
    }
    placed.push(p);
  }
  return result;
}
function edgeCurve(a,b,cross=false) {
  if(cross || (a.x+a.w>b.x && b.x+b.w>a.x)) {
    const sign=a.y<=b.y?1:-1;
    const x1=a.x+a.w/2,x2=b.x+b.w/2,y1=a.y+34+34*sign,y2=b.y+34-34*sign;
    if(Math.abs(x1-x2)<70 && Math.abs(y1-y2)>52){
      const right=Math.max(a.x+a.w,b.x+b.w),bulge=right+60;
      return 'M'+(a.x+a.w)+' '+(a.y+34)+' C'+bulge+' '+(a.y+34)+' '+bulge+' '+(b.y+34)+' '+(b.x+b.w)+' '+(b.y+34);
    }
    if(Math.abs(a.y-b.y)>76)return 'M'+x1+' '+y1+' C'+x1+' '+(y1+y2)/2+' '+x2+' '+(y1+y2)/2+' '+x2+' '+y2;
  }
  const left=a.x<=b.x?a:b,right=left===a?b:a;
  const x1=left.x+left.w,x2=right.x,y1=left.y+34,y2=right.y+34,mid=(x1+x2)/2;
  return 'M'+x1+' '+y1+' C'+mid+' '+y1+' '+mid+' '+y2+' '+x2+' '+y2;
}
function branchMembers(layout,id){
 return layout.filter(item=>{
   for(let p=item;p;p=p.parent)if(p.n.id===id)return true;
   return false
 })
}
if(typeof module!=='undefined')module.exports={arrangeCards,edgeCurve,branchMembers};
