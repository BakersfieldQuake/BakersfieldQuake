/* ==========================================================================
   BAKOQUAKE — Streaming Multi-Viewport WebGL2 3D & 360° Sprite Gallery
   Combines all-assets lazy-streamed .bin.gz models with featured 16-angle
   turnaround sprites, plus Fullscreen 3D Studio + Lightbox.
   ========================================================================== */
(function () {
  'use strict';

  const $ = (id) => document.getElementById(id);

  function escHtml(s) {
    return String(s == null ? '' : s)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  // ==================== PICTURE LIGHTBOX ====================
  let lbItems = [];
  let lbIdx = 0;

  function initLightbox() {
    const wraps = Array.from(document.querySelectorAll('.shot-img-wrap'));
    lbItems = [];
    wraps.forEach((w) => {
      const img = w.querySelector('img');
      if (!img) return;
      const card = w.closest('.shot-card');
      const capEl = card ? card.querySelector('.shot-cap') : null;
      const idx = lbItems.length;
      lbItems.push({
        src: img.getAttribute('src'),
        title: img.getAttribute('alt') || (capEl ? capEl.textContent.trim() : 'BAKOQUAKE'),
      });
      w.addEventListener('click', () => openLightbox(idx));
    });

    const modal = $('lightbox-modal');
    if (!modal) return;
    modal.addEventListener('click', (e) => {
      if (e.target === modal) closeLightbox();
    });
    if ($('lb-close')) $('lb-close').addEventListener('click', closeLightbox);
    if ($('lb-prev')) $('lb-prev').addEventListener('click', () => stepLightbox(-1));
    if ($('lb-next')) $('lb-next').addEventListener('click', () => stepLightbox(+1));
  }

  function openLightbox(idx) {
    if (!lbItems.length) return;
    lbIdx = ((idx % lbItems.length) + lbItems.length) % lbItems.length;
    const item = lbItems[lbIdx];
    const modal = $('lightbox-modal');
    if ($('lb-img')) $('lb-img').src = item.src;
    if ($('lb-caption')) $('lb-caption').textContent = item.title;
    if ($('lb-counter')) $('lb-counter').textContent = `${lbIdx + 1} / ${lbItems.length}`;
    if (modal) modal.classList.add('open');
  }

  function stepLightbox(delta) { openLightbox(lbIdx + delta); }
  function closeLightbox() {
    const modal = $('lightbox-modal');
    if (modal) modal.classList.remove('open');
  }

  // ==================== 4 CURATED 3D GALLERIES (54 ASSETS) ====================
  const GALLERIES = [
    {
      id: 'newguns',
      title: 'New & Fun Guns',
      sub: 'John Bomb, Cyrax Net, Foreloco, Pocket Kyle, Dookie Bazooka, Jar o\' Green Guys & NetSend Sentry.',
    },
    {
      id: 'arsenal',
      title: 'Heavy Weapons & Classics',
      sub: 'Signature BakersfieldQuake weapons, viewmodels, and 16-angle chasers.',
    },
    {
      id: 'vehicles',
      title: 'Vehicles, Karts & Tanks',
      sub: 'Driveable vans, Go-Karts, Bangkok Tuk-Tuks, school buses, and boss tanks.',
    },
    {
      id: 'characters',
      title: 'Characters, Parachutes & Hats',
      sub: 'Winged John Bird, sky parachutes, jetpacks, collectible hats, and arena landmarks.',
    },
  ];

  const CURATED = [
    // ---- 1. New & Fun Guns (18) ----
    { id: 'progs__v_johnbomb_c_md3', cat: 'newguns', title: 'John Bomb (Held)', pill: 'Pickup · 2D', desc: 'Hold fire to light the wick, let go to unleash a tornado storm.' },
    { id: 'progs__jbm_can_md3', cat: 'newguns', title: 'John Bomb Can', pill: 'Pickup · MD3', desc: '25 John Bomb pickups across Downtown — pink & yellow skins.' },
    { id: 'progs__jbm_tornado_md3', cat: 'newguns', title: 'John Bomb Tornado', pill: 'Vortex · MD3', zoom: 1.12, desc: '16-frame water tornado vortex that launches rivals sky-high.' },
    { id: 'progs__v_cyrax_md3', cat: 'newguns', title: 'Cyrax Net Launcher', pill: 'Key L · 2D', desc: 'Hold fire 1.1s to launch an energy net, click to Bonk Launch.' },
    { id: 'progs__cyrax_net_md3', cat: 'newguns', title: 'Cyrax Energy Net', pill: 'Key L · MD3', desc: '8-frame flying capture net that reels enemies or Milky grenades in.' },
    { id: 'progs__cyrax_wrap_md3', cat: 'newguns', title: 'Cyrax Trap Wrap', pill: 'Key L · MD3', desc: '8-frame energy cage wrapping netted players.' },
    { id: 'progs__v_foreloco_md3', cat: 'newguns', title: 'Foreloco (Held)', pill: 'Fun · MD3', desc: '40-frame 3D Four Loko viewmodel with drink & pour animations.' },
    { id: 'progs__foreloco_can_md3', cat: 'newguns', title: 'Foreloco Can', pill: 'Fun · MD3', desc: 'Throwable Four Loko can projectile & pickup.' },
    { id: 'progs__foreloco_bedpan_md3', cat: 'newguns', title: 'Foreloco Bedpan', pill: 'Fun · MD3', desc: '3D bouncy bedpan launch prop.' },
    { id: 'progs__kyle_torpedo_md3', cat: 'newguns', title: 'Pocket Kyle Torpedo', pill: 'Key Z · MD3', desc: 'Lock on (2x vs Winged John) and yeet the homing Kyle torpedo.' },
    { id: 'progs__v_kyle_md3', cat: 'newguns', title: 'Pocket Kyle (Held)', pill: 'Key Z · 2D', desc: 'First-person Pocket Kyle wind-up viewmodel.' },
    { id: 'progs__v_dookie_md3', cat: 'newguns', title: 'Dookie Bazooka MK-IV', pill: 'Key U · 2D', desc: 'Hold fire for a swirling vortex windup and wall poop splatters.' },
    { id: 'progs__dookie_wall_md3', cat: 'newguns', title: 'Dookie Wall Splatter', pill: 'Key U · MD3', desc: '3D splatter left behind on Bakersfield walls.' },
    { id: 'progs__v_greenjar_md3', cat: 'newguns', title: 'Jar o\' Green Guys', pill: 'Key I · 2D', desc: 'Shake the jar to unleash 12 wheel-driving mini green guys.' },
    { id: 'progs__greenguy_mini_spr32', cat: 'newguns', title: 'Mini Green Guy', pill: 'Key I · 360°', desc: '360° wheel-driving green guy that orbits enemies 3 laps before lunging.' },
    { id: 'progs__netsend_sentry_turret_md3', cat: 'newguns', title: 'NetSend Sentry Turret', pill: 'Key B/N · MD3', desc: 'Deployable 24-frame floppy-disk sentry turret with 5 skins.' },
    { id: 'progs__babes_folder_plus_md3', cat: 'newguns', title: 'Babes Folder', pill: 'Pickup · MD3', desc: 'Floating Babes Folder bonus prop spawned alongside John Bomb.' },
    { id: 'progs__jb_spraying_can_md3', cat: 'newguns', title: 'AquaNet Hairspray', pill: 'Key P · MD3', desc: '12-frame flaming hairspray can with 4 color skins.' },

    // ---- 2. Heavy Weapons & Classics (12) ----
    { id: 'progs__v_wewcannon_md3', cat: 'arsenal', title: 'WEW Cannon', pill: 'Key G · MD3', desc: 'Hold fire to bend the barrel 58° and launch Wheelman.' },
    { id: 'progs__megaman_md3', cat: 'arsenal', title: 'Mega Man', pill: 'Key 9 · MD3', desc: 'Autonomous boat-motor headcrab. Turns into a Blue Shell when trailing.' },
    { id: 'progs__v_mm_cannon_md3', cat: 'arsenal', title: 'Mega-Man Cannon', pill: 'Key 9 · MD3', desc: 'Shoulder-mounted Mega Man launcher viewmodel.' },
    { id: 'progs__v_m4_md3', cat: 'arsenal', title: 'M4A1 Rifle', pill: 'Key C/0 · MD3', desc: 'Stand-alone CS 1.6 automatic rifle with reload animations.' },
    { id: 'progs__v_hammer_mdl', cat: 'arsenal', title: 'Bonk Warhammer', pill: 'Key 1 · MDL', zoom: 1.28, desc: 'Hold fire to charge tiered swings and air-dash smashes.' },
    { id: 'progs__v_googun_md3', cat: 'arsenal', title: 'Bio-Foam Goo Gun', pill: 'Key 2 · MD3', desc: 'Launches glowing sticky bio-foam blobs.' },
    { id: 'progs__v_netsend_md3', cat: 'arsenal', title: 'NetSend Floppy Gun', pill: 'Key B/N · MD3', desc: 'Flicks LOL.BAT 3.5" floppy disks across the arena.' },
    { id: 'progs__netsend_pc_md3', cat: 'arsenal', title: 'NetSend Retro PC', pill: 'Key B/N · MD3', desc: 'Summoned CRT sentry desktop with 7 cycling screen skins.' },
    { id: 'progs__ltg_v3d_md3', cat: 'arsenal', title: 'Hacker Laptop Gun', pill: 'Key 4 · MD3', desc: '3D deployable laptop gun with guided ear-head fire.' },
    { id: 'pinklady_spr', cat: 'arsenal', title: 'Pink Lady', pill: 'Key 5 · 360°', desc: 'Singing chaser that hunts targets and splashes milk.' },
    { id: 'pickle_diva', cat: 'arsenal', title: 'Pickle Surprise', pill: 'Key X · 360°', desc: 'Screaming 16-angle pickle trap with 4 skins.' },
    { id: 'progs__v_robdob_mdl', cat: 'arsenal', title: 'Rob Dob Trap', pill: 'Key F · MDL', desc: 'Held floating head trap viewmodel.' },

    // ---- 3. Vehicles, Karts & Tanks (12) ----
    { id: 'progs__gokart_1_md3', cat: 'vehicles', title: 'Bakersfield Go-Kart #1', pill: 'Kart · MD3', desc: 'High-speed kart with Spin Bump, streak shields, and boost pads.' },
    { id: 'progs__gokart_4_md3', cat: 'vehicles', title: 'Bakersfield Go-Kart #4', pill: 'Kart · MD3', desc: 'Custom go-kart variant with animated driver & exhaust.' },
    { id: 'progs__gokart_shell_md3', cat: 'vehicles', title: 'Go-Kart Blue Shell', pill: 'Kart · MD3', desc: '16-frame spinning kart shell weapon projectile.' },
    { id: 'progs__triple_wheeled_md3', cat: 'vehicles', title: 'Triple-Wheeled Rider', pill: 'Ride · MD3', desc: '16-frame animated three-wheeled street rider.' },
    { id: 'progs__pink_supercar_md3', cat: 'vehicles', title: 'V12 Supercar', pill: 'Key H · MD3', desc: 'Rideable exotic cruiser parked on Bakersfield streets.' },
    { id: 'progs__veh_van_md3', cat: 'vehicles', title: 'Ram ProMaster Van', pill: 'Key H · MD3', desc: 'Driveable 6-player walk-in cargo van with clean & burned skins.' },
    { id: 'progs__veh_tuktuk_md3', cat: 'vehicles', title: 'Soi Cowboy Tuk-Tuk', pill: 'Key H · MD3', desc: 'Three-wheeled Bangkok street cruiser with mounted fire.' },
    { id: 'progs__veh_schoolbus_md3', cat: 'vehicles', title: 'Bakersfield School Bus', pill: 'Key H · MD3', desc: 'Heavy yellow school bus ready to plow through downtown.' },
    { id: 'progs__veh_gtcar_md3', cat: 'vehicles', title: 'GT Sports Muscle Car', pill: 'Key H · MD3', desc: 'Driveable street muscle car with clean & burned skins.' },
    { id: 'progs__fox__get_bus_md3', cat: 'vehicles', title: 'GET Downtown Bus', pill: 'Prop · MD3', desc: 'Golden Empire Transit city bus parked outside Fox Theater.' },
    { id: 'progs__mm_tank_v4_md3', cat: 'vehicles', title: 'Mega Man Tank', pill: 'Boss · MD3', desc: 'Armored Mega Man tank with recoil cannon and burned skin.' },
    { id: 'progs__skyveh_v3_md3', cat: 'vehicles', title: 'Sky-Chariot Autogyro', pill: 'Sky · MD3', desc: 'Airborne podracer autogyro soaring above the map.' },

    // ---- 4. Characters, Parachutes & Hats (12) ----
    { id: 'progs__john_bird_head_md3', cat: 'characters', title: 'Winged John Bird', pill: 'Key P · MD3', desc: 'Fly across maps with Shift swoop boost and breezy-hair skins.' },
    { id: 'progs__rocket_rider_md3', cat: 'characters', title: 'Rocket Rider', pill: 'Sky · MD3', desc: '8-clip airborne rocket flyer tearing across the skyline.' },
    { id: 'progs__parachute_md3', cat: 'characters', title: 'Sky Parachute', pill: 'Drop · MD3', zoom: 0.95, desc: '33-frame Downtown Bakersfield sky-spawn parachute.' },
    { id: 'progs__parachute_kart_md3', cat: 'characters', title: 'Sky-Kart Parachute', pill: 'Drop · MD3', zoom: 0.95, desc: '33-frame aerial parachute dropping a live Go-Kart onto the street.' },
    { id: 'progs__jetpack_md3', cat: 'characters', title: 'Twin-Turbine Jetpack', pill: 'Key J · MD3', desc: 'Found next to yellow armor — hover, climb, and dogfight.' },
    { id: 'progs__paycheck_rider_hd_spr32', cat: 'characters', title: 'Paycheck Rider HD', pill: '360° · SPR32', desc: '384-frame 8-direction HD sprite of Paycheck Rider.' },
    { id: 'progs__wheelman_dance_spr32', cat: 'characters', title: 'Survivor Wheelman', pill: '360° · SPR32', desc: 'Post-explosion survivor with 8 crazy 360° dance animations.' },
    { id: 'progs__firstplace_balloon_md3', cat: 'characters', title: 'First-Place Balloon', pill: 'Leader · MD3', desc: 'Floating marker balloon hovering above the #1 leader.' },
    { id: 'progs__hat_wizard_md3', cat: 'characters', title: 'Wizard Hat', pill: 'Hat · MD3', desc: 'Equippable Wizard Hat from the Bakersfield hats pack.' },
    { id: 'progs__hat_megaman_md3', cat: 'characters', title: 'Mega Man Hat', pill: 'Hat · MD3', desc: 'Wearable miniature Mega Man contraption helmet.' },
    { id: 'progs__hat_afro_md3', cat: 'characters', title: 'Afro Hat', pill: 'Hat · MD3', desc: 'Equippable Afro Hat cosmetic wearable.' },
    { id: 'progs__gw_horse_md3', cat: 'characters', title: 'Golden West Horse', pill: 'Prop · MD3', zoom: 1.15, desc: 'Rearing bronze statue from the Golden West Casino.' },
  ];

  // ==================== MATRIX & GZIP HELPERS ====================
  function mat4Identity(o) { o.fill(0); o[0] = o[5] = o[10] = o[15] = 1; return o; }

  function mat4Persp(o, fovy, aspect, near, far) {
    const f = 1.0 / Math.tan(fovy * 0.5);
    const nf = 1.0 / (near - far);
    o.fill(0);
    o[0] = f / Math.max(0.2, aspect);
    o[5] = f;
    o[10] = (far + near) * nf;
    o[11] = -1;
    o[14] = 2 * far * near * nf;
    return o;
  }

  function mat4LookAt(o, eye, tgt, up) {
    let zx = eye[0] - tgt[0], zy = eye[1] - tgt[1], zz = eye[2] - tgt[2];
    let zl = Math.hypot(zx, zy, zz) || 1;
    zx /= zl; zy /= zl; zz /= zl;
    let xx = up[1] * zz - up[2] * zy;
    let xy = up[2] * zx - up[0] * zz;
    let xz = up[0] * zy - up[1] * zx;
    let xl = Math.hypot(xx, xy, xz);
    if (xl < 1e-5) { xx = 1; xy = 0; xz = 0; xl = 1; }
    xx /= xl; xy /= xl; xz /= xl;
    const yx = zy * xz - zz * xy;
    const yy = zz * xx - zx * xz;
    const yz = zx * xy - zy * xx;
    o[0] = xx; o[1] = yx; o[2] = zx; o[3] = 0;
    o[4] = xy; o[5] = yy; o[6] = zy; o[7] = 0;
    o[8] = xz; o[9] = yz; o[10] = zz; o[11] = 0;
    o[12] = -(xx * eye[0] + xy * eye[1] + xz * eye[2]);
    o[13] = -(yx * eye[0] + yy * eye[1] + yz * eye[2]);
    o[14] = -(zx * eye[0] + zy * eye[1] + zz * eye[2]);
    o[15] = 1;
    return o;
  }

  function mat4Mul(o, a, b) {
    for (let c = 0; c < 4; c++) {
      const b0 = b[c * 4], b1 = b[c * 4 + 1], b2 = b[c * 4 + 2], b3 = b[c * 4 + 3];
      o[c * 4]     = a[0] * b0 + a[4] * b1 + a[8]  * b2 + a[12] * b3;
      o[c * 4 + 1] = a[1] * b0 + a[5] * b1 + a[9]  * b2 + a[13] * b3;
      o[c * 4 + 2] = a[2] * b0 + a[6] * b1 + a[10] * b2 + a[14] * b3;
      o[c * 4 + 3] = a[3] * b0 + a[7] * b1 + a[11] * b2 + a[15] * b3;
    }
    return o;
  }

  async function gunzipUint8(u8) {
    if (u8.length >= 2 && u8[0] === 0x1f && u8[1] === 0x8b) {
      const ds = new DecompressionStream('gzip');
      const writer = ds.writable.getWriter();
      const outP = new Response(ds.readable).arrayBuffer();
      await writer.write(u8);
      await writer.close();
      return await outP;
    }
    return u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength);
  }

  async function unpackGzipBase64(b64) {
    const binStr = atob(b64);
    const gz = new Uint8Array(binStr.length);
    for (let i = 0; i < binStr.length; i++) gz[i] = binStr.charCodeAt(i);
    const ds = new DecompressionStream('gzip');
    const stream = new Blob([gz]).stream().pipeThrough(ds);
    return await new Response(stream).arrayBuffer();
  }

  // ==================== MAIN WEBGL2 GALLERY ENGINE ====================
  async function initGallery() {
    const META = window.__SCROLL_META__;
    const EXTRA = window.__EXTRA_META__;
    const FEAT = window.BQ_FEATURED_SPRITES;
    const canvas = $('gl-canvas');
    const gridEl = $('gallery-grid');
    if (!canvas || !gridEl) return;

    const gl = canvas.getContext('webgl2', {
      alpha: true,
      premultipliedAlpha: false,
      antialias: true,
      depth: true,
      powerPreference: 'high-performance',
    });
    if (!gl) {
      gridEl.innerHTML = '<p style="color:#93a4be">WebGL2 is required to view the 3D gallery.</p>';
      return;
    }

    // Build unified texture table from all-assets + extra-assets + featured_sprites
    const allTextures = [];
    if (META && META.textures) {
      for (const t of META.textures) {
        allTextures.push(Object.assign({}, t, {
          fullUri: (/^(https?:|data:|blob:)/i.test(t.uri) ? t.uri : ('all-assets/' + t.uri.replace(/^\/+/, ''))),
        }));
      }
    }

    const extraTexOffset = allTextures.length;
    if (EXTRA && EXTRA.textures) {
      for (const t of EXTRA.textures) {
        allTextures.push(Object.assign({}, t, {
          fullUri: (/^(https?:|data:|blob:|extra-assets\/)/i.test(t.uri) ? t.uri : ('extra-assets/' + t.uri.replace(/^\/+/, ''))),
        }));
      }
    }

    const featTexOffset = allTextures.length;
    let featArenaPromise = null;
    if (FEAT && FEAT.textures) {
      for (const t of FEAT.textures) {
        allTextures.push(Object.assign({}, t, { fullUri: t.uri }));
      }
      featArenaPromise = unpackGzipBase64(FEAT.binGz);
    }

    // Index models from all sources (extra-assets takes priority over older all-assets if overlapping)
    const rawCatalogMap = {};
    if (META) {
      for (const m of (META.models || [])) rawCatalogMap[m.id] = Object.assign({}, m, { _texOffset: 0 });
      for (const sp of (META.sprites || [])) rawCatalogMap[sp.id] = Object.assign({}, sp, { _texOffset: 0 });
    }
    if (EXTRA && EXTRA.models) {
      for (const m of EXTRA.models) rawCatalogMap[m.id] = Object.assign({}, m, { _texOffset: extraTexOffset });
    }
    const featMap = {};
    if (FEAT && FEAT.models) {
      for (const m of FEAT.models) {
        const clone = JSON.parse(JSON.stringify(m));
        for (const s of clone.surfaces || []) {
          if (s.tex >= 0) s.tex += featTexOffset;
          if (s.glowTex >= 0) s.glowTex += featTexOffset;
        }
        for (const sk of clone.skins || []) {
          for (const ov of Object.values(sk.map || {})) {
            if (ov.tex !== undefined && ov.tex >= 0) ov.tex += featTexOffset;
            if (ov.glowTex !== undefined && ov.glowTex >= 0) ov.glowTex += featTexOffset;
          }
        }
        clone._fromFeatured = true;
        clone._texOffset = 0;
        featMap[clone.id] = clone;
      }
    }

    // Resolve curated list
    const galleryModels = [];
    const modelById = {};
    CURATED.forEach((spec, idx) => {
      const src = featMap[spec.id] || rawCatalogMap[spec.id];
      if (!src) return;
      const m = Object.assign({}, src, {
        idx,
        curatedTitle: spec.title,
        curatedPill: spec.pill,
        curatedCat: spec.cat,
        curatedDesc: spec.desc,
        curatedZoom: spec.zoom || 1.0,
        _uploaded: false,
        _fetching: false,
        _queued: false,
      });
      galleryModels.push(m);
      modelById[m.id] = m;
    });

    // ==================== SHADERS ====================
    function compileShader(type, src) {
      const sh = gl.createShader(type);
      gl.shaderSource(sh, src);
      gl.compileShader(sh);
      if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh));
      return sh;
    }
    function compileProg(vs, fs) {
      const p = gl.createProgram();
      gl.attachShader(p, compileShader(gl.VERTEX_SHADER, vs));
      gl.attachShader(p, compileShader(gl.FRAGMENT_SHADER, fs));
      gl.linkProgram(p);
      if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
      return p;
    }
    const uni = (p, names) => Object.fromEntries(names.map((n) => [n, gl.getUniformLocation(p, n)]));
    function mkBuf(target, data, usage) {
      const b = gl.createBuffer();
      gl.bindBuffer(target, b);
      gl.bufferData(target, data, usage || gl.STATIC_DRAW);
      return b;
    }

    const pSky = compileProg(`#version 300 es
precision highp float;
layout(location=0) in vec2 aQ;
out vec2 vUv;
void main() { vUv = aQ * 0.5 + 0.5; gl_Position = vec4(aQ, 0.9999, 1.0); }`, `#version 300 es
precision highp float;
in vec2 vUv;
uniform int uModal;
out vec4 fragColor;
void main() {
  vec3 top = uModal == 1 ? vec3(0.06, 0.11, 0.21) : vec3(0.07, 0.11, 0.19);
  vec3 bot = vec3(0.035, 0.05, 0.085);
  vec3 col = mix(bot, top, smoothstep(0.0, 1.0, vUv.y));
  float vig = 1.0 - 0.28 * dot(vUv - 0.5, vUv - 0.5);
  fragColor = vec4(col * vig, 1.0);
}`);
    const uSky = uni(pSky, ['uModal']);

    const pGround = compileProg(`#version 300 es
precision highp float;
layout(location=0) in vec2 aQ;
uniform mat4 uVP;
uniform float uSize;
out vec2 vP;
void main() { vP = aQ * uSize; gl_Position = uVP * vec4(vP, 0.0, 1.0); }`, `#version 300 es
precision highp float;
in vec2 vP;
uniform int uStaticGrid;
uniform float uTime;
out vec4 fragColor;
void main() {
  float scrollX = uStaticGrid == 1 ? 0.0 : uTime * 36.0;
  vec2 q = (vP + vec2(scrollX, 0.0)) / 28.0;
  vec2 g = abs(fract(q - 0.5) - 0.5) / max(fwidth(q), 1e-4);
  float line = 1.0 - min(min(g.x, g.y), 1.0);
  float fade = 1.0 - smoothstep(70.0, 320.0, length(vP));
  float a = line * fade * 0.32;
  if (a < 0.01) discard;
  fragColor = vec4(0.28, 0.64, 0.92, a);
}`);
    const uGround = uni(pGround, ['uVP', 'uSize', 'uStaticGrid', 'uTime']);

    const pMesh = compileProg(`#version 300 es
precision highp float;
precision highp int;
layout(location=0) in vec3 aPosA;
layout(location=1) in vec3 aPosB;
layout(location=2) in vec3 aNrmA;
layout(location=3) in vec3 aNrmB;
layout(location=4) in vec2 aUv;
uniform mat4 uVP;
uniform mat4 uRigid;
uniform int uUseRigid;
uniform int uBillboard;
uniform vec3 uBillRight;
uniform vec3 uBillUp;
uniform vec3 uOffset;
uniform float uLerp;
uniform float uPosScale;
uniform int uShadowPass;
out vec3 vWPos;
out vec3 vWNrm;
out vec2 vUv;
void main() {
  vec3 pLocal = mix(aPosA, aPosB, uLerp) * uPosScale;
  vec3 nLocal = normalize(mix(aNrmA, aNrmB, uLerp) + vec3(1e-5));
  vec3 p, n;
  if (uBillboard == 1) {
    p = uOffset + pLocal.y * uBillRight + pLocal.z * vec3(0.0, 0.0, 1.0);
    n = normalize(cross(uBillRight, vec3(0.0, 0.0, 1.0)));
  } else if (uBillboard == 2) {
    p = uOffset + pLocal.y * uBillRight + pLocal.z * uBillUp;
    n = normalize(cross(uBillRight, uBillUp));
  } else if (uUseRigid == 1) {
    p = (uRigid * vec4(pLocal, 1.0)).xyz + uOffset;
    n = normalize((uRigid * vec4(nLocal, 0.0)).xyz);
  } else {
    p = pLocal + uOffset;
    n = nLocal;
  }
  if (uShadowPass == 1) {
    vec3 L = normalize(vec3(0.32, -0.35, 1.25));
    float h = max(0.0, p.z);
    vec3 sp = vec3(p.x - L.x * (h / L.z), p.y - L.y * (h / L.z), 0.08);
    vWPos = sp; vWNrm = vec3(0.0, 0.0, 1.0); vUv = aUv;
    gl_Position = uVP * vec4(sp, 1.0);
  } else {
    vWPos = p; vWNrm = n; vUv = aUv;
    gl_Position = uVP * vec4(p, 1.0);
  }
}`, `#version 300 es
precision highp float;
precision highp int;
in vec3 vWPos;
in vec3 vWNrm;
in vec2 vUv;
uniform sampler2D uTex;
uniform sampler2D uGlowTex;
uniform int uHasGlow;
uniform vec4 uTileRect;
uniform float uScrollV;
uniform vec3 uEye;
uniform float uExposure;
uniform float uMetallic;
uniform float uRoughness;
uniform float uSpec;
uniform int uUnlit;
uniform int uAlphaTest;
uniform int uAlphaBlend;
uniform int uShadowPass;
out vec4 fragColor;
void main() {
  vec2 uv = uTileRect.xy + vec2(vUv.x, vUv.y + uScrollV) * uTileRect.zw;
  vec4 texel = texture(uTex, uv);
  if (uAlphaTest == 1 && texel.a < 0.35) discard;
  if (uShadowPass == 1) { fragColor = vec4(0.02, 0.03, 0.06, 0.28); return; }
  float outA = uAlphaBlend == 1 ? texel.a : 1.0;
  if (uUnlit == 1) {
    fragColor = vec4(texel.rgb * 1.06, outA);
    return;
  }
  vec3 N = normalize(gl_FrontFacing ? vWNrm : -vWNrm);
  vec3 V = normalize(uEye - vWPos);
  vec3 L1 = normalize(vec3( 0.45, -0.42, 0.79));
  vec3 L2 = normalize(vec3(-0.62,  0.55, 0.56));
  vec3 L3 = normalize(vec3( 0.15,  0.78, 0.25));
  vec3 hemi = mix(vec3(0.25, 0.27, 0.34), vec3(0.48, 0.54, 0.64), 0.5 + 0.5 * N.z);
  vec3 diff = hemi
            + vec3(1.06, 1.04, 1.00) * max(dot(N, L1), 0.0) * 0.88
            + vec3(0.56, 0.68, 0.84) * max(dot(N, L2), 0.0) * 0.42
            + vec3(0.38, 0.48, 0.60) * max(dot(N, L3), 0.0) * 0.24;
  float shin = mix(145.0, 14.0, uRoughness);
  float sp1 = pow(max(dot(N, normalize(L1 + V)), 0.0), shin);
  vec3 R = reflect(-V, N);
  vec3 envCol = mix(vec3(0.16, 0.20, 0.27), vec3(0.94, 0.98, 1.0), smoothstep(-0.2, 0.6, R.z));
  vec3 lit = texel.rgb * diff * (1.0 - 0.28 * uMetallic)
           + texel.rgb * envCol * (uMetallic * 0.66)
           + vec3(1.05, 1.02, 0.96) * sp1 * uSpec * 0.46;
  if (uHasGlow == 1) lit += texture(uGlowTex, uv).rgb * 1.35;
  lit *= uExposure;
  lit = (lit * (2.51 * lit + 0.03)) / (lit * (2.43 * lit + 0.59) + 0.14);
  fragColor = vec4(lit, outA);
}`);
    const uMesh = uni(pMesh, [
      'uVP', 'uRigid', 'uUseRigid', 'uBillboard', 'uBillRight', 'uBillUp', 'uOffset', 'uLerp', 'uPosScale',
      'uTileRect', 'uScrollV', 'uTex', 'uGlowTex', 'uHasGlow', 'uEye', 'uExposure', 'uMetallic', 'uRoughness',
      'uSpec', 'uUnlit', 'uAlphaTest', 'uAlphaBlend', 'uShadowPass',
    ]);

    const pWire = compileProg(`#version 300 es
precision highp float;
layout(location=0) in vec3 aPosA;
layout(location=1) in vec3 aPosB;
uniform mat4 uVP;
uniform mat4 uRigid;
uniform int uUseRigid;
uniform int uBillboard;
uniform vec3 uBillRight;
uniform vec3 uBillUp;
uniform vec3 uOffset;
uniform float uLerp;
uniform float uPosScale;
void main() {
  vec3 pLocal = mix(aPosA, aPosB, uLerp) * uPosScale;
  vec3 p;
  if (uBillboard == 1 || uBillboard == 2) p = uOffset + pLocal.y * uBillRight + pLocal.z * uBillUp;
  else if (uUseRigid == 1) p = (uRigid * vec4(pLocal, 1.0)).xyz + uOffset;
  else p = pLocal + uOffset;
  gl_Position = uVP * vec4(p, 1.0);
}`, `#version 300 es
precision highp float;
out vec4 fragColor;
void main() { fragColor = vec4(0.22, 0.85, 0.98, 0.62); }`);
    const uWire = uni(pWire, ['uVP', 'uRigid', 'uUseRigid', 'uBillboard', 'uBillRight', 'uBillUp', 'uOffset', 'uLerp', 'uPosScale']);

    const quadVao = gl.createVertexArray();
    gl.bindVertexArray(quadVao);
    mkBuf(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]));
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

    // ==================== TEXTURE LOADER ====================
    const fallbackTex = (() => {
      const t = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, t);
      const px = new Uint8Array(32 * 32 * 4);
      for (let y = 0; y < 32; y++) {
        for (let x = 0; x < 32; x++) {
          const v = ((x >> 2) + (y >> 2)) & 1 ? 160 : 95;
          const i = (y * 32 + x) * 4;
          px[i] = v; px[i + 1] = v + 8; px[i + 2] = v + 20; px[i + 3] = 255;
        }
      }
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 32, 32, 0, gl.RGBA, gl.UNSIGNED_BYTE, px);
      gl.generateMipmap(gl.TEXTURE_2D);
      return t;
    })();

    const placeholderPx = new Uint8Array([100, 118, 145, 255]);
    const texImages = new Array(allTextures.length);
    const glTextures = allTextures.map(() => {
      const tex = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, tex);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, placeholderPx);
      return tex;
    });

    function ensureTexLoaded(ti) {
      if (ti === undefined || ti < 0 || ti >= allTextures.length) return fallbackTex;
      const t = allTextures[ti];
      if (!t._started && t.fullUri) {
        t._started = true;
        const img = new Image();
        if (!t.fullUri.startsWith('data:')) img.crossOrigin = 'anonymous';
        img.onload = () => {
          t._loaded = true;
          gl.bindTexture(gl.TEXTURE_2D, glTextures[ti]);
          gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
          if (t.noMip || t.cols > 1 || t.rows > 1) {
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
            const flt = t.nearest ? gl.NEAREST : gl.LINEAR;
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, flt);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, flt);
          } else {
            gl.generateMipmap(gl.TEXTURE_2D);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, t.nearest ? gl.NEAREST_MIPMAP_LINEAR : gl.LINEAR_MIPMAP_LINEAR);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, t.nearest ? gl.NEAREST : gl.LINEAR);
            if (!t.wrap) {
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
            }
          }
        };
        img.src = t.fullUri;
        texImages[ti] = img;
      }
      return glTextures[ti];
    }

    function waitTexReady(ti) {
      return new Promise((resolve) => {
        if (ti < 0 || !allTextures[ti]) { resolve(null); return; }
        ensureTexLoaded(ti);
        const t = allTextures[ti];
        const img = texImages[ti];
        if (t._loaded && img) { resolve(img); return; }
        if (!img) { resolve(null); return; }
        img.addEventListener('load', () => resolve(img), { once: true });
        img.addEventListener('error', () => resolve(null), { once: true });
      });
    }

    function getTileRect(texIdx, tileIdx) {
      const t = allTextures[texIdx];
      if (!t || (t.cols <= 1 && t.rows <= 1 && t.count <= 1)) return [0, 0, 1, 1];
      const count = t.count || (t.cols * t.rows) || 1;
      const k = ((tileIdx % count) + count) % count;
      const c = k % t.cols, r = Math.floor(k / t.cols);
      const cw = t.tileW + 2 * (t.pad || 0), ch = t.tileH + 2 * (t.pad || 0);
      return [(c * cw + (t.pad || 0)) / t.w, (r * ch + (t.pad || 0)) / t.h, t.tileW / t.w, t.tileH / t.h];
    }

    // ==================== LAZY BINARY STREAMING QUEUE ====================
    const fetchQueue = [];
    let activeFetches = 0;
    const MAX_CONCURRENT = 6;

    function pumpFetchQueue() {
      while (activeFetches < MAX_CONCURRENT && fetchQueue.length > 0) {
        let pick = 0;
        for (let i = 0; i < fetchQueue.length; i++) {
          if (fetchQueue[i]._vp && fetchQueue[i]._vp.near) { pick = i; break; }
        }
        const m = fetchQueue.splice(pick, 1)[0];
        if (!m || m._uploaded || m._fetching) continue;
        m._fetching = true;
        activeFetches++;
        fetchAndUploadModel(m).finally(() => {
          activeFetches--;
          pumpFetchQueue();
        });
      }
    }

    function uploadModelBuffers(m, ab, binStart) {
      if (m._uploaded) return;
      const u16 = ([o, l]) => new Uint16Array(ab, binStart + o, l >> 1);
      const i16 = ([o, l]) => new Int16Array(ab, binStart + o, l >> 1);
      const i8  = ([o, l]) => new Int8Array(ab, binStart + o, l);
      const f32 = ([o, l]) => new Float32Array(ab, binStart + o, l >> 2);

      const [mn, mx] = m.bbox;
      m.size = [mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]];
      m.center = [(mn[0] + mx[0]) * 0.5, (mn[1] + mx[1]) * 0.5, (mn[2] + mx[2]) * 0.5];
      m.R = Math.max(6.0, Math.hypot(m.size[0], m.size[1], m.size[2]) * 0.48);
      const zOff = (mn[2] >= -2.0 && mn[2] <= 12.0) ? 0.0 : -mn[2];
      m.offset = [-m.center[0], -m.center[1], zOff];
      if (m.rigidMats) m._rigidArr = f32(m.rigidMats);

      for (const s of m.surfaces) {
        if (s.visible === undefined) s.visible = !s.defaultHidden;
        if (s.tex >= 0) ensureTexLoaded(s.tex);
        if (s.glowTex >= 0) ensureTexLoaded(s.glowTex);

        const stride = s.nv * 4;
        const pArr = new Int16Array(i16(s.pos));
        for (let i = stride; i < pArr.length; i++) pArr[i] = pArr[i - stride] + pArr[i];
        const nArr = new Int8Array(i8(s.nrm));
        for (let i = stride; i < nArr.length; i++) nArr[i] = nArr[i - stride] + nArr[i];

        s._cpuPos = pArr;
        s._cpuNrm = nArr;
        s._cpuUv  = f32(s.uv);
        s._cpuTris = u16(s.tris);

        s.vao = gl.createVertexArray();
        gl.bindVertexArray(s.vao);
        s.bufPos = mkBuf(gl.ARRAY_BUFFER, pArr);
        gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.SHORT, false, 8, 0);
        gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 3, gl.SHORT, false, 8, 0);
        s.bufNrm = mkBuf(gl.ARRAY_BUFFER, nArr);
        gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 3, gl.BYTE, true, 4, 0);
        gl.enableVertexAttribArray(3); gl.vertexAttribPointer(3, 3, gl.BYTE, true, 4, 0);
        s.bufUv = mkBuf(gl.ARRAY_BUFFER, s._cpuUv);
        gl.enableVertexAttribArray(4); gl.vertexAttribPointer(4, 2, gl.FLOAT, false, 0, 0);
        s.ibEdges = mkBuf(gl.ELEMENT_ARRAY_BUFFER, u16(s.edges));
        s.ibTris = mkBuf(gl.ELEMENT_ARRAY_BUFFER, s._cpuTris);
        s._lastKey = -1;
      }

      if (m.skins) {
        for (const sk of m.skins) {
          for (const ov of Object.values(sk.map || {})) {
            if (ov.tex >= 0) ensureTexLoaded(ov.tex);
            if (ov.glowTex >= 0) ensureTexLoaded(ov.glowTex);
          }
        }
      }

      m._uploaded = true;
      if (m._vp) {
        m._vp.cam = defaultOrbitForModel(m, 1.0);
        m._vp.stage.classList.add('ready');
        if (m._vp.syncUi) m._vp.syncUi();
      }
    }

    async function fetchAndUploadModel(m) {
      if (m._uploaded) return;
      if (m._loadPromise) return m._loadPromise;
      m._loadPromise = (async () => {
        if (m._fromFeatured && featArenaPromise) {
          const ab = await featArenaPromise;
          uploadModelBuffers(m, ab, 0);
          return;
        }
        const url = m.binFile.startsWith('extra-assets/')
          ? m.binFile
          : ('all-assets/' + m.binFile.replace(/^\/+/, ''));
        const resp = await fetch(url);
        if (!resp.ok) throw new Error(`HTTP ${resp.status} for ${url}`);
        const ab = await gunzipUint8(new Uint8Array(await resp.arrayBuffer()));
        const jsonLen = new DataView(ab).getUint32(0, true);
        const hdr = JSON.parse(new TextDecoder().decode(new Uint8Array(ab, 4, jsonLen)));
        const binStart = (4 + jsonLen + 7) & ~7;
        const tOff = m._texOffset || 0;
        m.surfaces = hdr.surfaces || [];
        if (tOff > 0) {
          for (const s of m.surfaces) {
            if (s.tex >= 0) s.tex += tOff;
            if (s.glowTex >= 0) s.glowTex += tOff;
          }
        }
        if (hdr.skins) {
          m.skins = hdr.skins;
          if (tOff > 0) {
            for (const sk of m.skins) {
              for (const ov of Object.values(sk.map || {})) {
                if (ov.tex !== undefined && ov.tex >= 0) ov.tex += tOff;
                if (ov.glowTex !== undefined && ov.glowTex >= 0) ov.glowTex += tOff;
              }
            }
          }
        }
        if (hdr.rigidMats) m.rigidMats = hdr.rigidMats;
        uploadModelBuffers(m, ab, binStart);
      })().catch((err) => {
        console.error('3D load error:', m.id, err);
        if (m._vp) {
          const ld = m._vp.stage.querySelector('.vp-loading');
          if (ld) ld.textContent = 'Load error';
        }
      });
      return m._loadPromise;
    }

    function queueModelLoad(m) {
      if (m._uploaded || m._fetching || m._queued) return;
      m._queued = true;
      fetchQueue.push(m);
      pumpFetchQueue();
    }

    // ==================== MATERIAL / SPRITE / CAMERA HELPERS ====================
    function resolveSurfaceMat(m, s, skinIdx) {
      if (!m.skins || skinIdx < 0 || skinIdx >= m.skins.length) return s;
      const sk = m.skins[skinIdx];
      const ov = sk && sk.map && (sk.map[s.name] || sk.map[s.shader]);
      return ov ? Object.assign({}, s, ov) : s;
    }

    function computeSpriteTile(m, az, clip, tSec, speed, exactFrame) {
      const sm = clip.sprMode;
      if (!sm) return 0;
      let d = 0;
      if (sm.dirs > 1) {
        const sgn = m.turnSign || 1;
        const normAz = (((az * sgn) / (2 * Math.PI)) % 1 + 1) % 1;
        d = Math.round(normAz * sm.dirs) % sm.dirs;
      }
      let f = 0;
      if (sm.fpd > 1) {
        if (exactFrame !== null) f = Math.max(0, Math.min(sm.fpd - 1, Math.floor(exactFrame)));
        else f = Math.floor(tSec * speed * (sm.fps || clip.fps || 10.0)) % sm.fpd;
      }
      return sm.base + d * sm.fpd + f;
    }

    function defaultOrbitForModel(m, zoomMult) {
      const [mn, mx] = m.bbox || [[-16, -16, 0], [16, 16, 32]];
      const sx = mx[0] - mn[0], sy = mx[1] - mn[1], sz = mx[2] - mn[2];
      const R = m.R || Math.max(6.0, Math.hypot(sx, sy, sz) * 0.48);
      const is2dVid = m.fmt === '2D VIDEO';
      const vFit = (sz * 0.62) / Math.tan(0.30);
      const baseDist = is2dVid ? R * 1.95 : Math.max(R * (m.isSprite ? 1.95 : 2.38), vFit);
      const zm = (zoomMult || 1.0) * (m.curatedZoom || 1.0);
      return {
        az: is2dVid ? 3.14 : (m.az !== undefined ? m.az : (m.isSprite ? 0.0 : 0.65)),
        el: is2dVid ? 0.06 : (m.el !== undefined ? m.el : (m.isSprite ? 0.10 : 0.24)),
        dist: baseDist * zm,
        minDist: Math.max(4.0, R * 0.30),
        maxDist: Math.max(400.0, R * 8.0),
        pan: [0, 0, 0],
        povYaw: 0,
        povPitch: 0,
      };
    }

    const matP = new Float32Array(16);
    const matV = new Float32Array(16);
    const matVP = new Float32Array(16);
    const matRigid = new Float32Array(16);
    mat4Identity(matRigid);

    function renderViewportScene(vp, tSec, isModal) {
      const m = vp.model;
      if (!m._uploaded) return;
      const clip = (m.clips && m.clips[vp.clipIdx % m.clips.length]) || { start: 0, count: 1, fps: 10 };
      const speed = vp.speed || 1.0;
      const exactFrame = vp.playing === false ? vp.manualFrame : null;

      let fa = 0, fb = 0, frac = 0.0;
      let sprTile = null;
      if (clip.sprMode) {
        sprTile = computeSpriteTile(m, vp.cam.az, clip, tSec, speed, exactFrame);
      } else if (m.turnDirs > 1 && m.nf >= m.turnDirs && clip.turnaround) {
        const sgn = m.turnSign || 1;
        const normAz = (((vp.cam.az * sgn) / (2 * Math.PI)) % 1 + 1) % 1;
        fa = clip.start + (Math.round(normAz * m.turnDirs) % m.turnDirs);
        fb = fa;
      } else if (exactFrame !== null) {
        const clp = Math.max(0, Math.min(m.nf - 1, exactFrame));
        fa = Math.floor(clp);
        fb = (fa + 1) % Math.max(1, m.nf);
        frac = clp - fa;
      } else if (clip.count <= 1) {
        fa = clip.start || 0;
        fb = fa;
      } else {
        const pos = ((tSec * speed * (clip.fps || 10)) % clip.count + clip.count) % clip.count;
        const i0 = Math.floor(pos);
        fa = (clip.start || 0) + i0;
        fb = (clip.start || 0) + ((i0 + 1) % clip.count);
        frac = pos - i0;
      }

      // 1. Opaque backdrop
      gl.disable(gl.BLEND);
      gl.disable(gl.DEPTH_TEST);
      gl.depthMask(false);
      gl.useProgram(pSky);
      gl.uniform1i(uSky.uModal, isModal ? 1 : 0);
      gl.bindVertexArray(quadVao);
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      gl.depthMask(true);
      gl.enable(gl.DEPTH_TEST);
      gl.clear(gl.DEPTH_BUFFER_BIT);

      // 2. Camera
      let eye, tgt, offX, offY, offZ;
      const aspect = Math.max(0.25, vp.aspect || 1.33);
      if (vp.povMode && m.pov) {
        const yaw = vp.cam.povYaw || 0, pitch = vp.cam.povPitch || 0;
        eye = [0, 0, 0];
        tgt = [100 * Math.cos(pitch) * Math.cos(yaw), 100 * Math.cos(pitch) * Math.sin(yaw), 100 * Math.sin(pitch)];
        offX = 0;
        offY = vp.playing !== false ? Math.sin(tSec * 2.3) * 0.22 : 0;
        offZ = vp.playing !== false ? Math.cos(tSec * 4.6) * 0.16 : 0;
        const fovV = 2.0 * Math.atan(Math.tan(Math.PI * 0.25) / Math.max(1.1, aspect));
        mat4Persp(matP, fovV, aspect, 0.5, 650.0);
      } else {
        const pan = vp.cam.pan || [0, 0, 0];
        const baseZ = (m.bbox[0][2] + m.offset[2]) + m.size[2] * 0.48;
        tgt = [pan[0], pan[1], baseZ + pan[2]];
        eye = [
          tgt[0] + vp.cam.dist * Math.cos(vp.cam.el) * Math.cos(vp.cam.az),
          tgt[1] + vp.cam.dist * Math.cos(vp.cam.el) * Math.sin(vp.cam.az),
          tgt[2] + vp.cam.dist * Math.sin(vp.cam.el),
        ];
        offX = m.offset[0]; offY = m.offset[1]; offZ = m.offset[2];
        mat4Persp(matP, 0.60, aspect, Math.max(0.4, m.R * 0.02), Math.max(2600.0, m.R * 18.0));
      }
      mat4LookAt(matV, eye, tgt, [0, 0, 1]);
      mat4Mul(matVP, matP, matV);

      const rx = matV[0], ry = matV[4], rl = Math.hypot(rx, ry) || 1;
      const billRight = [rx / rl, ry / rl, 0];
      const billUp = [matV[1], matV[5], matV[9]];

      const useRigid = m._rigidArr ? 1 : 0;
      if (useRigid) {
        const A = m._rigidArr;
        const o0 = (fa % m.nf) * 12;
        const o1 = (fb % m.nf) * 12;
        const inv = 1.0 - frac;
        matRigid[0] = A[o0] * inv + A[o1] * frac;     matRigid[1] = A[o0 + 1] * inv + A[o1 + 1] * frac; matRigid[2] = A[o0 + 2] * inv + A[o1 + 2] * frac; matRigid[3] = 0;
        matRigid[4] = A[o0 + 3] * inv + A[o1 + 3] * frac; matRigid[5] = A[o0 + 4] * inv + A[o1 + 4] * frac; matRigid[6] = A[o0 + 5] * inv + A[o1 + 5] * frac; matRigid[7] = 0;
        matRigid[8] = A[o0 + 6] * inv + A[o1 + 6] * frac; matRigid[9] = A[o0 + 7] * inv + A[o1 + 7] * frac; matRigid[10] = A[o0 + 8] * inv + A[o1 + 8] * frac; matRigid[11] = 0;
        matRigid[12] = A[o0 + 9] * inv + A[o1 + 9] * frac; matRigid[13] = A[o0 + 10] * inv + A[o1 + 10] * frac; matRigid[14] = A[o0 + 11] * inv + A[o1 + 11] * frac; matRigid[15] = 1;
      }

      // 3. Floor Grid
      if (!(vp.povMode && m.pov)) {
        gl.enable(gl.BLEND);
        gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE);
        gl.depthMask(false);
        gl.useProgram(pGround);
        gl.uniformMatrix4fv(uGround.uVP, false, matVP);
        gl.uniform1f(uGround.uSize, Math.max(180.0, m.R * 3.6));
        gl.uniform1i(uGround.uStaticGrid, (clip.lie || m.nf <= 1 || m.isSprite) ? 1 : 0);
        gl.uniform1f(uGround.uTime, vp.playing !== false ? tSec * speed : 0.0);
        gl.bindVertexArray(quadVao);
        gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
        gl.depthMask(true);
        gl.disable(gl.BLEND);
      }

      // 4. Surfaces
      const ordered = m.surfaces.slice().sort((a, b) => (a.additive ? 2 : (a.alphaBlend ? 1 : 0)) - (b.additive ? 2 : (b.alphaBlend ? 1 : 0)));
      for (const s of ordered) {
        if (s.visible === false) continue;
        const ms = resolveSurfaceMat(m, s, vp.skinIdx);
        if (ms.nodraw) continue;

        const sfa = s.nfGeom <= 1 ? 0 : (fa % s.nfGeom);
        const sfb = s.nfGeom <= 1 ? 0 : (fb % s.nfGeom);
        const sfrac = s.nfGeom <= 1 ? 0.0 : frac;
        gl.bindVertexArray(s.vao);
        const poseKey = sfa * 65536 + sfb;
        if (s._lastKey !== poseKey) {
          gl.bindBuffer(gl.ARRAY_BUFFER, s.bufPos);
          gl.vertexAttribPointer(0, 3, gl.SHORT, false, 8, sfa * s.nv * 8);
          gl.vertexAttribPointer(1, 3, gl.SHORT, false, 8, sfb * s.nv * 8);
          gl.bindBuffer(gl.ARRAY_BUFFER, s.bufNrm);
          gl.vertexAttribPointer(2, 3, gl.BYTE, true, 4, sfa * s.nv * 4);
          gl.vertexAttribPointer(3, 3, gl.BYTE, true, 4, sfb * s.nv * 4);
          s._lastKey = poseKey;
        }

        let tileIdx = 0;
        const tMeta = ms.tex >= 0 ? allTextures[ms.tex] : null;
        const tCount = tMeta ? (tMeta.count || (tMeta.cols * tMeta.rows) || 1) : 1;
        if (sprTile !== null && s.billboard) {
          tileIdx = sprTile;
        } else if (m.dirAtlas && m.turnDirs > 1 && tCount >= m.turnDirs) {
          const sgn = m.turnSign || 1;
          const normAz = (((vp.cam.az * sgn) / (2 * Math.PI)) % 1 + 1) % 1;
          tileIdx = Math.round(normAz * m.turnDirs) % m.turnDirs;
        } else if (ms.animFps > 0 && tCount > 1) {
          const seqLen = ms.animOrder ? ms.animOrder.length : tCount;
          const step = (exactFrame !== null && m.nf <= 1) ? Math.floor(exactFrame) % seqLen : Math.floor(tSec * speed * ms.animFps) % seqLen;
          tileIdx = ms.animOrder ? ms.animOrder[step] : step;
        } else if (ms.fixedTile !== undefined) {
          tileIdx = ms.fixedTile;
        }

        const tr = ms.tex >= 0 ? getTileRect(ms.tex, tileIdx) : [0, 0, 1, 1];
        const bb = (vp.povMode && m.pov) ? 0 : (s.billboard || 0);

        gl.useProgram(pMesh);
        gl.uniformMatrix4fv(uMesh.uVP, false, matVP);
        gl.uniformMatrix4fv(uMesh.uRigid, false, matRigid);
        gl.uniform1i(uMesh.uUseRigid, useRigid);
        gl.uniform1i(uMesh.uBillboard, bb);
        gl.uniform3f(uMesh.uBillRight, billRight[0], billRight[1], billRight[2]);
        gl.uniform3f(uMesh.uBillUp, bb === 2 ? billUp[0] : 0, bb === 2 ? billUp[1] : 0, bb === 2 ? billUp[2] : 1);
        gl.uniform3f(uMesh.uOffset, offX, offY, offZ);
        gl.uniform1f(uMesh.uLerp, sfrac);
        gl.uniform1f(uMesh.uPosScale, s.posScale);
        gl.uniform1i(uMesh.uShadowPass, 0);
        gl.uniform4f(uMesh.uTileRect, tr[0], tr[1], tr[2], tr[3]);
        gl.uniform1f(uMesh.uScrollV, ms.scrollV ? (tSec * ms.scrollV) % 1.0 : 0.0);
        gl.uniform3f(uMesh.uEye, eye[0], eye[1], eye[2]);
        gl.uniform1f(uMesh.uExposure, vp.wire ? 0.60 : 1.06);
        gl.uniform1f(uMesh.uMetallic, ms.metallic ?? 0.15);
        gl.uniform1f(uMesh.uRoughness, ms.roughness ?? 0.55);
        gl.uniform1f(uMesh.uSpec, ms.spec ?? 0.4);
        gl.uniform1i(uMesh.uUnlit, ms.unlit ? 1 : 0);
        gl.uniform1i(uMesh.uAlphaTest, ms.alphaTest ? 1 : 0);
        gl.uniform1i(uMesh.uAlphaBlend, ms.alphaBlend ? 1 : 0);

        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, ms.tex >= 0 ? ensureTexLoaded(ms.tex) : fallbackTex);
        gl.uniform1i(uMesh.uTex, 0);

        if (ms.glowTex >= 0) {
          gl.activeTexture(gl.TEXTURE1);
          gl.bindTexture(gl.TEXTURE_2D, ensureTexLoaded(ms.glowTex));
          gl.uniform1i(uMesh.uGlowTex, 1);
          gl.uniform1i(uMesh.uHasGlow, 1);
        } else {
          gl.activeTexture(gl.TEXTURE1);
          gl.bindTexture(gl.TEXTURE_2D, fallbackTex);
          gl.uniform1i(uMesh.uGlowTex, 1);
          gl.uniform1i(uMesh.uHasGlow, 0);
        }

        if (ms.additive) {
          gl.enable(gl.BLEND);
          gl.blendFuncSeparate(gl.ONE, gl.ONE, gl.ZERO, gl.ONE);
          gl.depthMask(false);
        } else if (ms.alphaBlend) {
          gl.enable(gl.BLEND);
          gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE);
          if (!ms.alphaTest) gl.depthMask(false);
        }

        gl.drawElements(gl.TRIANGLES, s.nt * 3, gl.UNSIGNED_SHORT, 0);

        if (ms.additive || ms.alphaBlend) {
          gl.depthMask(true);
          gl.disable(gl.BLEND);
        }

        if (vp.wire && !ms.additive && s.ibEdges && s.ne > 0) {
          gl.useProgram(pWire);
          gl.uniformMatrix4fv(uWire.uVP, false, matVP);
          gl.uniformMatrix4fv(uWire.uRigid, false, matRigid);
          gl.uniform1i(uWire.uUseRigid, useRigid);
          gl.uniform1i(uWire.uBillboard, bb);
          gl.uniform3f(uWire.uBillRight, billRight[0], billRight[1], billRight[2]);
          gl.uniform3f(uWire.uBillUp, bb === 2 ? billUp[0] : 0, bb === 2 ? billUp[1] : 0, bb === 2 ? billUp[2] : 1);
          gl.uniform3f(uWire.uOffset, offX, offY, offZ);
          gl.uniform1f(uWire.uLerp, sfrac);
          gl.uniform1f(uWire.uPosScale, s.posScale);
          gl.enable(gl.BLEND);
          gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, s.ibEdges);
          gl.drawElements(gl.LINES, s.ne * 2, gl.UNSIGNED_SHORT, 0);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, s.ibTris);
          gl.disable(gl.BLEND);
        }
      }
    }

    // ==================== ORBIT / PAN / ZOOM ====================
    function bindOrbitDragAndZoom(el, vp, onInteract) {
      let mode = null, lx = 0, ly = 0;
      el.addEventListener('contextmenu', (e) => e.preventDefault());
      el.addEventListener('pointerdown', (e) => {
        if (e.target.closest('button, a, select, input')) return;
        mode = (e.button === 2) ? 'pan' : 'orbit';
        lx = e.clientX; ly = e.clientY;
        el.classList.add('dragging');
        if (el.setPointerCapture) el.setPointerCapture(e.pointerId);
        if (onInteract) onInteract();
      });
      el.addEventListener('pointermove', (e) => {
        if (!mode) return;
        const dx = e.clientX - lx, dy = e.clientY - ly;
        lx = e.clientX; ly = e.clientY;
        if (vp.povMode && vp.model && vp.model.pov) {
          vp.cam.povYaw = Math.max(-0.55, Math.min(0.55, (vp.cam.povYaw || 0) - dx * 0.0045));
          vp.cam.povPitch = Math.max(-0.42, Math.min(0.42, (vp.cam.povPitch || 0) - dy * 0.0045));
        } else if (mode === 'orbit') {
          vp.cam.az -= dx * 0.0085;
          vp.cam.el = Math.max(-1.42, Math.min(1.48, vp.cam.el + dy * 0.0068));
        } else if (mode === 'pan') {
          const s = (vp.cam.dist || 80) * 0.0015;
          vp.cam.pan[0] -= Math.sin(vp.cam.az) * dx * s;
          vp.cam.pan[1] += Math.cos(vp.cam.az) * dx * s;
          vp.cam.pan[2] += dy * s;
        }
      });
      const end = (e) => {
        if (!mode) return;
        mode = null;
        el.classList.remove('dragging');
        if (el.releasePointerCapture) try { el.releasePointerCapture(e.pointerId); } catch (_) {}
      };
      el.addEventListener('pointerup', end);
      el.addEventListener('pointercancel', end);
      el.addEventListener('wheel', (e) => {
        if (!el.matches(':hover')) return;
        e.preventDefault();
        if (vp.povMode && vp.model && vp.model.pov) return;
        vp.cam.dist = Math.max(vp.cam.minDist, Math.min(vp.cam.maxDist, vp.cam.dist * Math.pow(1.0012, e.deltaY)));
      }, { passive: false });
    }

    // ==================== BUILD GALLERY CARDS ====================
    let globalSpin = true;
    let currentCat = 'all';
    const inlineViewports = [];

    const io = ('IntersectionObserver' in window)
      ? new IntersectionObserver((entries) => {
          for (const ent of entries) {
            const vp = ent.target._vp;
            if (!vp) continue;
            vp.near = ent.isIntersecting;
            if (ent.isIntersecting) queueModelLoad(vp.model);
          }
        }, { root: null, rootMargin: '450px 0px' })
      : null;

    function makeCardElement(m) {
      const card = document.createElement('article');
      card.className = 'vp-card';

      const hasClips = m.clips && m.clips.length > 1;
      const skinCount = m.skins ? m.skins.length : (m.skinCount || 0);
      const hasSkins = skinCount > 1;
      const hasPov = !!m.pov;

      card.innerHTML = `
        <div class="vp-hdr">
          <span class="vp-hdr-title" title="${escHtml(m.curatedTitle)}">${escHtml(m.curatedTitle)}</span>
          <span class="vp-pill">${escHtml(m.curatedPill)}</span>
        </div>
        <div class="vp-stage" title="Drag to spin 360° · Scroll to zoom">
          <div class="vp-loading">Loading 3D…</div>
          <div class="vp-drag-hint">Drag · Scroll</div>
        </div>
        <div class="vp-foot">
          <p class="vp-desc">${escHtml(m.curatedDesc)}</p>
          <div class="vp-actions">
            <div class="vp-btn-group">
              <button type="button" class="vp-btn active" data-act="spin">Spin</button>
              ${hasClips ? `<button type="button" class="vp-btn" data-act="clip">Anim 1/${m.clips.length}</button>` : ''}
              ${hasSkins ? `<button type="button" class="vp-btn" data-act="skin">Skin 1/${skinCount}</button>` : ''}
              ${hasPov ? `<button type="button" class="vp-btn" data-act="pov">POV</button>` : ''}
            </div>
            <button type="button" class="vp-btn vp-btn--full" data-act="full">Full 3D</button>
          </div>
        </div>
      `;

      const stageEl = card.querySelector('.vp-stage');
      const vp = {
        model: m,
        stage: stageEl,
        cam: defaultOrbitForModel(m, 1.0),
        clipIdx: 0,
        skinIdx: 0,
        povMode: false,
        spin: globalSpin,
        wire: false,
        playing: true,
        manualFrame: 0,
        speed: 1.0,
        aspect: 1.4,
        near: false,
        syncUi: null,
      };
      m._vp = vp;
      stageEl._vp = vp;

      if (m._uploaded) stageEl.classList.add('ready');
      if (io) io.observe(stageEl);
      else { vp.near = true; queueModelLoad(m); }

      const btnSpin = card.querySelector('[data-act="spin"]');
      const btnClip = card.querySelector('[data-act="clip"]');
      const btnSkin = card.querySelector('[data-act="skin"]');
      const btnPov = card.querySelector('[data-act="pov"]');
      const btnFull = card.querySelector('[data-act="full"]');

      function syncUi() {
        btnSpin.classList.toggle('active', vp.spin && !vp.povMode);
        if (btnClip) btnClip.textContent = `Anim ${vp.clipIdx + 1}/${m.clips.length}`;
        if (btnSkin) {
          const sc = (m.skins && m.skins.length) ? m.skins.length : skinCount;
          btnSkin.textContent = `Skin ${vp.skinIdx + 1}/${sc}`;
        }
        if (btnPov) btnPov.classList.toggle('active', vp.povMode);
      }
      vp.syncUi = syncUi;
      syncUi();

      btnSpin.onclick = () => {
        vp.povMode = false;
        vp.spin = !vp.spin;
        syncUi();
      };
      if (btnClip) {
        btnClip.onclick = () => {
          vp.clipIdx = (vp.clipIdx + 1) % m.clips.length;
          syncUi();
        };
      }
      if (btnSkin) {
        btnSkin.onclick = async () => {
          await fetchAndUploadModel(m);
          const sc = m.skins ? m.skins.length : 1;
          if (sc > 1) {
            vp.skinIdx = (vp.skinIdx + 1) % sc;
            syncUi();
          }
        };
      }
      if (btnPov) {
        btnPov.onclick = () => {
          vp.povMode = !vp.povMode;
          if (!vp.povMode) vp.cam = defaultOrbitForModel(m, 1.0);
          syncUi();
        };
      }
      btnFull.onclick = () => openHolodeckModal(m.id, vp.skinIdx, vp.clipIdx, vp.povMode);
      stageEl.ondblclick = () => openHolodeckModal(m.id, vp.skinIdx, vp.clipIdx, vp.povMode);

      bindOrbitDragAndZoom(stageEl, vp, () => {
        vp.spin = false;
        syncUi();
      });

      inlineViewports.push(vp);
      return card;
    }

    function buildCards(cat) {
      currentCat = cat;
      inlineViewports.length = 0;
      gridEl.innerHTML = '';

      const blocks = cat === 'all' ? GALLERIES : GALLERIES.filter((g) => g.id === cat);
      for (const g of blocks) {
        const items = galleryModels.filter((m) => m.curatedCat === g.id);
        if (!items.length) continue;
        const sec = document.createElement('div');
        sec.className = 'gallery-block';
        sec.innerHTML = `
          <div class="gallery-block__head">
            <h3>${escHtml(g.title)} (${items.length})</h3>
            <span>${escHtml(g.sub)}</span>
          </div>
          <div class="gallery-grid"></div>
        `;
        const innerGrid = sec.querySelector('.gallery-grid');
        for (const m of items) innerGrid.appendChild(makeCardElement(m));
        gridEl.appendChild(sec);
      }

      document.querySelectorAll('.filter-pill[data-cat]').forEach((b) => {
        const active = b.dataset.cat === cat;
        b.classList.toggle('active', active);
        b.setAttribute('aria-selected', String(active));
      });
    }

    document.querySelectorAll('.filter-pill[data-cat]').forEach((btn) => {
      btn.addEventListener('click', () => buildCards(btn.dataset.cat));
    });

    const btnGlobalSpin = $('btn-global-spin');
    if (btnGlobalSpin) {
      btnGlobalSpin.addEventListener('click', () => {
        globalSpin = !globalSpin;
        btnGlobalSpin.classList.toggle('active', globalSpin);
        btnGlobalSpin.setAttribute('aria-pressed', String(globalSpin));
        btnGlobalSpin.textContent = `Auto-Spin: ${globalSpin ? 'On' : 'Off'}`;
        for (const vp of inlineViewports) {
          vp.spin = globalSpin;
          if (vp.syncUi) vp.syncUi();
        }
      });
    }

    buildCards('all');

    // ==================== CLIENT-SIDE .GLB / .PNG EXPORT ====================
    function triggerBlobDownload(blob, filename) {
      const a = document.createElement('a');
      const u = URL.createObjectURL(blob);
      a.href = u; a.download = filename;
      document.body.appendChild(a); a.click(); a.remove();
      setTimeout(() => URL.revokeObjectURL(u), 5000);
    }
    async function imageToPngBytes(img) {
      const c = document.createElement('canvas');
      c.width = img.naturalWidth || img.width || 64;
      c.height = img.naturalHeight || img.height || 64;
      c.getContext('2d').drawImage(img, 0, 0);
      const blob = await new Promise((r) => c.toBlob(r, 'image/png'));
      return new Uint8Array(await blob.arrayBuffer());
    }
    async function exportModalAsset(vp) {
      const m = vp.model;
      await fetchAndUploadModel(m);
      const stem = (m.file || m.id).split('/').pop().replace(/\.[^.]+$/, '');
      if (m.isSprite) {
        const ms = resolveSurfaceMat(m, m.surfaces[0], vp.skinIdx);
        const img = await waitTexReady(ms.tex);
        if (img) triggerBlobDownload(new Blob([await imageToPngBytes(img)], { type: 'image/png' }), `${stem}_spritesheet.png`);
        return;
      }
      const fa = Math.max(0, Math.min(Math.max(0, m.nf - 1), Math.floor(vp.manualFrame || 0)));
      const chunks = [], bufferViews = [], accessors = [], images = [], textures = [], materials = [], primitives = [];
      let byteLen = 0;
      const texCache = new Map();
      function pushBytes(u8, target) {
        const pad = (4 - (byteLen & 3)) & 3;
        if (pad) { chunks.push(new Uint8Array(pad)); byteLen += pad; }
        const bv = { buffer: 0, byteOffset: byteLen, byteLength: u8.byteLength };
        if (target) bv.target = target;
        const idx = bufferViews.length;
        bufferViews.push(bv); chunks.push(u8); byteLen += u8.byteLength;
        return idx;
      }
      const SCALE_M = 1.0 / 32.0;
      const R = m._rigidArr ? m._rigidArr.subarray(fa * 12, fa * 12 + 12) : null;
      for (const s of m.surfaces) {
        if (s.visible === false || !s._cpuPos || !s._cpuTris) continue;
        const ms = resolveSurfaceMat(m, s, vp.skinIdx);
        if (ms.nodraw) continue;
        const sfa = s.nfGeom <= 1 ? 0 : (fa % s.nfGeom);
        const nv = s.nv, nt = s.nt, ps = s.posScale;
        const posOut = new Float32Array(nv * 3), nrmOut = new Float32Array(nv * 3), uvOut = new Float32Array(nv * 2);
        const pMin = [1e9, 1e9, 1e9], pMax = [-1e9, -1e9, -1e9];
        const tr = ms.tex >= 0 ? getTileRect(ms.tex, ms.fixedTile || 0) : [0, 0, 1, 1];
        for (let v = 0; v < nv; v++) {
          const i4 = (sfa * nv + v) * 4;
          let qx = s._cpuPos[i4] * ps, qy = s._cpuPos[i4 + 1] * ps, qz = s._cpuPos[i4 + 2] * ps;
          let nx = s._cpuNrm[i4] / 127, ny = s._cpuNrm[i4 + 1] / 127, nz = s._cpuNrm[i4 + 2] / 127;
          if (R) {
            const rx = R[0] * qx + R[3] * qy + R[6] * qz + R[9];
            const ry = R[1] * qx + R[4] * qy + R[7] * qz + R[10];
            const rz = R[2] * qx + R[5] * qy + R[8] * qz + R[11];
            const rnx = R[0] * nx + R[3] * ny + R[6] * nz;
            const rny = R[1] * nx + R[4] * ny + R[7] * nz;
            const rnz = R[2] * nx + R[5] * ny + R[8] * nz;
            qx = rx; qy = ry; qz = rz; nx = rnx; ny = rny; nz = rnz;
          }
          const gx = (qy + m.offset[1]) * SCALE_M, gy = (qz + m.offset[2]) * SCALE_M, gz = (qx + m.offset[0]) * SCALE_M;
          const nl = Math.hypot(ny, nz, nx) || 1.0;
          posOut[v * 3] = gx; posOut[v * 3 + 1] = gy; posOut[v * 3 + 2] = gz;
          nrmOut[v * 3] = ny / nl; nrmOut[v * 3 + 1] = nz / nl; nrmOut[v * 3 + 2] = nx / nl;
          if (gx < pMin[0]) pMin[0] = gx; if (gx > pMax[0]) pMax[0] = gx;
          if (gy < pMin[1]) pMin[1] = gy; if (gy > pMax[1]) pMax[1] = gy;
          if (gz < pMin[2]) pMin[2] = gz; if (gz > pMax[2]) pMax[2] = gz;
          uvOut[v * 2] = tr[0] + s._cpuUv[v * 2] * tr[2];
          uvOut[v * 2 + 1] = tr[1] + s._cpuUv[v * 2 + 1] * tr[3];
        }
        const idxOut = new Uint16Array(nt * 3);
        for (let t = 0; t < nt; t++) {
          const a = s._cpuTris[t * 3], b = s._cpuTris[t * 3 + 1], c = s._cpuTris[t * 3 + 2];
          idxOut[t * 3] = a; idxOut[t * 3 + 1] = b; idxOut[t * 3 + 2] = c;
        }
        const bvPos = pushBytes(new Uint8Array(posOut.buffer), 34962);
        const bvNrm = pushBytes(new Uint8Array(nrmOut.buffer), 34962);
        const bvUv  = pushBytes(new Uint8Array(uvOut.buffer), 34962);
        const bvIdx = pushBytes(new Uint8Array(idxOut.buffer), 34963);
        const accPos = accessors.length; accessors.push({ bufferView: bvPos, componentType: 5126, count: nv, type: 'VEC3', min: pMin, max: pMax });
        const accNrm = accessors.length; accessors.push({ bufferView: bvNrm, componentType: 5126, count: nv, type: 'VEC3' });
        const accUv  = accessors.length; accessors.push({ bufferView: bvUv, componentType: 5126, count: nv, type: 'VEC2' });
        const accIdx = accessors.length; accessors.push({ bufferView: bvIdx, componentType: 5123, count: nt * 3, type: 'SCALAR' });
        let gltfTex = -1;
        if (ms.tex >= 0) {
          if (texCache.has(ms.tex)) gltfTex = texCache.get(ms.tex);
          else {
            const img = await waitTexReady(ms.tex);
            if (img) {
              const bvImg = pushBytes(await imageToPngBytes(img));
              const imgIdx = images.length; images.push({ bufferView: bvImg, mimeType: 'image/png', name: allTextures[ms.tex].key });
              gltfTex = textures.length; textures.push({ source: imgIdx }); texCache.set(ms.tex, gltfTex);
            }
          }
        }
        const matObj = { name: s.name, doubleSided: true, pbrMetallicRoughness: { metallicFactor: Number((ms.metallic ?? 0.15).toFixed(3)), roughnessFactor: Number((ms.roughness ?? 0.55).toFixed(3)) } };
        if (gltfTex >= 0) matObj.pbrMetallicRoughness.baseColorTexture = { index: gltfTex };
        if (ms.alphaTest) { matObj.alphaMode = 'MASK'; matObj.alphaCutoff = 0.35; }
        else if (ms.alphaBlend) matObj.alphaMode = 'BLEND';
        const matIdx = materials.length; materials.push(matObj);
        primitives.push({ attributes: { POSITION: accPos, NORMAL: accNrm, TEXCOORD_0: accUv }, indices: accIdx, material: matIdx });
      }
      if (!primitives.length) return;
      const gltf = { asset: { version: '2.0', generator: 'BAKOQUAKE 3D Viewer' }, scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0, name: stem }], meshes: [{ name: stem, primitives }], buffers: [{ byteLength: byteLen }], bufferViews, accessors, materials };
      if (images.length) gltf.images = images;
      if (textures.length) gltf.textures = textures;
      let jsonBytes = new TextEncoder().encode(JSON.stringify(gltf));
      const jPad = (4 - (jsonBytes.length & 3)) & 3;
      if (jPad) { const p = new Uint8Array(jsonBytes.length + jPad); p.set(jsonBytes); p.fill(0x20, jsonBytes.length); jsonBytes = p; }
      const bPad = (4 - (byteLen & 3)) & 3;
      if (bPad) { chunks.push(new Uint8Array(bPad)); byteLen += bPad; }
      const total = 12 + 8 + jsonBytes.length + 8 + byteLen;
      const out = new Uint8Array(total), dv = new DataView(out.buffer);
      dv.setUint32(0, 0x46546C67, true); dv.setUint32(4, 2, true); dv.setUint32(8, total, true);
      dv.setUint32(12, jsonBytes.length, true); dv.setUint32(16, 0x4E4F534A, true); out.set(jsonBytes, 20);
      let pos = 20 + jsonBytes.length;
      dv.setUint32(pos, byteLen, true); dv.setUint32(pos + 4, 0x004E4942, true); pos += 8;
      for (const c of chunks) { out.set(c, pos); pos += c.byteLength; }
      triggerBlobDownload(new Blob([out], { type: 'model/gltf-binary' }), `${stem}.glb`);
    }

    // ==================== FULLSCREEN 3D INSPECTOR MODAL ====================
    const holoModal = $('holodeck-modal');
    const holoStage = $('holodeck-stage');
    const holo2dCanvas = $('holo-2d-canvas');
    const holo2dCtx = holo2dCanvas ? holo2dCanvas.getContext('2d') : null;

    const modalVp = {
      model: galleryModels[0],
      cam: defaultOrbitForModel(galleryModels[0], 0.95),
      clipIdx: 0,
      skinIdx: 0,
      povMode: false,
      spin: true,
      wire: false,
      pix2d: false,
      playing: true,
      manualFrame: 0,
      speed: 1.0,
      aspect: 1.6,
    };

    if (holoStage) {
      bindOrbitDragAndZoom(holoStage, modalVp, () => {
        modalVp.spin = false;
        syncHolodeckModalUi();
      });
    }

    function populateHolodeckSidebar(filterText) {
      const side = $('holo-sidebar-list');
      if (!side) return;
      const q = (filterText || '').trim().toLowerCase();
      side.innerHTML = '';
      for (const m of galleryModels) {
        const hay = `${m.curatedTitle} ${m.curatedPill} ${m.curatedCat} ${m.file}`.toLowerCase();
        if (q && !hay.includes(q)) continue;
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'holo-item' + (m.id === modalVp.model.id ? ' active' : '');
        b.innerHTML = `<span class="holo-item__name">${escHtml(m.curatedTitle)}</span><span class="holo-item__sub">${escHtml(m.curatedPill)}</span>`;
        b.onclick = () => openHolodeckModal(m.id, 0, 0, false);
        side.appendChild(b);
      }
    }

    function syncHolodeckModalUi() {
      const m = modalVp.model;
      if (!m) return;
      if ($('holo-title')) $('holo-title').textContent = m.curatedTitle;
      if ($('holo-fmt')) $('holo-fmt').textContent = m.fmt || '3D';
      if ($('holo-meta')) {
        const stat = m.turnDirs > 1
          ? `${m.turnDirs} angles · ${m.nf} sprites`
          : `${(m.nt || 0).toLocaleString()} tris · ${(m.nv || 0).toLocaleString()} verts · ${m.nf || 1}f`;
        $('holo-meta').textContent = `${m.file || m.id} · ${stat}`;
      }
      if ($('holo-desc')) $('holo-desc').textContent = m.curatedDesc;
      if ($('holo-btn-export')) $('holo-btn-export').textContent = m.isSprite ? 'Export .PNG' : 'Export .GLB';

      const clipSel = $('holo-clip-sel');
      if (clipSel) {
        clipSel.innerHTML = '';
        (m.clips || [{ label: 'Default' }]).forEach((c, idx) => {
          const opt = document.createElement('option');
          opt.value = idx;
          opt.textContent = c.label;
          if (idx === modalVp.clipIdx) opt.selected = true;
          clipSel.appendChild(opt);
        });
      }

      const skinWrap = $('holo-skin-btns');
      if (skinWrap) {
        skinWrap.innerHTML = '';
        if (m.skins && m.skins.length > 1) {
          m.skins.forEach((sk, idx) => {
            const sb = document.createElement('button');
            sb.type = 'button';
            sb.className = 'btn btn--sm' + (idx === modalVp.skinIdx ? ' active' : '');
            sb.textContent = sk.label || `Skin ${idx + 1}`;
            sb.onclick = () => { modalVp.skinIdx = idx; syncHolodeckModalUi(); };
            skinWrap.appendChild(sb);
          });
        }
      }

      if ($('holo-btn-spin')) $('holo-btn-spin').classList.toggle('active', modalVp.spin);
      if ($('holo-btn-wire')) $('holo-btn-wire').classList.toggle('active', modalVp.wire);
      if ($('holo-btn-play')) $('holo-btn-play').textContent = modalVp.playing ? 'Pause' : 'Play';
      if ($('holo-btn-pov')) {
        $('holo-btn-pov').style.display = m.pov ? 'inline-flex' : 'none';
        $('holo-btn-pov').classList.toggle('active', modalVp.povMode);
      }
      const can2d = !!(m.isSprite || (m.fmt && m.fmt.includes('2D')));
      if ($('holo-btn-2d')) {
        $('holo-btn-2d').style.display = can2d ? 'inline-flex' : 'none';
        $('holo-btn-2d').classList.toggle('active', modalVp.pix2d && can2d);
      }
      if (holoStage) holoStage.classList.toggle('pix2d', modalVp.pix2d && can2d);

      const scrub = $('holo-scrub');
      if (scrub) {
        const c = (m.clips && m.clips[modalVp.clipIdx]) || { start: 0, count: 1 };
        const maxF = c.sprMode ? Math.max(0, c.sprMode.fpd - 1) : Math.max(0, (m.nf || 1) - 1);
        scrub.max = String(maxF);
      }
    }

    async function openHolodeckModal(modelId, skinIdx, clipIdx, povMode) {
      const m = modelById[modelId] || galleryModels[0];
      modalVp.model = m;
      modalVp.skinIdx = skinIdx || 0;
      modalVp.clipIdx = clipIdx || 0;
      modalVp.povMode = !!povMode && !!m.pov;
      modalVp.spin = !modalVp.povMode;
      modalVp.pix2d = false;
      modalVp.playing = true;
      modalVp.cam = defaultOrbitForModel(m, 0.95);

      if (holoModal) holoModal.classList.add('open');
      document.body.classList.add('holodeck-open');
      populateHolodeckSidebar($('holo-search') ? $('holo-search').value : '');
      syncHolodeckModalUi();

      await fetchAndUploadModel(m);
      if (modalVp.model.id === m.id) {
        modalVp.cam = defaultOrbitForModel(m, 0.95);
        syncHolodeckModalUi();
      }
    }

    function closeHolodeckModal() {
      if (holoModal) holoModal.classList.remove('open');
      document.body.classList.remove('holodeck-open');
    }

    if ($('holo-close')) $('holo-close').onclick = closeHolodeckModal;
    if ($('holo-search')) $('holo-search').oninput = (e) => populateHolodeckSidebar(e.target.value);
    if ($('holo-clip-sel')) {
      $('holo-clip-sel').onchange = (e) => {
        modalVp.clipIdx = parseInt(e.target.value, 10) || 0;
        syncHolodeckModalUi();
      };
    }
    if ($('holo-btn-spin')) $('holo-btn-spin').onclick = () => { modalVp.spin = !modalVp.spin; syncHolodeckModalUi(); };
    if ($('holo-btn-wire')) $('holo-btn-wire').onclick = () => { modalVp.wire = !modalVp.wire; syncHolodeckModalUi(); };
    if ($('holo-btn-pov')) $('holo-btn-pov').onclick = () => { modalVp.povMode = !modalVp.povMode; syncHolodeckModalUi(); };
    if ($('holo-btn-2d')) $('holo-btn-2d').onclick = () => { modalVp.pix2d = !modalVp.pix2d; syncHolodeckModalUi(); };
    if ($('holo-btn-play')) $('holo-btn-play').onclick = () => { modalVp.playing = !modalVp.playing; syncHolodeckModalUi(); };
    if ($('holo-btn-export')) $('holo-btn-export').onclick = () => exportModalAsset(modalVp);
    if ($('holo-btn-reset')) {
      $('holo-btn-reset').onclick = () => {
        modalVp.cam = defaultOrbitForModel(modalVp.model, 0.95);
        modalVp.spin = !modalVp.povMode;
        syncHolodeckModalUi();
      };
    }
    if ($('holo-scrub')) {
      $('holo-scrub').oninput = (e) => {
        modalVp.playing = false;
        modalVp.manualFrame = parseFloat(e.target.value) || 0;
        syncHolodeckModalUi();
      };
    }

    function draw2DSpritePreview(vp, tSec) {
      if (!holo2dCtx || !holo2dCanvas) return;
      const m = vp.model;
      if (!m._uploaded || !m.surfaces || !m.surfaces.length) return;
      const ms = resolveSurfaceMat(m, m.surfaces[0], vp.skinIdx);
      const tObj = allTextures[ms.tex];
      const img = texImages[ms.tex];
      if (!tObj || !img || !tObj._loaded) return;
      const clip = (m.clips && m.clips[vp.clipIdx]) || { start: 0, count: 1 };
      let tile = 0;
      if (clip.sprMode) {
        tile = computeSpriteTile(m, vp.cam.az, clip, tSec, vp.speed, vp.playing ? null : vp.manualFrame);
      } else if (ms.animFps > 0) {
        tile = Math.floor(tSec * ms.animFps) % (tObj.count || 1);
      }
      const count = tObj.count || (tObj.cols * tObj.rows) || 1;
      const k = ((tile % count) + count) % count;
      const c = k % tObj.cols, r = Math.floor(k / tObj.cols);
      const pad = tObj.pad || 0;
      const sx = c * (tObj.tileW + 2 * pad) + pad;
      const sy = r * (tObj.tileH + 2 * pad) + pad;
      if (holo2dCanvas.width !== tObj.tileW || holo2dCanvas.height !== tObj.tileH) {
        holo2dCanvas.width = tObj.tileW;
        holo2dCanvas.height = tObj.tileH;
      }
      holo2dCtx.clearRect(0, 0, tObj.tileW, tObj.tileH);
      holo2dCtx.imageSmoothingEnabled = false;
      holo2dCtx.drawImage(img, sx, sy, tObj.tileW, tObj.tileH, 0, 0, tObj.tileW, tObj.tileH);
    }

    // ==================== 60FPS SCISSORED RENDER LOOP ====================
    const topbarEl = document.querySelector('.topbar');
    let lastTs = performance.now();
    function frame(now) {
      const dt = Math.min(0.08, (now - lastTs) * 0.001);
      lastTs = now;
      const tSec = now * 0.001;

      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const cRect = canvas.getBoundingClientRect();
      const cssW = Math.max(1, cRect.width || window.innerWidth);
      const cssH = Math.max(1, cRect.height || window.innerHeight);
      const cw = Math.round(cssW * dpr);
      const ch = Math.round(cssH * dpr);
      if (canvas.width !== cw || canvas.height !== ch) {
        canvas.width = cw;
        canvas.height = ch;
      }

      gl.disable(gl.SCISSOR_TEST);
      gl.viewport(0, 0, cw, ch);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

      const lbOpen = $('lightbox-modal') && $('lightbox-modal').classList.contains('open');
      const holoOpen = holoModal && holoModal.classList.contains('open');

      if (!lbOpen) {
        gl.enable(gl.SCISSOR_TEST);
        if (holoOpen && holoStage) {
          if (modalVp.spin && !modalVp.povMode) modalVp.cam.az += dt * 0.55;
          if (modalVp.pix2d && (modalVp.model.isSprite || (modalVp.model.fmt && modalVp.model.fmt.includes('2D')))) {
            draw2DSpritePreview(modalVp, tSec);
          } else {
            const r = holoStage.getBoundingClientRect();
            if (r.width > 12 && r.height > 12) {
              const vx = Math.round((r.left - cRect.left) * dpr);
              const vy = Math.round((cRect.bottom - r.bottom) * dpr);
              const vw = Math.round(r.width * dpr);
              const vh = Math.round(r.height * dpr);
              modalVp.aspect = vw / Math.max(1, vh);
              gl.viewport(vx, vy, vw, vh);
              gl.scissor(vx, vy, vw, vh);
              renderViewportScene(modalVp, tSec, true);
            }
          }
        } else {
          const topClipPx = topbarEl ? Math.max(cRect.top, topbarEl.getBoundingClientRect().bottom) : cRect.top;
          for (const vp of inlineViewports) {
            if (!vp.model._uploaded) continue;
            const r = vp.stage.getBoundingClientRect();
            if (r.bottom <= topClipPx + 2 || r.top >= cRect.bottom - 2 || r.right <= cRect.left + 2 || r.left >= cRect.right - 2) continue;
            if (r.width < 16 || r.height < 16) continue;
            if (vp.spin && !vp.povMode) {
              if (vp.model.fmt === '2D VIDEO') {
                vp.cam.az = 3.14 + Math.sin(tSec * 0.95 + vp.model.idx) * 0.26;
              } else {
                vp.cam.az += dt * 0.52;
              }
            }

            const vx = Math.round((r.left - cRect.left) * dpr);
            const vy = Math.round((cRect.bottom - r.bottom) * dpr);
            const vw = Math.round(r.width * dpr);
            const vh = Math.round(r.height * dpr);

            // Clamp scissor strictly inside card border & below sticky topbar
            const sx = Math.ceil((r.left - cRect.left) * dpr);
            const sr = Math.floor((r.right - cRect.left) * dpr);
            const sw = Math.max(0, sr - sx);
            const visTop = Math.max(r.top, topClipPx);
            const visBot = Math.min(r.bottom, cRect.bottom);
            const sy = Math.ceil((cRect.bottom - visBot) * dpr);
            const st = Math.floor((cRect.bottom - visTop) * dpr);
            const sh = Math.max(0, st - sy);
            if (sw <= 2 || sh <= 2) continue;

            vp.aspect = vw / Math.max(1, vh);
            gl.viewport(vx, vy, vw, vh);
            gl.scissor(sx, sy, sw, sh);
            renderViewportScene(vp, tSec, false);
          }
        }
        gl.disable(gl.SCISSOR_TEST);
      }

      requestAnimationFrame(frame);
    }
    requestAnimationFrame(frame);

    window.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        closeLightbox();
        closeHolodeckModal();
      } else if ($('lightbox-modal') && $('lightbox-modal').classList.contains('open')) {
        if (e.key === 'ArrowLeft') stepLightbox(-1);
        else if (e.key === 'ArrowRight') stepLightbox(+1);
      }
    });
  }

  document.addEventListener('DOMContentLoaded', () => {
    initLightbox();
    initGallery().catch((err) => console.error('Gallery init error:', err));
  });
})();
