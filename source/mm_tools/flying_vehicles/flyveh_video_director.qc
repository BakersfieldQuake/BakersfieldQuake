/*
flyveh_video_director.qc — Flying Vehicles 3rd-Person, 360 Orbit & 10-Aircraft Funny Royale (~38.0s)
Compiled ONLY into an isolated temp progs_fv_vid.dat (BakersfieldQuake/progs.dat UNTOUCHED).
Map: maps/bakersfielddowntown.bsp

Acts:
  Act 1 ( 0.0s .. 10.5s): 3rd-person chase all over Downtown Bakersfield behind the two new
                           vehicles: Janky Propeller Plane (fv_jankyplane.md3) and 3x-Ear Eric Head
                           (fv_erichead.md3), weaving past Fox Theater, down H St, barrel-rolling,
                           and blasting bolts & Four Loko cans.
  Act 2 (10.5s .. 19.0s): Smooth full 360-degree mid-air orbit around both vehicles flying side by side
                           through the Downtown open bowl beside Historic Padre Hotel.
  Act 3 (19.0s .. 38.0s): 10 completely different aircraft vehicles warp into the sky together,
                           chasing each other in tight interlocking loops and shooting comedic
                           projectiles & voice clips across Downtown:
                             0: Janky Propeller Plane   (fv_jankyplane.md3)
                             1: 3x-Ear Eric Head        (fv_erichead.md3)
                             2: Will Riding Mega Man    (fv_willmegaman.md3)
                             3: Winged John Bird        (john_bird_head.md3)
                             4: Rocket Rider            (rocket_rider.md3 + rider)
                             5: Superman-Torpedo Kyle   (kyle_torpedo.md3)
                             6: Parachute Go-Kart       (gokart_1.md3 + driver + parachute_kart.md3)
                             7: 1st-Place Hot Balloon   (firstplace_balloon.md3)
                             8: Winged Blue Shell       (gokart_shell.md3)
                             9: Flying BAKO LAN Van     (veh_van.md3)
*/

.float	fv_vid_tag;
.float	fv_vid_born;
.float	fv_vid_life;
.float	fv_vid_targ;
.float	fv_vid_kind;
.vector	fv_vid_p0;
.vector	fv_vid_p1;
.entity	fv_vid_sub1;
.entity	fv_vid_sub2;
.entity	fv_vid_tail;

entity	fvv_dir;
entity	fvv_cam;
entity	fvv_bgm;

entity	fvv_craft0;
entity	fvv_craft1;
entity	fvv_craft2;
entity	fvv_craft3;
entity	fvv_craft4;
entity	fvv_craft5;
entity	fvv_craft6;
entity	fvv_craft7;
entity	fvv_craft8;
entity	fvv_craft9;

float	fvv_t0;
float	fvv_ev;
float	fvv_bgm_on;
float	fvv_cam_fixed;
float	fvv_stopped;
float	fvv_quitted;
float	fvv_clip_warns;
float	fvv_tick_n;
float	fvv_next_shot;
float	fvv_shot_idx;
float	fvv_royal_spawned;

float	fvv_hit_until0;
float	fvv_hit_until1;
float	fvv_hit_until2;
float	fvv_hit_until3;
float	fvv_hit_until4;
float	fvv_hit_until5;
float	fvv_hit_until6;
float	fvv_hit_until7;
float	fvv_hit_until8;
float	fvv_hit_until9;

float	fvv_fx_rocket;
float	fvv_fx_boost;
float	fvv_fx_contrail;
float	fvv_fx_mmtrail;
float	fvv_fx_hairfire;
float	fvv_fx_smoke;

vector	fvv_cam_pos;
vector	fvv_cam_ang;

// ---------------------------------------------------------------- Math Helpers (mirrored 1:1 in build_flyveh_video.py)
float(float u) FVV_Clamp01 =
{
	if (u < 0) return 0;
	if (u > 1) return 1;
	return u;
};

float(float u) FVV_Smooth =
{
	u = FVV_Clamp01 (u);
	return u * u * (3.0 - 2.0 * u);
};

float(float x) FVV_Sin =
{
	local float r;
	r = sin (x);
	return r;
};

float(float x) FVV_Cos =
{
	local float r;
	r = cos (x);
	return r;
};

float(float a, float b, float u) FVV_Lerp =
{
	return a + (b - a) * u;
};

vector(vector a, vector b, float u) FVV_VLerp =
{
	return a + (b - a) * u;
};

float(float a) FVV_Norm180 =
{
	while (a > 180.0) a = a - 360.0;
	while (a < -180.0) a = a + 360.0;
	return a;
};

vector(vector from, vector to, float roll) FVV_Look =
{
	local vector a;
	local float px;
	a = vectoangles (to - from);
	px = a_x;
	if (px > 180.0) px = px - 360.0;
	a_x = 0.0 - px;
	a_z = roll;
	return a;
};

float() FVV_ShowAll = { return TRUE; };

void(string samp, float vol) FVV_Cue =
{
	local entity p;
	p = find (world, classname, "player");
	if (p)
		sound (p, CHAN_AUTO, samp, vol, ATTN_NONE);
};

// ---------------------------------------------------------------- Master Paths (mirrored 1:1 in Python)
// Acts 1 & 2 center path flying all over Downtown H St -> Open Bowl
vector(float t) FVV_HeroCenter =
{
	local float u1, u2, sw, damp, px, py, pz;
	local vector pos;

	if (t <= 10.5)
	{
		u1 = FVV_Clamp01 (t / 10.5);
		damp = 1.0 - FVV_Smooth (FVV_Clamp01 ((t - 8.2) / 2.3));
		sw = FVV_Sin (t * 0.95);
		px = -8520.0 + 720.0 * FVV_Smooth (u1) + 280.0 * sw * damp;
		py = 3150.0 - 6100.0 * (0.28 * u1 + 0.72 * FVV_Smooth (u1));
		pz = 740.0 + 300.0 * FVV_Smooth (u1) + 125.0 * FVV_Sin (t * 1.45) * damp;
	}
	else
	{
		u2 = FVV_Clamp01 ((t - 10.5) / 8.5);
		px = -7800.0 + 60.0 * FVV_Sin (u2 * 6.2831853);
		py = -2950.0 - 620.0 * (0.35 * u2 + 0.65 * FVV_Smooth (u2));
		pz = 1040.0 + 35.0 * FVV_Sin (u2 * 6.2831853);
	}

	pos_x = px;
	pos_y = py;
	pos_z = pz;
	return pos;
};

vector(float id, float t) FVV_HeroPos =
{
	local vector c0, vel, fwd, right, pos;
	local float tight, f_off, r_off, u_off;

	c0 = FVV_HeroCenter (t);
	vel = FVV_HeroCenter (t + 0.05) - FVV_HeroCenter (t - 0.05);
	if (vlen (vel) < 0.01) vel = '0 -1 0';
	fwd = normalize (vel);
	right_x = fwd_y;
	right_y = 0.0 - fwd_x;
	right_z = 0.0;
	if (vlen (right) < 0.01) right = '1 0 0';
	else right = normalize (right);

	tight = FVV_Smooth (FVV_Clamp01 ((t - 9.8) / 1.4));
	if (id == 0)
	{
		// Janky Propeller Plane (port-lead hero)
		f_off = FVV_Lerp (36.0, 26.0, tight);
		r_off = FVV_Lerp (-82.0, -78.0, tight) - 24.0 * FVV_Sin (t * 1.2) * (1.0 - tight);
		u_off = 12.0 + 18.0 * FVV_Sin (t * 1.8) * (1.0 - tight * 0.6);
	}
	else
	{
		// 3x-Ear Eric Head (starboard wingman)
		f_off = FVV_Lerp (-18.0, -10.0, tight);
		r_off = FVV_Lerp (86.0, 82.0, tight) + 26.0 * FVV_Cos (t * 1.3) * (1.0 - tight);
		u_off = -8.0 + 22.0 * FVV_Cos (t * 1.9 + 1.1) * (1.0 - tight * 0.6);
	}

	pos = c0 + fwd * f_off + right * r_off;
	pos_z = pos_z + u_off;
	return pos;
};

// Act 3: 10 distinct aircraft in wild interlocking chase loops over Downtown open bowl
vector(float id, float t) FVV_RoyalePos =
{
	local float tau, ang, r, z, dir, phase;
	local vector ac, p;

	tau = max (0.0, t - 19.0);
	ac = '-7800 -3400 1100';

	// Split 10 aircraft across 3 chasing rings so they weave, dive, and pursue each other cleanly:
	// Inner high-speed chase pair/trio, mid chaotic chase ring, and outer figure-8 / high-bank loop!
	if (id == 0)
	{
		// 0: Janky Plane chased closely by 1 & 8
		ang = -1.6 + 1.78 * tau + 0.012 * tau * tau;
		r = 335.0 + 55.0 * FVV_Sin (tau * 1.3);
		z = 25.0 + 85.0 * FVV_Sin (tau * 1.65);
	}
	else if (id == 1)
	{
		// 1: 3x-Ear Eric Head chasing Janky Plane's tail!
		ang = -1.6 + 1.78 * tau + 0.012 * tau * tau - 0.58;
		r = 350.0 + 48.0 * FVV_Cos (tau * 1.5);
		z = 42.0 + 78.0 * FVV_Sin (tau * 1.65 - 0.5);
	}
	else if (id == 8)
	{
		// 8: Winged Blue Shell homing relentlessly right behind Eric & Janky!
		ang = -1.6 + 1.78 * tau + 0.012 * tau * tau - 1.15;
		r = 320.0 + 42.0 * FVV_Sin (tau * 2.1);
		z = 12.0 + 75.0 * FVV_Sin (tau * 1.65 - 1.0);
	}
	else if (id == 2)
	{
		// 2: Will Mega Man orbiting opposite direction mid ring
		ang = 1.2 - 1.62 * tau;
		r = 455.0 + 45.0 * FVV_Cos (tau * 1.4);
		z = 115.0 + 68.0 * FVV_Cos (tau * 1.8);
	}
	else if (id == 3)
	{
		// 3: Winged John Bird chasing Will Mega Man!
		ang = 1.2 - 1.62 * tau + 0.62;
		r = 470.0 + 55.0 * FVV_Sin (tau * 1.7);
		z = 135.0 + 72.0 * FVV_Cos (tau * 1.8 + 0.6);
	}
	else if (id == 4)
	{
		// 4: Rocket Rider screaming fast outer swoop!
		ang = 0.4 + 2.05 * tau;
		r = 525.0 + 45.0 * FVV_Sin (tau * 1.9);
		z = -45.0 + 95.0 * FVV_Sin (tau * 1.35 + 1.2);
	}
	else if (id == 5)
	{
		// 5: Superman Kyle cutting diagonally inside chasing Rocket Rider!
		ang = 0.4 + 2.05 * tau - 0.55;
		r = 490.0 + 60.0 * FVV_Cos (tau * 2.0);
		z = -20.0 + 95.0 * FVV_Sin (tau * 1.35 + 0.7);
	}
	else if (id == 6)
	{
		// 6: Parachute Go-Kart gliding & weaving high-to-low!
		ang = -2.4 - 1.28 * tau;
		r = 250.0 + 50.0 * FVV_Sin (tau * 1.2 + 2.1);
		z = 185.0 + 75.0 * FVV_Sin (tau * 1.15);
	}
	else if (id == 7)
	{
		// 7: 1st-Place Hot Air Balloon floating proudly in the center bowl!
		ang = 0.75 * tau;
		r = 120.0 + 35.0 * FVV_Sin (tau * 0.9);
		z = 195.0 + 38.0 * FVV_Cos (tau * 1.1);
	}
	else
	{
		// 9: Flying BAKO LAN Van barreling around chasing Parachute Go-Kart!
		ang = -2.4 - 1.28 * tau + 0.85;
		r = 510.0 + 55.0 * FVV_Cos (tau * 1.4 + 1.0);
		z = -65.0 + 80.0 * FVV_Sin (tau * 1.5 + 2.4);
	}

	p_x = ac_x + r * FVV_Cos (ang);
	p_y = ac_y + r * FVV_Sin (ang);
	p_z = ac_z + z;
	return p;
};

vector(float id, float t) FVV_CraftPos =
{
	local vector p_hero, p_roy;
	local float b;

	if (id <= 1)
	{
		p_hero = FVV_HeroPos (id, t);
		if (t <= 19.0) return p_hero;
		p_roy = FVV_RoyalePos (id, t);
		if (t < 20.4)
		{
			b = FVV_Smooth ((t - 19.0) / 1.4);
			return FVV_VLerp (p_hero, p_roy, b);
		}
		return p_roy;
	}
	return FVV_RoyalePos (id, t);
};

void(float t) FVV_EvalCam =
{
	local vector c0, vel, fwd, right, c_a1, l_a1, c_a2, l_a2, pivot;
	local vector c_3a, l_3a, c_3b, l_3b, c_3c, l_3c, p0, p1, fwd0, r0, ac;
	local vector cpos, look;
	local float roll, u, theta, r_orb, dz_orb, sway, boost_pull, ang_a, ang_c, s;

	roll = 0.0;
	ac = '-7800 -3400 1100';

	c0 = FVV_HeroCenter (t);
	vel = FVV_HeroCenter (t + 0.05) - FVV_HeroCenter (t - 0.05);
	if (vlen (vel) < 0.01) vel = '0 -1 0';
	fwd = normalize (vel);
	right_x = fwd_y;
	right_y = 0.0 - fwd_x;
	right_z = 0.0;
	if (vlen (right) < 0.01) right = '1 0 0';
	else right = normalize (right);

	// Act 1 (0..10.5s): Tight dynamic 3rd-person chase directly behind Janky Plane + Eric Head!
	boost_pull = 28.0 * FVV_Smooth (FVV_Clamp01 ((t - 5.2) / 1.2));
	sway = 26.0 * FVV_Sin (t * 0.85);
	c_a1 = c0 - fwd * (245.0 + boost_pull) + right * sway + '0 0 1' * (88.0 + 18.0 * FVV_Cos (t * 0.9));
	l_a1 = c0 + fwd * 68.0 + '0 0 28';

	// Act 2 (10.5..19.0s): Smooth full 360-degree mid-air orbit around both vehicles!
	u = FVV_Clamp01 ((t - 10.5) / 8.5);
	theta = 6.2831853 * (0.12 * FVV_Smooth (u) + 0.88 * u);
	pivot = c0 + '0 0 34';
	r_orb = 268.0 - 16.0 * FVV_Cos (2.0 * theta);
	dz_orb = 46.0 * FVV_Cos (theta) + 24.0 * FVV_Sin (2.0 * theta) + 22.0;
	c_a2 = pivot + fwd * (0.0 - r_orb * FVV_Cos (theta)) + right * (r_orb * FVV_Sin (theta)) + '0 0 1' * dz_orb;
	l_a2 = pivot;

	if (t < 10.5)
	{
		cpos = c_a1;
		look = l_a1;
		roll = -6.0 * FVV_Sin (t * 0.95);
	}
	else if (t < 19.0)
	{
		if (t < 11.35)
		{
			s = FVV_Smooth ((t - 10.5) / 0.85);
			cpos = FVV_VLerp (c_a1, c_a2, s);
			look = FVV_VLerp (l_a1, l_a2, s);
		}
		else
		{
			cpos = c_a2;
			look = l_a2;
		}
	}
	else
	{
		// Act 3A (19.0..25.5s): Wide circling overview showing all 10 aircraft shooting & chasing
		u = FVV_Clamp01 ((t - 19.0) / 6.5);
		ang_a = 1.25 - 1.35 * u;
		c_3a_x = ac_x + 860.0 * FVV_Cos (ang_a);
		c_3a_y = ac_y + 860.0 * FVV_Sin (ang_a);
		c_3a_z = ac_z + 245.0 - 50.0 * FVV_Sin (u * 3.1415927);
		l_3a = ac + '0 0 40';

		// Act 3B (25.5..32.0s): Banked 3rd-person tail chase locked behind Janky Plane inside the furball!
		p0 = FVV_CraftPos (0, t);
		p1 = FVV_CraftPos (1, t);
		vel = FVV_CraftPos (0, t + 0.04) - FVV_CraftPos (0, t - 0.04);
		if (vlen (vel) < 0.01) vel = '1 0 0';
		fwd0 = normalize (vel);
		r0_x = fwd0_y;
		r0_y = 0.0 - fwd0_x;
		r0_z = 0.0;
		if (vlen (r0) < 0.01) r0 = '1 0 0';
		else r0 = normalize (r0);
		c_3b = p0 - fwd0 * 305.0 - r0 * 115.0 + '0 0 112';
		l_3b = ac * 0.48 + p0 * 0.28 + p1 * 0.24 + '0 0 40';

		// Act 3C (32.0..38.0s): Elevated 360-ish chaos sweep around Padre skyline & explosions
		u = FVV_Clamp01 ((t - 32.0) / 6.0);
		ang_c = -0.25 + 1.85 * u;
		c_3c_x = ac_x + 790.0 * FVV_Cos (ang_c);
		c_3c_y = ac_y + 790.0 * FVV_Sin (ang_c);
		c_3c_z = ac_z + 225.0 + 60.0 * FVV_Smooth (u);
		l_3c = ac + '0 0 55';

		if (t < 25.5)
		{
			if (t < 20.1)
			{
				s = FVV_Smooth ((t - 19.0) / 1.1);
				cpos = FVV_VLerp (c_a2, c_3a, s);
				look = FVV_VLerp (l_a2, l_3a, s);
			}
			else
			{
				cpos = c_3a;
				look = l_3a;
			}
		}
		else if (t < 32.0)
		{
			if (t < 26.25)
			{
				s = FVV_Smooth ((t - 25.5) / 0.75);
				cpos = FVV_VLerp (c_3a, c_3b, s);
				look = FVV_VLerp (l_3a, l_3b, s);
				roll = -11.0 * s;
			}
			else
			{
				cpos = c_3b;
				look = l_3b;
				roll = -11.0;
			}
		}
		else
		{
			if (t < 32.85)
			{
				s = FVV_Smooth ((t - 32.0) / 0.85);
				cpos = FVV_VLerp (c_3b, c_3c, s);
				look = FVV_VLerp (l_3b, l_3c, s);
				roll = -11.0 * (1.0 - s);
			}
			else
			{
				cpos = c_3c;
				look = l_3c;
				roll = 0.0;
			}
		}
	}

	fvv_cam_pos = cpos;
	fvv_cam_ang = FVV_Look (cpos, look, roll);
};

// ---------------------------------------------------------------- Projectiles & Comedic Flak Explosions
entity(float id) FVV_GetCraft =
{
	if (id == 0) return fvv_craft0;
	if (id == 1) return fvv_craft1;
	if (id == 2) return fvv_craft2;
	if (id == 3) return fvv_craft3;
	if (id == 4) return fvv_craft4;
	if (id == 5) return fvv_craft5;
	if (id == 6) return fvv_craft6;
	if (id == 7) return fvv_craft7;
	if (id == 8) return fvv_craft8;
	return fvv_craft9;
};

void(float id, float dur) FVV_SetHit =
{
	local float until;
	until = time + dur;
	if (id == 0) fvv_hit_until0 = until;
	else if (id == 1) fvv_hit_until1 = until;
	else if (id == 2) fvv_hit_until2 = until;
	else if (id == 3) fvv_hit_until3 = until;
	else if (id == 4) fvv_hit_until4 = until;
	else if (id == 5) fvv_hit_until5 = until;
	else if (id == 6) fvv_hit_until6 = until;
	else if (id == 7) fvv_hit_until7 = until;
	else if (id == 8) fvv_hit_until8 = until;
	else fvv_hit_until9 = until;
};

float(float id) FVV_GetHitUntil =
{
	if (id == 0) return fvv_hit_until0;
	if (id == 1) return fvv_hit_until1;
	if (id == 2) return fvv_hit_until2;
	if (id == 3) return fvv_hit_until3;
	if (id == 4) return fvv_hit_until4;
	if (id == 5) return fvv_hit_until5;
	if (id == 6) return fvv_hit_until6;
	if (id == 7) return fvv_hit_until7;
	if (id == 8) return fvv_hit_until8;
	return fvv_hit_until9;
};

void() FVV_BoomThink =
{
	local float el;
	el = time - self.fv_vid_born;
	if (el > 0.65)
	{
		remove (self);
		return;
	}
	self.frame = floor (el * 9.0);
	if (self.frame > 6) self.frame = 6;
	self.scale = 1.45 + el * 3.8;
	self.alpha = 0.90 * (1.0 - el / 0.65);
	self.nextthink = time + 0.03;
};

void(vector org, float targ_id) FVV_SpawnBoom =
{
	local entity fb;

	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, org_x);
	WriteCoord (MSG_BROADCAST, org_y);
	WriteCoord (MSG_BROADCAST, org_z);

	if (fvv_fx_hairfire > 0)
		pointparticles (fvv_fx_hairfire, org, '0 0 36', 1);

	fb = spawn ();
	fb.fv_vid_tag = 1;
	fb.classname = "fvv_boom";
	fb.movetype = MOVETYPE_NONE;
	fb.solid = SOLID_NOT;
	fb.fv_vid_born = time;
	setmodel (fb, "progs/s_explodbig.spr");
	fb.effects = EF_FULLBRIGHT;
	fb.scale = 1.45;
	fb.customizeentityforclient = FVV_ShowAll;
	setsize (fb, '0 0 0', '0 0 0');
	setorigin (fb, org);
	fb.think = FVV_BoomThink;
	fb.nextthink = time + 0.02;

	FVV_SetHit (targ_id, 0.72);
	FVV_Cue ("weapons/r_exp3.wav", 0.55);
};

void() FVV_ProjThink =
{
	local float el, u;
	local vector pos;

	el = time - self.fv_vid_born;
	if (el >= self.fv_vid_life)
	{
		if (self.fv_vid_targ >= 0)
			FVV_SpawnBoom (self.fv_vid_p1, self.fv_vid_targ);
		remove (self);
		return;
	}
	u = FVV_Clamp01 (el / self.fv_vid_life);
	pos = FVV_VLerp (self.fv_vid_p0, self.fv_vid_p1, u);
	setorigin (self, pos);
	self.angles_z = el * 640.0;
	if (fvv_fx_rocket > 0)
		pointparticles (fvv_fx_rocket, pos, '0 0 0', 1);
	self.nextthink = time + 0.02;
};

void(float shooter_id, float target_id, float shot_id) FVV_FireShot =
{
	local entity shooter, target, m;
	local vector dir, p0, p1, ang, miss_ofs;
	local float dist, do_boom;
	local string pmdl;

	shooter = FVV_GetCraft (shooter_id);
	if (!shooter) return;

	if (target_id >= 0)
	{
		target = FVV_GetCraft (target_id);
		if (!target) return;
		dir = normalize (target.origin - shooter.origin);
		p0 = shooter.origin + dir * 56.0 + '0 0 28';
		miss_ofs_x = FVV_Sin (shot_id * 2.3) * 48.0;
		miss_ofs_y = FVV_Cos (shot_id * 2.9) * 48.0;
		miss_ofs_z = FVV_Sin (shot_id * 1.7) * 32.0;
		p1 = target.origin + miss_ofs + dir * 60.0;
		do_boom = TRUE;
	}
	else
	{
		// Salvo forward in Act 1 / Act 2
		makevectors ('0 0 0' + shooter.angles);
		dir = v_forward;
		p0 = shooter.origin + dir * 56.0 + '0 0 24';
		p1 = p0 + dir * 680.0;
		do_boom = FALSE;
	}

	dist = vlen (p1 - p0);
	if (dist < 64.0) return;

	if (shooter_id == 0) pmdl = "progs/fv_janky_bolt.md3";
	else if (shooter_id == 1) pmdl = "progs/fv_fourloko.md3";
	else if (shooter_id == 2) pmdl = "progs/fv_minibar.md3";
	else if (shooter_id == 3) pmdl = "progs/jb_hairspray_can.md3";
	else if (shooter_id == 5) pmdl = "progs/kyle_scissors.md3";
	else if (shooter_id == 6 || shooter_id == 8) pmdl = "progs/gokart_shell.md3";
	else if (shooter_id == 7) pmdl = "progs/jbm_can.md3";
	else pmdl = "progs/missile.mdl";

	m = spawn ();
	m.fv_vid_tag = 1;
	m.classname = "fvv_proj";
	m.movetype = MOVETYPE_NONE;
	m.solid = SOLID_NOT;
	setmodel (m, pmdl);
	m.scale = 1.45;
	m.effects = EF_FULLBRIGHT;
	if (fvv_fx_rocket > 0) m.traileffectnum = fvv_fx_rocket;
	m.customizeentityforclient = FVV_ShowAll;
	setsize (m, '0 0 0', '0 0 0');
	m.fv_vid_p0 = p0;
	m.fv_vid_p1 = p1;
	m.fv_vid_targ = do_boom ? target_id : -1;
	m.fv_vid_born = time;
	m.fv_vid_life = bound (0.28, dist / 1450.0, 0.72);
	ang = vectoangles (p1 - p0);
	if (ang_x > 180.0) ang_x = ang_x - 360.0;
	m.angles = ang;
	setorigin (m, p0);
	m.think = FVV_ProjThink;
	m.nextthink = time + 0.02;

	if (shooter_id == 0) FVV_Cue ("flyvehicles/plane_fire.wav", 0.55);
	else if (shooter_id == 1) FVV_Cue ("flyvehicles/eric_fire.wav", 0.58);
	else if (shooter_id == 2) FVV_Cue ("flyvehicles/will_fire.wav", 0.50);
	else FVV_Cue ("weapons/rocket1i.wav", 0.45);
};

// ---------------------------------------------------------------- Precache & Camera Sync
void() Showcase_Precache =
{
	precache_model ("progs/spike.mdl");
	precache_model ("progs/missile.mdl");
	precache_model ("progs/s_explodbig.spr");

	// All 10 aircraft + synced sub-entities + signature projectiles
	precache_model ("progs/fv_jankyplane.md3");
	precache_model ("progs/fv_janky_bolt.md3");
	precache_model ("progs/fv_erichead.md3");
	precache_model ("progs/fv_fourloko.md3");
	precache_model ("progs/fv_willmegaman.md3");
	precache_model ("progs/fv_minibar.md3");
	precache_model ("progs/john_bird_head.md3");
	precache_model ("progs/jb_hairspray_can.md3");
	precache_model ("progs/rocket_rider.md3");
	precache_model ("progs/rocket_rider_rider.md3");
	precache_model ("progs/kyle_torpedo.md3");
	precache_model ("progs/kyle_scissors.md3");
	precache_model ("progs/gokart_1.md3");
	precache_model ("progs/gokart_driver.md3");
	precache_model ("progs/parachute_kart.md3");
	precache_model ("progs/firstplace_balloon.md3");
	precache_model ("progs/jbm_can.md3");
	precache_model ("progs/gokart_shell.md3");
	precache_model ("progs/veh_van.md3");

	// Sounds (all verified present across PK3s)
	precache_sound ("bako/theme.ogg");
	precache_sound ("flyvehicles/plane_takeoff.wav");
	precache_sound ("flyvehicles/plane_boost.wav");
	precache_sound ("flyvehicles/plane_fire.wav");
	precache_sound ("flyvehicles/plane_flip.wav");
	precache_sound ("flyvehicles/plane_horn.wav");
	precache_sound ("flyvehicles/eric_takeoff.wav");
	precache_sound ("flyvehicles/eric_boost.wav");
	precache_sound ("flyvehicles/eric_fire.wav");
	precache_sound ("flyvehicles/eric_flip.wav");
	precache_sound ("flyvehicles/eric_flap1.wav");
	precache_sound ("flyvehicles/eric_voice3.wav");
	precache_sound ("flyvehicles/eric_voice4.wav");
	precache_sound ("flyvehicles/eric_voice5.wav");
	precache_sound ("flyvehicles/eric_voice6.wav");
	precache_sound ("flyvehicles/will_fire.wav");
	precache_sound ("flyvehicles/will_horn.wav");
	precache_sound ("john_bird/takeoff.wav");
	precache_sound ("john_bird/jb_flame_roar.wav");
	precache_sound ("john_bird/jb_bomb_boom.wav");
	precache_sound ("john_bird/jv_fly14.wav");
	precache_sound ("kyle/kyle_hey.wav");
	precache_sound ("kyle/plane_whoosh.wav");
	precache_sound ("vehicles/lanvan.wav");
	precache_sound ("vehicles/horn.wav");
	precache_sound ("funny/fart2.wav");
	precache_sound ("weapons/rocket1i.wav");
	precache_sound ("weapons/r_exp3.wav");
	precache_sound ("misc/null.wav");

	fvv_fx_rocket = particleeffectnum ("TR_ROCKET");
	fvv_fx_boost = particleeffectnum ("veh_boost");
	fvv_fx_contrail = particleeffectnum ("fd_trail");
	fvv_fx_mmtrail = particleeffectnum ("mm_tank_bar_trail");
	fvv_fx_hairfire = particleeffectnum ("jb_fx_hairfire");
	fvv_fx_smoke = particleeffectnum ("jp_smoke");
};

void() FVV_CleanWorld =
{
	local entity e, nxt;
	e = nextent (world);
	while (e)
	{
		nxt = nextent (e);
		if (e != fvv_dir && e != fvv_cam && e != fvv_bgm && e.classname != "player" && e.solid != SOLID_BSP)
		{
			if (e.classname == "misc_eric_cannon" || e.classname == "ec_yoke" || e.classname == "ec_tube"
			 || e.classname == "misc_vehicle_johnbird" || e.classname == "npc_crowd"
			 || e.classname == "npc_greensuit_wheelman" || e.classname == "npc_robeguy"
			 || e.classname == "misc_mm_tank" || e.classname == "misc_gokart"
			 || substring (e.classname, 0, 12) == "misc_vehicle")
				remove (e);
		}
		e = nxt;
	}
};

void(entity p) FVV_EnsureCam =
{
	if (!fvv_cam)
	{
		fvv_cam = spawn ();
		fvv_cam.classname = "fvv_camera";
		fvv_cam.movetype = MOVETYPE_NONE;
		fvv_cam.solid = SOLID_NOT;
		setmodel (fvv_cam, "progs/spike.mdl");
		fvv_cam.scale = 0.01;
		fvv_cam.alpha = 0.01;
		setsize (fvv_cam, '0 0 0', '0 0 0');
		setorigin (fvv_cam, fvv_cam_pos);
	}
	if (!fvv_bgm)
	{
		fvv_bgm = spawn ();
		fvv_bgm.classname = "fvv_bgm";
		fvv_bgm.movetype = MOVETYPE_NONE;
		fvv_bgm.solid = SOLID_NOT;
		setmodel (fvv_bgm, "progs/spike.mdl");
		fvv_bgm.scale = 0.01;
		fvv_bgm.alpha = 0.01;
		setsize (fvv_bgm, '0 0 0', '0 0 0');
		setorigin (fvv_bgm, fvv_cam_pos);
	}
	if (p.clientcamera != fvv_cam)
	{
		p.clientcamera = fvv_cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);
		WriteEntity (MSG_ONE, fvv_cam);
	}
};

float() Showcase_PlayerHook =
{
	self.movetype = MOVETYPE_NONE;
	self.solid = SOLID_NOT;
	self.takedamage = DAMAGE_NO;
	self.flags = self.flags | FL_NOTARGET;
	self.health = 100;
	self.armorvalue = 0;
	self.items = 0;
	self.weapon = 0;
	self.model = "";
	self.modelindex = 0;
	self.weaponmodel = "";
	self.alpha = 0.01;
	self.effects = EF_NODRAW;
	self.velocity = '0 0 0';
	self.punchangle = '0 0 0';
	self.viewzoom = 1;
	setorigin (self, fvv_cam_pos - self.view_ofs);
	self.angles = fvv_cam_ang;
	self.v_angle = fvv_cam_ang;
	return TRUE;
};

void(entity p) Showcase_SyncPlayer =
{
	if (!p) return;
	FVV_EnsureCam (p);
	setorigin (fvv_cam, fvv_cam_pos);
	fvv_cam.angles = fvv_cam_ang;
	if (fvv_bgm) setorigin (fvv_bgm, fvv_cam_pos);

	p.movetype = MOVETYPE_NONE;
	p.solid = SOLID_NOT;
	p.takedamage = DAMAGE_NO;
	p.flags = p.flags | FL_NOTARGET;
	p.model = "";
	p.modelindex = 0;
	p.weaponmodel = "";
	p.alpha = 0.01;
	p.effects = EF_NODRAW;
	setorigin (p, fvv_cam_pos - p.view_ofs);
	p.angles = fvv_cam_ang;
	p.v_angle = fvv_cam_ang;
	if (!fvv_cam_fixed)
	{
		fvv_cam_fixed = TRUE;
		p.fixangle = TRUE;
	}
};

// ---------------------------------------------------------------- Aircraft Spawning & Animation
entity(string mdl, float id, float sc) FVV_SpawnSub =
{
	local entity s;
	s = spawn ();
	s.fv_vid_tag = 1;
	s.classname = "fvv_sub";
	s.movetype = MOVETYPE_NONE;
	s.solid = SOLID_NOT;
	setmodel (s, mdl);
	s.scale = sc;
	s.effects = 0;
	s.customizeentityforclient = FVV_ShowAll;
	setsize (s, '0 0 0', '0 0 0');
	setorigin (s, FVV_CraftPos (id, 0));
	return s;
};

entity(string mdl, float id, float sc) FVV_SpawnCraft =
{
	local entity e, t;
	e = spawn ();
	e.fv_vid_tag = 1;
	e.fv_vid_kind = id;
	e.classname = "fvv_craft";
	e.movetype = MOVETYPE_NONE;
	e.solid = SOLID_NOT;
	setmodel (e, mdl);
	e.scale = sc;
	e.effects = 0;
	e.customizeentityforclient = FVV_ShowAll;
	setsize (e, '0 0 0', '0 0 0');
	setorigin (e, FVV_CraftPos (id, 0));

	t = spawn ();
	t.fv_vid_tag = 1;
	t.classname = "fvv_tail";
	t.movetype = MOVETYPE_NONE;
	t.solid = SOLID_NOT;
	setmodel (t, "progs/spike.mdl");
	t.scale = 0.01;
	t.alpha = 0.01;
	t.customizeentityforclient = FVV_ShowAll;
	setsize (t, '0 0 0', '0 0 0');
	setorigin (t, e.origin);
	e.fv_vid_tail = t;
	return e;
};

float(float id, float t) FVV_EvalFrame =
{
	local float hit_until, k, st, cnt, fps;
	hit_until = FVV_GetHitUntil (id);

	if (id <= 2)
	{
		// 180-frame FlyVeh clips (0..179)
		if (time < hit_until)
		{
			st = 116; cnt = 16; fps = 26;	// hit_flail
		}
		else if ((t >= 6.4 && t < 7.8) || (t >= 31.0 && t < 32.5))
		{
			st = 148; cnt = 16; fps = 26;	// crazy_flip barrel roll!
		}
		else if (t >= 10.5 && t < 15.2)
		{
			st = 32; cnt = 16; fps = 14;	// hover_flutter closeup in 360 orbit
		}
		else if (t >= 5.2 && t < 10.5)
		{
			st = 132; cnt = 16; fps = 28;	// skypad_hyper!
		}
		else if (t >= 19.0)
		{
			st = 100; cnt = 16; fps = 22;	// fast_fly!
		}
		else
		{
			st = 0; cnt = 16; fps = 18;		// fly_cruise!
		}
		k = floor (t * fps + id * 3.1);
		k = k - cnt * floor (k / cnt);
		return st + k;
	}
	if (id == 3)
	{
		// John Bird (164 frames): combat_fly / hit_flail / fly_cruise
		if (time < hit_until) { st = 116; cnt = 16; fps = 26; }
		else { st = 72; cnt = 16; fps = 20; }
		k = floor (t * fps + 5.0);
		k = k - cnt * floor (k / cnt);
		return st + k;
	}
	if (id == 4)
	{
		// Rocket Rider (100 frames)
		if (time < hit_until) { st = 68; cnt = 16; fps = 24; }
		else { st = 16; cnt = 16; fps = 22; }
		k = floor (t * fps);
		k = k - cnt * floor (k / cnt);
		return st + k;
	}
	if (id == 5)
	{
		// Kyle Torpedo (8 frames snapping scissors)
		k = floor (t * 20.0);
		return k - 8.0 * floor (k / 8.0);
	}
	if (id == 8)
	{
		// Winged Blue Shell (16 frames flapping)
		k = floor (t * 24.0);
		return k - 16.0 * floor (k / 16.0);
	}
	return 0;
};

void(entity e, float id, float t) FVV_UpdateCraft =
{
	local vector p_prev, p_cur, p_next, p_next2, v0, v1, ang0, ang1, mv_ang, noz;
	local float dyaw, yaw_rate, pitch, roll, flip_u;

	if (!e) return;

	p_cur = FVV_CraftPos (id, t);
	p_prev = FVV_CraftPos (id, max (0.0, t - 0.04));
	p_next = FVV_CraftPos (id, t + 0.04);
	p_next2 = FVV_CraftPos (id, t + 0.08);

	v0 = p_next - p_prev;
	if (vlen (v0) < 0.05) v0 = '0 -1 0';
	v1 = p_next2 - p_cur;
	if (vlen (v1) < 0.05) v1 = v0;

	ang0 = vectoangles (v0);
	ang1 = vectoangles (v1);
	pitch = ang0_x;
	if (pitch > 180.0) pitch = pitch - 360.0;
	if (id == 7)
		pitch = bound (-10.0, pitch * 0.25, 10.0);	// Hot air balloon gently tilts
	else
		pitch = bound (-42.0, pitch, 42.0);

	dyaw = FVV_Norm180 (ang1_y - ang0_y);
	yaw_rate = dyaw / 0.04;
	if (id == 7)
		roll = 8.0 * FVV_Sin (t * 1.5);
	else
		roll = bound (-58.0, 0.0 - yaw_rate * 0.45, 58.0);

	// Comedic 360-degree barrel roll in Act 1 & chaotic wobble in Act 3!
	if (id <= 1 && t >= 6.4 && t < 7.8)
	{
		flip_u = (t - 6.4) / 1.4;
		roll = roll + (id == 0 ? 360.0 : -360.0) * flip_u;
	}
	else if (id == 9)
	{
		// Flying BAKO Van banks slightly more dramatically!
		roll = bound (-65.0, roll * 1.2 + 12.0 * FVV_Sin (t * 2.4), 65.0);
	}

	setorigin (e, p_cur);
	e.angles_x = pitch;
	e.angles_y = ang0_y;
	e.angles_z = roll;
	e.frame = FVV_EvalFrame (id, t);

	// Sync attachments (Rocket Rider's rider; Parachute Go-Kart's driver + canopy)
	mv_ang_x = 0.0 - e.angles_x;
	mv_ang_y = e.angles_y;
	mv_ang_z = e.angles_z;
	makevectors (mv_ang);

	if (id == 4 && e.fv_vid_sub1)
	{
		setorigin (e.fv_vid_sub1, p_cur);
		e.fv_vid_sub1.angles = e.angles;
		e.fv_vid_sub1.frame = e.frame;
	}
	else if (id == 6)
	{
		if (e.fv_vid_sub1)
		{
			setorigin (e.fv_vid_sub1, p_cur + v_up * 4.0);
			e.fv_vid_sub1.angles = e.angles;
		}
		if (e.fv_vid_sub2)
		{
			setorigin (e.fv_vid_sub2, p_cur);
			e.fv_vid_sub2.angles = e.angles;
		}
	}

	if (e.fv_vid_tail)
	{
		noz = p_cur + v_forward * -48.0 + v_up * 18.0;
		setorigin (e.fv_vid_tail, noz);
		if (t >= 19.0 && fvv_fx_contrail > 0)
			e.fv_vid_tail.traileffectnum = fvv_fx_contrail;
		else if (t >= 5.2 && t < 10.5 && fvv_fx_mmtrail > 0)
			e.fv_vid_tail.traileffectnum = fvv_fx_mmtrail;
		else if (fvv_fx_smoke > 0 && (fvv_tick_n - 2.0 * floor (fvv_tick_n / 2.0)) < 0.5)
		{
			e.fv_vid_tail.traileffectnum = 0;
			pointparticles (fvv_fx_smoke, noz, v_forward * -160.0, 1);
		}
		else
			e.fv_vid_tail.traileffectnum = 0;

		if ((t >= 5.2 && t < 10.5) || t >= 19.0)
		{
			if (fvv_fx_boost > 0 && ((fvv_tick_n + id) - 3.0 * floor ((fvv_tick_n + id) / 3.0)) < 0.5)
				pointparticles (fvv_fx_boost, noz, v_forward * -180.0, 1);
		}
	}
};

// ---------------------------------------------------------------- Master Director Tick (50 Hz)
void() FVV_DirectorTick =
{
	local entity p;
	local float t, fa, s_id, t_id, m;

	self.nextthink = time + 0.02;
	p = find (world, classname, "player");
	if (!p) return;

	if (fvv_t0 == 0)
	{
		fvv_t0 = time;
		dprint ("FVV_T0 ", ftos (fvv_t0), "\n");
		FVV_CleanWorld ();
		fvv_craft0 = FVV_SpawnCraft ("progs/fv_jankyplane.md3", 0, 1.15);
		fvv_craft1 = FVV_SpawnCraft ("progs/fv_erichead.md3", 1, 1.15);
		fvv_next_shot = 1.6;
		fvv_shot_idx = 0;
		fvv_tick_n = 0;
		fvv_royal_spawned = FALSE;
	}
	t = time - fvv_t0;
	fvv_tick_n = fvv_tick_n + 1;

	if (!fvv_bgm_on)
	{
		fvv_bgm_on = TRUE;
		FVV_EnsureCam (p);
		sound (fvv_bgm, 1, "bako/theme.ogg", 0.24, ATTN_NONE);
	}

	// Warp in the other 8 aircraft when Act 3 begins!
	if (t >= 19.0 && !fvv_royal_spawned)
	{
		fvv_royal_spawned = TRUE;
		fvv_craft2 = FVV_SpawnCraft ("progs/fv_willmegaman.md3", 2, 1.18);
		fvv_craft3 = FVV_SpawnCraft ("progs/john_bird_head.md3", 3, 1.18);
		fvv_craft4 = FVV_SpawnCraft ("progs/rocket_rider.md3", 4, 1.05);
		fvv_craft4.fv_vid_sub1 = FVV_SpawnSub ("progs/rocket_rider_rider.md3", 4, 1.05);
		fvv_craft5 = FVV_SpawnCraft ("progs/kyle_torpedo.md3", 5, 1.32);
		fvv_craft6 = FVV_SpawnCraft ("progs/gokart_1.md3", 6, 1.25);
		fvv_craft6.fv_vid_sub1 = FVV_SpawnSub ("progs/gokart_driver.md3", 6, 1.25);
		fvv_craft6.fv_vid_sub2 = FVV_SpawnSub ("progs/parachute_kart.md3", 6, 1.25);
		fvv_craft7 = FVV_SpawnCraft ("progs/firstplace_balloon.md3", 7, 0.78);
		fvv_craft8 = FVV_SpawnCraft ("progs/gokart_shell.md3", 8, 2.35);
		fvv_craft8.skin = 2;
		fvv_craft9 = FVV_SpawnCraft ("progs/veh_van.md3", 9, 0.58);

		FVV_Cue ("john_bird/takeoff.wav", 0.75);
		FVV_Cue ("vehicles/lanvan.wav", 0.90);
	}

	FVV_UpdateCraft (fvv_craft0, 0, t);
	FVV_UpdateCraft (fvv_craft1, 1, t);
	if (fvv_royal_spawned)
	{
		FVV_UpdateCraft (fvv_craft2, 2, t);
		FVV_UpdateCraft (fvv_craft3, 3, t);
		FVV_UpdateCraft (fvv_craft4, 4, t);
		FVV_UpdateCraft (fvv_craft5, 5, t);
		FVV_UpdateCraft (fvv_craft6, 6, t);
		FVV_UpdateCraft (fvv_craft7, 7, t);
		FVV_UpdateCraft (fvv_craft8, 8, t);
		FVV_UpdateCraft (fvv_craft9, 9, t);
	}

	FVV_EvalCam (t);

	// Check world geometry camera clearance
	if (fvv_craft0 && fvv_clip_warns < 16)
	{
		traceline (fvv_craft0.origin + '0 0 32', fvv_cam_pos, TRUE, world);
		if (trace_fraction < 1.0)
		{
			fvv_clip_warns = fvv_clip_warns + 1;
			dprint ("FVV_CAM_CLIP t=", ftos (t), " frac=", ftos (trace_fraction), "\n");
		}
	}

	// Audio & Voice Cue Choreography (heavy comedic personality!)
	if (t >= 0.4 && fvv_ev < 1) { fvv_ev = 1; FVV_Cue ("flyvehicles/plane_takeoff.wav", 0.78); FVV_Cue ("flyvehicles/eric_takeoff.wav", 0.75); }
	if (t >= 2.2 && fvv_ev < 2) { fvv_ev = 2; FVV_Cue ("flyvehicles/eric_voice3.wav", 0.95); }
	if (t >= 5.2 && fvv_ev < 3) { fvv_ev = 3; FVV_Cue ("flyvehicles/plane_boost.wav", 0.80); FVV_Cue ("flyvehicles/eric_boost.wav", 0.80); }
	if (t >= 6.4 && fvv_ev < 4) { fvv_ev = 4; FVV_Cue ("flyvehicles/plane_flip.wav", 0.82); FVV_Cue ("flyvehicles/eric_flip.wav", 0.82); }
	if (t >= 8.2 && fvv_ev < 5) { fvv_ev = 5; FVV_Cue ("flyvehicles/eric_voice6.wav", 0.98); }
	if (t >= 11.2 && fvv_ev < 6) { fvv_ev = 6; FVV_Cue ("flyvehicles/plane_horn.wav", 0.75); FVV_Cue ("flyvehicles/eric_flap1.wav", 0.70); }
	if (t >= 14.2 && fvv_ev < 7) { fvv_ev = 7; FVV_Cue ("flyvehicles/eric_voice5.wav", 0.95); }
	if (t >= 17.0 && fvv_ev < 8) { fvv_ev = 8; FVV_Cue ("flyvehicles/eric_voice4.wav", 0.92); }
	if (t >= 20.5 && fvv_ev < 9) { fvv_ev = 9; FVV_Cue ("john_bird/jv_fly14.wav", 0.90); FVV_Cue ("kyle/kyle_hey.wav", 0.88); }
	if (t >= 23.2 && fvv_ev < 10) { fvv_ev = 10; FVV_Cue ("vehicles/horn.wav", 0.82); FVV_Cue ("flyvehicles/eric_voice3.wav", 0.92); }
	if (t >= 26.2 && fvv_ev < 11) { fvv_ev = 11; FVV_Cue ("funny/fart2.wav", 0.95); FVV_Cue ("kyle/plane_whoosh.wav", 0.78); }
	if (t >= 28.8 && fvv_ev < 12) { fvv_ev = 12; FVV_Cue ("flyvehicles/will_horn.wav", 0.85); FVV_Cue ("flyvehicles/eric_voice6.wav", 0.95); }
	if (t >= 31.8 && fvv_ev < 13) { fvv_ev = 13; FVV_Cue ("vehicles/lanvan.wav", 0.95); FVV_Cue ("john_bird/jb_flame_roar.wav", 0.85); }
	if (t >= 34.4 && fvv_ev < 14) { fvv_ev = 14; FVV_Cue ("john_bird/jb_bomb_boom.wav", 0.90); FVV_Cue ("flyvehicles/plane_horn.wav", 0.80); }

	// Firing Volleys: forward fire in Acts 1-2, non-stop 10-way shooting chaos in Act 3!
	if (t >= fvv_next_shot && t <= 36.2)
	{
		fvv_shot_idx = fvv_shot_idx + 1;
		if (t < 19.0)
		{
			fvv_next_shot = t + 1.05;
			m = fvv_shot_idx - 2 * floor (fvv_shot_idx / 2);
			FVV_FireShot (m, -1, fvv_shot_idx);
		}
		else
		{
			fvv_next_shot = t + 0.34;
			s_id = fvv_shot_idx - 10 * floor (fvv_shot_idx / 10);
			t_id = (fvv_shot_idx + 1) - 10 * floor ((fvv_shot_idx + 1) / 10);
			FVV_FireShot (s_id, t_id, fvv_shot_idx);
		}
	}

	// Clean fade & auto-quit
	if (t >= 36.4 && t < 37.9)
	{
		fa = floor (FVV_Clamp01 ((t - 36.4) / 1.45) * 255.0);
		stuffcmd (p, strcat ("v_cshift 0 0 0 ", ftos (fa), "\n"));
	}
	else if (t >= 37.9)
	{
		if (!fvv_stopped)
		{
			fvv_stopped = TRUE;
			if (fvv_bgm) sound (fvv_bgm, 1, "misc/null.wav", 1, ATTN_NONE);
			stuffcmd (p, "v_cshift 0 0 0 255\n");
			localcmd ("stop\n");
		}
		if (t >= 38.4 && !fvv_quitted)
		{
			fvv_quitted = TRUE;
			if (cvar ("intro_autoquit") > 0)
				localcmd ("quit\n");
		}
	}

	Showcase_SyncPlayer (p);
};

void() Showcase_StartDirector =
{
	fvv_t0 = 0;
	fvv_ev = 0;
	fvv_bgm_on = FALSE;
	fvv_cam_fixed = FALSE;
	fvv_stopped = FALSE;
	fvv_quitted = FALSE;
	fvv_clip_warns = 0;
	fvv_tick_n = 0;
	fvv_royal_spawned = FALSE;
	FVV_EvalCam (0);

	fvv_dir = spawn ();
	fvv_dir.classname = "fvv_director";
	fvv_dir.think = FVV_DirectorTick;
	fvv_dir.nextthink = time + 0.02;
};
