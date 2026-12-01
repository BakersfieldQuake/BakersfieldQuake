"""Build 18 Longer, Unhinged Pure Office Slapstick Parkour animations for classic Quake Ranger (`progs/player_id1.mdl`).

Animations (appended into `progs/player_id1.mdl` via `build_player_deaths.py`):
  Spider Wall, Ceiling & Sprint Loops (20 fps, seamless loops):
    1.  pk_wall_strut       : Over-the-top chest-out high-knee wall power-walk (24f loop)
    2.  pk_spider_crawl     : Unhinged splayed 4-limb gremlin spider scuttle (18f loop)
    3.  pk_ceil_stroll      : Smug hands-behind-back upside-down Sunday stroll (24f loop)
    4.  pk_sprint           : Full 45-deg forward Naruto-arm panic hallway sprint (16f loop)

  14 Multi-Beat Slapstick Tricks (40..52 frames = 2.0..2.6s each @ 20 fps):
    5.  pk_couch_flop       : Huge starfish belly-flop dive -> double bounce -> worm squirm (44f)
    6.  pk_somersault       : Crooked double forward somersault -> dizzy butt-sit sway (42f)
    7.  pk_car_thumbsup     : Intense windup -> 2-inch micro-hop -> shameless fist-pump flex (44f)
    8.  pk_leapfrog         : Giant split-straddle vault -> stuck in painful floor splits panic (40f)
    9.  pk_gainer_360       : Andy's double-360 helicopter spin + backflip windmill disaster (48f)
    10. pk_box_crash        : Confident swan-dive -> head-first vertical floor plunge + 1s leg tantrum (52f)
    11. pk_speed_plank      : Stiff-as-a-board human surfboard log-roll skim (40f)
    12. pk_jazz_stick       : Deep trembling squat -> explosive Olympic jazz-hands pose-off (42f)
    13. pk_piggyback_fail   : Phantom piggyback bronco ride clutching imaginary shoulders (44f)
    14. pk_cartwheel_fail   : Botched slow-mo sideways cartwheel -> faceplant slide -> casual pop-up (44f)
    15. pk_breakdance_freeze: Spontaneous upside-down 720-deg breakdance leg-helicopter headspin (48f)
    16. pk_desk_scramble    : Frantic invisible mountain-of-desks swimming/clawing scramble (42f)
    17. pk_moonwalk_slide   : Zero-friction 45-deg heel-slide -> backwards moonwalk strut (40f)
    18. pk_banana_slip      : Cartoon Looney-Tunes foot-in-air slip -> suspended kick -> flat back-slam (46f)
"""
import math
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import build_player_deaths as bpd


def _clamp01(t):
    return max(0.0, min(1.0, t))


def _loop_phase(i, n):
    return (i / float(n)) * 2.0 * math.pi


def _gen_pk_wall_strut(rig):
    """1. Over-the-top arrogant Sunday power-walk upright on a vertical wall."""
    n = 24
    frames = []
    for i in range(n):
        ph = _loop_phase(i, n)
        s = math.sin(ph)
        c = math.cos(ph)
        l_up = max(0.0, s)
        r_up = max(0.0, -s)
        bob = 3.5 * abs(c)
        p = bpd._base_pose(
            spine_pitch=-16.0 + 4.0 * math.cos(2.0 * ph),
            spine_yaw=16.0 * s,
            spine_roll=-10.0 * s,
            pelvis_pitch=-6.0,
            head_pitch=-12.0 + 4.0 * math.sin(2.0 * ph),
            head_yaw=-14.0 * s,
            la_pitch=16.0 - 82.0 * s,
            la_abd=28.0,
            la_elbow=68.0 + 26.0 * max(0.0, -s),
            ra_pitch=16.0 + 82.0 * s,
            ra_abd=28.0,
            ra_elbow=68.0 + 26.0 * max(0.0, s),
            ll_pitch=10.0 + 76.0 * s,
            ll_abd=10.0,
            ll_knee=10.0 + 86.0 * l_up,
            ll_ankle=-18.0 * s,
            rl_pitch=10.0 - 76.0 * s,
            rl_abd=10.0,
            rl_knee=10.0 + 86.0 * r_up,
            rl_ankle=18.0 * s,
            body_z=bob,
            floor_clamp=1.0,
            weapon_scale=0.0,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_wall_strut",
        "cat": "pk_wall_strut",
        "title": "Wall Arrogant Power-Strut",
        "desc": "Knee-to-chest marching stride with huge swinging arms sticking straight out from a wall.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_spider_crawl(rig):
    """2. Unhinged widely-splayed 4-limb gremlin crawl scrambling up buildings."""
    n = 18
    frames = []
    for i in range(n):
        ph = _loop_phase(i, n)
        s = math.sin(ph)
        c = math.cos(ph)
        p = bpd._base_pose(
            spine_pitch=56.0 + 8.0 * math.sin(2.0 * ph),
            spine_yaw=24.0 * s,
            spine_roll=12.0 * c,
            pelvis_pitch=34.0,
            head_pitch=-50.0 + 8.0 * math.cos(2.0 * ph),
            head_yaw=28.0 * c,
            head_roll=-16.0 * s,
            la_pitch=116.0 + 44.0 * s,
            la_abd=68.0 + 14.0 * c,
            la_elbow=64.0 + 30.0 * max(0.0, -s),
            ra_pitch=116.0 - 44.0 * s,
            ra_abd=68.0 - 14.0 * c,
            ra_elbow=64.0 + 30.0 * max(0.0, s),
            ll_pitch=58.0 - 44.0 * s,
            ll_abd=58.0 + 12.0 * s,
            ll_yaw=-24.0,
            ll_knee=88.0 + 28.0 * max(0.0, -s),
            rl_pitch=58.0 + 44.0 * s,
            rl_abd=58.0 - 12.0 * s,
            rl_yaw=-24.0,
            rl_knee=88.0 + 28.0 * max(0.0, s),
            body_z=-5.0 + 3.0 * abs(s),
            floor_clamp=1.0,
            weapon_scale=0.0,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_spider_crawl",
        "cat": "pk_spider_crawl",
        "title": "Unhinged Gremlin Spider Crawl",
        "desc": "Widely splayed 4-limb raccoon scramble looking frantically left and right on walls.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_ceil_stroll(rig):
    """3. Smug hands-behind-back upside-down Sunday stroll on ceilings."""
    n = 24
    frames = []
    for i in range(n):
        ph = _loop_phase(i, n)
        s = math.sin(ph)
        c = math.cos(ph)
        p = bpd._base_pose(
            spine_pitch=-14.0,
            spine_yaw=12.0 * s,
            spine_roll=10.0 * c,
            pelvis_pitch=-6.0,
            head_pitch=-14.0 + 6.0 * math.sin(2.0 * ph),
            head_yaw=32.0 * s,
            la_pitch=-46.0 + 8.0 * s,
            la_abd=12.0,
            la_elbow=88.0,
            ra_pitch=-46.0 - 8.0 * s,
            ra_abd=12.0,
            ra_elbow=88.0,
            ll_pitch=12.0 + 58.0 * s,
            ll_abd=10.0,
            ll_knee=12.0 + 62.0 * max(0.0, s),
            rl_pitch=12.0 - 58.0 * s,
            rl_abd=10.0,
            rl_knee=12.0 + 62.0 * max(0.0, -s),
            body_z=2.8 * abs(c),
            floor_clamp=1.0,
            weapon_scale=0.0,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_ceil_stroll",
        "cat": "pk_ceil_stroll",
        "title": "Upside-Down Smug Ceiling Stroll",
        "desc": "Hands locked calmly behind his back taking a jaunty Sunday stroll upside down.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_sprint(rig):
    """4. Full 45-degree forward Naruto-wings office hallway sprint."""
    n = 16
    frames = []
    for i in range(n):
        ph = _loop_phase(i, n)
        s = math.sin(ph)
        c = math.cos(ph)
        p = bpd._base_pose(
            spine_pitch=44.0 + 5.0 * math.sin(2.0 * ph),
            spine_yaw=14.0 * s,
            spine_roll=8.0 * s,
            pelvis_pitch=24.0,
            head_pitch=-38.0 + 6.0 * math.cos(2.0 * ph),
            la_pitch=-98.0 + 16.0 * s,
            la_abd=36.0 + 10.0 * c,
            la_elbow=16.0,
            ra_pitch=-98.0 - 16.0 * s,
            ra_abd=36.0 + 10.0 * c,
            ra_elbow=16.0,
            ll_pitch=16.0 + 74.0 * s,
            ll_abd=10.0,
            ll_knee=22.0 + 82.0 * max(0.0, s),
            rl_pitch=16.0 - 74.0 * s,
            rl_abd=10.0,
            rl_knee=22.0 + 82.0 * max(0.0, -s),
            body_z=4.2 * abs(c),
            floor_clamp=1.0,
            weapon_scale=0.0,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_sprint",
        "cat": "pk_sprint",
        "title": "Naruto-Wings Office Sprint",
        "desc": "Torso pitched 45 degrees forward with both arms swept straight back at full speed.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_couch_flop(rig):
    """5. Michael's Couch Belly-Flop: huge dive -> double splat bounce -> worm squirm -> scramble (44f)."""
    n = 44
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        # 0..0.12 windup -> 0.12..0.38 high starfish dive -> 0.38..0.80 flat splat + double worm bounce -> 0.80..1.0 pop up
        crouch = math.sin(_clamp01(t / 0.13) * math.pi) if t < 0.13 else 0.0
        dive_env = bpd._smoothstep((t - 0.08) / 0.12) * (1.0 - bpd._smoothstep((t - 0.78) / 0.14))
        air_arc = math.sin(_clamp01((t - 0.10) / 0.30) * math.pi) if 0.10 <= t <= 0.40 else 0.0
        b1 = math.sin(_clamp01((t - 0.40) / 0.16) * math.pi) if 0.40 <= t <= 0.56 else 0.0
        b2 = math.sin(_clamp01((t - 0.56) / 0.16) * math.pi) if 0.56 <= t <= 0.72 else 0.0
        worm = math.sin((t - 0.40) * 32.0) * (1.0 if 0.40 <= t <= 0.78 else 0.0)
        scramble = math.sin(_clamp01((t - 0.76) / 0.18) * math.pi) if 0.76 <= t <= 0.94 else 0.0

        p = bpd._base_pose(
            spine_pitch=24.0 * crouch - 24.0 * dive_env + 34.0 * b1 + 28.0 * b2 + 40.0 * scramble,
            pelvis_pitch=14.0 * crouch - 10.0 * dive_env + 22.0 * scramble,
            head_pitch=-62.0 * dive_env - 22.0 * b1,
            head_yaw=20.0 * worm,
            la_pitch=150.0 * dive_env + 24.0 * worm,
            la_abd=16.0 + 68.0 * dive_env,
            la_elbow=16.0 + 48.0 * scramble,
            ra_pitch=150.0 * dive_env - 24.0 * worm,
            ra_abd=16.0 + 68.0 * dive_env,
            ra_elbow=16.0 + 48.0 * scramble,
            ll_pitch=-16.0 * dive_env + 42.0 * b1 + 36.0 * scramble,
            ll_abd=8.0 + 48.0 * dive_env,
            ll_knee=14.0 + 54.0 * crouch + 72.0 * b1 + 58.0 * b2 + 60.0 * scramble,
            rl_pitch=-16.0 * dive_env + 42.0 * b2 + 24.0 * scramble,
            rl_abd=8.0 + 48.0 * dive_env,
            rl_knee=14.0 + 54.0 * crouch + 72.0 * b2 + 58.0 * b1 + 60.0 * scramble,
            body_pitch=90.0 * dive_env + 14.0 * worm * 0.4 + 26.0 * scramble,
            body_roll=14.0 * worm,
            body_z=24.0 * air_arc + 8.0 * b1 + 5.0 * b2,
            floor_clamp=1.0 if t >= 0.39 else 0.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_couch_flop",
        "cat": "pk_couch_flop",
        "title": "Starfish Belly-Flop + Worm Bounce",
        "desc": "Dives high horizontally like a flying starfish, smacks flat, bounces like a fish, and squirms up.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_somersault(rig):
    """6. Clumsy DOUBLE corridor somersault -> lands sitting on butt dizzy swaying (42f)."""
    n = 42
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        # 0..0.56 messy 720-deg double roll -> 0.56..0.84 sitting on butt dizzy -> 0.84..1.0 stagger up
        roll_u = bpd._smootherstep(_clamp01((t - 0.06) / 0.50))
        tuck = math.sin(_clamp01((t - 0.04) / 0.54) * math.pi)
        dizzy = bpd._smoothstep((t - 0.52) / 0.10) * (1.0 - bpd._smoothstep((t - 0.82) / 0.12))
        sway = math.sin(t * 26.0) * dizzy

        p = bpd._base_pose(
            spine_pitch=48.0 * tuck + 18.0 * dizzy,
            spine_roll=22.0 * sway,
            pelvis_pitch=34.0 * tuck - 32.0 * dizzy,
            head_pitch=36.0 * tuck + 16.0 * dizzy,
            head_yaw=28.0 * sway,
            head_roll=24.0 * sway,
            la_pitch=88.0 * tuck + 110.0 * dizzy,
            la_abd=24.0 + 36.0 * dizzy,
            la_elbow=90.0 * tuck + 96.0 * dizzy,
            ra_pitch=88.0 * tuck + 110.0 * dizzy,
            ra_abd=24.0 + 36.0 * dizzy,
            ra_elbow=90.0 * tuck + 96.0 * dizzy,
            ll_pitch=76.0 * tuck + 74.0 * dizzy,
            ll_abd=14.0 + 24.0 * dizzy,
            ll_knee=106.0 * tuck + 22.0 * dizzy,
            rl_pitch=76.0 * tuck + 74.0 * dizzy,
            rl_abd=14.0 + 24.0 * dizzy,
            rl_knee=106.0 * tuck + 22.0 * dizzy,
            body_pitch=720.0 * roll_u,
            body_roll=28.0 * math.sin(roll_u * 2.0 * math.pi),
            body_yaw=22.0 * math.sin(roll_u * 2.0 * math.pi),
            body_z=8.0 * tuck - 4.0 * dizzy,
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_somersault",
        "cat": "pk_somersault",
        "title": "Double Botched Somersault + Dizzy Sit",
        "desc": "Trips into two crooked forward rolls and lands flat on his butt swaying dizzy.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_car_thumbsup(rig):
    """7. Huge windup -> 2-inch micro-hop -> shameless double fist-pump & left-right flexing (44f)."""
    n = 44
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        windup = math.sin(_clamp01(t / 0.22) * math.pi) if t < 0.22 else 0.0
        hop = math.sin(_clamp01((t - 0.20) / 0.14) * math.pi) if 0.20 <= t <= 0.34 else 0.0
        celeb = bpd._smoothstep((t - 0.32) / 0.10) * (1.0 - bpd._smoothstep((t - 0.84) / 0.10))
        pump = math.sin((t - 0.34) * 28.0) * celeb

        p = bpd._base_pose(
            spine_pitch=34.0 * windup - 24.0 * celeb,
            spine_yaw=24.0 * math.sin((t - 0.35) * 14.0) * celeb,
            pelvis_pitch=22.0 * windup - 12.0 * celeb,
            head_pitch=-18.0 * celeb,
            head_yaw=30.0 * math.sin((t - 0.35) * 12.0) * celeb,
            la_pitch=-44.0 * windup + (140.0 + 30.0 * pump) * celeb,
            la_abd=16.0 + 52.0 * celeb,
            la_elbow=16.0 + 48.0 * max(0.0, -pump),
            ra_pitch=-44.0 * windup + (140.0 - 30.0 * pump) * celeb,
            ra_abd=16.0 + 52.0 * celeb,
            ra_elbow=16.0 + 48.0 * max(0.0, pump),
            ll_pitch=26.0 * windup - 10.0 * celeb,
            ll_abd=8.0 + 28.0 * celeb,
            ll_knee=14.0 + 78.0 * windup + 34.0 * hop,
            rl_pitch=26.0 * windup + 12.0 * celeb,
            rl_abd=8.0 + 28.0 * celeb,
            rl_knee=14.0 + 78.0 * windup + 34.0 * hop,
            body_z=5.0 * hop,
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_car_thumbsup",
        "cat": "pk_car_thumbsup",
        "title": "Micro-Hop + Shameless Celebration",
        "desc": "Giant Olympic windup for a 2-inch hop, followed by shameless double fist-pumping.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_leapfrog(rig):
    """8. Playground Leapfrog into painful over-wide floor splits + hand-waving panic (40f)."""
    n = 40
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        frog = math.sin(_clamp01((t - 0.06) / 0.34) * math.pi) if 0.06 <= t <= 0.40 else 0.0
        splits = bpd._smoothstep((t - 0.34) / 0.10) * (1.0 - bpd._smoothstep((t - 0.80) / 0.12))
        panic = math.sin((t - 0.36) * 34.0) * splits

        p = bpd._base_pose(
            spine_pitch=42.0 * frog - 16.0 * splits,
            spine_roll=10.0 * panic,
            pelvis_pitch=24.0 * frog,
            head_pitch=-28.0 * frog - 20.0 * splits,
            head_yaw=24.0 * panic,
            la_pitch=56.0 * frog + (110.0 + 40.0 * panic) * splits,
            la_abd=18.0 + 22.0 * frog + 48.0 * splits,
            la_elbow=16.0 + 36.0 * splits,
            ra_pitch=56.0 * frog + (110.0 - 40.0 * panic) * splits,
            ra_abd=18.0 + 22.0 * frog + 48.0 * splits,
            ra_elbow=16.0 + 36.0 * splits,
            ll_pitch=68.0 * frog + 18.0 * splits,
            ll_abd=8.0 + 68.0 * frog + 78.0 * splits,
            ll_yaw=-24.0 * (frog + splits),
            ll_knee=14.0 + 54.0 * frog + 12.0 * splits,
            rl_pitch=68.0 * frog + 18.0 * splits,
            rl_abd=8.0 + 68.0 * frog + 78.0 * splits,
            rl_yaw=-24.0 * (frog + splits),
            rl_knee=14.0 + 54.0 * frog + 12.0 * splits,
            body_z=22.0 * frog,
            floor_clamp=1.0 if t >= 0.36 else 0.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_leapfrog",
        "cat": "pk_leapfrog",
        "title": "Leapfrog into Painful Splits",
        "desc": "Giant frog straddle jump that lands straight into accidental floor splits with panic waving.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_gainer_360(rig):
    """9. Andy's 720-spin + backflip helicopter windmill disaster (48f)."""
    n = 48
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        crouch = math.sin(_clamp01(t / 0.14) * math.pi) if t < 0.14 else 0.0
        air_u = _clamp01((t - 0.10) / 0.72)
        spin_u = bpd._smootherstep(air_u)
        tuck = math.sin(air_u * math.pi) if 0.10 <= t <= 0.82 else 0.0
        wobble = math.sin((t - 0.80) * 24.0) * (1.0 - _clamp01((t - 0.94) / 0.06)) if t >= 0.80 else 0.0
        wm = t * 38.0

        p = bpd._base_pose(
            spine_pitch=28.0 * crouch - 16.0 * tuck + 22.0 * abs(wobble),
            spine_roll=18.0 * wobble,
            pelvis_pitch=18.0 * crouch - 10.0 * tuck,
            head_pitch=-28.0 * tuck,
            la_pitch=108.0 * tuck + 74.0 * math.sin(wm) * tuck + 60.0 * wobble,
            la_abd=24.0 + 56.0 * tuck + 30.0 * abs(wobble),
            la_elbow=22.0,
            ra_pitch=108.0 * tuck - 74.0 * math.sin(wm) * tuck - 60.0 * wobble,
            ra_abd=24.0 + 56.0 * tuck + 30.0 * abs(wobble),
            ra_elbow=22.0,
            ll_pitch=58.0 * tuck + 38.0 * math.cos(wm) * tuck + 26.0 * crouch,
            ll_abd=10.0 + 32.0 * tuck,
            ll_knee=14.0 + 74.0 * crouch + 92.0 * tuck,
            rl_pitch=58.0 * tuck - 38.0 * math.cos(wm) * tuck + 22.0 * crouch,
            rl_abd=10.0 + 32.0 * tuck,
            rl_knee=14.0 + 74.0 * crouch + 92.0 * tuck,
            body_yaw=720.0 * spin_u,
            body_pitch=-360.0 * spin_u,
            body_roll=32.0 * math.sin(air_u * 3.0 * math.pi) + 18.0 * wobble,
            body_z=26.0 * tuck,
            floor_clamp=1.0 if (t < 0.12 or t > 0.80) else 0.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_gainer_360",
        "cat": "pk_gainer_360",
        "title": "Andy 720 Helicopter Backflip",
        "desc": "Double-360 twist + backflip windmilling all limbs like a broken ceiling fan.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_box_crash(rig):
    """10. Confident swan-dive -> nose-first vertical floor plunge + long leg-kicking tantrum (52f)."""
    n = 52
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.05) + max(0.0, (t - 0.91) / 0.09)
        blend_stand = min(1.0, blend_stand)

        # 0..0.18 dive -> 0.18..0.76 stuck upside down kicking -> 0.76..1.0 collapse & stand
        inv_env = bpd._smoothstep((t - 0.06) / 0.14) * (1.0 - bpd._smoothstep((t - 0.74) / 0.16))
        kick_env = math.sin(_clamp01((t - 0.18) / 0.56) * math.pi) if 0.18 <= t <= 0.74 else 0.0
        kick = math.sin(t * 42.0)

        p = bpd._base_pose(
            spine_pitch=26.0 * inv_env,
            head_pitch=28.0 * inv_env,
            la_pitch=148.0 * inv_env,
            la_abd=18.0 + 48.0 * inv_env,
            la_elbow=48.0 * inv_env,
            ra_pitch=148.0 * inv_env,
            ra_abd=18.0 + 48.0 * inv_env,
            ra_elbow=48.0 * inv_env,
            ll_pitch=58.0 * kick * kick_env,
            ll_abd=12.0 + 28.0 * kick_env,
            ll_knee=14.0 + 78.0 * max(0.0, -kick) * kick_env,
            rl_pitch=-58.0 * kick * kick_env,
            rl_abd=12.0 + 28.0 * kick_env,
            rl_knee=14.0 + 78.0 * max(0.0, kick) * kick_env,
            body_pitch=164.0 * inv_env,
            body_roll=22.0 * math.sin(t * 28.0) * kick_env,
            body_z=8.0 * math.sin(_clamp01((t - 0.05) / 0.15) * math.pi),
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_box_crash",
        "cat": "pk_box_crash",
        "title": "Box Plunge + Leg Tantrum",
        "desc": "Plummets vertically nose-first into the floor and kicks his legs helplessly for over a second.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_speed_plank(rig):
    """11. Stiff-as-a-board sideways human surfboard 360 log-roll skim (40f)."""
    n = 40
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        plank = bpd._smoothstep((t - 0.06) / 0.12) * (1.0 - bpd._smoothstep((t - 0.78) / 0.14))
        roll_u = bpd._smootherstep(_clamp01((t - 0.16) / 0.62))
        arc = math.sin(_clamp01((t - 0.05) / 0.82) * math.pi) if 0.05 <= t <= 0.87 else 0.0

        p = bpd._base_pose(
            spine_pitch=-8.0 * plank,
            head_yaw=36.0 * plank,
            ra_pitch=10.0 * plank,
            ra_abd=6.0,
            ra_elbow=6.0,
            la_pitch=10.0 * plank,
            la_abd=6.0,
            la_elbow=6.0,
            ll_pitch=-6.0 * plank,
            ll_abd=4.0,
            ll_knee=6.0,
            rl_pitch=6.0 * plank,
            rl_abd=4.0,
            rl_knee=6.0,
            body_roll=90.0 * plank + 360.0 * roll_u,
            body_pitch=14.0 * plank,
            body_z=22.0 * arc,
            floor_clamp=1.0 if (t < 0.08 or t > 0.86) else 0.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_speed_plank",
        "cat": "pk_speed_plank",
        "title": "Human Surfboard Log-Roll",
        "desc": "Freezes completely rigid with arms pinned to his sides and log-rolls 360 degrees mid-air.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_jazz_stick(rig):
    """12. Deep trembling landing squat -> explosive Olympic jazz-hands judge pose-off (42f)."""
    n = 42
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        squat = bpd._smoothstep((t - 0.04) / 0.12) * (1.0 - bpd._smoothstep((t - 0.78) / 0.14))
        jazz = bpd._smoothstep((t - 0.22) / 0.12) * (1.0 - bpd._smoothstep((t - 0.80) / 0.14))
        shake = math.sin(t * 36.0) * jazz

        p = bpd._base_pose(
            spine_pitch=24.0 * squat - 28.0 * jazz,
            spine_yaw=22.0 * math.sin((t - 0.22) * 14.0) * jazz,
            pelvis_pitch=18.0 * squat,
            head_pitch=-26.0 * jazz,
            head_yaw=32.0 * math.sin((t - 0.22) * 14.0) * jazz,
            la_pitch=(102.0 + 18.0 * shake) * jazz,
            la_abd=16.0 + 68.0 * jazz,
            la_elbow=10.0,
            ra_pitch=(102.0 - 18.0 * shake) * jazz,
            ra_abd=16.0 + 68.0 * jazz,
            ra_elbow=10.0,
            ll_pitch=42.0 * squat,
            ll_abd=16.0 * squat,
            ll_knee=14.0 + 78.0 * squat,
            rl_pitch=34.0 * squat,
            rl_abd=16.0 * squat,
            rl_knee=14.0 + 78.0 * squat,
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_jazz_stick",
        "cat": "pk_jazz_stick",
        "title": "10.0 Olympic Jazz-Hands Pose",
        "desc": "Drops into a deep trembling landing squat then explodes into shaking Olympic jazz-hands.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_piggyback_fail(rig):
    """13. Phantom piggyback bronco ride: clutches invisible shoulders & kicks heels mid-air (44f)."""
    n = 44
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        ride = bpd._smoothstep((t - 0.08) / 0.12) * (1.0 - bpd._smoothstep((t - 0.72) / 0.16))
        buck = math.sin(t * 28.0) * ride
        fall = math.sin(_clamp01((t - 0.70) / 0.22) * math.pi) if 0.70 <= t <= 0.92 else 0.0

        p = bpd._base_pose(
            spine_pitch=26.0 * ride + 14.0 * buck - 32.0 * fall,
            pelvis_pitch=16.0 * ride - 18.0 * fall,
            head_pitch=-22.0 * ride + 18.0 * fall,
            la_pitch=88.0 * ride + 24.0 * buck,
            la_abd=24.0 + 18.0 * ride,
            la_elbow=68.0 * ride,
            ra_pitch=88.0 * ride - 24.0 * buck,
            ra_abd=24.0 + 18.0 * ride,
            ra_elbow=68.0 * ride,
            ll_pitch=52.0 * ride + 28.0 * buck,
            ll_abd=8.0 + 52.0 * ride,
            ll_knee=16.0 + 82.0 * ride,
            rl_pitch=52.0 * ride - 28.0 * buck,
            rl_abd=8.0 + 52.0 * ride,
            rl_knee=16.0 + 82.0 * ride,
            body_pitch=12.0 * buck - 48.0 * fall,
            body_z=18.0 * ride + 4.0 * abs(buck),
            floor_clamp=1.0 if (t < 0.10 or t > 0.74) else 0.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_piggyback_fail",
        "cat": "pk_piggyback_fail",
        "title": "Phantom Piggyback Bronco Ride",
        "desc": "Leaps onto an imaginary coworker's back, rides them like a bull, and tumbles off backward.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_cartwheel_fail(rig):
    """14. Botched slow-mo sideways cartwheel -> flat sideways faceplant -> casual pop-up (44f)."""
    n = 44
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        spin_u = bpd._smoothstep((t - 0.08) / 0.44)
        splat = bpd._smoothstep((t - 0.48) / 0.10) * (1.0 - bpd._smoothstep((t - 0.78) / 0.14))
        star = math.sin(_clamp01((t - 0.06) / 0.46) * math.pi) if 0.06 <= t <= 0.52 else 0.0

        p = bpd._base_pose(
            spine_pitch=10.0 * splat,
            head_pitch=-30.0 * splat,
            la_pitch=60.0 * star + 90.0 * splat,
            la_abd=16.0 + 74.0 * (star + splat),
            la_elbow=14.0,
            ra_pitch=60.0 * star + 90.0 * splat,
            ra_abd=16.0 + 74.0 * (star + splat),
            ra_elbow=14.0,
            ll_pitch=10.0 * splat,
            ll_abd=8.0 + 48.0 * star + 22.0 * splat,
            ll_knee=12.0 + 26.0 * splat,
            rl_pitch=10.0 * splat,
            rl_abd=8.0 + 48.0 * star + 22.0 * splat,
            rl_knee=12.0 + 26.0 * splat,
            body_roll=450.0 * spin_u * (1.0 - bpd._smoothstep((t - 0.78) / 0.14)) + 90.0 * splat,
            body_pitch=45.0 * splat,
            body_z=16.0 * star,
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_cartwheel_fail",
        "cat": "pk_cartwheel_fail",
        "title": "Botched Cartwheel Faceplant",
        "desc": "Flails through a crooked sideways cartwheel, whiffs the landing, and slides flat on his face.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_breakdance_freeze(rig):
    """15. Spontaneous upside-down 720-deg breakdance leg-helicopter headspin (48f)."""
    n = 48
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        inv = bpd._smoothstep((t - 0.06) / 0.14) * (1.0 - bpd._smoothstep((t - 0.76) / 0.14))
        spin_u = bpd._smootherstep(_clamp01((t - 0.14) / 0.64))
        v_open = math.sin(_clamp01((t - 0.14) / 0.66) * math.pi) if 0.14 <= t <= 0.80 else 0.0

        p = bpd._base_pose(
            spine_pitch=-12.0 * inv,
            head_pitch=16.0 * inv,
            la_pitch=34.0 * inv,
            la_abd=16.0 + 68.0 * inv,
            la_elbow=22.0,
            ra_pitch=34.0 * inv,
            ra_abd=16.0 + 68.0 * inv,
            ra_elbow=22.0,
            ll_pitch=24.0 * v_open,
            ll_abd=8.0 + 68.0 * v_open,
            ll_knee=12.0 + 24.0 * v_open,
            rl_pitch=-24.0 * v_open,
            rl_abd=8.0 + 68.0 * v_open,
            rl_knee=12.0 + 24.0 * v_open,
            body_pitch=168.0 * inv,
            body_yaw=720.0 * spin_u,
            body_z=4.0 * inv,
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_breakdance_freeze",
        "cat": "pk_breakdance_freeze",
        "title": "Breakdance 720 Headspin Helicopter",
        "desc": "Drops onto his helmet mid-run and helicopters his wide-open legs 720 degrees.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_desk_scramble(rig):
    """16. Panicked invisible mountain-of-desks swimming/clawing scramble (42f)."""
    n = 42
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        climb = bpd._smoothstep((t - 0.06) / 0.10) * (1.0 - bpd._smoothstep((t - 0.78) / 0.14))
        ph = t * 34.0
        s = math.sin(ph)

        p = bpd._base_pose(
            spine_pitch=52.0 * climb,
            spine_yaw=16.0 * s * climb,
            pelvis_pitch=30.0 * climb,
            head_pitch=-42.0 * climb,
            la_pitch=(105.0 + 52.0 * s) * climb,
            la_abd=24.0 + 22.0 * climb,
            la_elbow=48.0 * climb,
            ra_pitch=(105.0 - 52.0 * s) * climb,
            ra_abd=24.0 + 22.0 * climb,
            ra_elbow=48.0 * climb,
            ll_pitch=(48.0 - 44.0 * s) * climb,
            ll_abd=16.0 + 24.0 * climb,
            ll_knee=14.0 + (78.0 + 24.0 * max(0.0, -s)) * climb,
            rl_pitch=(48.0 + 44.0 * s) * climb,
            rl_abd=16.0 + 24.0 * climb,
            rl_knee=14.0 + (78.0 + 24.0 * max(0.0, s)) * climb,
            body_pitch=16.0 * climb,
            body_z=14.0 * math.sin(_clamp01((t - 0.08) / 0.70) * math.pi),
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_desk_scramble",
        "cat": "pk_desk_scramble",
        "title": "Panicked Desk-Mountain Scramble",
        "desc": "Claws furiously through mid-air on all fours as if scaling a mountain of reception desks.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_moonwalk_slide(rig):
    """17. Zero-friction 45-deg heel-slide with windmilling arms -> backwards moonwalk (40f)."""
    n = 40
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.06) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        slide = bpd._smoothstep((t - 0.06) / 0.12) * (1.0 - bpd._smoothstep((t - 0.56) / 0.14))
        moon = bpd._smoothstep((t - 0.54) / 0.10) * (1.0 - bpd._smoothstep((t - 0.84) / 0.10))
        wm = t * 34.0
        ms = math.sin(t * 28.0)

        p = bpd._base_pose(
            spine_pitch=-38.0 * slide + 10.0 * moon,
            spine_yaw=16.0 * ms * moon,
            pelvis_pitch=-22.0 * slide,
            head_pitch=24.0 * slide - 10.0 * moon,
            la_pitch=(84.0 + 68.0 * math.sin(wm)) * slide - 20.0 * ms * moon,
            la_abd=24.0 + 48.0 * slide,
            la_elbow=22.0 + 40.0 * moon,
            ra_pitch=(84.0 - 68.0 * math.sin(wm)) * slide + 20.0 * ms * moon,
            ra_abd=24.0 + 48.0 * slide,
            ra_elbow=22.0 + 40.0 * moon,
            ll_pitch=58.0 * slide + 36.0 * ms * moon,
            ll_abd=10.0 + 18.0 * slide,
            ll_knee=10.0 + 42.0 * max(0.0, -ms) * moon,
            rl_pitch=24.0 * slide - 36.0 * ms * moon,
            rl_abd=10.0 + 18.0 * slide,
            rl_knee=18.0 + 44.0 * slide + 42.0 * max(0.0, ms) * moon,
            body_pitch=-26.0 * slide,
            floor_clamp=1.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_moonwalk_slide",
        "cat": "pk_moonwalk_slide",
        "title": "Heel-Slide + Moonwalk Recovery",
        "desc": "Leans back 45 degrees sliding across the floor windmilling arms, then moonwalks upright.",
        "fps": 20,
        "frames": frames,
    }


def _gen_pk_banana_slip(rig):
    """18. Cartoon Looney-Tunes slip: leg shoots straight overhead -> air-cycle -> flat back slam (46f)."""
    n = 46
    frames = []
    for i in range(n):
        t = i / float(n - 1)
        blend_stand = max(0.0, 1.0 - t / 0.05) + max(0.0, (t - 0.90) / 0.10)
        blend_stand = min(1.0, blend_stand)

        # 0..0.18 foot shoots skyward -> 0.18..0.52 suspended horizontal back-cycle -> 0.52..0.78 flat back-slam -> 0.78..1.0 recover
        kick_up = math.sin(_clamp01((t - 0.04) / 0.20) * math.pi) if 0.04 <= t <= 0.24 else 0.0
        hang = bpd._smoothstep((t - 0.14) / 0.10) * (1.0 - bpd._smoothstep((t - 0.72) / 0.14))
        air_c = math.sin(_clamp01((t - 0.16) / 0.36) * math.pi) if 0.16 <= t <= 0.52 else 0.0
        bounce = math.sin(_clamp01((t - 0.52) / 0.18) * math.pi) if 0.52 <= t <= 0.70 else 0.0
        cyc = math.sin(t * 38.0)

        p = bpd._base_pose(
            spine_pitch=-24.0 * kick_up + 22.0 * bounce,
            head_pitch=24.0 * hang,
            la_pitch=(120.0 + 50.0 * cyc) * hang,
            la_abd=24.0 + 48.0 * hang,
            la_elbow=26.0,
            ra_pitch=(120.0 - 50.0 * cyc) * hang,
            ra_abd=24.0 + 48.0 * hang,
            ra_elbow=26.0,
            ll_pitch=128.0 * kick_up + 48.0 * cyc * air_c,
            ll_abd=10.0 + 28.0 * hang,
            ll_knee=10.0 + 58.0 * max(0.0, -cyc) * air_c,
            rl_pitch=24.0 * kick_up - 48.0 * cyc * air_c,
            rl_abd=10.0 + 28.0 * hang,
            rl_knee=10.0 + 58.0 * max(0.0, cyc) * air_c,
            body_pitch=-90.0 * hang - 34.0 * kick_up * (1.0 - hang),
            body_z=22.0 * air_c + 6.0 * bounce,
            floor_clamp=1.0 if (t < 0.14 or t >= 0.50) else 0.0,
            weapon_scale=0.0,
            blend_stand=blend_stand,
        )
        frames.append(rig.pose(p))
    return {
        "id": "pk_banana_slip",
        "cat": "pk_banana_slip",
        "title": "Looney-Tunes Banana Slip",
        "desc": "Boot shoots sky-high, cycles both legs suspended mid-air, then slams flat onto his back.",
        "fps": 20,
        "frames": frames,
    }


def generate_parkour_anims(rig):
    """Return all 18 slapstick parkour animations in fixed QC frame order."""
    anims = [
        _gen_pk_wall_strut(rig),
        _gen_pk_spider_crawl(rig),
        _gen_pk_ceil_stroll(rig),
        _gen_pk_sprint(rig),
        _gen_pk_couch_flop(rig),
        _gen_pk_somersault(rig),
        _gen_pk_car_thumbsup(rig),
        _gen_pk_leapfrog(rig),
        _gen_pk_gainer_360(rig),
        _gen_pk_box_crash(rig),
        _gen_pk_speed_plank(rig),
        _gen_pk_jazz_stick(rig),
        _gen_pk_piggyback_fail(rig),
        _gen_pk_cartwheel_fail(rig),
        _gen_pk_breakdance_freeze(rig),
        _gen_pk_desk_scramble(rig),
        _gen_pk_moonwalk_slide(rig),
        _gen_pk_banana_slip(rig),
    ]
    for a in anims:
        a.setdefault("qc", {})
    return anims


def render_parkour_sheet(mdl_info, anims, out_path):
    """Render an 18-row x 5-col diagnostic contact sheet PNG for visual verification."""
    tris = mdl_info["tris"]
    cw, ch = 260, 210
    cols, rows = 5, len(anims)
    im = Image.new("RGB", (cw * cols, ch * rows), (14, 18, 28))
    dr = ImageDraw.Draw(im)

    yr, pr = math.radians(-68.0), math.radians(14.0)
    cyw, syw = math.cos(yr), math.sin(yr)
    cpt, spt = math.cos(pr), math.sin(pr)

    for r_idx, anim in enumerate(anims):
        nf = len(anim["frames"])
        sample_idxs = [0, nf // 4, nf // 2, (3 * nf) // 4, nf - 1]
        sc = 1.9
        for c_idx, fi in enumerate(sample_idxs):
            ox = c_idx * cw + cw // 2
            oy = r_idx * ch + int(ch * 0.62)
            verts = anim["frames"][fi]
            proj = []
            for vx, vy, vz in verts:
                rx = vx * cyw - vy * syw
                ry = vx * syw + vy * cyw
                px = rx * cpt + vz * spt
                pz = -rx * spt + vz * cpt
                proj.append((ox + ry * sc, oy - pz * sc, px))
            draw_tris = []
            for _, v0, v1, v2 in tris:
                p0, p1, p2 = verts[v0], verts[v1], verts[v2]
                fn = bpd._vcross(bpd._vsub(p1, p0), bpd._vsub(p2, p0))
                if math.sqrt(fn[0] ** 2 + fn[1] ** 2 + fn[2] ** 2) < 1e-4:
                    continue
                zavg = (proj[v0][2] + proj[v1][2] + proj[v2][2]) / 3.0
                shade = max(0.28, min(1.0, 0.55 + 0.45 * bpd._vnorm(fn)[2]))
                draw_tris.append((zavg, v0, v1, v2, shade))
            draw_tris.sort(key=lambda t: t[0])
            for _, v0, v1, v2, shade in draw_tris:
                col = (int(208 * shade), int(158 * shade), int(116 * shade))
                pts = [(proj[v0][0], proj[v0][1]), (proj[v1][0], proj[v1][1]), (proj[v2][0], proj[v2][1])]
                dr.polygon(pts, fill=col, outline=(28, 34, 48))
            dr.rectangle([c_idx * cw, r_idx * ch, (c_idx + 1) * cw - 1, (r_idx + 1) * ch - 1], outline=(40, 48, 68))
            dr.text((c_idx * cw + 6, r_idx * ch + 6), f"{anim['id']} f{fi}/{nf-1}", fill=(255, 196, 108))

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    im.save(out_path)
    print(f"Wrote parkour contact sheet: {out_path}")


def build_parkour_viewer(mdl_info, rig, anims, out_html):
    """Build interactive WebGL2 3D viewer HTML for all 18 Parkour animations."""
    import build_player_actions as bpa

    orig_cats = list(bpa.ACTION_CATEGORIES)
    cats = []
    picks = {}
    loop_ids = {"pk_wall_strut", "pk_spider_crawl", "pk_ceil_stroll", "pk_sprint"}
    for idx, a in enumerate(anims, start=1):
        is_loop = a["id"] in loop_ids
        badge = f"LOOP {idx}" if is_loop else f"TRICK {idx - 4}"
        cat_label = f"{idx:02d}. {a['title']}"
        a["cat_label"] = cat_label
        a["badge"] = badge
        a["traj"] = None
        a.setdefault("pause_end", 0.0 if is_loop else 0.45)
        a.setdefault("cam", {"yaw": -74.0, "pitch": 16.0, "dist": 135.0, "focus_z": 18.0})
        cats.append({"cat": a["cat"], "label": cat_label, "badge": badge, "summary": a["desc"]})
        picks[a["cat"]] = a["id"]

    try:
        bpa.ACTION_CATEGORIES = cats
        bpa.build_actions_html(mdl_info, rig, anims, picks, out_html=out_html)
    finally:
        bpa.ACTION_CATEGORIES = orig_cats


if __name__ == "__main__":
    mdl_info = bpd.load_id1_full()
    rig = bpd.RangerRig(mdl_info)
    anims = generate_parkour_anims(rig)
    out_png = os.path.join(HERE, "out", "player_parkour_check.png")
    render_parkour_sheet(mdl_info, anims, out_png)
    repo_root = os.path.dirname(os.path.dirname(HERE))
    out_html = os.path.join(repo_root, "docs", "player_parkour_viewer.html")
    build_parkour_viewer(mdl_info, rig, anims, out_html)
    for a in anims:
        print(f"{a['id']:22s} {len(a['frames']):2d}f  {a['title']}")
