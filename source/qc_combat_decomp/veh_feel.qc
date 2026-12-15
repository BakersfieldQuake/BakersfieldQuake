/*
================
VEHICLE FEEL (veh_feel.qc, 2026-12-15): what every drivable vehicle shares

  - Veh_Snd* / Veh_EngineSound / Veh_SkidSound: every vehicle has its own engine, starter, horn and tyres
    (zz_vehfeel.pk3, built by source/mm_tools/vehicle_feel)
  - Veh_Slick: Milky Gun puddles take the grip away
  - Veh_WallHit / Veh_WallPeel: bounce off what you hit, then the nose swings along the wall instead of sitting against it
  - Veh_TumbleStart / Veh_TumbleStep / Veh_Touchdown: launch pads throw vehicles into whole flips that end wheels down
  - Veh_RoofCarry: players stand on the roof of a moving vehicle and ride along
  - Veh_DamageFX: smoke, then flames, then a real fire, as the health goes

Used by the cars (vehicle_drive.qc), karts (gokart.qc), the Mega Man tank (mm_tank.qc) and the Will Dozer (will_dozer.qc).
================
*/

float	VF_HOP			= 0.28;		// master_sounds.py: an engine grain is 0.56 s long and the next one starts after 0.28 s

// ---------------------------------------------------------------- sounds

string(float kind) Veh_SndSet =
{
	if (kind == VEH_TRUCK)		return "truck";
	if (kind == VEH_SEDAN)		return "sedan";
	if (kind == VEH_VAN)		return "van";
	if (kind == VEH_COUPE)		return "coupe";
	if (kind == VEH_HDTRUCK)	return "rig";
	if (kind == VEH_SCHOOLBUS)	return "bus";
	if (kind == VEH_GTCAR)		return "gt";
	if (kind == VEH_GOLFCART)	return "golf";
	if (kind == VEH_TUKTUK)		return "tuk";
	if (kind == VEH_GOKART_1)	return "kart1";
	if (kind == VEH_GOKART_2)	return "kart2";
	if (kind == VEH_GOKART_3)	return "kart3";
	if (kind == VEH_GOKART_4)	return "kart4";
	if (kind == VEH_GOKART_5)	return "kart5";
	if (kind == VEH_GOKART_6)	return "kart6";
	return "sedan";
};

// the karts share everything but the engine note
string(float kind, string slot) Veh_SndName =
{
	local string set;

	set = Veh_SndSet (kind);
	if (Veh_IsKart (kind) && slot != "lo" && slot != "hi")
		set = "kart";
	return strcat ("vehsnd/", set, "_", strcat (slot, ".ogg"));
};

void(float kind) Veh_PrecacheSndKind =
{
	precache_sound (strzone (Veh_SndName (kind, "idle")));
	precache_sound (strzone (Veh_SndName (kind, "id")));
	precache_sound (strzone (Veh_SndName (kind, "lo")));
	precache_sound (strzone (Veh_SndName (kind, "hi")));
	precache_sound (strzone (Veh_SndName (kind, "start")));
	precache_sound (strzone (Veh_SndName (kind, "horn")));
	precache_sound (strzone (Veh_SndName (kind, "skid")));
	if (Veh_IsKart (kind))
	{
		precache_sound ("vehsnd/boom_kart1.ogg");
		precache_sound ("vehsnd/boom_kart2.ogg");
		precache_sound ("vehsnd/kart_crash.ogg");
		precache_sound ("vehsnd/land_kart.ogg");
		precache_sound ("vehsnd/nitro.ogg");
		precache_sound ("vehsnd/rkt_fire.ogg");
		precache_sound ("vehsnd/rkt_load.ogg");
		precache_sound ("vehsnd/rkt_lock.ogg");
		precache_sound ("vehsnd/rkt_up.ogg");
	}
	else if (Veh_Weight (kind) >= 2)
	{
		precache_sound ("vehsnd/boom_heavy1.ogg");
		precache_sound ("vehsnd/boom_heavy2.ogg");
		precache_sound ("vehsnd/crash_heavy.ogg");
	}
	else
	{
		precache_sound ("vehsnd/boom_car1.ogg");
		precache_sound ("vehsnd/boom_car2.ogg");
		precache_sound ("vehsnd/boom_car3.ogg");
	}
};

float	vf_precached;
void() Veh_PrecacheSndShared =
{
	if (vf_precached)
		return;
	vf_precached = TRUE;
	precache_sound ("vehsnd/boom_far.ogg");
	precache_sound ("vehsnd/boom_second.ogg");
	precache_sound ("vehsnd/debris.ogg");
	precache_sound ("vehsnd/ignite.ogg");
	precache_sound ("vehsnd/fire_small.ogg");
	precache_sound ("vehsnd/fire_big.ogg");
	precache_sound ("vehsnd/steam.ogg");
	precache_sound ("vehsnd/backfire1.ogg");
	precache_sound ("vehsnd/backfire2.ogg");
	precache_sound ("vehsnd/crash1.ogg");
	precache_sound ("vehsnd/crash2.ogg");
	precache_sound ("vehsnd/bump1.ogg");
	precache_sound ("vehsnd/bump2.ogg");
	precache_sound ("vehsnd/scrape.ogg");
	precache_sound ("vehsnd/land1.ogg");
	precache_sound ("vehsnd/land2.ogg");
	precache_sound ("vehsnd/splash.ogg");
	precache_sound ("vehsnd/slide_wet.ogg");
	precache_sound ("vehsnd/whoosh.ogg");
	precache_sound ("vehsnd/roof_thud.ogg");
	vf_fx_dsmoke = particleeffectnum ("veh_dmg_smoke");
	vf_fx_dfire = particleeffectnum ("veh_dmg_fire");
	vf_fx_blaze = particleeffectnum ("veh_blaze");
	vf_fx_milk = particleeffectnum ("veh_milk");
	vf_fx_scrape = particleeffectnum ("veh_scrape");
	vf_fx_dust = particleeffectnum ("veh_land_dust");
	vf_fx_backfire = particleeffectnum ("veh_backfire");
	vf_fx_backblast = particleeffectnum ("veh_backblast");
};

// 0 = kart / cart, 1 = car, 2 = van, pickup, rig, bus
float(float kind) Veh_Weight =
{
	if (!kind)
		return 2;						// the tank and the Will Dozer
	if (Veh_IsKart (kind) || kind == VEH_GOLFCART || kind == VEH_TUKTUK)
		return 0;
	if (kind == VEH_VAN || kind == VEH_TRUCK || kind == VEH_HDTRUCK || kind == VEH_SCHOOLBUS)
		return 2;
	return 1;
};

float(entity v) Veh_HealthFrac =
{
	if (v.max_health <= 0)
		return 1;
	return bound (0, v.health / v.max_health, 1);
};

/*
The engine: overlapping windowed grains of the vehicle's own recording, pitched by the revs. Three layers: idle, low and
high revs; each grain fades in over the last one's tail, so changing layer is a short crossfade. A badly damaged engine
misses beats and backfires.
*/
void(entity v, float thr) Veh_EngineSound =
{
	local float pitch, vol, hurt, boosted;
	local string slot;

	if (time < v.veh_eng_t)
		return;
	boosted = (v.gk_boosting || time < v.gk_boost_t);
	if (v.veh_rpm < 0.16 && thr < 0.1)
	{
		slot = "id";
		pitch = 100;
		v.veh_eng_ch = 0;
	}
	else
	{
		if (v.veh_rpm > 0.56)
			v.veh_eng_ch = 1;
		else if (v.veh_rpm < 0.46)
			v.veh_eng_ch = 0;
		if (v.veh_eng_ch)
		{
			slot = "hi";
			pitch = 64 + 54 * v.veh_rpm;
		}
		else
		{
			slot = "lo";
			pitch = 76 + 92 * v.veh_rpm;
		}
	}
	if (time < v.veh_shift_t)
		pitch = pitch * 0.86;
	if (boosted)
		pitch = pitch * 1.14;
	vol = 0.50 + 0.34 * thr;
	if (v.veh_eng_t < time - 0.2)
		v.veh_eng_t = time;
	v.veh_eng_t = v.veh_eng_t + VF_HOP * 100 / pitch;
	hurt = Veh_HealthFrac (v);
	if (hurt < 0.5 && random () < (0.5 - hurt) * 0.36)
	{
		if (random () < 0.30)
			Veh_Backfire (v);
		return;						// a missed beat
	}
	if (hurt < 0.5)
		pitch = pitch * (0.94 + random () * 0.08);
	sound7 (v, VD_SOUND_CH, Veh_SndName (v.veh_kind, slot), vol, ATTN_NORM, pitch);
};

void(entity v) Veh_Backfire =
{
	local vector fwd, lft, ex;

	if (time < v.veh_bfire_t)
		return;
	v.veh_bfire_t = time + 0.7;
	fwd = Veh_Fwd (v.angles_y);
	lft = Veh_Lft (v.angles_y);
	ex = v.origin - fwd * (Veh_HalfLen (v.veh_kind) - 2) + lft * (Veh_HalfWid (v.veh_kind) * 0.55) + '0 0 11';
	if (vf_fx_backfire > 0)
		pointparticles (vf_fx_backfire, ex, fwd * -160, 1);
	sound7 (v, CHAN_AUTO, (random () < 0.6) ? "vehsnd/backfire1.ogg" : "vehsnd/backfire2.ogg", 0.9, ATTN_NORM, 92 + random () * 20);
};

void(entity v, float pitch) Veh_HornSound =
{
	sound7 (v, CHAN_WEAPON, Veh_SndName (v.veh_kind, "horn"), 1, ATTN_NORM, pitch);
};

void(entity v, float imp, vector at) Veh_CrashSound =
{
	local float vol, w;

	w = Veh_Weight (v.veh_kind);
	vol = bound (0.5, imp / 420, 1);
	if (imp < 200)
		sound7 (v, CHAN_BODY, (random () < 0.5) ? "vehsnd/bump1.ogg" : "vehsnd/bump2.ogg", vol, ATTN_NORM, 92 + random () * 18);
	else if (Veh_IsKart (v.veh_kind))
		sound7 (v, CHAN_BODY, "vehsnd/kart_crash.ogg", vol, ATTN_NORM, 92 + random () * 18);
	else if (w == 2 && (imp > 330 || !v.veh_kind))
		sound7 (v, CHAN_BODY, "vehsnd/crash_heavy.ogg", vol, 0.8, 92 + random () * 14);
	else
		sound7 (v, CHAN_BODY, (random () < 0.5) ? "vehsnd/crash1.ogg" : "vehsnd/crash2.ogg", vol, 0.8, 92 + random () * 16);
};

void(entity v, float slip) Veh_SkidSound =
{
	local vector rear, fwd, lft;
	local float vol, fx;

	if (time >= v.veh_skid_t)
	{
		vol = bound (0.3, (slip - 60) / 260, 1);
		if (time < v.veh_slick_t)
			sound7 (v, VD_SOUND_CH, "vehsnd/slide_wet.ogg", 0.9, ATTN_NORM, 92 + random () * 16);
		else
			sound7 (v, VD_SOUND_CH, Veh_SndName (v.veh_kind, "skid"), vol * 0.85, ATTN_NORM, bound (88, 92 + slip * 0.04, 122));
		v.veh_skid_t = time + 0.3;
	}
	if (time >= v.veh_smoke_t2 && time >= v.veh_slick_t)
	{
		v.veh_smoke_t2 = time + 0.06;			// one wheel per tick, double count
		fx = veh_fx_drift;
		if (fx <= 0)
			fx = veh_fx_smoke;
		fwd = Veh_Fwd (v.angles_y);
		lft = Veh_Lft (v.angles_y);
		v.gk_fx_side = 1 - v.gk_fx_side;
		rear = v.origin - fwd * (Veh_HalfLen (v.veh_kind) * 0.62) + lft * (Veh_HalfWid (v.veh_kind) * (v.gk_fx_side ? 0.84 : -0.84)) + '0 0 6';
		pointparticles (fx, rear, '0 0 0', 2);
	}
};

// ---------------------------------------------------------------- milk puddles

float(vector org, float rad) Milk_SlipAt =
{
	local entity e;
	local float dx, dy, dz, r;

	e = milk_qhead;
	while (e)
	{
		if (e.classname == "milk_puddle")
		{
			dz = org_z - e.origin_z;
			if (dz > -24 && dz < 28)
			{
				dx = org_x - e.origin_x;
				dy = org_y - e.origin_y;
				r = e.milk_r + rad;
				if (dx * dx + dy * dy < r * r)
					return TRUE;
			}
		}
		e = e.milk_qnext;
	}
	return FALSE;
};

// TRUE while v slides on milk (and for a moment after it: the tyres are still wet). in_air / rad are the caller's
float(entity v, float in_air, float rad, float yawrate, float spd) Veh_Slick =
{
	if (milk_qhead != world && !in_air && spd > 40 && time >= v.veh_slick_scan_t)
	{
		v.veh_slick_scan_t = time + 0.06;
		if (Milk_SlipAt (v.origin, rad))
		{
			if (time >= v.veh_slick_t)
			{
				sound7 (v, CHAN_AUTO, "vehsnd/splash.ogg", 1, ATTN_NORM, 90 + random () * 20);
				if (fabs (yawrate) > 8)
					v.veh_slick_dir = (yawrate > 0) ? 1 : -1;
				else
					v.veh_slick_dir = (random () < 0.5) ? 1 : -1;
			}
			v.veh_slick_t = time + 0.75;
			if (vf_fx_milk > 0)
				pointparticles (vf_fx_milk, v.origin + '0 0 5', v.velocity * 0.35 + '0 0 60', bound (1, spd / 220, 3));
		}
	}
	return time < v.veh_slick_t;
};

// ---------------------------------------------------------------- walls

/*
The nose is against something and a pedal is held: pick the way out and swing that way for a moment. The side is the one
the driver steers to, else the one the nose already leans to, else the one with more room.
dir +1 = turn left (yaw grows). back = he is reversing into it.
*/
void(entity v, vector n, float yaw, float steer_in, float back) Veh_WallPeel =
{
	local float c;
	local vector f, p, side;

	if (time > v.veh_peel_t + 0.7)
		v.veh_peel_dir = 0;
	if (fabs (steer_in) > 0.2)
		v.veh_peel_dir = (steer_in > 0) ? -1 : 1;
	else if (v.veh_peel_dir == 0)
	{
		f = Veh_Fwd (yaw);
		if (back)
			f = f * -1;
		c = n_y * f_x - n_x * f_y;			// > 0: the nose already leans left of straight-in
		if (fabs (c) < 0.10)
		{
			side = '0 0 0';
			side_x = n_y;					// left along the wall as seen facing it
			side_y = 0 - n_x;
			p = v.origin + n * 12 + '0 0 30';
			traceline (p, p + side * 500, TRUE, v);
			c = trace_fraction;
			traceline (p, p - side * 500, TRUE, v);
			c = c - trace_fraction;
			if (c == 0)
				c = random () - 0.5;
		}
		v.veh_peel_dir = (c > 0) ? 1 : -1;
	}
	v.veh_peel_t = time + 0.22;
};

/*
A vehicle moving at vel ran into a solid thing with flat normal n. Returns the new velocity. One crash is one event
(vf_fresh: first contact for 0.15 s), so nothing here depends on the frame rate:
  - a glancing hit slides along, loses a little speed once, and showers sparks while it lasts
  - a square hit at speed bounces back (restitution rest), kicks the tail round and cuts the engine for a moment
*/
vector(entity v, vector vel, vector n, float rest) Veh_WallHit =
{
	local float vn, imp, sp;
	local vector tang;

	vn = vel * n;
	imp = 0 - vn;
	sp = max (1, vlen (vel));
	tang = vel - n * vn;
	vf_fresh = (time >= v.veh_wall_t);
	v.veh_wall_t = time + 0.15;
	vf_headon = FALSE;
	if (imp >= 140 && imp > sp * 0.70)
	{
		vf_headon = TRUE;
		v.veh_stun_t = time + bound (0.25, imp / 1300, 0.6);
		if (v.veh_stk_t)
			v.veh_stk_t = v.veh_stun_t + 0.35;		// bouncing back is not being stuck
		return tang * 0.75 + n * min (320, imp * rest);
	}
	if (vf_fresh)
		tang = tang * (1 - 0.24 * imp / sp);
	if (sp > 190 && time >= v.veh_scrape_t)
	{
		v.veh_scrape_t = time + 0.30;
		sound7 (v, VD_SOUND_CH, "vehsnd/scrape.ogg", bound (0.35, sp / 700, 0.9), ATTN_NORM, 90 + sp * 0.03);
	}
	if (sp > 190 && vf_fx_scrape > 0 && time >= v.veh_scrape_fx_t)
	{
		v.veh_scrape_fx_t = time + 0.07;
		pointparticles (vf_fx_scrape, vd_hitpos + '0 0 8', tang * 0.5 + n * 60, 1);
	}
	return tang + n * min (45, imp * 0.25);
};

// v ran into the parked vehicle hit (n: surface normal, towards v): it gets shoved along, the lighter the further
void(entity v, entity hit, vector n, float imp, entity who) Veh_Shove =
{
	local float k;
	local vector push;

	if (bm_wasfreed (hit) || !hit.veh_kind || hit.veh_driver != world || hit.veh_state == VEH_STATE_WRECK || hit.think != Veh_Think)
		return;
	if (hit.veh_kind == VEH_VAN || hit.movetype == MOVETYPE_PUSH || hit.movetype == MOVETYPE_TOSS || hit.veh_air || imp < 170)
		return;					// a parked van is a walk-in room
	k = bound (0.15, 0.50 + 0.18 * (Veh_Weight (v.veh_kind) - Veh_Weight (hit.veh_kind)), 0.9);
	push = n * (0 - min (430, imp * k));
	push_z = 0;
	if (vlen (push) < 60)
		return;
	hit.velocity = push;
	hit.veh_igniter = who;
	hit.veh_coast_until = time + 1.2;
	hit.nextthink = time + 0.03;
};

// ---------------------------------------------------------------- launch pads, flips and landings

void(entity v) Veh_FlightHonk =
{
	if (time < v.veh_pad_horn_t)
		return;
	v.veh_pad_horn_t = time + 0.55 + random () * 0.9;
	Veh_HornSound (v, 80 + random () * 46);
};

/*
Thrown up at vz: plan whole turns that fit the flight. Heavy things go slowly end over end, cars barrel-roll,
carts and karts do what they like. Short hops stay flat.
*/
void(entity v, float vz) Veh_TumbleStart =
{
	local float grav, t, n, s, w;

	Veh_ResetPadStunt (v);
	grav = cvar ("sv_gravity");
	if (grav <= 10)
		grav = VD_GRAVITY;
	t = 2 * vz / grav;
	v.veh_padflight = TRUE;
	sound7 (v, CHAN_AUTO, "vehsnd/whoosh.ogg", 1, ATTN_NORM, 88 + random () * 20);
	v.veh_pad_horn_t = time + 0.25 + random () * 0.4;
	if (t < 0.85 || v.gk_para_on)
		return;
	w = Veh_Weight (v.veh_kind);
	s = (random () < 0.5) ? 1 : -1;
	v.veh_pad_spin = TRUE;
	v.veh_pad_launch_t = time + 0.12;
	v.veh_tum_f = 0;
	v.veh_tum_end = time + t * 0.90;
	v.veh_tum_x0 = Veh_AngDelta (v.angles_x, 0);
	v.veh_tum_z0 = Veh_AngDelta (v.angles_z, 0);
	v.veh_spin_yaw = 0;
	v.veh_spin_pitch = 0;
	v.veh_spin_roll = 0;
	if (w == 2)
	{
		n = max (1, floor (t / 1.7));
		v.veh_spin_pitch = 360 * n;						// nose up and over: the pad kicks the front first
		v.veh_tum_wob = s * 14;
	}
	else if (w == 1)
	{
		n = max (1, floor (t / 1.05));
		v.veh_spin_roll = s * 360 * n;
		v.veh_tum_wob = 16;
	}
	else
	{
		n = max (1, floor (t / 0.85));
		if (random () < 0.5)
			v.veh_spin_pitch = 360 * n;
		else
			v.veh_spin_roll = s * 360 * n;
		v.veh_tum_wob = 24;
	}
	v.veh_tum_scan_t = time + t * 0.4;
};

// the tank and the Will Dozer only turn flat, like a thrown plate: their turret, crew and blade follow the yaw alone
void(entity v, float vz) Veh_SpinStart =
{
	local float grav, t, n;

	Veh_ResetPadStunt (v);
	grav = cvar ("sv_gravity");
	if (grav <= 10)
		grav = VD_GRAVITY;
	t = 2 * vz / grav;
	v.veh_padflight = TRUE;
	sound7 (v, CHAN_AUTO, "vehsnd/whoosh.ogg", 1, 0.7, 72 + random () * 12);
	if (t < 0.7)
		return;
	n = max (1, floor (t / 1.5));
	v.veh_pad_spin = TRUE;
	v.veh_spin_yaw = ((random () < 0.5) ? 360 : -360) * n / t;
};

// each frame of the flight: angles follow the plan, and the plan is hurried if the ground comes early
void(entity v, float dt) Veh_TumbleStep =
{
	local float rem, grav, d, vz, tt, wob, lvl;

	if (!v.veh_pad_spin)
		return;
	rem = v.veh_tum_end - time;
	if (time >= v.veh_tum_scan_t && v.veh_tum_f < 1)
	{
		v.veh_tum_scan_t = time + 0.08;
		traceline (v.origin + '0 0 20', v.origin - '0 0 2400', TRUE, v);
		if (trace_fraction < 1)
		{
			grav = cvar ("sv_gravity");
			if (grav <= 10)
				grav = VD_GRAVITY;
			d = max (0, v.origin_z - trace_endpos_z);
			vz = v.veh_vz;
			tt = (vz + sqrt (vz * vz + 2 * grav * d)) / grav;
			if (v.veh_tum_f > 0.5 && rem < tt * 0.88)
				rem = min (tt * 0.88, rem + 0.25);			// more air than planned: take the time
			v.veh_tum_end = time + min (rem, tt * 0.88);
			rem = v.veh_tum_end - time;
		}
	}
	if (v.veh_tum_f < 1)
	{
		v.veh_tum_f = min (1, v.veh_tum_f + dt * (1 - v.veh_tum_f) / max (rem, dt));
		wob = sin (v.veh_tum_f * 12.566);
		wob = wob * v.veh_tum_wob;
		lvl = 1 - v.veh_tum_f;
		v.angles_x = Veh_AngDelta (v.veh_tum_x0 * lvl + v.veh_spin_pitch * v.veh_tum_f + (v.veh_spin_pitch ? 0 : wob), 0);
		v.angles_z = Veh_AngDelta (v.veh_tum_z0 * lvl + v.veh_spin_roll * v.veh_tum_f + (v.veh_spin_roll ? 0 : wob), 0);
	}
	else
	{
		v.angles_x = Veh_AngDelta (v.angles_x, 0) * (1 - min (1, dt * 5));
		v.angles_z = Veh_AngDelta (v.angles_z, 0) * (1 - min (1, dt * 5));
	}
};

/*
Wheels touch at imp u/s. Plays the landing, and returns the speed it bounces back up with (0 = it stays down).
half: half the vehicle's width, for the dust. w: 0 light, 1 car, 2 heavy.
*/
float(entity v, float imp, float w, float half) Veh_Touchdown =
{
	local float vol, big;

	if (imp < 110)
		return 0;
	vol = bound (0.45, imp / 520, 1);
	big = (imp > 330);
	if (w == 0)
		sound7 (v, CHAN_BODY, big ? "vehsnd/land1.ogg" : "vehicles/tire_thud2.wav", vol, ATTN_NORM, big ? 116 + random () * 10 : 96 + random () * 12);
	else if (w == 1)
		sound7 (v, CHAN_BODY, big ? "vehsnd/land1.ogg" : "vehicles/tire_thud2.wav", vol, ATTN_NORM, 90 + random () * 14);
	else
		sound7 (v, CHAN_BODY, big ? "vehsnd/land2.ogg" : "vehicles/tire_thud1.wav", vol, 0.8, 88 + random () * 14);
	if (big)
	{
		if (vf_fx_dust > 0)
			pointparticles (vf_fx_dust, v.origin + '0 0 4', v.velocity * 0.15, bound (1, imp / 420, 3));
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, v.origin + Veh_Lft (v.angles_y) * (half * ((random () < 0.5) ? 1 : -1)) + '0 0 4', v.velocity * 0.3, 2);
		if (w == 2 && imp > 480)
			Veh_ShakeNearby (v.origin, 520, 4.5, 0.35);
	}
	if (imp < 300)
		return 0;
	return min ((w == 2) ? 130 : 190, imp * ((w == 2) ? 0.17 : 0.25));
};

// what a launch pad gives a vehicle: all of the height, but not a rocket sled's forward speed
vector(vector vel, float spd) Veh_PadClamp =
{
	local float h, lim, z;

	z = vel_z;
	vel_z = 0;
	h = vlen (vel);
	lim = bound (640, spd * 1.35, 980);
	if (h > lim)
		vel = vel * (lim / h);
	vel_z = z;
	return vel;
};

// ---------------------------------------------------------------- riding on the roof

// roof height above the vehicle's origin, lx ahead of its middle (hoods and pickup beds are lower than cabins)
float(entity v, float lx) Veh_RoofZ =
{
	local float k, low, h;

	if (v.classname == "misc_mm_tank")
		return 132.5;						// its two wheels
	k = v.veh_kind;
	if (!k)
		return 124.5;						// the Will Dozer
	h = Veh_BodyHeight (k);
	low = Veh_DrivenTopZ (k) + 2;
	if (k == VEH_SEDAN || k == VEH_COUPE || k == VEH_GTCAR)
	{
		if (lx > 34 || lx < -62)
			return min (low, h);
		return h;
	}
	if (k == VEH_TRUCK || k == VEH_HDTRUCK)
	{
		if (lx > 56 || lx < -22)
			return low;
		return h;
	}
	if (k == VEH_VAN && lx > 78)
		return low;
	if (k == VEH_SCHOOLBUS && lx > 118)
		return low;
	return max (h, low);
};

void(entity e, vector vel) Veh_RoofRelease =
{
	e.veh_roof = world;
	e.veh_roof_t = 0;
	e.velocity = e.velocity + vel;
	e.flags = e.flags - (e.flags & FL_ONGROUND);
};

// everyone on v's roof is thrown off with vel (a crash, a flip, an explosion)
void(entity v, vector vel) Veh_RoofFling =
{
	local entity e;

	e = bm_player_head;
	while (e)
	{
		if (e.veh_roof == v && time < e.veh_roof_t)
		{
			e.velocity = '0 0 0';
			Veh_RoofRelease (e, vel + '0 0 1' * (220 + random () * 120) + '1 0 0' * (crandom () * 90) + '0 1 0' * (crandom () * 90));
			e.veh_roof_cd = time + 0.9;
		}
		e = e.bm_player_next;
	}
};

// is hit standing on v? (then v does not run into him)
float(entity v, entity hit) Veh_OnRoof =
{
	return (hit.veh_roof == v && time < hit.veh_roof_t);
};

/*
Called after v moved from (o0, y0) to where it is now. The driven body's solid box is lower and shorter than the model, so
standing on the roof is done here: anyone whose feet come down through the roof is kept on it, carried and turned with
it. His own velocity stays relative to the roof, so he walks, shoots and jumps off as usual.
hl, hw: half length and width of the roof. vel: the vehicle's speed, given to him when he leaves.
*/
void(entity v, entity drv, vector o0, float y0, vector vel, float hl, float hw) Veh_RoofCarry =
{
	local entity e;
	local vector f0, l0, f1, l1, rel, to, from;
	local float lx, ly, feet, rz, riding, rise, up, rx, ry;

	if (vlen (v.origin - o0) > 220)
		return;									// a teleport, not a drive
	f0 = Veh_Fwd (y0);
	l0 = Veh_Lft (y0);
	f1 = Veh_Fwd (v.angles_y);
	l1 = Veh_Lft (v.angles_y);
	rx = Veh_Sin (bound (-35, Veh_AngDelta (v.angles_x, 0), 35));
	ry = Veh_Sin (bound (-35, Veh_AngDelta (v.angles_z, 0), 35));
	e = bm_player_head;
	while (e)
	{
		riding = (e.veh_roof == v && time < e.veh_roof_t);
		rel = e.origin - o0;
		if (e != drv && (riding || (fabs (rel_x) < hl + 70 && fabs (rel_y) < hl + 70)) && e.health > 0 && e.movetype == MOVETYPE_WALK && e.solid != SOLID_NOT
			&& e.veh_van == world && e.veh_ride == world && e.mmt_tank == world && e.wd_dozer == world && e.fv_vehicle == world && !e.jp_on && !e.para_on)
		{
			lx = rel * f0;
			ly = rel * l0;
			feet = rel_z + e.mins_z;
			if (fabs (lx) < hl + 12 && fabs (ly) < hw + 12)
			{
				rz = Veh_RoofZ (v, lx) + lx * rx + ly * ry;
				rise = rz - feet;				// how far his feet are under the roof
				if (riding)
				{
					if (e.velocity_z > 90 || rise < -70)
					{
						Veh_RoofRelease (e, vel);	// he jumped: off with the vehicle's speed
						riding = -1;
					}
				}
				else if (time >= e.veh_roof_cd && e.velocity_z <= 70 && rise > -5 && rise < min (28, rz - 22))
				{
					if (time > e.veh_roof_t + 1.5)
					{
						sound7 (v, CHAN_AUTO, "vehsnd/roof_thud.ogg", 0.9, ATTN_NORM, 92 + random () * 16);
						if (e.ishuman == 1 && vlen (vel) > 40)
							sprint (e, "^3Roof ride!^7 Jump to get off.\n");
					}
					e.veh_roof = v;
					riding = 1;
				}
				if (riding == 1)
				{
					up = rz + 1;
					if (rise < -1)
						up = max (rz + 1, feet - 700 * frametime);		// stepping down from the cabin to the hood
					if (v.classname == "misc_mm_tank" && fabs (ly) < 62)
						ly = ly + ((ly < 0) ? -130 : 130) * frametime;		// nothing but the bar in the middle: onto a wheel with him
					to = v.origin + f1 * lx + l1 * ly;
					to_z = v.origin_z + up - e.mins_z;
					from = e.origin;
					if (rise > 0)
						from_z = o0_z + up - e.mins_z;			// up onto the roof first, then along
					tracebox (from, e.mins, e.maxs, to, TRUE, e);
					if (trace_startsolid || trace_allsolid)
						Veh_RoofRelease (e, vel * 0.3);
					else if (trace_fraction < 1)
					{
						// a sign, a bridge or an awning wiped him off
						setorigin (e, trace_endpos);
						e.velocity = '0 0 0';
						Veh_RoofRelease (e, vel * -0.15 + '0 0 130');
						e.veh_roof_cd = time + 0.8;
						sound7 (e, CHAN_BODY, "vehicles/tire_thud1.wav", 1, ATTN_NORM, 84);
					}
					else
					{
						setorigin (e, trace_endpos);
						e.velocity_z = 0;
						e.flags = e.flags | FL_ONGROUND;
						e.veh_roof_t = time + 0.15;
					}
				}
			}
			else if (riding)
				Veh_RoofRelease (e, vel);				// walked off the edge
		}
		e = e.bm_player_next;
	}
};

// sv_cheats test help, impulse 186 while driving: the first other living player is put on your roof
void(entity v, entity drv) Veh_TestRoof =
{
	local entity e;

	e = bm_player_head;
	while (e)
	{
		if (e != drv && e.health > 0 && e.veh_van == world && !e.bm_obs)
		{
			setorigin (e, v.origin + '0 0 1' * (Veh_RoofZ (v, 0) + 2 - e.mins_z));
			e.velocity = '0 0 0';
			e.veh_roof_cd = 0;
			e.attack_finished = time + 2;			// he is there to be filmed, not to shoot the driver
			return;
		}
		e = e.bm_player_next;
	}
};

// cars and karts: the usual call after a move
void(entity v, vector o0, float y0) Veh_RoofRide =
{
	if (v.veh_pad_spin)
	{
		Veh_RoofFling (v, v.velocity * 0.85);
		return;
	}
	Veh_RoofCarry (v, v.veh_driver, o0, y0, v.velocity, Veh_HalfLen (v.veh_kind), Veh_HalfWid (v.veh_kind));
};

// ---------------------------------------------------------------- damage you can see

/*
Smoke and fire by health, drawn at spot (world) with the vehicle's speed. f = health 0..1, burning = it is past saving.
  under 75%: thin smoke   under 55%: dark smoke and licks of flame   burning: the whole bay is on fire, more as it dies
k scales it (1 = car, 0.6 = kart, 2 = tank). One or two particle messages a tick, whatever the stage.
*/
void(entity v, float f, float burning, vector spot, vector vel, float k) Veh_DamageFX =
{
	if (time < v.veh_dfx_t)
		return;
	if (burning)
	{
		v.veh_dfx_t = time + 0.08;
		if (vf_fx_blaze > 0)
			pointparticles (vf_fx_blaze, spot, vel * 0.55, k * (1 + 0.8 * (1 - bound (0, f / 0.30, 1))));
		return;
	}
	if (f >= 0.75)
	{
		v.veh_dfx_t = time + 0.5;
		return;
	}
	if (f >= 0.55)
	{
		v.veh_dfx_t = time + 0.16;
		if (vf_fx_dsmoke > 0)
			pointparticles (vf_fx_dsmoke, spot, vel * 0.5, k);
		if (time >= v.veh_dsnd_t)
		{
			v.veh_dsnd_t = time + 0.9;
			sound7 (v, CHAN_ITEM, "vehsnd/steam.ogg", 0.35, ATTN_STATIC, 96 + random () * 10);
		}
		return;
	}
	v.veh_dfx_t = time + 0.11;
	if (vf_fx_dfire > 0)
		pointparticles (vf_fx_dfire, spot, vel * 0.55, k * (1 + (0.55 - f) * 2.5));
	if (time >= v.veh_dsnd_t)
	{
		v.veh_dsnd_t = time + 0.9;
		sound7 (v, CHAN_ITEM, "vehsnd/fire_small.ogg", 0.65, ATTN_NORM, 94 + random () * 12);
	}
};

// the paint chars as the health goes: 1 at 80%, a dark 0.42 at nothing
void(entity v, float f, vector base) Veh_CharPaint =
{
	local float k;

	k = bound (0.42, 0.42 + 0.58 * f / 0.80, 1);
	if (vlen (base) < 0.05)
		base = '1 1 1';
	if (k >= 1)
		base = base;
	else
		base = base * k;
	if (vlen (v.colormod - base) > 0.03)
		v.colormod = base;
};
