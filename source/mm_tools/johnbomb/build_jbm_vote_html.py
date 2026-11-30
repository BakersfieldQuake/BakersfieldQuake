"""The John Bomb vote page: one self-contained HTML file. The three held-model sets run side by side on a level
screenshot at their true place on a 16:9 screen (press and hold a panel to light the wick, let go to throw), a frame
scrubber per clip, the world assets (the 32-view bomb, the sooty head, the can labels, the tornado texture), the
Superwave takes, in-game shots and the vote form (POSTs to /api/johnbomb-vote when served from the BAKOQUAKE site).

python3 build_jbm_vote_html.py [--out FILE] [--ingame DIR]
"""
import argparse
import base64
import glob
import io
import json
import os
import subprocess
import sys
import tempfile
import zipfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_jbm_view as bv  # noqa: E402

WORK = bv.WORK
LEVELSHOTS = os.path.join(bv.jk.GAME_DIR, "zz_levelshots.pk3")
BGS = [("start", "start"), ("bklan6", "Padre Hotel (bklan6)"), ("dm3", "dm3")]
PREVIEW_W = 480


def uri(mime, raw):
    return "data:%s;base64,%s" % (mime, base64.b64encode(raw).decode("ascii"))


def webp(im, q=78):
    b = io.BytesIO()
    im.save(b, "WEBP", quality=q, method=5, alpha_quality=85)
    return uri("image/webp", b.getvalue())


def jpeg(im, q=82):
    b = io.BytesIO()
    im.convert("RGB").save(b, "JPEG", quality=q, optimize=True)
    return uri("image/jpeg", b.getvalue())


def mp3(path):
    with tempfile.TemporaryDirectory() as td:
        out = os.path.join(td, "a.mp3")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-b:a", "80k", out], check=True)
        return uri("audio/mpeg", open(out, "rb").read())


def frame_uris(sid, n):
    out = []
    for i in range(n):
        im = Image.open(os.path.join(WORK, "preview", sid, "f%03d.png" % i)).convert("RGBA")
        im = im.resize((PREVIEW_W, round(im.height * PREVIEW_W / im.width)), Image.LANCZOS)
        out.append(webp(im))
    return out


TEMPLATE = r"""<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>John Bomb vote</title>
<style>
:root{--bg:#14110f;--fg:#efe7dc;--mut:#b4a898;--card:#221c18;--acc:#ff5fb7;--acc2:#ffd23f;--line:#3a3029}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}
header{padding:22px 16px 8px;max-width:1500px;margin:0 auto}h1{margin:0;font-size:28px}h1 b{color:var(--acc)}
.sub{color:var(--mut)}main{max-width:1500px;margin:0 auto;padding:0 16px 40px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(420px,1fr));gap:16px}
.panel{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:12px}
.panel h2{margin:0 0 4px;font-size:19px}.tag{display:inline-block;border-radius:6px;padding:0 7px;font-weight:700;margin-right:6px;color:#111}
.tA{background:#ffb347}.tB{background:var(--acc)}.tC{background:#6cb6ff}
canvas{width:100%;aspect-ratio:16/9;border-radius:6px;background:#000;display:block;touch-action:none;cursor:pointer}
.row{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin:8px 0}
button,select{background:#2f2721;color:var(--fg);border:1px solid #4a3e35;border-radius:6px;padding:5px 10px;font:inherit;cursor:pointer}
button.on{background:var(--acc);color:#111;border-color:var(--acc)}input[type=range]{flex:1;min-width:120px}
.clip{font-size:13px;color:var(--mut)}.clip b{color:var(--fg)}table{border-collapse:collapse;width:100%;font-size:13px}
td,th{border-bottom:1px solid var(--line);padding:4px 6px;text-align:left;vertical-align:top}
.views{display:grid;grid-template-columns:repeat(8,1fr);gap:4px}.views img{width:100%;background:#3a332d;border-radius:4px}
.flex{display:flex;gap:12px;flex-wrap:wrap}.flex img{max-height:220px;border-radius:6px;background:#3a332d}
.shots{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:8px}.shots img{width:100%;border-radius:6px}
form label{display:block;margin:4px 0}textarea{width:100%;min-height:70px;background:#1b1613;color:var(--fg);border:1px solid #4a3e35;border-radius:6px;font:inherit;padding:6px}
.big{font-size:17px}#vmsg{margin-left:10px;color:var(--acc2)}h3{margin:22px 0 6px}audio{width:100%;max-width:340px}
.hint{font-size:13px;color:var(--acc2)}
</style></head><body>
<header><h1>THE <b>JOHN BOMB</b>: pick the held animation</h1>
<p class="sub">Three complete sets built from your ten videos, shown where they sit on a 16:9 screen in game (the dark band is the HUD).
<span class="hint">Press and hold a panel to light the wick; let go to throw.</span> Background:
<select id="bgsel"></select> <button id="allplay">Play all demos</button> <button id="slow">Slow motion</button></p></header>
<main>
<div class="grid" id="sets"></div>
<h3>How it plays</h3>
<ul class="sub">
<li><b>Pickup:</b> John's head with a pink and a yellow can strapped to it, spinning on maps (two per deathmatch map, next to spawn points; 60 s respawn). Grab it and it is in your hand (fun-gun slot 9, impulse 69).</li>
<li><b>Hold fire:</b> the left hand lights the wick (the set's ignite clip). The fuse (4.2 s) starts when the wick catches. Let go: the throw clip, and the real head leaves the hand on the release frame. Hold too long and it drops at your feet.</li>
<li><b>Thrown:</b> it bounces and rolls (the 32 turntable views turn with the distance rolled). 0.95 s before the blast it rises, spins and sings one of the four Superwaves.</li>
<li><b>Phase 1:</b> a fiery blast (120), the head stays on the ground, sooty. 14 hairspray cans (18 in set B) fly off and ricochet with the CCC Laser Cannon's exact bounce code, but every can bounces 4 times before it bursts. A hit does 14 (21 after a bank shot) and slows you 1.6 s. Three BMX riders (Rob on the bike) circle the head; touch one and you are sucked toward the head. John's lines play.</li>
<li><b>Phase 2 (4.6 s in):</b> a wavy water tornado rises, pulls in everyone within 560 units who can see it and spins them round inside it (your view turns too) while the slow-motion Superwave plays.</li>
<li><b>Finale (9.8 s in):</b> a money explosion (bills and coins, 70 damage), and everyone is flung out.</li>
<li>The effect style follows the set: A orange fire, blue tornado, paper money; B pink hairspray fire, 18 cans, magenta-foam tornado; C deep-blue tornado, extra money.</li>
</ul>
<div class="panel"><h3 style="margin-top:0">Superwave takes</h3><div class="flex" id="sounds"></div></div>
<h3>World assets</h3>
<div class="panel"><p class="sub">The pickup and the thrown bomb: 32 views keyed from the turntable video (the game shows the view facing you).</p>
<div class="views" id="views"></div>
<div class="flex" style="margin-top:10px" id="world"></div></div>
<h3>In the game</h3><div class="shots" id="ingame"></div>
<h3>Clips and sources</h3><div id="notes"></div>
<h3>Vote</h3>
<div class="panel"><form id="vote">
<label class="big"><input type="radio" name="pick" value="A"> <span class="tag tA">A</span> Bomb Shell</label>
<label class="big"><input type="radio" name="pick" value="B"> <span class="tag tB">B</span> Hairspray Punk</label>
<label class="big"><input type="radio" name="pick" value="C"> <span class="tag tC">C</span> Full Take</label>
<label>Name <input name="name" style="background:#1b1613;color:var(--fg);border:1px solid #4a3e35;border-radius:6px;padding:4px"></label>
<label>Anything to change (mix clips from different sets, speed, size, effects)?<textarea name="notes"></textarea></label>
<button type="submit" class="big">Send vote</button><span id="vmsg"></span></form></div>
</main>
<script>
const D=/*__DATA__*/null;
const imgs={};let slow=1;const panels=[];
function img(src){const i=new Image();i.src=src;return i}
const bgs=D.bgs.map(b=>({name:b.name,img:img(b.uri)}));let bgi=0;
const sel=document.getElementById('bgsel');bgs.forEach((b,i)=>{const o=document.createElement('option');o.value=i;o.textContent=b.name;sel.appendChild(o)});
sel.onchange=()=>{bgi=+sel.value};
for(const sid of Object.keys(D.sets)){
 const S=D.sets[sid];S.im=S.frames.map(img);
 const C={};S.clips.forEach(c=>C[c.kind+(c.kind=='trick'?c.first:'')]=c);
 const tricks=S.clips.filter(c=>c.kind=='trick');
 const el=document.createElement('div');el.className='panel';
 el.innerHTML=`<h2><span class="tag t${sid}">${sid}</span>${S.title}</h2><p class="sub" style="margin:0 0 8px">${S.blurb}</p>
 <canvas width="960" height="540"></canvas><div class="row"><button class="demo on">Demo loop</button>
 <select class="clipsel"></select><input type="range" class="scrub" min="0" value="0"><span class="clip fi"></span></div>
 <div class="clip">${S.frames.length} frames &middot; lit ${(S.lit/S.ignfps).toFixed(2)} s after fire &middot; head leaves the hand ${(S.rel/S.thfps).toFixed(2)} s into the throw &middot; ~${S.vram} MB of textures in game</div>`;
 document.getElementById('sets').appendChild(el);
 const cv=el.querySelector('canvas'),cx=cv.getContext('2d'),cs=el.querySelector('.clipsel'),sc=el.querySelector('.scrub'),fi=el.querySelector('.fi'),db=el.querySelector('.demo');
 S.clips.forEach((c,k)=>{const o=document.createElement('option');o.value=k;o.textContent=`${c.name} (${c.count} f, ${c.fps} fps)`;cs.appendChild(o)});
 const P={sid,S,cv,cx,mode:'demo',t0:performance.now()/1000,state:'raise',st:0,trick:0,holding:false,manual:null};
 panels.push(P);
 db.onclick=()=>{P.mode='demo';P.manual=null;db.classList.add('on');P.state='raise';P.st=now()};
 const showClip=()=>{const c=S.clips[+cs.value];sc.max=c.count-1;P.mode='scrub';db.classList.remove('on');P.manual=c.first+(+sc.value);fi.textContent=`skin ${P.manual}: ${c.note||''}`};
 cs.onchange=()=>{sc.value=0;showClip()};sc.oninput=showClip;
 const down=e=>{e.preventDefault();P.mode='play';P.manual=null;db.classList.remove('on');P.holding=true;if(P.state!='ignite'&&P.state!='hold'){P.state='ignite';P.st=now()}};
 const up=()=>{if(!P.holding)return;P.holding=false;P.want=true};
 cv.addEventListener('pointerdown',down);window.addEventListener('pointerup',up);
}
function now(){return performance.now()/1000*slow}
function clip(S,kind){return S.clips.find(c=>c.kind==kind)}
function pp(c,t,back=1){const per=2*c.count-2;let k=Math.floor(t*c.fps)%Math.max(1,per);return k<c.count?k:per-k}
function frameOf(P){
 const S=P.S,t=now()-P.st;
 if(P.mode=='scrub')return P.manual;
 const go=(s)=>{P.state=s;P.st=now()};
 const once=(c)=>Math.min(c.count-1,Math.floor(t*c.fps));
 switch(P.state){
 case 'raise':{const c=clip(S,'raise');if(t>=c.count/c.fps){go('rest');return clip(S,'rest').first}return c.first+once(c)}
 case 'rest':{const c=clip(S,'rest');if(P.mode=='demo'&&t>2.2){const tr=S.clips.filter(x=>x.kind=='trick');P.tc=tr[P.trick++%tr.length];go('trick')}return c.first+pp(c,t)}
 case 'trick':{const c=P.tc;let len,idx;if(c.play=='pingpong'){const f=(c.count-1)/c.fps;len=f+(c.count-1)/(c.fps*c.back);idx=t<f?Math.floor(t*c.fps):c.count-1-Math.floor((t-f)*c.fps*c.back)}else{len=c.count/c.fps;idx=Math.floor(t*c.fps)}
  if(t>=len){go(P.mode=='demo'?'rest2':'rest');return clip(S,'rest').first}return c.first+Math.max(0,Math.min(c.count-1,idx))}
 case 'rest2':{const c=clip(S,'rest');if(t>1.3){go('ignite');P.want=false;P.demoHold=true}return c.first+pp(c,t)}
 case 'ignite':{const c=clip(S,'ignite');if(t>=c.count/c.fps){go('hold')}return c.first+once(c)}
 case 'hold':{const c=clip(S,'hold');if((P.mode=='demo'&&t>1.1)||(P.mode=='play'&&P.want&&!P.holding)){P.want=false;go('throw')}return c.first+pp(c,t)}
 case 'throw':{const c=clip(S,'throw');if(t>=c.count/c.fps+0.3){go('gone')}return c.first+once(c)}
 case 'gone':{if(t>0.7)go('raise');return -1}}
 return clip(S,'rest').first}
function draw(){
 for(const P of panels){const {cx,cv,S}=P;const W=cv.width,H=cv.height;const b=bgs[bgi].img;
  if(b.complete)cx.drawImage(b,0,0,W,H);else{cx.fillStyle='#333';cx.fillRect(0,0,W,H)}
  const f=frameOf(P);let dy=0;
  if(P.state=='throw'&&!S.im[f]){}
  if(f>=0){const im=S.im[f];const s=S.screen;if(im&&im.complete){
   let yo=0;if(P.state=='gone'){yo=0}
   cx.drawImage(im,s.x0/s.w*W,(s.y0)*H+yo,(s.x1-s.x0)/s.w*W,(s.y1-s.y0)*H)}}
  // HUD band and crosshair
  cx.fillStyle='rgba(0,0,0,.35)';cx.fillRect(W*.27,H*.885,W*.48,H*.095);cx.fillStyle='#ddd';cx.fillRect(W/2-1,H/2-6,2,12);cx.fillRect(W/2-6,H/2-1,12,2);
  cx.fillStyle='#fff';cx.font='bold 20px system-ui';cx.fillText(P.state=='gone'?'':P.state,12,26)}
 requestAnimationFrame(draw)}
requestAnimationFrame(draw);
document.getElementById('allplay').onclick=()=>panels.forEach(P=>{P.mode='demo';P.state='raise';P.st=now()});
document.getElementById('slow').onclick=e=>{slow=slow==1?0.25:1;e.target.classList.toggle('on',slow!=1);panels.forEach(P=>P.st=now())};
const snd=document.getElementById('sounds');D.sounds.forEach(s=>{const d=document.createElement('div');d.innerHTML=`<div><b>${s.name}</b> <span class="sub">${s.note}</span></div><audio controls preload="none" src="${s.uri}"></audio>`;snd.appendChild(d)});
const v=document.getElementById('views');D.world.views.forEach(u=>{const i=img(u);v.appendChild(i)});
const w=document.getElementById('world');D.world.other.forEach(o=>{const d=document.createElement('div');d.innerHTML=`<img src="${o.uri}"><div class="sub">${o.name}</div>`;w.appendChild(d)});
const ig=document.getElementById('ingame');if(D.ingame.length==0)ig.innerHTML='<p class="sub">(none yet)</p>';D.ingame.forEach(o=>{const d=document.createElement('div');d.innerHTML=`<img src="${o.uri}"><div class="sub">${o.name}</div>`;ig.appendChild(d)});
document.getElementById('notes').innerHTML=D.notes;
document.getElementById('vote').onsubmit=async e=>{e.preventDefault();const f=new FormData(e.target);const pick=f.get('pick');const m=document.getElementById('vmsg');
 if(!pick){m.textContent='Pick A, B or C first.';return}
 try{const r=await fetch('/api/johnbomb-vote',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({pick,name:f.get('name')||'',notes:f.get('notes')||''})});
  m.textContent=r.ok?'Thanks, vote sent!':'Could not send ('+r.status+'). Tell Claude your pick instead.'}catch(err){m.textContent='Could not reach the vote server. Tell Claude your pick: '+pick}};
</script></body></html>
"""


def notes_html(manifest):
    rows = []
    for sid, s in sorted(manifest["sets"].items()):
        for c in s["clips"]:
            rows.append("<tr><td><span class='tag t%s'>%s</span></td><td><b>%s</b></td><td>%d</td><td>%g</td><td>%s</td></tr>"
                        % (sid, sid, c["name"], c["count"], c["fps"], c.get("note", "")))
    return ("<div class='panel'><table><thead><tr><th>Set</th><th>Clip</th><th>Frames</th><th>fps</th><th>Made from</th>"
            "</tr></thead><tbody>%s</tbody></table><p class='sub'>Video names: g1/g2/g3 = the three Gemini clips; "
            "k0 = the Grok spray-light-throw take, k1 = can on the head, k2/k3/k4 = the three 736x400 Grok clips "
            "(registered onto k0's still), crowd = the lit bomb held over the tiny crowd, turn = the 360 turntable. "
            "Grok forearms are extended past the bottom and left of the video so the arms always run off the screen; "
            "Gemini and Grok frames that meet in one clip are scaled and colour-matched, with optical-flow glides or "
            "motion-blurred smears between them.</p></div>" % "".join(rows))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(WORK, "johnbomb_vote.html"))
    ap.add_argument("--ingame", default=os.path.join(WORK, "ingame_pick"))
    args = ap.parse_args()
    with open(os.path.join(WORK, "manifest.json")) as f:
        manifest = json.load(f)
    data = dict(sets={}, bgs=[], sounds=[], world=dict(views=[], other=[]), ingame=[])
    for sid, s in sorted(manifest["sets"].items()):
        c = {x["kind"]: x for x in s["clips"]}
        data["sets"][sid] = dict(title=s["title"], blurb=s["blurb"], screen=s["screen"], clips=s["clips"],
                                 frames=frame_uris(sid, s["frames"]), lit=c["ignite"]["lit"],
                                 ignfps=c["ignite"]["fps"], rel=c["throw"]["release"], thfps=c["throw"]["fps"],
                                 vram=round(s.get("cards", {}).get("vram_mb", 0)))
        print("set %s: %d frames" % (sid, s["frames"]), flush=True)
    with zipfile.ZipFile(LEVELSHOTS) as z:
        for name, label in BGS:
            im = Image.open(io.BytesIO(z.read("levelshots/%s.png" % name))).convert("RGB").resize((960, 540))
            data["bgs"].append(dict(name=label, uri=jpeg(im, 80)))
    snd = os.path.join(WORK, "game", "sound", "johnbomb")
    for name, note in [("superwave1", "clean (de-hissed, warmed)"), ("superwave2", "Wave: chorus + flanger + hall"),
                       ("superwave3", "Stutter: su-su-SUPERWAVE"), ("superwave4", "Deep: four semitones down, echoes"),
                       ("superwave_slow", "slow motion, inside the tornado")]:
        data["sounds"].append(dict(name=name, note=note, uri=mp3(os.path.join(snd, name + ".wav"))))
    sheet = Image.open(os.path.join(WORK, "preview_world", "jbm_bomb_views.png")).convert("RGBA")
    for k in range(32):
        tile = sheet.crop(((k % 8) * 256, (k // 8) * 256, (k % 8 + 1) * 256, (k // 8 + 1) * 256)).resize((128, 128))
        data["world"]["views"].append(webp(tile))
    for path, label in [(os.path.join(WORK, "preview_world", "jbm_head.png"), "the head left on the ground: clean / sooty"),
                        (os.path.join(WORK, "preview_world", "jbm_can_labels.png"), "the new can labels"),
                        (os.path.join(WORK, "game", "progs", "jbm_tornado_a.png"), "tornado water (set A)"),
                        (os.path.join(WORK, "game", "progs", "jbm_tornado_b.png"), "tornado water (set B)"),
                        (os.path.join(WORK, "game", "progs", "jbm_tornado_c.png"), "tornado water (set C)")]:
        if os.path.exists(path):
            data["world"]["other"].append(dict(name=label, uri=webp(Image.open(path).convert("RGBA"))))
    for p in sorted(glob.glob(os.path.join(args.ingame, "*.jpg"))):
        data["ingame"].append(dict(name=os.path.splitext(os.path.basename(p))[0].replace("_", " "),
                                   uri=jpeg(Image.open(p), 80)))
    data["notes"] = notes_html(manifest)
    html = TEMPLATE.replace("/*__DATA__*/null", json.dumps(data))
    with open(args.out, "w", encoding="utf-8") as f:
        f.write(html)
    print("wrote %s (%.1f MB)" % (args.out, os.path.getsize(args.out) / 1e6))


if __name__ == "__main__":
    main()
