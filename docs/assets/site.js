(function(){
var d=document,h=d.documentElement;h.classList.add("js");
function $(s,c){return(c||d).querySelector(s)}function $$(s,c){return[].slice.call((c||d).querySelectorAll(s))}
var RM=matchMedia("(prefers-reduced-motion:reduce)").matches;
var bar=$(".pbar"),rig=$(".rig"),sh=$("#showcase"),ring=$(".ring"),phs=$$(".ph"),caps=$$(".cap"),dots=$$(".dots i");
var tx=0,ty=0,cx=0,cy=0,rp=0,cur=-1,mx=innerWidth/2,my=innerHeight/3,px=0,py=0,sp=$(".spot"),pgs=$$(".oct .pg"),ho=$(".rig .oct");
// stagger + reveal
$$(".stg").forEach(function(p){$$(".rv",p).forEach(function(el,i){el.style.setProperty("--d",i*80+"ms")})});
if("IntersectionObserver"in window){var io=new IntersectionObserver(function(es){es.forEach(function(e){if(e.isIntersecting){e.target.classList.add("in");io.unobserve(e.target)}})},{threshold:.12});$$(".rv").forEach(function(el){io.observe(el)})}else $$(".rv").forEach(function(el){el.classList.add("in")});
addEventListener("pointermove",function(e){tx=e.clientX/innerWidth-.5;ty=e.clientY/innerHeight-.5;mx=e.clientX;my=e.clientY;if(sp&&e.pointerType==="mouse"){sp.style.opacity=1;sp.style.setProperty("--sx",mx+"px");sp.style.setProperty("--sy",my+"px")}},{passive:true});
function setCap(i){if(i===cur)return;cur=i;caps.forEach(function(c,k){c.classList.toggle("on",k===i)});dots.forEach(function(c,k){c.classList.toggle("on",k===i)})}
function frame(t){
 var y=scrollY,s=Math.min(1,y/innerHeight),k=innerWidth<860?.4:1;
 if(bar)bar.style.transform="scaleX("+(y/Math.max(1,h.scrollHeight-innerHeight))+")";
 if(rig&&!RM){cx+=(tx-cx)*.08;cy+=(ty-cy)*.08;
  rig.style.transform="rotateX("+(5-cy*12*k+s*10*k)+"deg) rotateY("+(-16*k+cx*22*k-s*30*k+Math.sin(t/1700)*3*k)+"deg) translateZ("+(-s*160*k)+"px)"}
 if(ring){var r=sh.getBoundingClientRect(),p=Math.max(0,Math.min(1,-r.top/(r.height-innerHeight)));rp+=(p-rp)*(RM?1:.1);
  var x=rp*3,f=Math.floor(x),e=Math.min(1,Math.max(0,(x-f-.2)/.6));e=e*e*(3-2*e);var rot=-(f+e)*90;ring.style.setProperty("--rot",rot+"deg");
  phs.forEach(function(el,i){var a=(((i*90+rot)%360)+540)%360-180;el.style.opacity=(.22+.78*Math.max(0,Math.cos(a*Math.PI/180))).toFixed(3)});
  setCap(Math.round(rp*3))}
 if(ho&&pgs.length&&!RM){var b=ho.getBoundingClientRect(),dx=mx-(b.left+b.width/2),dy=my-(b.top+b.height*.45),dist=Math.hypot(dx,dy)||1,m=Math.min(1,dist/320)*18;px+=(dx/dist*m-px)*.14;py+=(dy/dist*m-py)*.14;pgs.forEach(function(g){g.style.transform="translate("+px.toFixed(2)+"px,"+py.toFixed(2)+"px)"})}
 if(!RM)requestAnimationFrame(frame)}
requestAnimationFrame(frame);if(RM)addEventListener("scroll",function(){requestAnimationFrame(frame)},{passive:true});
// tilt tiles
$$(".tile,.dl").forEach(function(el){var o=el.querySelector(".oct");
 el.addEventListener("pointermove",function(e){if(RM)return;var b=el.getBoundingClientRect(),x=(e.clientX-b.left)/b.width,y=(e.clientY-b.top)/b.height;
  el.style.setProperty("--mx",x*100+"%");el.style.setProperty("--my",y*100+"%");
  el.style.transform="rotateX("+(.5-y)*10+"deg) rotateY("+(x-.5)*12+"deg)";if(o)o.style.transform="translate("+(x-.5)*18+"px,"+(y-.5)*14+"px) rotate("+(x-.5)*8+"deg)"});
 el.addEventListener("pointerleave",function(){el.style.transform="";if(o)o.style.transform=""})});
// tabs
$$(".tabs button").forEach(function(b){b.addEventListener("click",function(){$$(".tabs button").forEach(function(x){x.setAttribute("aria-selected",x===b)});$$(".tpanel div").forEach(function(p){p.hidden=p.id!==b.getAttribute("aria-controls")})})});
// steps + spy
var tl=$(".tl"),secs=$$("main section[id]"),links=$$("[data-p]");
function onscroll(){
 if(tl){var r=tl.getBoundingClientRect(),f=Math.max(0,Math.min(1,(innerHeight*.65-r.top)/r.height));tl.style.setProperty("--f",f);$$("li",tl).forEach(function(li){li.classList.toggle("on",li.offsetTop/tl.offsetHeight<f+.02)})}
 var a="";secs.forEach(function(s){if(s.getBoundingClientRect().top<innerHeight*.5)a=s.id});
 links.forEach(function(l){var on=l.getAttribute("data-p")===a;l.classList.toggle("on",on);if(on)l.setAttribute("aria-current","true");else l.removeAttribute("aria-current")})}
addEventListener("scroll",onscroll,{passive:true});onscroll();
// releases
var R="https://api.github.com/repos/shreyagarwal72/gitswift/releases";
function g(u,f){try{fetch(u).then(function(r){return r.ok?r.json():Promise.reject()}).then(f).catch(function(){})}catch(e){}}
var v=$("#ver");if(v)g(R+"/latest",function(x){var a=x.assets||[],apk=a.filter(function(y){return/\.apk$/.test(y.name)})[0],s=a.filter(function(y){return/\.sha256$/.test(y.name)})[0];
 if(apk)$$("a.apk").forEach(function(l){l.href=apk.browser_download_url});if(s)$("#sha").href=s.browser_download_url;v.textContent="Latest version: "+x.tag_name;$$(".vtag").forEach(function(t){t.textContent=x.tag_name+" is out"})});
var c=$("#rel");if(c)g(R+"?per_page=10",function(x){if(!x.length)return;c.innerHTML="";x.forEach(function(r){var e=d.createElement("div");e.className="release";var h3=d.createElement("h3"),l=d.createElement("a");l.href=r.html_url;l.textContent=r.name||r.tag_name;h3.appendChild(l);var p=d.createElement("pre");p.textContent=r.body||"";e.appendChild(h3);e.appendChild(p);c.appendChild(e)})});
})();
