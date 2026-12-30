// Runs the extension's own GML in Node: enough of GameMaker's functions for scripts/GMMotionMatching, nothing more.
const fs=require('fs');
function conv(s){
  s=s.replace(/^#macro (\w+) (.*)$/gm,'var $1 = $2;');
  s=s.replace(/\$"((?:[^"\\]|\\.)*)"/g,(m,t)=>'`'+t.replace(/\{/g,'${')+'`');
  s=s.replace(/(\w+)\[# ([^,\]]+), ([^\]]+)\] = ([^;]+);/g,'ds_grid_set($1, $2, $3, $4);').replace(/\[@ ?/g,'[').replace(/\[\$ /g,'[').replace(/\bmod\b/g,'%').replace(/\bself\b/g,'this');
  s=s.replace(/catch \(_e\)/g,'catch (_e)').replace(/\brepeat \(([^)]*)\)/g,'for(let __r=0;__r<($1);__r++)');
  // constructors
  let out='',i=0; const re=/function (\w+)\(([^)]*)\) constructor\s*\{/g; let m;
  while((m=re.exec(s))){ out+=s.slice(i,m.index); let d=1,j=re.lastIndex; while(d){const c=s[j]; if(c=='"'){j++;while(s[j]!='"'){if(s[j]=='\\')j++;j++}} else if(c=='/'&&s[j+1]=='/'){while(s[j]!='\n')j++} else if(c=='{')d++; else if(c=='}')d--; j++}
    let b=s.slice(re.lastIndex,j-1);
    const F=new Set(); let depth=0; for(const l of b.split('\n')){ const c=l.replace(/"(?:[^"\\]|\\.)*"|`[^`]*`/g,'').replace(/\/\/.*/,''); if(depth==0){ let q=/^\s*static (\w+) =/.exec(c)||/^\s*(\w+) = /.exec(c); if(q)F.add(q[1]); for(const w of c.matchAll(/;\s*(\w+) = /g))F.add(w[1]);} for(const ch of c){if(ch=='{')depth++;if(ch=='}')depth--} }
    F.delete('var');
    b=b.replace(/static (\w+) = function/g,'$1 = function');
    let r='',tk=/"(?:[^"\\]|\\.)*"|`[^`]*`|\/\/.*|[A-Za-z_]\w*|\.\s*[A-Za-z_]\w*|\s+|./g,all=b.match(tk);
    for(let k=0;k<all.length;k++){const w=all[k]; if(w[0]=='`'){r+=w.replace(/\$\{(\w+)/g,(x,y)=>F.has(y)?'${self.'+y:x);continue} if(F.has(w)){let n=k+1;while(/^\s+$/.test(all[n]||''))n++; let p=k-1;while(/^\s+$/.test(all[p]||''))p--; if(all[n]==':'&&(all[p]=='{'||all[p]==',')){r+=w;continue} r+='self.'+w} else r+=w}
    b=r;
    out+=`function ${m[1]}(${m[2]}) { this.__type='${m[1]}'; const self=this; ${b} }`; i=j; re.lastIndex=j; }
  out+=s.slice(i);
  out=out.replace(/static (_\w+ = [^;]*;)/g,'var $1');
  return out;
}
const G=globalThis; const R=Math.PI/180;
Object.assign(G,{infinity:Infinity,buffer_s16:'i16',buffer_u16:'u16',buffer_f32:'f32',buffer_u32:'u32',buffer_u8:'u8',buffer_string:'str',buffer_text:'text',buffer_grow:1,buffer_fixed:0,buffer_seek_start:0,
 sqrt:Math.sqrt,sin:Math.sin,cos:Math.cos,exp:Math.exp,arctan2:Math.atan2,floor:Math.floor,ceil:Math.ceil,abs:Math.abs,sign:Math.sign,sqr:x=>x*x,round:x=>{const f=Math.floor(x),d=x-f;return d<.5?f:d>.5?f+1:(f%2?f+1:f)},
 min:Math.min,max:Math.max,clamp:(x,a,b)=>x<a?a:x>b?b:x,lerp:(a,b,t)=>a+(b-a)*t,degtorad:x=>x*R,dcos:x=>Math.cos(x*R),dsin:x=>-0+Math.sin(x*R),darctan2:(y,x)=>Math.atan2(y,x)/R,point_distance:(a,b,c,d)=>Math.hypot(c-a,d-b),point_distance_3d:(a,b,c,d,e,f)=>Math.hypot(d-a,e-b,f-c),
 array_create:(n,v=0)=>new Array(n).fill(v),array_length:a=>a.length,array_push:(a,...v)=>a.push(...v),array_pop:a=>a.pop(),array_copy:(d,i,s,j,n)=>{for(let k=0;k<n;k++)d[i+k]=s[j+k]},array_get_index:(a,v)=>a.indexOf(v),array_sort:(a)=>a.sort((x,y)=>x-y),
 is_array:Array.isArray,struct_get_names:Object.keys,is_struct:x=>x!==null&&typeof x=='object'&&!Array.isArray(x),is_string:x=>typeof x=='string',is_numeric:x=>typeof x=='number'||typeof x=='boolean',is_nan:Number.isNaN,is_infinity:x=>Math.abs(x)==Infinity,is_instanceof:(x,t)=>x instanceof t,
 string:x=>String(x),real:x=>{const v=Number(x);if(Number.isNaN(v)||x==='')throw 1;return v},string_lower:s=>s.toLowerCase(),string_pos:(a,s)=>s.indexOf(a)+1,string_length:s=>s.length,string_copy:(s,i,n)=>s.substr(i-1,n),string_delete:(s,i,n)=>s.slice(0,i-1)+s.slice(i-1+n),string_replace:(s,a,b)=>s.replace(a,b),
 string_split_ext:(s,d,r)=>s.split(new RegExp('['+d.map(x=>x.replace(/\\/g,'\\\\')).join('')+']')).filter(x=>!r||x!==''),
 file_exists:f=>fs.existsSync(f),filename_name:f=>f.split(/[\\/]/).pop(),filename_change_ext:(f,e)=>f.replace(/\.[^.]*$/,e),matrix_build_identity:()=>[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]});
const B=[];const Z={i16:2,u16:2,f32:4,u32:4,u8:1};const rd={i16:(v,o)=>v.readInt16LE(o),u16:(v,o)=>v.readUInt16LE(o),f32:(v,o)=>v.readFloatLE(o),u32:(v,o)=>v.readUInt32LE(o),u8:(v,o)=>v.readUInt8(o)},wr={i16:(v,o,x)=>v.writeInt16LE(x,o),u16:(v,o,x)=>v.writeUInt16LE(x,o),f32:(v,o,x)=>v.writeFloatLE(x,o),u32:(v,o,x)=>v.writeUInt32LE(x>>>0,o),u8:(v,o,x)=>v.writeUInt8(x&255,o)};
const D=[],row=(g,x1,y1,x2,f)=>{for(let x=x1;x<=x2;x++)f(y1*g.w+x,x-x1)};
Object.assign(G,{ds_grid_create:(w,h)=>D.push({w,h,a:new Float64Array(w*h)})-1,ds_grid_destroy:i=>{D[i]=null},ds_grid_clear:(i,v)=>D[i].a.fill(v),ds_grid_set:(i,x,y,v)=>{D[i].a[y*D[i].w+x]=v},ds_grid_get:(i,x,y)=>D[i].a[y*D[i].w+x],
ds_grid_set_grid_region:(d,s,x1,y1,x2,y2,x,y)=>row(D[s],x1,y1,x2,(k,n)=>D[d].a[y*D[d].w+x+n]=D[s].a[k]),ds_grid_add_grid_region:(d,s,x1,y1,x2,y2,x,y)=>row(D[s],x1,y1,x2,(k,n)=>D[d].a[y*D[d].w+x+n]+=D[s].a[k]),ds_grid_multiply_grid_region:(d,s,x1,y1,x2,y2,x,y)=>row(D[s],x1,y1,x2,(k,n)=>D[d].a[y*D[d].w+x+n]*=D[s].a[k]),
ds_grid_multiply_region:(d,x1,y1,x2,y2,v)=>row(D[d],x1,y1,x2,k=>D[d].a[k]*=v),ds_grid_get_min:(d,x1,y1,x2)=>{let m=Infinity;row(D[d],x1,y1,x2,k=>{m=Math.min(m,D[d].a[k])});return m},ds_grid_value_x:(d,x1,y1,x2,y2,v)=>{for(let x=x1;x<=x2;x++)if(Math.abs(D[d].a[y1*D[d].w+x]-v)<1e-5)return x;return -1}});
Object.assign(G,{buffer_create:(n)=>B.push({b:Buffer.alloc(n),p:0})-1,buffer_exists:i=>!!B[i],buffer_delete:i=>{B[i]=null},buffer_load:f=>B.push({b:fs.readFileSync(f),p:0})-1,buffer_save:(i,f)=>fs.writeFileSync(f,B[i].b.slice(0,B[i].p)),buffer_get_size:i=>B[i].b.length,buffer_tell:i=>B[i].p,buffer_seek:(i,a,p)=>{B[i].p=p},
 buffer_peek:(i,o,t)=>rd[t](B[i].b,o),buffer_poke:(i,o,t,v)=>wr[t](B[i].b,o,v),buffer_copy:(s,o,n,d,p)=>B[s].b.copy(B[d].b,p,o,o+n),
 buffer_read:(i,t)=>{const x=B[i];if(t=='text'){const r=x.b.slice(x.p).toString();x.p=x.b.length;return r}if(t=='str'){let e=x.b.indexOf(0,x.p);const r=x.b.slice(x.p,e).toString();x.p=e+1;return r}const v=rd[t](x.b,x.p);x.p+=Z[t];return v},
 buffer_write:(i,t,v)=>{const x=B[i];const n=t=='str'?Buffer.byteLength(v)+1:Z[t];if(x.p+n>x.b.length){const c=Buffer.alloc(Math.max(x.b.length*2,x.p+n));x.b.copy(c);x.b=c}if(t=='str'){x.b.write(v,x.p);x.b[x.p+n-1]=0}else wr[t](x.b,x.p,v);x.p+=n}});
G.global={};
exports.load=(f)=>{const js=conv(fs.readFileSync(f,'utf8'));(0,eval)(js)};
