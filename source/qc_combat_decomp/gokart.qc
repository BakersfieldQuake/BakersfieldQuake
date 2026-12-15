#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
GO-KART MARIO KART PHYSICS & MECHANICS (gokart.qc)

Dedicated arcade driving branch for VEH_GOKART_1..6 (progs/gokart_1..6.md3):
  - 64 MD3 frames: 0..11 idle, 12..27 fast drive, 28..43 super boost, 44..63 explode
  - Cruises at ~33 mph, nitro ~50 (2026-12-15: it did 57 / 90 and was over before you could steer)
  - SPACE (+button2): snappy hop on press; hold + steer locks into angled powerslide drift
    charging 3-tier Mini-Turbo sparks (Blue -> Orange -> Purple); release for burst + Nitro refill
  - SHIFT (+button4): rechargeable Nitro meter (0..100), super frames, exhaust flames, camera pullback
  - MOUSE1: the three-tube rocket launcher on the kart's tail. Click = fire where the kart points (homing if somebody is in
    the brackets), hold = look around with the mouse and release to fire. The tubes reload by themselves.
  - E or any weapon key: horn.  R / V / MOUSE3: spin bump
  - Launch pads, flips, walls, milk, damage smoke: veh_feel.qc
  - Big knockback + speed-scaled damage on players/bots
================
*/

float	GK_TOP_CRUISE	= 580;		// cruise top speed (a man runs 320)
float	GK_TOP_NITRO	= 880;		// Shift Nitro top speed
float	GK_RAM_K		= 1.72;		// ram damage and throw were tuned for a 1000 u/s kart: speeds are scaled up for them
float	GK_REV_TOP		= 280;		// reverse top speed
float	GK_ACCEL		= 620;		// snappy arcade acceleration
float	GK_REV_ACCEL	= 520;
float	GK_BRAKE		= 1100;
float	GK_COAST		= 150;
float	GK_TURN_MAX		= 155;		// deg/s at low/mid speed
float	GK_TURN_HI		= 132;		// deg/s at cruise/boost (crisp cornering at all speeds)
float	GK_GRIP			= 3400;		// lateral grip when not drifting
float	GK_GRAVITY		= 800;		// matches sv_gravity & SkyPad_CalcVel ballistic arcs

float	GK_RKT_RACK			= 3;		// tubes in the launcher
float	GK_RKT_RELOAD		= 2.8;		// seconds to load one tube
float	GK_RKT_GAP			= 0.45;		// between two shots
float	GK_RKT_AIM_T		= 0.28;		// MOUSE1 held this long: free aim with the mouse, fires on release

.float	gk_ex_side;		// exhaust FX alternate the two pipes
.float	gk_hud_key;		// last centerprinted HUD state (resend only when it changes)
.float	gk_hud_keep;	// keep-alive resend so the centerprint never fades while unchanged
.float	gk_pad_scan_t;	// next jump/sky pad scan (entity-list walk throttled to 20 Hz)

void(entity v) GK_InitKart =
{
	v.gk_nitro = 100;
	v.gk_boosting = FALSE;
	v.gk_boost_t = 0;
	v.gk_boost_pwr = 0;
	v.gk_hop_prev = FALSE;
	v.gk_drift_dir = 0;
	v.gk_drift_charge = 0;
	v.gk_drift_tier = 0;
	v.gk_drift_fx_t = 0;
	v.gk_boost_snd_t = 0;
	v.gk_pad_cool = 0;
	v.gk_air_t = 0;
	v.gk_hud_t = 0;
	v.gk_speed = 0;
	v.gk_smoke_t = 0;
	v.gk_m1_prev = FALSE;
	v.gk_m1_hold_t = 0;
	v.gk_rkt_aim = FALSE;
	v.gk_aim_enter = FALSE;
	v.gk_rkt_cd = 0;
	v.gk_ammo = GK_RKT_RACK;
	v.gk_ammo_t = 0;
	v.gk_combo_n = 0;
	v.gk_combo_t = 0;
	v.gk_spin_cd = 0;
	v.gk_spin_t = 0;
	v.gk_spin_ang = 0;
	v.gk_shield_t = 0;
	v.gk_shield_pct = 0;
	v.gk_horn_t = 0;
	v.gk_pad_fx_t = 0;
	v.gk_btn3_prev = FALSE;
};

// Cockpit view: the driver sees his own arms and hands on the wheel, but not the inside of his head.
// gokart_driver.md3 skin 1 (zz_karts.pk3) draws the "head" surface with an invisible shader.
float() GK_DriverCustomize =
{
	local entity v;

	v = self.owner;
	if (v != world && other == v.veh_driver && other.veh_camera == 0)
		self.skin = 1;
	else
		self.skin = 0;
	return TRUE;
};

// the launcher goes when its kart has no driver any more
void() GK_RackThink =
{
	local entity v;

	v = self.owner;
	self.nextthink = time + 0.1;
	if (v == world || bm_wasfreed (v) || v.gk_rack != self || v.veh_driver == world || v.veh_state == VEH_STATE_WRECK)
		remove (self);
};

// The rocket launcher on the kart's tail: rises out of the bodywork when a driver gets in, one rocket per loaded tube
// (gokart_rack.md3: frames 0..3 = rockets loaded, same space as the kart)
void(entity v) GK_SyncRack =
{
	local entity r;
	local float up;

	r = v.gk_rack;
	if (r == world || bm_wasfreed (r) || r.owner != v || r.classname != "gokart_rack")
	{
		r = spawn ();
		r.classname = "gokart_rack";
		r.owner = v;
		r.movetype = MOVETYPE_NONE;
		r.solid = SOLID_NOT;
		setmodel (r, "progs/gokart_rack.md3");
		setsize (r, '0 0 0', '0 0 0');
		r.think = GK_RackThink;
		r.nextthink = time + 0.1;
		v.gk_rack = r;
		v.gk_rack_up = time + 0.25;
		sound7 (v, CHAN_AUTO, "vehsnd/rkt_up.ogg", 0.9, ATTN_NORM, 100);
	}
	up = bound (0, (time - v.gk_rack_up) / 0.45, 1);
	up = up * (2 - up);
	makevectors ('0 1 0' * v.angles_y - '1 0 0' * v.angles_x + '0 0 1' * v.angles_z);
	setorigin (r, v.origin - v_up * (22 * (1 - up)));
	r.angles = v.angles;
	r.frame = floor (bound (0, v.gk_ammo, GK_RKT_RACK));
};

// Keep attached seated Quake Ranger driver entity synced to kart origin, angles & animation frame
void(entity v) GK_SyncDriverEnt =
{
	local entity de;

	de = v.veh_driverent;
	if (de == world)
		return;
	if (v.veh_driver == world || v.veh_state == VEH_STATE_WRECK)
	{
		remove (de);
		v.veh_driverent = world;
		return;
	}
	setorigin (de, v.origin);
	de.angles = v.angles;
	de.frame = v.frame;
	// drawn for everyone; in cockpit view the driver gets the headless skin (GK_DriverCustomize)
	de.owner = v;
	de.customizeentityforclient = GK_DriverCustomize;
	de.nodrawtoclient = world;
	de.effects = de.effects - (de.effects & EF_NODRAW);
	GK_SyncRack (v);
};

// Frame ranges on gokart_1..6.md3: 0..11 idle, 12..27 fast drive, 28..43 super boost, 44..63 explode
// Keep rate <= 1.0 so MD3 vertex interpolation (r_lerpmodels) never skips frames and collapses spinning wheels.
void(entity v) GK_ThinkAnim =
{
	local float rate, spd, boosted;

	if (v.veh_state == VEH_STATE_WRECK)
		return;

	if (v.veh_driver == world && v.veh_coast_until <= 0)
	{
		v.frame = 0;
		GK_SyncDriverEnt (v);
		return;
	}

	spd = v.gk_speed;
	boosted = (v.gk_boosting || time < v.gk_boost_t);
	if (v.veh_driver != world && boosted)
		rate = 1.0;
	else if ((v.veh_driver != world || v.veh_coast_until > 0) && spd > 35)
		rate = 0.45 + 0.55 * bound (0, spd / GK_TOP_CRUISE, 1);
	else
		rate = 0.55;

	v.veh_anim = v.veh_anim + rate;
	if (v.veh_driver != world && boosted)
	{
		v.veh_anim = v.veh_anim - 16 * floor (v.veh_anim / 16);
		v.frame = 28 + floor (v.veh_anim);
	}
	else if ((v.veh_driver != world || v.veh_coast_until > 0) && spd > 35)
	{
		v.veh_anim = v.veh_anim - 16 * floor (v.veh_anim / 16);
		v.frame = 12 + floor (v.veh_anim);
	}
	else
	{
		v.veh_anim = v.veh_anim - 12 * floor (v.veh_anim / 12);
		v.frame = floor (v.veh_anim);
	}

	GK_SyncDriverEnt (v);
};

// Emit thick rear tire smoke & optional rim sparks during peel-outs, burnouts, and high-speed skids
void(entity v, float slip_mag, float with_sparks) GK_PeelAndSkidFX =
{
	local vector fwd, lft, rw, smkvel;
	local float vol, pitch;

	fwd = Veh_Fwd (v.angles_y);
	lft = Veh_Lft (v.angles_y);
	smkvel = fwd * -48 + '0 0 28';

	// network: one message per effect per tick, alternating rear wheels, 3x count (was both wheels every 0.045 s)
	if (time >= v.gk_smoke_t)
	{
		v.gk_smoke_t = time + 0.065;
		v.gk_fx_side = 1 - v.gk_fx_side;
		if (v.gk_fx_side)
			rw = v.origin - fwd * 28 + lft * 26 + '0 0 4';
		else
			rw = v.origin - fwd * 28 - lft * 26 + '0 0 4';
		if (gk_fx_smoke > 0)
			pointparticles (gk_fx_smoke, rw, smkvel, 3);
		if (with_sparks && veh_fx_drift > 0)
			pointparticles (veh_fx_drift, rw, smkvel, 3);
		else if (gk_fx_smoke <= 0 && veh_fx_smoke > 0)
			pointparticles (veh_fx_smoke, rw, smkvel, 3);
	}

	if (time >= v.veh_skid_t)
	{
		vol = bound (0.30, slip_mag / 260, 0.85);
		pitch = bound (90, 96 + slip_mag * 0.08, 128);
		if (time < v.veh_slick_t)
			sound7 (v, VD_SOUND_CH, "vehsnd/slide_wet.ogg", 0.9, ATTN_NORM, 100 + random () * 16);
		else
			sound7 (v, VD_SOUND_CH, "vehsnd/kart_skid.ogg", vol, ATTN_NORM, pitch);
		v.veh_skid_t = time + 0.28;
	}
};

// Emit Blue / Orange / Purple Mini-Turbo sparks + thick tire smoke from both rear tires while drifting
void(entity v, float tier) GK_DriftSparks =
{
	local vector fwd, lft, rw, spvel, side;
	local float col;

	// network: alternate rear wheels, one message per effect, 3x count (caller ticks every 0.08 s, was both wheels every 0.055 s)
	fwd = Veh_Fwd (v.angles_y);
	lft = Veh_Lft (v.angles_y);
	v.gk_fx_side = 1 - v.gk_fx_side;
	if (v.gk_fx_side)
		side = lft;
	else
		side = lft * -1;
	rw = v.origin - fwd * 30 + side * 26 + '0 0 4';
	spvel = fwd * -90 + '0 0 55';

	if (gk_fx_smoke > 0)
		pointparticles (gk_fx_smoke, rw, fwd * -45 + '0 0 24', 3);
	if (veh_fx_drift > 0)
		pointparticles (veh_fx_drift, rw, spvel, 3);
	if (tier == 1)
		col = 212;		// Blue sparks
	else if (tier == 2)
		col = 194;		// Orange sparks
	else if (tier >= 3)
		col = 149;		// Purple / Ultra sparks
	else
		col = 15;		// Neutral white/grey drift dust

	particle (rw, spvel + side * 40, col, (6 + tier * 4) * 3);	// <= 54, well under 255 (= explosion)
	if (tier >= 2 && veh_fx_boost > 0)
		pointparticles (veh_fx_boost, rw, spvel, 3);
};

// Emit twin rear exhaust flames & sparks during Shift Nitro or Mini-Turbo
void(entity v) GK_BoostExhaust =
{
	local vector fwd, lft, ex;

	if (veh_fx_boost <= 0)
		return;
	// network: alternate the two pipes with 3x count, one message per call (drive frame ticks every 0.05 s, was 2 per 0.035 s)
	fwd = Veh_Fwd (v.angles_y);
	lft = Veh_Lft (v.angles_y);
	v.gk_ex_side = 1 - v.gk_ex_side;
	if (v.gk_ex_side)
		ex = v.origin - fwd * 44 + lft * 11 + '0 0 14';
	else
		ex = v.origin - fwd * 44 - lft * 11 + '0 0 14';
	pointparticles (veh_fx_boost, ex, fwd * -150, 3);
};

// One-time brief controls hint on entering a kart; live Nitro, Speed, Drift, Spin, Streak & Rocket HUD is drawn at 60fps in CSQC.
void(entity p, entity v, float dirty) GK_UpdateHUD =
{
	local string hdr, line2;

	if (p.ishuman != 1)
		return;
	if (!dirty || v.gk_hud_t > 0)
		return;
	v.gk_hud_t = time + 9999;

	hdr = (autocvar_bm_kartmode > 0) ? "^3GO-KART ^1+ ROCKET LAUNCHER ^5[KART CHAOS!]" : "^3GO-KART ^1+ ROCKET LAUNCHER";
	line2 = "^1CLICK^7 rocket  ^1HOLD^7 aim it  ^3SPACE^7 drift  ^3SHIFT^7 nitro  ^3R^7 spin  ^3E^7 horn  ^3K^7 cam  ^3H^7 exit";
	centerprint (p, strcat (hdr, "\n", line2));
};

// Hull overlap test for trigger_push and info_skypad
float(vector bmin, vector bmax, entity pad) GK_OverlapPad =
{
	if (bmin_x > pad.absmax_x || bmax_x < pad.absmin_x)
		return FALSE;
	if (bmin_y > pad.absmax_y || bmax_y < pad.absmin_y)
		return FALSE;
	if (bmin_z > pad.absmax_z || bmax_z < pad.absmin_z)
		return FALSE;
	return TRUE;
};

float(entity v, entity driver) GK_CheckPads =
{
	local entity e;
	local vector bmin, bmax, vel, hvel;
	local float spd, maxv;

	if (time < v.gk_pad_cool)
		return FALSE;
	// two find() walks over every entity: 20 Hz is plenty (75 u at full nitro, shorter than the 104 u kart)
	if (time < v.gk_pad_scan_t)
		return FALSE;
	v.gk_pad_scan_t = time + 0.05;

	bmin = v.origin + '-52 -36 -4';
	bmax = v.origin + '52 36 44';

	if (skypad_present)
	{
		e = skypad_head;
		while (e != world)
		{
			if (!bm_wasfreed (e) && GK_OverlapPad (bmin, bmax, e))
			{
				SkyPad_RaiseMaxVel ();
				if (driver != world && driver.ishuman == 1 && !driver.skypad_vel_sent)
				{
					driver.skypad_vel_sent = TRUE;
					stuffcmd (driver, "sv_maxvelocity 6500\n");
				}
				vel = SkyPad_CalcVel (v.origin + '0 0 2', e.pos1, e.height);
				v.gk_pad_cool = time + 0.65;
				v.veh_air = TRUE;
				v.veh_vz = vel_z;
				v.velocity = vel;
				Veh_TumbleStart (v, vel_z);
				hvel = vel;
				hvel_z = 0;
				if (vlen (hvel) > 120)
					v.angles_y = vectoyaw (hvel);
				setorigin (v, v.origin + '0 0 4');
				sound7 (v, CHAN_AUTO, "skypad/launch.wav", 0.85, ATTN_NORM, SNDSPD * (0.96 + random () * 0.08));
				pointparticles (particleeffectnum ("TE_TELEPORT"), e.origin + '0 0 12', '0 0 0', 1);
				if (e.message != "" && driver != world && driver.ishuman == 1)
					sprint (driver, strcat ("Sky Pad -> ", e.message, "\n"));
				return TRUE;
			}
			e = e.skypad_next;
		}
	}

	e = bm_push_head;
	while (e != world)
	{
		if (!bm_wasfreed (e) && GK_OverlapPad (bmin, bmax, e))
		{
			local float is_flat_boost;
			is_flat_boost = (e.classname == "trigger_kart_boost" || (fabs (e.movedir_z) < 0.25 && vlen (e.movedir) > 0.1));
			if (is_flat_boost)
			{
				hvel = e.movedir;
				hvel_z = 0;
				if (vlen (hvel) > 0.05)
					hvel = normalize (hvel);
				else
					hvel = Veh_Fwd (v.angles_y);
				vel = hvel * 860;
				vel_z = v.velocity_z;
				v.gk_pad_cool = time + 0.45;
				v.velocity = vel;
				v.angles_y = vectoyaw (hvel);
				v.gk_boost_t = max (v.gk_boost_t, time + 1.15);
				v.gk_boost_pwr = max (v.gk_boost_pwr, 860);
				v.gk_nitro = min (100, v.gk_nitro + 25);
				GK_BoostExhaust (v);
				sound7 (v, CHAN_AUTO, "vehsnd/nitro.ogg", 1, ATTN_NORM, 108 + random () * 10);
				if (driver != world && driver.ishuman == 1 && time >= v.gk_pad_fx_t)
				{
					v.gk_pad_fx_t = time + 1.1;
					centerprint (driver, "^5>> BOOST PAD! ^3(+25 NITRO) <<");
				}
				if (e.spawnflags & PUSH_ONCE)
					BM_PushRemove (e);
				return TRUE;
			}
			spd = e.speed;
			if (!spd)
				spd = 1000;
			if (e.spawnflags & ADD_VEL)
				vel = v.velocity + spd * e.movedir * 5;
			else
				vel = spd * e.movedir * 10;
			if (vlen (vel) > 1800)
			{
				SkyPad_RaiseMaxVel ();
				if (driver != world && driver.ishuman == 1 && !driver.skypad_vel_sent)
				{
					driver.skypad_vel_sent = TRUE;
					stuffcmd (driver, "sv_maxvelocity 6500\n");
				}
			}
			maxv = cvar ("sv_maxvelocity");
			if (maxv <= 0)
				maxv = 2000;
			vel_x = bound (0 - maxv, vel_x, maxv);
			vel_y = bound (0 - maxv, vel_y, maxv);
			vel_z = bound (0 - maxv, vel_z, maxv);

			vel = Veh_PadClamp (vel, vlen (v.velocity));
			v.gk_pad_cool = time + 0.40;
			v.velocity = vel;
			if (vel_z > 10)
			{
				v.veh_air = TRUE;
				v.veh_vz = vel_z;
				Veh_TumbleStart (v, vel_z);
				setorigin (v, v.origin + '0 0 4');
			}
			hvel = vel;
			hvel_z = 0;
			if (vlen (hvel) > 200)
				v.angles_y = vectoyaw (hvel);
			v.gk_boost_t = max (v.gk_boost_t, time + 0.60);
			v.gk_boost_pwr = max (v.gk_boost_pwr, 780);
			if (!(e.spawnflags & NO_SOUND))
				sound7 (v, CHAN_AUTO, "ambience/windfly.wav", 0.78, ATTN_NORM, SNDSPD * (0.95 + random () * 0.12));
			if (e.spawnflags & PUSH_ONCE)
				BM_PushRemove (e);
			return TRUE;
		}
		e = e.bm_push_next;
	}
	return FALSE;
};

vector	gk_slip_pos;	// resolved lateral corner-slip position from GK_TryCornerSlip

// Check if the kart's rotated hull overlaps solid BSP geometry (nomonsters=TRUE so bots/players never trigger warps)
float(entity v, vector org, float yaw) GK_IsEmbedded =
{
	local float i, c, s;
	local vector o, p;

	tracebox (org + '0 0 22', '-16 -16 0', '16 16 20', org + '0 0 22', TRUE, v);
	if (trace_startsolid || trace_allsolid)
		return TRUE;
	c = Veh_Cos (yaw);
	s = Veh_Sin (yaw);
	i = 0;
	while (i < 4)
	{
		if (i == 0) o = '26 14 0';
		else if (i == 1) o = '26 -14 0';
		else if (i == 2) o = '-26 14 0';
		else o = '-26 -14 0';
		p = org;
		p_x = org_x + c * o_x - s * o_y;
		p_y = org_y + s * o_x + c * o_y;
		p_z = org_z + 22;
		tracebox (p, '-8 -8 0', '8 8 20', p, TRUE, v);
		if (trace_startsolid || trace_allsolid)
			return TRUE;
		i = i + 1;
	}
	return FALSE;
};

// Automatic anti-stuck depenetration nudge
void(entity v) GK_Depenetrate =
{
	local float rad, ang, a;
	local vector cand;

	if (!GK_IsEmbedded (v, v.origin, v.angles_y))
		return;

	rad = 12;
	while (rad <= 36)
	{
		ang = 0;
		while (ang < 8)
		{
			a = ang * 45;
			cand = v.origin + Veh_Fwd (a) * rad;
			if (!GK_IsEmbedded (v, cand, v.angles_y))
			{
				setorigin (v, cand);
				return;
			}
			ang = ang + 1;
		}
		cand = v.origin + '0 0 1' * rad;
		if (!GK_IsEmbedded (v, cand, v.angles_y))
		{
			setorigin (v, cand);
			return;
		}
		rad = rad + 12;
	}
};

// Chamfered capsule-like 20-hull perimeter (~88u x 52u with rounded corners) so karts don't snag on street junk
vector(float i) GK_ProbeOfs =
{
	local float k;

	if (i == 0) return '26 -15 0';
	if (i == 1) return '34 -5 0';
	if (i == 2) return '34 5 0';
	if (i == 3) return '26 15 0';
	if (i == 4) return '-26 -15 0';
	if (i == 5) return '-34 -5 0';
	if (i == 6) return '-34 5 0';
	if (i == 7) return '-26 15 0';
	if (i < 14)
	{
		k = i - 8;
		return '0 16 0' + '1 0 0' * (-18 + 7.2 * k);
	}
	k = i - 14;
	return '0 -16 0' + '1 0 0' * (-18 + 7.2 * k);
};

// Swept footprint around the kart at z+22..z+42 so <=22u pipes/curbs pass underneath cleanly
float(entity v, vector org0, float yaw0, vector org1, float yaw1, float zbase) GK_Sweep =
{
	local float i, best, c0, s0, c1, s1;
	local vector o, p0, p1;

	c0 = Veh_Cos (yaw0);
	s0 = Veh_Sin (yaw0);
	c1 = Veh_Cos (yaw1);
	s1 = Veh_Sin (yaw1);
	best = 1;
	vd_hitent = world;
	vd_hitnorm = '0 0 0';
	i = 0;
	while (i < 20)
	{
		o = GK_ProbeOfs (i);
		p0 = org0;
		p0_x = org0_x + c0 * o_x - s0 * o_y;
		p0_y = org0_y + s0 * o_x + c0 * o_y;
		p0_z = org0_z + zbase;
		p1 = org1;
		p1_x = org1_x + c1 * o_x - s1 * o_y;
		p1_y = org1_y + s1 * o_x + c1 * o_y;
		p1_z = org1_z + zbase;
		tracebox (p0, '-10 -10 0', '10 10 20', p1, FALSE, v);
		if (!trace_startsolid && trace_fraction < best && trace_plane_normal_z < 0.7)
		{
			best = trace_fraction;
			vd_hitnorm = trace_plane_normal;
			vd_hitpos = trace_endpos;
			vd_hitent = trace_ent;
		}
		i = i + 1;
	}
	if (best >= 1)
		return TRUE;
	vd_hitnorm_z = 0;
	if (vlen (vd_hitnorm) < 0.01)
		vd_hitnorm = Veh_Fwd (yaw0) * -1;
	vd_hitnorm = normalize (vd_hitnorm);
	return FALSE;
};

// Try a subtle sideways slip around a narrow pole, pipe, or wall-corner snag without changing heading/camera
float(entity v, vector org0, float yaw0, vector org1, float yaw1, vector lft, vector hitpos) GK_TryCornerSlip =
{
	local float side_dot, try_idx, nudge;
	local vector dir, step0, cand;

	side_dot = (hitpos - org0) * lft;
	if (side_dot >= 0)
		dir = lft * -1;
	else
		dir = lft;

	try_idx = 0;
	while (try_idx < 2)
	{
		nudge = 10;
		while (nudge <= 18)
		{
			step0 = org0 + dir * nudge;
			if (GK_Sweep (v, org0, yaw0, step0, yaw0, 22))
			{
				cand = org1 + dir * nudge;
				if (GK_Sweep (v, step0, yaw0, cand, yaw1, 22))
				{
					gk_slip_pos = cand;
					return TRUE;
				}
			}
			nudge = nudge + 8;
		}
		// Only try the other side if the snag was nearly dead-center on the nose
		if (fabs (side_dot) > 6)
			break;
		dir = dir * -1;
		try_idx = try_idx + 1;
	}
	return FALSE;
};

entity(entity v) GK_DamageAttacker =
{
	if (v.veh_driver != world)
		return v.veh_driver;
	if (v.veh_igniter != world)
		return v.veh_igniter;
	return v;
};

// Small breakable street/room props the kart should plow straight through (excludes explosive barrels & structural map pieces)
float(entity e) GK_IsSmashableProp =
{
	if (e == world || !e.takedamage)
		return FALSE;
	if (e.veh_kind > 0 || e.classname == "veh_van_clip")
		return FALSE;
	if (e.lan_kind > 0)
		return TRUE;
	if (e.classname == "misc_bicycle" || e.classname == "misc_bike_cruiser" || e.classname == "misc_bike_bmx" || e.classname == "misc_bike_road")
		return TRUE;
	if (e.classname == "bk_trashcan")
		return TRUE;
	return FALSE;
};

// Living targets include players, bots, monsters, and ambient street/party humanoid NPCs
float(entity e) GK_IsLivingTarget =
{
	if (e == world || !e.takedamage || e.health <= 0)
		return FALSE;
	if (e.veh_kind > 0 || e.classname == "veh_van_clip" || e.classname == "misc_mm_tank")
		return FALSE;
	if (GK_IsSmashableProp (e))
		return FALSE;
	if ((e.flags & FL_CLIENT) || (e.flags & FL_MONSTER))
		return TRUE;
	if (e.solid == SOLID_SLIDEBOX && e.bako_group == 0 && e.classname != "func_breakable")
		return TRUE;
	return FALSE;
};

// Kart hits a player, bot, or monster: high speed-scaled damage, huge forward/arc throw if they survive,
// nitro/boost reward, combo callout, and wall-slam follow-through
float(entity v, entity hit, float spd) GK_RamLiving =
{
	local entity driver, drv_p;
	local float dmg, boosted, horiz, vz, side_amt, killed, real_spd;
	local vector dir, lft, away, throw_vel;
	local string cname, toast;

	if (hit == v.veh_driver || Veh_OnRoof (v, hit) || time < hit.veh_hit_t || hit.veh_ride == v || (hit.veh_last_van == v && time < hit.veh_bail_safe_t))
		return FALSE;
	if (hit.veh_van != world || hit.mmt_tank != world || hit.jb_vehicle != world || hit.rr_vehicle != world)
		return FALSE;
	if (spd < 90)
		return FALSE;
	real_spd = spd;
	spd = spd * GK_RAM_K;

	driver = GK_DamageAttacker (v);
	if (((teamplay == 1) || CTF_ENABLED) && driver != world && hit.team > 0 && hit.team == driver.team && hit != driver)
		return FALSE;

	lft = Veh_Lft (v.angles_y);
	dir = v.velocity;
	dir_z = 0;
	if (vlen (dir) > 10)
		dir = normalize (dir);
	else
		dir = Veh_Fwd (v.angles_y);

	away = hit.origin - v.origin;
	away_z = 0;
	side_amt = bound (-0.35, (away * lft) / 36, 0.35);
	if (v.gk_drift_dir != 0)
		side_amt = bound (-0.55, side_amt - v.gk_drift_dir * 0.30, 0.55);
	dir = normalize (dir + lft * side_amt);

	boosted = (v.gk_boosting || time < v.gk_boost_t);
	if (spd <= 1000)
		dmg = bound (55, 55 + (spd - 130) * (75 / 870), 130);
	else
		dmg = 130 + (spd - 1000) * 0.14;
	if (boosted)
	{
		dmg = dmg + 40;
		if (spd >= 700 && dmg < 140)
			dmg = 140;
	}
	if (v.gk_drift_dir != 0 || v.veh_air)
		dmg = dmg + 20;

	horiz = 1040 + spd * 1.25 + (boosted ? 240 : 0) + ((v.gk_drift_dir != 0) ? 180 : 0);
	vz = min (1080, 560 + spd * 0.34 + (boosted ? 120 : 0) + ((v.gk_drift_dir != 0) ? 90 : 0));
	throw_vel = dir * horiz + '0 0 1' * vz;

	hit.veh_hit_t = time + 0.45;
	hit.flags = hit.flags - (hit.flags & FL_ONGROUND);
	tracebox (hit.origin, hit.mins, hit.maxs, hit.origin + '0 0 8', TRUE, hit);
	if (!trace_startsolid)
		setorigin (hit, trace_endpos);
	hit.velocity = throw_vel;

	veh_runover = 2;
	T_Damage (hit, v, driver, dmg);
	veh_runover = FALSE;

	killed = (bm_wasfreed (hit) || hit.health <= 0);
	if (autocvar_veh_debug)
	{
		dprint ("GK ram ");
		dprint (hit.classname);
		dprint (" spd=");
		dprint (ftos (floor (spd)));
		dprint (" dmg=");
		dprint (ftos (floor (dmg)));
		dprint (" horiz=");
		dprint (ftos (floor (horiz)));
		dprint (" vz=");
		dprint (ftos (floor (vz)));
		dprint (" killed=");
		dprint (ftos (killed));
		dprint ("\n");
	}
	if (!killed)
	{
		// Victim survived: guarantee clean high-arc throw (override generic T_Damage radial push)
		hit.flags = hit.flags - (hit.flags & FL_ONGROUND);
		hit.velocity = throw_vel;
		if (hit.classname == "player")
		{
			hit.gk_launch_until = time + 0.75;
			hit.gk_throw_slam_t = time + 1.40;
			hit.gk_thrown_by = (driver != world && driver.classname == "player") ? driver : world;
			if (hit.ishuman == 1)
				hit.disableclientprediction = 1;
			hit.punchangle = '16 0 0' + '0 0 1' * (((random () < 0.5) ? 1 : -1) * (14 + random () * 10));
		}
		sound7 (hit, CHAN_BODY, "vehicles/tire_thud1.wav", 1, ATTN_NORM, 72 + random () * 16);
		sound7 (hit, CHAN_AUTO, "floathead/boing.wav", 0.95, ATTN_NORM, 92 + random () * 24);
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, hit.origin + '0 0 24', throw_vel * 0.25, 2);
		if (gk_fx_smoke > 0)
			pointparticles (gk_fx_smoke, hit.origin + '0 0 12', throw_vel * 0.15, 3);
	}
	else if (!bm_wasfreed (hit))
	{
		if (!(hit.flags & FL_CLIENT))
			hit.solid = SOLID_NOT;
		sound7 (hit, CHAN_BODY, "vehicles/tire_thud1.wav", 1, ATTN_NORM, 68 + random () * 14);
		if (boosted || dmg >= 135)
			sound7 (hit, CHAN_AUTO, "hammer/frying_pan.wav", 0.90, ATTN_NORM, 98 + random () * 16);
		else
			sound7 (hit, CHAN_AUTO, "vehicles/tire_thud2.wav", 0.95, ATTN_NORM, 82 + random () * 14);
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, hit.origin + '0 0 24', throw_vel * 0.25, 2);
		pointparticles (particleeffectnum ("TE_BLOOD"), hit.origin + '0 0 24', throw_vel * 0.35, 3);
	}

	// Reward driver with Nitro, hit-boost momentum, wheel feedback, horn bonus, and streak perks
	drv_p = v.veh_driver;
	if (drv_p != world && !bm_wasfreed (drv_p))
	{
		local float honk_bonus, streak_perk;
		local string pfx, sfx_tag;

		honk_bonus = (time <= v.gk_horn_t);
		if (honk_bonus)
			v.gk_horn_t = 0;

		v.gk_nitro = min (100, v.gk_nitro + (killed ? 45 : 25) + (honk_bonus ? 15 : 0));
		v.gk_boost_t = max (v.gk_boost_t, time + 0.55);
		v.gk_boost_pwr = max (v.gk_boost_pwr, max (real_spd, 720));
		GK_BoostExhaust (v);
		sound7 (v, CHAN_AUTO, "john_bird/swoop.wav", 0.72, ATTN_NORM, 128);
		Veh_AddShake (drv_p, bound (2.0, spd / 240, 6.0), 0.22);
		if (!v.veh_air)
			v.veh_land_dip = -4.5;

		if (time > v.gk_combo_t)
			v.gk_combo_n = 0;
		v.gk_combo_n = v.gk_combo_n + 1;
		v.gk_combo_t = time + 5.5;

		streak_perk = 0;
		if (v.gk_combo_n == 2)
		{
			streak_perk = 1;
			v.gk_nitro = min (100, v.gk_nitro + 25);
			v.gk_ammo = min (GK_RKT_RACK, v.gk_ammo + 1);
			v.gk_shield_t = time + 12.0;
			v.gk_shield_pct = 0.25;
		}
		else if (v.gk_combo_n >= 3)
		{
			streak_perk = 2;
			v.gk_nitro = 100;
			v.gk_ammo = GK_RKT_RACK;
			v.health = min (v.max_health, v.health + 25);
			v.gk_shield_t = time + 12.0;
			v.gk_shield_pct = 0.40;
		}

		if (drv_p.ishuman == 1)
		{
			cname = (!bm_wasfreed (hit) && hit.netname != "") ? hit.netname : "target";
			pfx = honk_bonus ? "^3BEEP BEEP! " : "";
			sfx_tag = "";
			if (streak_perk == 1)
				sfx_tag = " ^5[+SHIELD]";
			else if (streak_perk == 2)
				sfx_tag = " ^2[FRENZY SHIELD +25HP]";

			if (honk_bonus)
				sound7 (v, CHAN_AUTO, "bikes/spoke_ping.wav", 0.85, ATTN_NORM, 152);

			if (killed)
			{
				if (drv_p.bm_fun_cp_t != time)
				{
					drv_p.bm_fun_cp_t = time;
					if (v.gk_combo_n >= 3)
						toast = strcat (pfx, "^1KART STRIKE x", ftos (v.gk_combo_n), "! ^7", cname, " ^3(+45 NITRO)", sfx_tag);
					else if (v.gk_combo_n == 2)
						toast = strcat (pfx, "^1DOUBLE ROADKILL! ^7", cname, " ^3(+45 NITRO)", sfx_tag);
					else
						toast = strcat (pfx, "^1ROADKILL! ^7", cname, " ^3(+45 NITRO)");
					centerprint (drv_p, toast);
				}
			}
			else
			{
				sound7 (v, CHAN_AUTO, "bikes/spoke_ping.wav", 0.75, ATTN_NORM, 135);
				if (v.gk_combo_n >= 2)
					centerprint (drv_p, strcat (pfx, "^3LAUNCHED ^7", cname, " ^x0ff[x", ftos (v.gk_combo_n), " +25 NITRO]", sfx_tag));
				else
					centerprint (drv_p, strcat (pfx, "^3LAUNCHED ^7", cname, " ^x0ff(+25 NITRO)"));
			}
		}
	}
	return TRUE;
};

// Catch living targets overlapping the kart hull that GK_Sweep skipped (e.g. trace_startsolid on turn, side-swipe, or hop)
void(entity v, entity p, float spd) GK_CheckOverlapRam =
{
	local entity e, hits, nxt;
	local vector d;
	local float c, s, lx, ly;

	if (spd < 90)
		return;

	c = Veh_Cos (v.angles_y);
	s = Veh_Sin (v.angles_y);
	hits = world;
	e = findradius (v.origin + '0 0 22', 64);
	while (e != world)
	{
		if (e != v && e != p && GK_IsLivingTarget (e) && !Veh_OnRoof (v, e))
		{
			if (time >= e.veh_hit_t && e.veh_ride != v && e.veh_van == world && e.mmt_tank == world && e.jb_vehicle == world && e.rr_vehicle == world)
			{
				if (e.absmin_z <= v.origin_z + 52 && e.absmax_z >= v.origin_z - 16)
				{
					d = e.origin - v.origin;
					lx = c * d_x + s * d_y;
					ly = 0 - s * d_x + c * d_y;
					if (fabs (lx) <= 48 && fabs (ly) <= 34)
					{
						e.gk_ram_next = hits;
						hits = e;
					}
				}
			}
		}
		e = e.chain;
	}

	while (hits != world)
	{
		nxt = hits.gk_ram_next;
		hits.gk_ram_next = world;
		if (!bm_wasfreed (v) && p.veh_van == v && v.veh_state != VEH_STATE_WRECK)
			GK_RamLiving (v, hits, spd);
		hits = nxt;
	}
};

// Follow-through for surviving kart-launched players/bots: wall-slam bounce & hard landing thud
void() GK_ThrownStep =
{
	local vector hvel;
	local float hspd, slam_dmg;
	local entity atk;

	if (time >= self.gk_throw_slam_t)
		return;
	if (self.health <= 0 || self.veh_van != world || self.mmt_tank != world || self.jb_vehicle != world || self.rr_vehicle != world)
	{
		self.gk_throw_slam_t = 0;
		self.gk_launch_until = 0;
		return;
	}

	if ((self.flags & FL_ONGROUND) && self.jump_flag < -480)
	{
		sound7 (self, CHAN_BODY, "vehicles/tire_thud2.wav", 0.90, ATTN_NORM, 84 + random () * 16);
		if (gk_fx_smoke > 0)
			pointparticles (gk_fx_smoke, self.origin - '0 0 18', '0 0 40', 3);
		self.punchangle_x = 12;
		self.gk_throw_slam_t = 0;
		self.gk_launch_until = 0;
		if (self.jump_flag < -680)
		{
			atk = self.gk_thrown_by;
			if (atk == world || bm_wasfreed (atk) || atk.classname != "player")
				atk = world;
			slam_dmg = bound (15, (0 - self.jump_flag - 620) * 0.06, 30);
			veh_runover = 3;
			T_Damage (self, atk, atk, slam_dmg);
			veh_runover = FALSE;
		}
		return;
	}

	if (!(self.flags & FL_ONGROUND))
	{
		hvel = self.velocity;
		hvel_z = 0;
		hspd = vlen (hvel);
		if (hspd > 520)
		{
			tracebox (self.origin, self.mins, self.maxs, self.origin + normalize (hvel) * 26, TRUE, self);
			if (!trace_startsolid && trace_fraction < 1 && trace_plane_normal_z < 0.45 && trace_plane_normal_z > -0.45)
			{
				self.velocity = (self.velocity - trace_plane_normal * (1.45 * (self.velocity * trace_plane_normal))) * 0.45;
				if (self.velocity_z < 180)
					self.velocity_z = 180;
				sound7 (self, CHAN_BODY, "vehicles/tire_thud1.wav", 1, ATTN_NORM, 76 + random () * 16);
				if (veh_fx_sparks > 0)
					pointparticles (veh_fx_sparks, trace_endpos, trace_plane_normal * 80, 2);
				if (gk_fx_smoke > 0)
					pointparticles (gk_fx_smoke, trace_endpos, trace_plane_normal * 50, 3);
				self.punchangle = '14 0 0' + '0 0 1' * (((random () < 0.5) ? 1 : -1) * (14 + random () * 10));
				self.gk_throw_slam_t = 0;
				atk = self.gk_thrown_by;
				if (atk == world || bm_wasfreed (atk) || atk.classname != "player")
					atk = world;
				slam_dmg = bound (16, hspd * 0.032, 38);
				if (autocvar_veh_debug)
				{
					dprint ("GK wall-slam ");
					dprint (self.classname);
					dprint (" hspd=");
					dprint (ftos (floor (hspd)));
					dprint (" dmg=");
					dprint (ftos (floor (slam_dmg)));
					dprint ("\n");
				}
				veh_runover = 3;
				T_Damage (self, atk, atk, slam_dmg);
				veh_runover = FALSE;
			}
		}
	}
};

// Kart smashes cleanly through breakable street/room props (bikes, LAN gear, rocket trashcans)
float(entity v, entity hit, float spd) GK_SmashProp =
{
	local entity driver;
	local float dmg;

	if (spd < 75)
		return FALSE;
	driver = GK_DamageAttacker (v);
	dmg = max (160, hit.health + 60);
	sound7 (hit, CHAN_BODY, "vehicles/tire_thud1.wav", 0.85, ATTN_NORM, 92 + random () * 16);
	if (veh_fx_sparks > 0)
		pointparticles (veh_fx_sparks, hit.origin + '0 0 16', '0 0 0', 1);
	veh_runover = TRUE;
	T_Damage (hit, v, driver, dmg);
	veh_runover = FALSE;
	return TRUE;
};

// Kart bumps another vehicle/kart: deal bump damage without hurting our own kart
void(entity v, entity hit, float imp) GK_RamVehicle =
{
	local entity driver;
	local float dmg;

	if (imp < 90 || time < hit.veh_hit_t)
		return;
	driver = GK_DamageAttacker (v);
	Veh_Shove (v, hit, vd_hitnorm, imp, driver);
	hit.veh_hit_t = time + 0.35;
	dmg = bound (12, (imp - 60) * 0.13, 55);
	if (v.gk_boosting)
		dmg = dmg * 1.5;
	if (veh_fx_sparks > 0)
		pointparticles (veh_fx_sparks, vd_hitpos, '0 0 0', 1);
	veh_runover = TRUE;
	T_Damage (hit, v, driver, dmg);
	veh_runover = FALSE;
};

void() GK_RocketSeek;

void() GK_RocketThink =
{
	local float rem;

	// Wait up to 0.28s total if still right on top of the firing kart (e.g. cruising downward shots),
	// then hand ownership back to the driver so frag credit and high-speed Nitro rear-ends work cleanly.
	if (self.gk_kart != world && !bm_wasfreed (self.gk_kart))
	{
		if (time < self.gk_safe_t + 0.14 && vlen (self.origin - self.gk_kart.origin) < 58)
		{
			self.nextthink = time + 0.04;
			return;
		}
	}
	if (self.gk_shooter != world && !bm_wasfreed (self.gk_shooter))
		self.owner = self.gk_shooter;
	if (self.gk_seek != world)
	{
		self.think = GK_RocketSeek;		// heat seeker
		self.nextthink = time;
		return;
	}
	rem = max (0.10, (self.gk_safe_t + 4.86) - time);
	self.think = SUB_Remove;
	self.nextthink = time + rem;
};

void() GK_RocketTouch =
{
	if (other != world && self.gk_shooter != world && other == self.gk_shooter)
		return;
	if (other != world && self.gk_kart != world && !bm_wasfreed (self.gk_kart) && other == self.gk_kart.veh_driverent)
		return;
	if (other == self.gk_kart && time < self.gk_safe_t)
		return;
	if (self.gk_shooter != world && !bm_wasfreed (self.gk_shooter))
		self.owner = self.gk_shooter;
	T_MissileTouch ();
};

// ---------------------------------------------------------------- heat-seeking rockets
// While the rocket crosshair is up, another player near it (on foot, in a vehicle or in a tank) is locked on, and the
// rocket fired then follows him.

float	GK_LOCK_RANGE	= 3500;
float	GK_LOCK_CONE	= 0.93;		// cos of the angle from the crosshair to get a lock (about 21 degrees)
float	GK_LOCK_KEEP	= 0.82;		// ...and to keep it
float	GK_SEEK_SPEED	= 1150;
float	GK_DUMB_SPEED	= 1400;
.float	gk_aim_st_t;	// next crosshair point sent to the driver
float	GK_SEEK_TURN	= 5;		// how fast the rocket turns onto its target (fraction of the gap per second)

// what stands for player e in the world right now (his vehicle or tank while he is in one)
entity(entity e) GK_LockBody =
{
	if (e.veh_van != world && e.veh_van.veh_driver == e)
		return e.veh_van;
	if (e.mmt_tank != world && e.mmt_tank.mmt_driver == e)
		return e.mmt_tank;
	return e;
};

vector(entity e) GK_LockPoint =
{
	local entity b;

	b = GK_LockBody (e);
	if (b.classname == "misc_mm_tank")
		return b.origin + '0 0 63';
	if (b != e)
		return b.origin + '0 0 24';
	return e.origin + '0 0 4';
};

float(entity p, entity e) GK_Lockable =
{
	if (e == world || e == p || bm_wasfreed (e) || e.classname != "player" || e.health <= 0)
		return FALSE;
	if ((e.items & IT_INVISIBILITY) || ((e.flags & FL_NOTARGET) && e.mmt_tank == world))
		return FALSE;
	if (teamplay && p.team > 0 && e.team == p.team)
		return FALSE;
	return TRUE;
};

// how well e sits under the crosshair: the cosine, or -1 if out of range or hidden
float(entity v, entity e, vector from, vector dir) GK_LockScore =
{
	local vector to;
	local float c;

	to = GK_LockPoint (e) - from;
	if (vlen (to) > GK_LOCK_RANGE)
		return -1;
	c = normalize (to) * dir;
	traceline (v.origin + '0 0 44', GK_LockPoint (e), TRUE, v);
	if (trace_fraction < 0.98 && trace_ent != GK_LockBody (e))
		return -1;
	return c;
};

// where a rocket leaves the launcher: the tube that is next to fire
vector(entity v) GK_RocketMuzzle =
{
	local vector o;

	o = v.origin + '0 0 52' - Veh_Fwd (v.angles_y) * 6;
	if (v.gk_ammo >= 3)
		return o + Veh_Lft (v.angles_y) * 9;
	if (v.gk_ammo >= 2)
		return o - Veh_Lft (v.angles_y) * 9;
	return o;
};

// which way an unguided rocket goes: along the kart (and the hill), or where the mouse looks while MOUSE1 is held
vector(entity p, entity v) GK_AimDir =
{
	local entity cam;
	local vector ang, from, pt, d;

	ang = '0 0 0';
	if (!v.gk_rkt_aim)
	{
		ang_y = Veh_NormYaw (v.angles_y - v.gk_spin_ang);
		if (!v.veh_air)
			ang_x = 0 - bound (-25, Veh_AngDelta (v.angles_x, 0), 25);
		makevectors (ang);
		return v_forward;
	}
	ang_x = p.veh_cam_pitch;
	ang_y = p.veh_cam_yaw;
	makevectors (ang);
	d = v_forward;
	cam = v.veh_cament;
	if (p.veh_camera != 0 && cam != world)
	{
		// the crosshair is the chase camera's: converge on what it looks at
		from = GK_RocketMuzzle (v);
		traceline (cam.origin, cam.origin + d * 4096, FALSE, v);
		pt = trace_endpos;
		if (vlen (pt - cam.origin) > max (80, p.veh_cam_dist + 24) && vlen (pt - from) > 24)
			d = normalize (pt - from);
	}
	return d;
};

// The launcher looks for a player near its line of fire all the time, not only while aiming: the brackets on him say the
// rocket will follow. Getting a lock takes a moment (GK_LOCK_T).
float	GK_LOCK_T		= 0.30;

void(entity p, entity v) GK_UpdateLock =
{
	local entity e, best;
	local vector from, dir, pt;
	local float c, bc;

	best = world;
	from = v.origin + '0 0 44';
	dir = GK_AimDir (p, v);
	if (GK_Lockable (p, v.gk_lock_ent) && GK_LockScore (v, v.gk_lock_ent, from, dir) > GK_LOCK_KEEP)
		best = v.gk_lock_ent;
	else if (time >= v.gk_lock_scan_t)
	{
		v.gk_lock_scan_t = time + 0.1;
		bc = GK_LOCK_CONE;
		e = bm_player_head;
		while (e)
		{
			if (GK_Lockable (p, e))
			{
				c = GK_LockScore (v, e, from, dir);
				if (c > bc)
				{
					best = e;
					bc = c;
				}
			}
			e = e.bm_player_next;
		}
	}
	if (best != v.gk_lock_ent)
	{
		v.gk_lock_ent = best;
		v.gk_lock_t = time;
		v.gk_rkt_armed = FALSE;
	}
	if (best != world && !v.gk_rkt_armed && time > v.gk_lock_t + GK_LOCK_T)
	{
		v.gk_rkt_armed = TRUE;			// locked
		if (p.ishuman == 1 && v.gk_ammo >= 1)
			FG_Snd (p, CHAN_AUTO, "vehsnd/rkt_lock.ogg", 0.8, 1);
	}
	if (p.ishuman != 1)
		return;
	if (best != world)
	{
		pt = GK_LockPoint (best);
		p.gk_st_lock = v.gk_rkt_armed ? 1 : 3;
	}
	else
	{
		if (time < v.gk_aim_st_t)
			return;
		v.gk_aim_st_t = time + 0.025;
		from = GK_RocketMuzzle (v);
		traceline (from, from + dir * 1600, FALSE, v);
		pt = trace_endpos;
		p.gk_st_lock = 2;				// only the crosshair: where the rocket goes
	}
	p.gk_st_tx = floor (pt_x);
	p.gk_st_ty = floor (pt_y);
	p.gk_st_tz = floor (pt_z);
};

void() GK_RocketSeek =
{
	local vector want, dir, pt;
	local entity body, oth;
	local float d;

	if (time >= self.gk_safe_t + 4.86)
	{
		remove (self);
		return;
	}
	self.nextthink = time + 0.03;
	if (time < self.skypad_steer_t)
		return;
	if (!GK_Lockable (self.gk_shooter, self.gk_seek))
		return;			// target gone: fly straight on
	body = GK_LockBody (self.gk_seek);
	pt = GK_LockPoint (self.gk_seek);
	d = vlen (pt - self.origin);
	// proximity fuse: a near miss still counts, or it would circle its target and plough into the road
	if (d < ((body == self.gk_seek) ? 56 : 90))
	{
		oth = other;
		other = body;
		GK_RocketTouch ();
		other = oth;
		return;
	}
	want = normalize (pt + body.velocity * min (0.4, d / GK_SEEK_SPEED) - self.origin);		// lead a moving target
	dir = normalize (self.velocity);
	dir = normalize (dir + (want - dir) * min (1, GK_SEEK_TURN * 0.03 * 1.5));
	self.velocity = dir * GK_SEEK_SPEED;
	self.angles = vectoangles (self.velocity);
};

void(entity p, entity v) GK_FireRocket =
{
	local entity missile;
	local vector launch_org, dir, bk;
	local float homing;

	dir = GK_AimDir (p, v);
	launch_org = GK_RocketMuzzle (v);
	homing = (v.gk_rkt_armed && GK_Lockable (p, v.gk_lock_ent));
	if (homing)
		dir = normalize (dir + normalize (GK_LockPoint (v.gk_lock_ent) - launch_org));		// half way round already
	traceline (v.origin + '0 0 44', launch_org, TRUE, v);
	if (trace_fraction < 1)
		launch_org = v.origin + '0 0 44';

	v.gk_ammo = max (0, v.gk_ammo - 1);
	if (v.gk_ammo_t < time)
		v.gk_ammo_t = time + GK_RKT_RELOAD;
	v.gk_rkt_cd = time + GK_RKT_GAP;

	sound7 (v, CHAN_WEAPON, "vehsnd/rkt_fire.ogg", 1, ATTN_NORM, 94 + random () * 14);
	// back blast, a nudge and a shake
	bk = v.origin - Veh_Fwd (v.angles_y) * 50 + '0 0 48';
	if (vf_fx_backfire > 0)
		pointparticles (vf_fx_backfire, bk, dir * -260, 2);
	if (vf_fx_backblast > 0)
		pointparticles (vf_fx_backblast, bk, dir * -320, 5);		// thrown well back: it must not hide the kart
	Veh_AddShake (p, 2.2, 0.14);
	v.veh_land_dip = 3.5;

	missile = spawn ();
	missile.cansplash = TRUE;
	// Own to the kart briefly so engine physics pass cleanly through the kart hull,
	// then GK_RocketThink / GK_RocketTouch switches .owner to the driver p for frag credit & self-collision.
	missile.owner = v;
	missile.gk_shooter = p;
	missile.gk_kart = v;
	missile.gk_safe_t = time + 0.14;
	missile.movetype = MOVETYPE_FLYMISSILE;
	missile.solid = SOLID_BBOX;
	missile.classname = "missile";
	missile.velocity = dir * (homing ? GK_SEEK_SPEED : GK_DUMB_SPEED);
	missile.angles = vectoangles (missile.velocity);
	missile.touch = GK_RocketTouch;
	missile.nextthink = time + 0.14;
	missile.think = GK_RocketThink;
	if (homing)
		missile.gk_seek = v.gk_lock_ent;
	setmodel (missile, "progs/missile.mdl");
	setsize (missile, VEC_ORIGIN, VEC_ORIGIN);
	setorigin (missile, launch_org);
};

// Horn honk: sets BEEP BEEP roadkill window and scatters nearby crowd / random street NPCs!
void(entity p, entity v) GK_Honk =
{
	local entity e;
	local float voiced;

	v.veh_horn_t = time + 0.55;
	v.gk_horn_t = time + 2.0;
	Veh_HornSound (v, 96 + random () * 8);

	voiced = 0;
	e = findradius (v.origin + '0 0 22', 420);
	while (e != world)
	{
		if (e.health > 0 && !bm_wasfreed (e))
		{
			if (e.classname == "npc_crowd" && !e.npc_dead)
			{
				if (e.cn_mood == 0)
				{
					e.cn_mood = 1;
					e.cn_enemy = p;
					e.cn_mood_end = time + 4.5;
					if (voiced < 2 && time >= e.cn_voice_t)
					{
						e.cn_voice_t = time + 2.0;
						sound (e, CHAN_VOICE, CN_FleeSound (e.cn_kind), 0.9, ATTN_NORM);
						voiced = voiced + 1;
					}
				}
			}
			else if (e.rnpc_kind > 0 && !e.npc_dead)
			{
				e.npc_state = 2;
				e.npc_phase_end = time + 3.0;
				e.angles_y = vectoyaw (e.origin - v.origin) + (random () - 0.5) * 35;
				if (voiced < 2 && time > e.npc_next_voice)
				{
					RandomNPC_PlayVoice (e, 2);
					e.npc_next_voice = time + 2.2;
					voiced = voiced + 1;
				}
			}
		}
		e = e.chain;
	}
};

// 360-degree Spin Bump (R / V / M3): knocks back nearby foes, shunts enemy karts, and deflects incoming projectiles
void(entity p, entity v) GK_TriggerSpinBump =
{
	local entity e, hits, nxt, driver;
	local vector dir, away, throw_vel, ppos;
	local float i, hits_n, defl_n, killed;

	if (v.gk_nitro < 18 || time < v.gk_spin_cd)
	{
		if (p.ishuman == 1)
			sound7 (v, CHAN_AUTO, "weapons/guncock.wav", 0.45, ATTN_NORM, 88);
		return;
	}

	v.gk_nitro = max (0, v.gk_nitro - 18);
	if (v.gk_nitro <= 0)
		v.gk_boosting = FALSE;
	v.gk_spin_cd = time + 1.60;
	v.gk_spin_t = time + 0.32;
	v.gk_boost_t = max (v.gk_boost_t, time + 0.35);
	v.gk_boost_pwr = max (v.gk_boost_pwr, 700);

	sound7 (v, CHAN_AUTO, "john_bird/swoop.wav", 0.88, ATTN_NORM, 136);
	sound7 (v, CHAN_BODY, "bikes/tire_bounce.wav", 0.80, ATTN_NORM, 125);
	sound7 (v, VD_SOUND_CH, "vehsnd/kart_skid.ogg", 0.9, ATTN_NORM, 112);
	Veh_AddShake (p, 2.5, 0.16);

	i = 0;
	while (i < 6)
	{
		ppos = v.origin + Veh_Fwd (i * 60) * 34 + '0 0 14';
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, ppos, Veh_Fwd (i * 60) * 140, 1);
		if (gk_fx_smoke > 0)
			pointparticles (gk_fx_smoke, ppos, Veh_Fwd (i * 60) * 90 + '0 0 24', 1);
		i = i + 1;
	}

	hits = world;
	defl_n = 0;
	e = findradius (v.origin + '0 0 22', 140);
	while (e != world)
	{
		if (e != v && e != p && !bm_wasfreed (e))
		{
			if ((e.classname == "missile" || e.classname == "grenade" || e.classname == "proximity_grenade" || e.classname == "mm_shot" || e.classname == "dookie" || e.classname == "minibanana" || e.classname == "bigbanana" || e.classname == "nail" || e.classname == "spike" || e.classname == "laser") && e.owner != p && e.owner != v && e.gk_shooter != p)
			{
				away = e.origin - (v.origin + '0 0 20');
				away_z = 0;
				dir = (vlen (away) > 1) ? normalize (away) : Veh_Fwd (v.angles_y);
				e.velocity = dir * max (850, vlen (e.velocity)) + '0 0 110';
				e.angles = vectoangles (e.velocity);
				e.owner = p;
				if (e.gk_seek != world)
					e.gk_seek = world;
				if (veh_fx_sparks > 0)
					pointparticles (veh_fx_sparks, e.origin, dir * 120, 2);
				defl_n = defl_n + 1;
			}
			else if (GK_IsLivingTarget (e) || GK_IsSmashableProp (e) || (e.veh_kind > 0 && e.veh_state != VEH_STATE_WRECK))
			{
				e.gk_ram_next = hits;
				hits = e;
			}
		}
		e = e.chain;
	}

	driver = GK_DamageAttacker (v);
	hits_n = 0;
	while (hits != world)
	{
		nxt = hits.gk_ram_next;
		hits.gk_ram_next = world;
		if (!bm_wasfreed (hits) && !bm_wasfreed (v) && v.veh_state != VEH_STATE_WRECK)
		{
			if (hits.classname == "player" && Veh_OnRoof (v, hits))
				Veh_RoofFling (v, '0 0 160');			// spun off the roof
			away = hits.origin - v.origin;
			away_z = 0;
			dir = (vlen (away) > 1) ? normalize (away) : Veh_Fwd (v.angles_y);
			if (hits.veh_kind > 0)
			{
				if (time >= hits.veh_hit_t)
				{
					hits.veh_hit_t = time + 0.35;
					hits.velocity = hits.velocity + dir * 480 + '0 0 90';
					if (veh_fx_sparks > 0)
						pointparticles (veh_fx_sparks, hits.origin + '0 0 20', dir * 140, 2);
					veh_runover = TRUE;
					T_Damage (hits, v, driver, 36);
					veh_runover = FALSE;
					hits_n = hits_n + 1;
				}
			}
			else if (GK_IsSmashableProp (hits))
			{
				GK_SmashProp (v, hits, 460);
			}
			else if (GK_IsLivingTarget (hits))
			{
				if (!(teamplay == 1 || CTF_ENABLED) || driver == world || hits.team <= 0 || hits.team != driver.team)
				{
					throw_vel = dir * 720 + '0 0 380';
					hits.veh_hit_t = time + 0.45;
					hits.flags = hits.flags - (hits.flags & FL_ONGROUND);
					hits.velocity = throw_vel;
					veh_runover = 2;
					T_Damage (hits, v, driver, 54);
					veh_runover = FALSE;
					killed = (bm_wasfreed (hits) || hits.health <= 0);
					if (!killed)
					{
						hits.flags = hits.flags - (hits.flags & FL_ONGROUND);
						hits.velocity = throw_vel;
						if (hits.classname == "player")
						{
							hits.gk_launch_until = time + 0.70;
							hits.gk_throw_slam_t = time + 1.30;
							hits.gk_thrown_by = (driver != world && driver.classname == "player") ? driver : world;
							if (hits.ishuman == 1)
								hits.disableclientprediction = 1;
							hits.punchangle = '14 0 14';
						}
					}
					v.gk_nitro = min (100, v.gk_nitro + (killed ? 25 : 15));
					hits_n = hits_n + 1;
				}
			}
		}
		hits = nxt;
	}

	if (defl_n > 0)
	{
		sound7 (v, CHAN_AUTO, "bikes/spoke_ping.wav", 0.9, ATTN_NORM, 148);
		if (p.ishuman == 1)
			centerprint (p, "^5SPIN DEFLECT!");
	}
	else if (hits_n > 0)
		sound7 (v, CHAN_BODY, "vehicles/tire_thud1.wav", 0.95, ATTN_NORM, 96);
};

float	GK_COCKPIT_TILT		= 32;		// degrees the cockpit view looks down, to show the wheel and hands
float	GK_COCKPIT_X		= -8;		// cockpit eye in kart space (driver head: x -9.5..0, z 34.5..45; shoulders z <= 38)
float	GK_COCKPIT_Z		= 40;

void(entity p, entity v, float dt) GK_DriveCamera =
{
	local entity cam;
	local vector fwd, pos, tgt, ang, vel_xy;
	local float yaw, pitch, d, spd, lead, cdist, cup, lock_view, drv_yaw;
	local float want_dist, spd_frac, vf_cam, look_fwd, tgt_yaw, vel_d, want_pitch, boosted;

	cam = v.veh_cament;
	drv_yaw = Veh_NormYaw (v.angles_y - v.gk_spin_ang);
	fwd = Veh_Fwd (drv_yaw);
	vel_xy = v.velocity;
	vel_xy_z = 0;
	spd = vlen (vel_xy);
	boosted = (v.gk_boosting || time < v.gk_boost_t);
	lock_view = (!v.gk_rkt_aim || v.gk_aim_enter);

	if (p.veh_camera == 0 && !v.veh_pad_spin)
	{
		// eye where the driver's eyes are (his head is hidden from him: GK_DriverCustomize), above the shoulders,
		// so the wheel and his hands are in front of you (playtest 1.76); the view tilts down (GK_COCKPIT_TILT)
		pos = v.origin + fwd * GK_COCKPIT_X + '0 0 1' * GK_COCKPIT_Z;
		if (v.gk_rkt_aim)
		{
			if (v.gk_aim_enter)
			{
				v.gk_aim_enter = FALSE;
				yaw = p.veh_cam_yaw;
				pitch = p.veh_cam_pitch;
			}
			else
			{
				yaw = Veh_NormYaw (p.v_angle_y);
				pitch = bound (-70, p.v_angle_x, 75);
				p.veh_cam_yaw = yaw;
				p.veh_cam_pitch = pitch;
			}
		}
		else
		{
			lead = 0 - v.veh_steer * 10 * bound (0, spd / 240, 1);
			p.veh_cam_look = p.veh_cam_look + (lead - p.veh_cam_look) * min (1, dt * 6);
			yaw = Veh_NormYaw (drv_yaw + p.veh_cam_look);
			pitch = GK_COCKPIT_TILT - v.angles_x;
			p.veh_cam_yaw = yaw;
			p.veh_cam_pitch = pitch;
		}
	}
	else
	{
		cdist = v.gk_para_on ? 235 : 136;
		cup = v.gk_para_on ? 64 : 48;
		spd_frac = bound (0, spd / GK_TOP_CRUISE, 1);
		want_dist = cdist + 30 * spd_frac;
		if (boosted)
			want_dist = want_dist + 36;
		if (p.veh_cam_dist < 80)
			p.veh_cam_dist = want_dist;
		p.veh_cam_dist = p.veh_cam_dist + (want_dist - p.veh_cam_dist) * min (1, dt * 6.0);

		if (v.gk_rkt_aim)
		{
			if (v.gk_aim_enter)
			{
				v.gk_aim_enter = FALSE;
				yaw = p.veh_cam_yaw;
				pitch = p.veh_cam_pitch;
			}
			else
			{
				yaw = Veh_NormYaw (p.v_angle_y);
				pitch = bound (-70, p.v_angle_x, 75);
				p.veh_cam_yaw = yaw;
				p.veh_cam_pitch = pitch;
			}
			tgt = v.origin + '0 0 1' * cup;
		}
		else
		{
			vf_cam = vel_xy * fwd;
			look_fwd = 14 + 18 * bound (0, vf_cam / GK_TOP_CRUISE, 1);
			tgt_yaw = drv_yaw;
			if (spd > 110 && vf_cam > 50)
			{
				vel_d = Veh_AngDelta (vectoyaw (vel_xy), drv_yaw);
				tgt_yaw = Veh_NormYaw (drv_yaw + bound (-22, vel_d * 0.45, 22));
			}
			d = Veh_AngDelta (tgt_yaw, p.veh_cam_yaw);
			p.veh_cam_yaw = Veh_NormYaw (p.veh_cam_yaw + d * min (1, dt * 7.2));
			yaw = p.veh_cam_yaw;

			want_pitch = 12 - (v.veh_pad_spin ? 0 : v.angles_x * 0.35);
			p.veh_cam_pitch = p.veh_cam_pitch + (want_pitch - p.veh_cam_pitch) * min (1, dt * 7.0);
			pitch = p.veh_cam_pitch;

			tgt = v.origin + fwd * look_fwd + '0 0 1' * cup;
		}
		traceline (v.origin + '0 0 24', tgt, 3, v);
		if (trace_fraction < 1)
			tgt = trace_endpos + trace_plane_normal * 6;

		ang = '0 0 0';
		ang_x = pitch;
		ang_y = yaw;
		makevectors (ang);
		pos = tgt - v_forward * p.veh_cam_dist;
		traceline (tgt, pos, 3, v);
		pos = trace_endpos;
		if (trace_fraction < 1)
			pos = pos + trace_plane_normal * 10;
		traceline (pos, pos + '0 0 10', 3, v);
		if (trace_fraction < 1)
			pos_z = trace_endpos_z - 10;
	}
	setorigin (cam, pos);
	cam.angles = '0 0 0';
	cam.angles_x = pitch;
	cam.angles_y = yaw;
	p.angles = '0 0 0';
	p.angles_x = pitch;
	p.angles_y = yaw;
	if (lock_view)
		p.fixangle = TRUE;
	Veh_ApplyCamShake (p, cam, v);
};

float(entity p, entity v, float dt) GK_DriveFrame =
{
	local float thr, brk, steer_in, spc, spc_edge, started;
	local float yaw0, yaw1, vf, vl, spd, acc, brake_a, turn_rate, yr, yr_in;
	local float ctop, k, launch, power, d, z, imp, vn, new_tier, mt_dur, mt_pwr, mt_nitro, grav;
	local float pitch_tgt, roll_tgt, hud_dirty, pass, old_solid, climbed, is_boosted;
	local float lat_grip, vf1, vl1, peeling, skidding, slip_mag, m1, slick;
	local float spin_btn, spin_edge, st_flags;
	local vector fwd, lft, fwd1, lft1, vel, vel_world, org0, org1, org2, n;
	local entity hit, restore1, restore2, restore3, restore4;
	local float rsol1, rsol2, rsol3, rsol4, rcnt, gone, is_living, is_prop, is_veh;

	if (v.gk_spin_ang != 0)
	{
		v.angles_y = Veh_NormYaw (v.angles_y - v.gk_spin_ang);
		v.gk_spin_ang = 0;
	}

	hud_dirty = FALSE;
	started = (time >= v.veh_start_t);
	thr = bound (0, p.movement_x / 160, 1);
	brk = bound (0, 0 - p.movement_x / 160, 1);
	steer_in = bound (-1, p.movement_y / 160, 1);		// + = D = right
	spc = (p.button2 != 0);
	spc_edge = (spc && !v.gk_hop_prev);
	v.gk_hop_prev = spc;
	spin_btn = (p.button3 != 0);
	spin_edge = (gk_spin_imp || (spin_btn && !v.gk_btn3_prev));
	v.gk_btn3_prev = spin_btn;
	gk_spin_imp = FALSE;

	if (!started)
	{
		thr = 0;
		brk = 0;
	}
	else if (spin_edge)
	{
		GK_TriggerSpinBump (p, v);
	}
	local float pedal_dir;		// for the stuck watch (veh_unstick.qc)
	pedal_dir = 0;
	if (thr > 0 && brk == 0)
		pedal_dir = 1;
	else if (brk > 0 && thr == 0)
		pedal_dir = -1;

	// Snappy arcade steering input easing
	if (steer_in == 0)
		v.veh_steer = Veh_Approach (v.veh_steer, 0, 18.0 * dt);
	else if (steer_in * v.veh_steer < 0)
		v.veh_steer = Veh_Approach (v.veh_steer, steer_in, 24.0 * dt);
	else
		v.veh_steer = Veh_Approach (v.veh_steer, steer_in, 15.0 * dt);

	yaw0 = v.angles_y;
	fwd = Veh_Fwd (yaw0);
	lft = Veh_Lft (yaw0);
	vel = v.velocity;
	vel_z = 0;
	vf = vel * fwd;
	vl = vel * lft;
	spd = vlen (vel);
	v.gk_speed = spd;

	if (GK_CheckPads (v, p))
	{
		// Pad just launched/pushed us this frame: re-read velocity & facing
		fwd = Veh_Fwd (v.angles_y);
		lft = Veh_Lft (v.angles_y);
		yaw0 = v.angles_y;
		vel = v.velocity;
		vel_z = 0;
		vf = vel * fwd;
		vl = vel * lft;
		spd = vlen (vel);
	}

	Veh_GroundSample (v, v.origin, yaw0);

	slick = Veh_Slick (v, v.veh_air, 22, v.veh_yawrate, spd);		// on Milky Gun milk
	power = 1;
	if (v.veh_state == VEH_STATE_FIRE)
		power = 0.85;
	if (time < v.veh_stun_t)
		power = power * 0.2;
	if (pointcontents (v.origin + '0 0 18') <= CONTENT_WATER)
	{
		power = power * 0.72;
		vf = vf * (1 - 1.2 * dt);
		vl = vl * (1 - 1.2 * dt);
	}

	// ---- SHIFT (+button4): Nitro Boost
	if (started && p.button4 && time >= v.veh_stun_t)
	{
		if (v.gk_boosting)
		{
			if (v.gk_nitro <= 0)
			{
				v.gk_boosting = FALSE;
				hud_dirty = TRUE;
			}
		}
		else if (v.gk_nitro >= 10)
		{
			v.gk_boosting = TRUE;
			hud_dirty = TRUE;
			if (!v.veh_air && vf > -40)
				vf = min (max (vf, 620), vf + 170);		// the kick in the back
			if (time >= v.gk_boost_snd_t)
			{
				v.gk_boost_snd_t = time + 1.1;
				sound7 (v, CHAN_AUTO, "vehsnd/nitro.ogg", 1, ATTN_NORM, 98 + random () * 8);
			}
		}
	}
	else
	{
		if (v.gk_boosting)
			hud_dirty = TRUE;
		v.gk_boosting = FALSE;
	}

	if (v.gk_boosting)
	{
		v.gk_nitro = max (0, v.gk_nitro - 32 * dt);
		if (v.gk_nitro <= 0)
		{
			v.gk_boosting = FALSE;
			hud_dirty = TRUE;
		}
		if (time >= v.gk_boost_snd_t)
		{
			v.gk_boost_snd_t = time + 1.1;
			sound7 (v, CHAN_AUTO, "vehsnd/nitro.ogg", 0.7, ATTN_NORM, 104 + random () * 8);
		}
	}
	else
	{
		v.gk_nitro = min (100, v.gk_nitro + ((autocvar_bm_kartmode > 0) ? 22 : 14) * dt);
		if (v.veh_air && v.gk_air_t > 0.60)
			v.gk_nitro = min (100, v.gk_nitro + 22 * dt);
	}

	if (v.gk_para_on)
	{
		local float crouch_now, crouch_edge;

		if (v.veh_pad_spin)
		{
			Veh_ResetPadStunt (v);			// the chute pulls it upright
			v.angles_x = 0;
			v.angles_z = 0;
		}

		crouch_now = (p.movement_z < -50);
		crouch_edge = (crouch_now && !p.para_crouch_prev);
		p.para_crouch_prev = crouch_now;
		if (v.gk_boosting)
			GK_BoostExhaust (v);
		if (Para_KartDriveStep (p, v, dt, thr, brk, steer_in, spc_edge, crouch_edge, (v.gk_boosting || time < v.gk_boost_t)))
			return TRUE;
		spc_edge = FALSE;
	}

	// ---- SPACE (+button2): Hop & Mario Kart 3-Tier Drift
	if (started && spc_edge && !v.veh_air && time >= v.gk_para_hop_guard)
	{
		v.veh_air = TRUE;
		v.veh_vz = 215;
		v.gk_air_t = 0;
		setorigin (v, v.origin + '0 0 3');
		sound7 (v, CHAN_BODY, "bikes/tire_bounce.wav", 0.82, ATTN_NORM, 138 + random () * 10);
		if (fabs (steer_in) > 0.15 && vf > 130)
			v.gk_drift_dir = (steer_in > 0) ? 1 : -1;
	}
	else if (started && spc && v.gk_drift_dir == 0 && fabs (steer_in) > 0.25 && vf > 140)
	{
		// Also allow locking drift as soon as steering starts while holding SPACE
		v.gk_drift_dir = (steer_in > 0) ? 1 : -1;
	}

	if (spc && v.gk_drift_dir != 0)
	{
		if (!v.veh_air && vf > 125)
		{
			// Steering into the drift charges Mini-Turbo 1.45x faster!
			k = 1.0;
			if (steer_in * v.gk_drift_dir > 0.2)
				k = 1.45;
			else if (steer_in * v.gk_drift_dir < -0.2)
				k = 0.65;
			if (autocvar_bm_kartmode > 0)
				k = k * 1.25;
			v.gk_drift_charge = v.gk_drift_charge + dt * k;

			new_tier = 0;
			if (v.gk_drift_charge >= 2.00)
				new_tier = 3;
			else if (v.gk_drift_charge >= 1.15)
				new_tier = 2;
			else if (v.gk_drift_charge >= 0.45)
				new_tier = 1;

			if (new_tier > v.gk_drift_tier)
			{
				v.gk_drift_tier = new_tier;
				hud_dirty = TRUE;
				sound7 (v, CHAN_AUTO, "bikes/spoke_ping.wav", 0.78, ATTN_NORM, 105 + new_tier * 22);
			}
			if (time >= v.gk_drift_fx_t)
			{
				v.gk_drift_fx_t = time + 0.08;		// one wheel per tick, 3x count (GK_DriftSparks)
				GK_DriftSparks (v, v.gk_drift_tier);
				if (time >= v.veh_skid_t)
				{
					v.veh_skid_t = time + 0.28;
					sound7 (v, VD_SOUND_CH, "vehsnd/kart_skid.ogg", 0.7, ATTN_NORM, 100 + v.gk_drift_tier * 7);
				}
			}
		}
		else if (vf <= 90)
		{
			v.gk_drift_dir = 0;
			v.gk_drift_charge = 0;
			v.gk_drift_tier = 0;
		}
	}
	else if (!spc && v.gk_drift_dir != 0)
	{
		// Released SPACE: trigger Mini-Turbo if charged!
		if (v.gk_drift_tier >= 1 && vf > 100)
		{
			if (v.gk_drift_tier == 1)
			{
				mt_dur = 0.75;
				mt_pwr = 690;
				mt_nitro = 20;
			}
			else if (v.gk_drift_tier == 2)
			{
				mt_dur = 1.25;
				mt_pwr = 750;
				mt_nitro = 38;
			}
			else
			{
				mt_dur = 1.85;
				mt_pwr = 820;
				mt_nitro = 60;
			}
			v.gk_boost_t = max (v.gk_boost_t, time + mt_dur);
			v.gk_boost_pwr = max (v.gk_boost_pwr, mt_pwr);
			v.gk_nitro = min (100, v.gk_nitro + mt_nitro);
			vf = max (vf, mt_pwr * 0.90);
			GK_BoostExhaust (v);
			sound7 (v, CHAN_AUTO, "vehsnd/nitro.ogg", 0.9, ATTN_NORM, 100 + v.gk_drift_tier * 8);
			if (v.gk_drift_tier >= 3)
				Veh_Backfire (v);
			hud_dirty = TRUE;
		}
		v.gk_drift_dir = 0;
		v.gk_drift_charge = 0;
		v.gk_drift_tier = 0;
	}

	// ---- the launcher reloads itself, one tube at a time
	if (v.gk_ammo < GK_RKT_RACK)
	{
		if (time >= v.gk_ammo_t)
		{
			if (v.gk_ammo_t > 0)
			{
				v.gk_ammo = v.gk_ammo + 1;
				sound7 (v, CHAN_AUTO, "vehsnd/rkt_load.ogg", 0.8, ATTN_NORM, 96 + v.gk_ammo * 5);
			}
			v.gk_ammo_t = time + GK_RKT_RELOAD * ((autocvar_bm_kartmode > 0) ? 0.75 : 1);
		}
	}
	else
		v.gk_ammo_t = 0;

	// ---- weapon keys: horn
	if (gk_horn_imp && started && time >= v.veh_horn_t)
		GK_Honk (p, v);
	gk_horn_imp = FALSE;

	GK_UpdateLock (p, v);

	// ---- MOUSE1: click = rocket. Keep it down = look round with the mouse, let go = the next rocket goes there
	m1 = (started && p.button0 != 0);
	if (v.gk_m1_hold_t < 0)
	{
		// Entered the kart while M1 was already held: ignore until released once
		if (!m1)
			v.gk_m1_hold_t = 0;
		v.gk_m1_prev = FALSE;
	}
	else if (m1)
	{
		if (!v.gk_m1_prev)
		{
			v.gk_m1_hold_t = 0;
			v.gk_rkt_aim = FALSE;
			v.gk_aim_enter = FALSE;
			if (v.gk_ammo >= 1 && time >= v.gk_rkt_cd)
				GK_FireRocket (p, v);
			else if (v.gk_ammo < 1)
				sound7 (v, CHAN_AUTO, "weapons/guncock.wav", 0.6, ATTN_NORM, 92);
		}
		else
		{
			v.gk_m1_hold_t = v.gk_m1_hold_t + dt;
			if (!v.gk_rkt_aim && v.gk_m1_hold_t >= GK_RKT_AIM_T)
			{
				v.gk_rkt_aim = TRUE;
				v.gk_aim_enter = TRUE;
			}
		}
		v.gk_m1_prev = TRUE;
	}
	else if (v.gk_m1_prev)
	{
		if (v.gk_rkt_aim)
		{
			if (v.gk_ammo >= 1 && time >= v.gk_rkt_cd)
				GK_FireRocket (p, v);
			else
				sound7 (v, CHAN_AUTO, "weapons/guncock.wav", 0.6, ATTN_NORM, 92);
		}
		v.gk_m1_hold_t = 0;
		v.gk_rkt_aim = FALSE;
		v.gk_aim_enter = FALSE;
		v.gk_m1_prev = FALSE;
	}

	if (p.ishuman == 1)
	{
		// 1 + rockets loaded, + 8 while aiming with the mouse; and how far the next one is
		p.gk_st_mode = 1 + v.gk_ammo + (v.gk_rkt_aim ? 8 : 0);
		if (v.gk_ammo >= GK_RKT_RACK || v.gk_ammo_t <= 0)
			p.gk_st_prog = 100;
		else
			p.gk_st_prog = floor (bound (0, 1 - (v.gk_ammo_t - time) / GK_RKT_RELOAD, 1) * 20) * 5;
		p.gk_st_nitro = floor (bound (0, v.gk_nitro, 100) + 0.5);
	}

	is_boosted = (v.gk_boosting || time < v.gk_boost_t);
	ctop = GK_TOP_CRUISE;
	if (v.gk_boosting)
		ctop = max (ctop, GK_TOP_NITRO);
	if (time < v.gk_boost_t)
		ctop = max (ctop, v.gk_boost_pwr);
	ctop = ctop * power;

	// ---- Acceleration & Braking
	acc = 0;
	brake_a = 0;
	if (v.gk_boosting && started)
	{
		// Shift nitro drives hard on ground and adds gentle forward thrust in mid-air
		if (v.veh_air)
		{
			if (vf < ctop)
				vf = min (ctop, vf + 300 * dt);
		}
		else
		{
			k = bound (0, vf / ctop, 1);
			acc = GK_ACCEL * 2.2 * power * (1 - pow (k, 2.6));
		}
	}
	else if (time < v.gk_boost_t && !v.veh_air)
	{
		k = bound (0, vf / ctop, 1);
		acc = GK_ACCEL * 2.0 * power * (1 - pow (k, 2.4));
	}
	else if (!v.veh_air)
	{
		if (thr > 0 && brk > 0)
		{
			if (spd > 16)
				brake_a = GK_BRAKE;
		}
		else if (thr > 0)
		{
			if (vf < -16)
				brake_a = GK_BRAKE * thr;
			else
			{
				k = bound (0, vf / ctop, 1);
				launch = 1 + 0.65 * (1 - min (1, spd / 210));
				acc = thr * GK_ACCEL * launch * power * (1 - pow (k, 2.2));
			}
		}
		else if (brk > 0)
		{
			if (vf > 16)
				brake_a = GK_BRAKE * brk;
			else
			{
				k = bound (0, 0 - vf / GK_REV_TOP, 1);
				acc = 0 - brk * GK_REV_ACCEL * power * (1 - pow (k, 1.5));
			}
		}
		else
			brake_a = GK_COAST + spd * 0.14;
	}

	// Stationary SPACE acts as crisp handbrake
	if (spc && v.gk_drift_dir == 0 && !v.veh_air && thr == 0)
		brake_a = brake_a + 420;

	if (slick)
	{
		acc = acc * 0.5;
		brake_a = brake_a * 0.18;
	}
	else if (time < v.veh_stun_t)
		brake_a = brake_a * 0.18;			// let the rebound roll back before he drives on
	if (!v.veh_air)
	{
		vf = vf + acc * dt;
		if (brake_a > 0)
		{
			if (vf > 0)
				vf = max (0, vf - brake_a * dt);
			else
				vf = min (0, vf + brake_a * dt);
		}
		vf = vf - 260 * vd_slope_f * dt;
		vl = vl - 260 * vd_slope_l * dt;
	}

	// ---- Snappy Arcade Steering + Natural High-Speed Oversteer & Skid
	turn_rate = GK_TURN_MAX - (GK_TURN_MAX - GK_TURN_HI) * bound (0, spd / GK_TOP_CRUISE, 1);
	if (v.veh_air)
	{
		// Gentle air steering so player can line up landings
		yr = 0 - v.veh_steer * 65;
	}
	else if (v.gk_drift_dir != 0)
	{
		// Drifting: base curve in drift_dir; steer into drift tightens, counter-steer widens
		yr_in = 0 - v.gk_drift_dir * 108;
		if (v.veh_steer * v.gk_drift_dir > 0)
			yr_in = yr_in - v.veh_steer * 68;
		else
			yr_in = yr_in - v.veh_steer * 56;
		yr = yr_in;
	}
	else if (fabs (vf) < 18)
	{
		yr = 0;
	}
	else if (vf < 0)
	{
		yr = v.veh_steer * (turn_rate * 0.72) * bound (0, fabs (vf) / 100, 1);
	}
	else
	{
		yr = 0 - v.veh_steer * turn_rate * bound (0, vf / 90, 1);
	}
	k = 14;
	if (slick && spd > 60)
	{
		yr = yr * 0.5 + v.veh_slick_dir * bound (60, spd * 0.55, 330);		// round and round it goes
		k = 4;
	}
	else if (v.veh_air)
		k = 5;
	else if (time < v.veh_peel_t)
		yr = v.veh_peel_dir * max (150, yr * v.veh_peel_dir);				// nose against a wall: swing along it
	else if (time < v.veh_stun_t)
		k = 2.5;
	v.veh_yawrate = v.veh_yawrate + (yr - v.veh_yawrate) * min (1, dt * k);
	yaw1 = Veh_NormYaw (yaw0 + v.veh_yawrate * dt);

	// Reconstruct world XY velocity before heading step, then resolve tire slip against new heading!
	vel_world = fwd * vf + lft * vl;
	fwd1 = Veh_Fwd (yaw1);
	lft1 = Veh_Lft (yaw1);
	if (!v.veh_air)
	{
		vf1 = vel_world * fwd1;
		vl1 = vel_world * lft1;
		if (v.gk_drift_dir != 0)
		{
			// Locked SPACE powerslide: pronounced tail-out angle without losing forward drive
			k = min (170, 40 + spd * 0.24) * v.gk_drift_dir;
			vl1 = Veh_Approach (vl1, k, (slick ? 160 : 1050) * dt);
		}
		else
		{
			// Natural high-speed skidding & trail-brake slides!
			lat_grip = 2100;
			if (brk > 0.15 && fabs (v.veh_steer) > 0.22 && spd > 140)
			{
				// Slamming brake + steer kicks the rear end out into a fast slide
				lat_grip = 330;
			}
			else if (spd > 320 && fabs (v.veh_steer) > 0.38)
			{
				// Going really fast into a corner naturally breaks rear traction!
				lat_grip = bound (380, 1900 - (spd - 320) * 3.4 * fabs (v.veh_steer), 1900);
				if (is_boosted)
					lat_grip = lat_grip * 0.8;
			}
			if (slick)
				lat_grip = 90;
			vl1 = Veh_Approach (vl1, 0, lat_grip * dt);
		}
		vel = fwd1 * vf1 + lft1 * vl1;
	}
	else
	{
		vl1 = vl;
		vel = vel_world;
	}

	// ---- Peel-Outs & High-Speed Tire Smoke / Squeal
	peeling = (!v.veh_air && ((thr > 0.65 && fabs (vf) < 210) || (thr > 0.35 && brk > 0.35) || (is_boosted && spd < 660)));
	skidding = (!v.veh_air && (fabs (vl1) > 60 || slick || (brk > 0.25 && spd > 190 && fabs (v.veh_steer) > 0.28)));
	if ((peeling || skidding) && v.gk_drift_dir == 0)
	{
		slip_mag = fabs (vl1);
		if (peeling && slip_mag < 170)
			slip_mag = 170;
		GK_PeelAndSkidFX (v, slip_mag, skidding);
	}

	// ---- Swept Move + Living Launch + Curb Climb + Elastic Wall Bounce + Depenetration
	org0 = v.origin;
	org1 = org0;
	org1_x = org0_x + vel_x * dt;
	org1_y = org0_y + vel_y * dt;

	rcnt = 0;
	gone = FALSE;
	restore1 = world;
	restore2 = world;
	restore3 = world;
	restore4 = world;
	rsol1 = rsol2 = rsol3 = rsol4 = SOLID_NOT;
	pass = 0;
	while (pass < 4)
	{
		if (GK_Sweep (v, org0, yaw0, org1, yaw1, 22))
			break;

		// Living target or breakable street/room prop: plow cleanly through at 98% speed (only when actually launched/smashed!)
		is_living = GK_IsLivingTarget (vd_hitent);
		is_prop = (!is_living && GK_IsSmashableProp (vd_hitent));
		if (is_living || is_prop)
		{
			local float plowed;
			hit = vd_hitent;
			old_solid = hit.solid;
			if (is_living)
				plowed = GK_RamLiving (v, hit, spd);
			else
				plowed = GK_SmashProp (v, hit, spd);
			// the ram's frag may have released the driver (match end / intermission): stop driving him
			if (p.veh_van != v || bm_wasfreed (v))
			{
				gone = TRUE;
				break;
			}
			if (plowed)
			{
				if (time >= v.veh_wall_t)
					vel = vel * 0.95;
				v.veh_wall_t = time + 0.1;
				org1 = org0;
				org1_x = org0_x + vel_x * dt;
				org1_y = org0_y + vel_y * dt;
				hit.solid = SOLID_NOT;
				// one restore slot per pass (4), so no rammed body is left SOLID_NOT for good
				if (rcnt == 0) { restore1 = hit; rsol1 = old_solid; }
				else if (rcnt == 1) { restore2 = hit; rsol2 = old_solid; }
				else if (rcnt == 2) { restore3 = hit; rsol3 = old_solid; }
				else { restore4 = hit; rsol4 = old_solid; }
				rcnt = rcnt + 1;
				pass = pass + 1;
				continue;
			}
		}

		// Try curb-step / low-pipe / BSP ramp climbing (+24u step-up) on world and SOLID_BSP geometry, preserving hit globals on failure!
		climbed = FALSE;
		if (vd_hitent == world || vd_hitent.solid == SOLID_BSP)
		{
			local vector saved_norm, saved_pos;
			local entity saved_ent;
			saved_norm = vd_hitnorm;
			saved_pos = vd_hitpos;
			saved_ent = vd_hitent;
			if (GK_Sweep (v, org0, yaw0, org1, yaw1, 36))
			{
				Veh_GroundSample (v, org1, yaw1);
				if (vd_found && vd_gh <= org0_z + 24 && vd_gh >= org0_z - 12)
					climbed = TRUE;
			}
			if (!climbed)
			{
				vd_hitnorm = saved_norm;
				vd_hitpos = saved_pos;
				vd_hitent = saved_ent;
			}
		}
		if (climbed)
			break;

		// Arcade ledge hop (veh_unstick.qc): a wall low enough bounces the kart up and over it; hold while rising
		if (Veh_HopCheck (v, org0, yaw0, org1, yaw1, vel, 1))
		{
			org1_x = org0_x;
			org1_y = org0_y;
			yaw1 = yaw0;
			break;
		}

		// Non-living obstacle (wall, object, vehicle/kart): corner slip-around / smooth wall slide / head-on bounce
		n = vd_hitnorm;
		vn = vel * n;
		is_veh = (vd_hitent != world && (vd_hitent.veh_kind > 0 || vd_hitent.classname == "veh_van_clip"));
		if (vn < 0)
		{
			imp = 0 - vn;
			if (is_veh)
			{
				GK_RamVehicle (v, vd_hitent, imp);
				if (p.veh_van != v || bm_wasfreed (v))
				{
					gone = TRUE;
					break;
				}
			}

			// Narrow pole/pipe/corner snag: slip subtly sideways around it without jerking heading or camera
			if (!is_veh && fabs (vn) >= max (100, spd * 0.85) && GK_TryCornerSlip (v, org0, yaw0, org1, yaw1, lft, vd_hitpos))
			{
				org1 = gk_slip_pos;
				if (time >= v.veh_wall_t)
					vel = vel * 0.85;
				v.veh_wall_t = time + 0.15;
				break;
			}

			vel = Veh_WallHit (v, vel, n, 0.52);
			if (vf_headon)
			{
				// square into it: rebound with the tail stepping out, boost gone
				Veh_CrashSound (v, imp, vd_hitpos);
				Veh_AddShake (p, bound (1.5, imp / 110, 6.5), bound (0.14, imp / 900, 0.36));
				if (veh_fx_sparks > 0)
					pointparticles (veh_fx_sparks, vd_hitpos, n * 60, 2);
				if (imp > 420)
					Veh_RoofFling (v, vel);
				v.gk_boosting = FALSE;
				v.gk_boost_t = 0;
				v.gk_drift_dir = 0;
				v.gk_drift_charge = 0;
				v.gk_drift_tier = 0;
				Veh_WallPeel (v, n, yaw0, v.veh_steer, (vf < 0));
				v.veh_peel_t = 0;
				v.veh_yawrate = v.veh_peel_dir * min (190, imp * 0.34);
				v.veh_land_dip = 0 - min (10, imp * 0.02);
			}
			else
			{
				if (vf_fresh && imp > 110)
					Veh_CrashSound (v, imp, vd_hitpos);
				if (pedal_dir != 0)
					Veh_WallPeel (v, n, yaw0, v.veh_steer, (pedal_dir < 0));
			}
		}

		org2 = org0;
		org2_x = org0_x + vel_x * dt;
		org2_y = org0_y + vel_y * dt;
		if (GK_Sweep (v, org0, yaw0, org2, yaw1, 22))
			org1 = org2;
		else
		{
			// wedged in a corner: ease off the wall, turn if the body can
			org2 = org0 + n * min (3, 90 * dt);
			if (GK_Sweep (v, org0, yaw0, org2, yaw1, 22))
				org1 = org2;
			else if (GK_Sweep (v, org0, yaw0, org2, yaw0, 22))
			{
				org1 = org2;
				yaw1 = yaw0;
			}
			else if (yaw1 != yaw0 && GK_Sweep (v, org0, yaw0, org0, yaw1, 22))
				org1 = org0;
			else
			{
				org1 = org0;
				yaw1 = yaw0;
				v.veh_yawrate = v.veh_yawrate * max (0, 1 - 6 * dt);
			}
			vel = vel * max (0, 1 - 5 * dt);
		}
		break;
	}

	if (gone)
	{
		// driver was let go during the ram: put back the bodies we made SOLID_NOT and leave the kart alone
		if (restore1 != world && !bm_wasfreed (restore1) && restore1.health > 0 && restore1.takedamage != DAMAGE_NO) restore1.solid = rsol1;
		if (restore2 != world && !bm_wasfreed (restore2) && restore2.health > 0 && restore2.takedamage != DAMAGE_NO) restore2.solid = rsol2;
		if (restore3 != world && !bm_wasfreed (restore3) && restore3.health > 0 && restore3.takedamage != DAMAGE_NO) restore3.solid = rsol3;
		if (restore4 != world && !bm_wasfreed (restore4) && restore4.health > 0 && restore4.takedamage != DAMAGE_NO) restore4.solid = rsol4;
		return TRUE;
	}

	// ---- Vertical Ground Follow, Airtime & Landing Boost
	Veh_GroundSample (v, org1, yaw1);
	z = org1_z;
	if (v.veh_air)
	{
		grav = cvar ("sv_gravity");
		if (grav <= 10)
			grav = GK_GRAVITY;
		v.gk_air_t = v.gk_air_t + dt;
		v.veh_vz = v.veh_vz - grav * dt;
		// Ceiling guard so high SkyPad / jump-pad launches never embed into arches
		if (v.veh_vz > 0)
		{
			tracebox (org1 + '0 0 8', '-24 -24 0', '24 24 34', org1 + '0 0 1' * (8 + v.veh_vz * dt + 4), TRUE, v);
			if (trace_fraction < 1 && trace_plane_normal_z < -0.5)
				v.veh_vz = 0;
		}
		z = z + v.veh_vz * dt;
		if (vd_found && v.veh_vz <= 0 && z <= vd_gh + 2)
		{
			imp = 0 - v.veh_vz;
			z = vd_gh;
			v.veh_vz = Veh_Touchdown (v, imp, 0, 22);
			v.veh_air = (v.veh_vz > 0);				// a hard one bounces
			if (v.veh_pad_spin)
			{
				Veh_ResetPadStunt (v);
				v.angles_x = Veh_AngDelta (v.angles_x, 0) * 0.35;
				v.angles_z = Veh_AngDelta (v.angles_z, 0) * 0.35;
			}
			v.veh_padflight = FALSE;
			if (v.gk_air_t >= 0.68)
			{
				// Landing boost on touchdown from real airtime (ramps/drops/jump pads)!
				v.gk_boost_t = max (v.gk_boost_t, time + 0.85);
				v.gk_boost_pwr = max (v.gk_boost_pwr, 760);
				v.gk_nitro = min (100, v.gk_nitro + 20);
				vel = vel + Veh_Fwd (yaw1) * 110;
				GK_BoostExhaust (v);
				sound7 (v, CHAN_BODY, "vehsnd/land_kart.ogg", 1, ATTN_NORM, 94 + random () * 12);
				hud_dirty = TRUE;
			}
			v.gk_air_t = 0;
			v.veh_land_dip = 0 - min (6, imp * 0.014);
		}
	}
	else if (!vd_found)
	{
		v.veh_air = TRUE;
		v.gk_air_t = 0;
	}
	else
	{
		d = vd_gh - z;
		if (d < -14)
		{
			v.veh_air = TRUE;
			v.gk_air_t = 0;
		}
		else
		{
			if (d > 0.5)
				z = z + d * min (1, dt * 28);
			else
				z = vd_gh;
			v.veh_vz = bound (-280, v.veh_vz * 0.5 + ((z - org1_z) / dt) * 0.5, 420);
		}
	}
	org1_z = z;

	// ---- Pitch & Roll Attitude (smooth mid-air pitch stabilization + snappy drift/turn lean)
	v.veh_land_dip = Veh_Approach (v.veh_land_dip, 0, dt * 20);
	if (v.veh_air && v.veh_pad_spin)
	{
		Veh_TumbleStep (v, dt);
		Veh_FlightHonk (v);
	}
	else if (v.veh_air)
	{
		pitch_tgt = bound (-26, v.veh_vz * 0.03, 26);
		v.angles_x = v.angles_x + (pitch_tgt - v.angles_x) * min (1, dt * 5.0);
		v.angles_z = v.angles_z + (0 - v.angles_z) * min (1, dt * 5.0);
	}
	else if (vd_found)
	{
		pitch_tgt = vd_pitch + (is_boosted ? 4.0 : 2.0 * thr) + v.veh_land_dip;
		v.angles_x = v.angles_x + (pitch_tgt - v.angles_x) * min (1, dt * 12);
		roll_tgt = bound (-12, v.veh_yawrate * bound (0, spd / 300, 1) * 0.07 + vd_slope_l * 28, 12);
		v.angles_z = v.angles_z + (roll_tgt - v.angles_z) * min (1, dt * 12);
	}

	v.angles_y = yaw1;
	v.velocity = vel;
	if (v.veh_air)
		v.velocity_z = v.veh_vz;
	setorigin (v, org1);
	GK_Depenetrate (v);
	// Restore solids on launched living entities / un-broken props after depenetration
	if (restore1 != world && !bm_wasfreed (restore1) && restore1.health > 0 && restore1.takedamage != DAMAGE_NO) restore1.solid = rsol1;
	if (restore2 != world && !bm_wasfreed (restore2) && restore2.health > 0 && restore2.takedamage != DAMAGE_NO) restore2.solid = rsol2;
	if (restore3 != world && !bm_wasfreed (restore3) && restore3.health > 0 && restore3.takedamage != DAMAGE_NO) restore3.solid = rsol3;
	if (restore4 != world && !bm_wasfreed (restore4) && restore4.health > 0 && restore4.takedamage != DAMAGE_NO) restore4.solid = rsol4;
	Veh_DriveBounds (v);
	Veh_RoofRide (v, org0, yaw0);
	GK_CheckOverlapRam (v, p, spd);
	if (p.veh_van != v || bm_wasfreed (v))
		return TRUE;
	Veh_StuckWatch (v, p, pedal_dir);

	// Out of the world: setorigin movement never touches trigger_hurt/teleporters, so a kart that drops below the map
	// or into sky would fall forever and a map kart would never respawn. Blow it up the deferred way (on its own think).
	if (v.veh_chain_t == 0 && ((world.maxs_z > world.mins_z && v.origin_z < world.mins_z - 64) || pointcontents (v.origin + '0 0 8') == CONTENT_SKY || pointcontents (v.origin - '0 0 4') == CONTENT_SKY))
	{
		v.health = 1;
		v.takedamage = DAMAGE_NO;
		v.veh_chain_t = time;
		v.think = Veh_Think;
		v.nextthink = time;
	}

	// ---- Engine Revs, Boost Exhaust & Animation Frame Sync
	spd = vlen (vel);
	v.gk_speed = spd;
	v.veh_rpm = bound (0.14, 0.16 + 0.84 * (spd / GK_TOP_CRUISE), 1.0);
	if (is_boosted)
		v.veh_rpm = 1.0;
	if (started)
		Veh_EngineSound (v, max (thr, is_boosted));

	if (is_boosted && time >= v.veh_fx_boost_t)
	{
		v.veh_fx_boost_t = time + 0.05;		// one pipe per tick, 3x count (GK_BoostExhaust)
		GK_BoostExhaust (v);
	}

	// Keep MD3 super-boost / drive frames locked responsively every client frame while preserving wheel phase
	if (is_boosted && (v.frame < 28 || v.frame > 43))
	{
		if (v.frame >= 12 && v.frame <= 27)
			v.veh_anim = floor ((v.frame - 12) * 0.5);
		else
			v.veh_anim = 0;
		v.frame = 28 + v.veh_anim;
	}
	else if (!is_boosted && spd > 35 && (v.frame < 12 || v.frame > 27))
	{
		if (v.frame >= 28 && v.frame <= 43)
		{
			local float kf;
			kf = (v.frame - 28) * 2;
			v.veh_anim = kf - 16 * floor (kf / 16);
		}
		else
			v.veh_anim = 0;
		v.frame = 12 + v.veh_anim;
	}

	// ---- Nitro / Drift HUD: one-time controls toast on entry; 60fps telemetry via clientstats
	if (time >= v.gk_hud_t || v.gk_hud_t == 0)
		GK_UpdateHUD (p, v, (v.gk_hud_t == 0) || hud_dirty);

	if (time < v.gk_spin_t)
	{
		v.gk_spin_ang = Veh_NormYaw (360 * (1 - (v.gk_spin_t - time) / 0.32));
		v.angles_y = Veh_NormYaw (yaw1 + v.gk_spin_ang);
	}
	else
	{
		v.gk_spin_ang = 0;
	}

	if (p.ishuman == 1)
	{
		if (time > v.gk_combo_t)
			v.gk_combo_n = 0;
		p.gk_st_speed = floor (spd + 0.5);
		p.gk_st_nitro = floor (bound (0, v.gk_nitro, 100) + 0.5);
		if (time >= v.gk_spin_cd)
			p.gk_st_spin = 100;
		else
			p.gk_st_spin = floor (bound (0, (1 - (v.gk_spin_cd - time) / 1.60) * 100, 100) + 0.5);
		p.gk_st_combo = bound (0, v.gk_combo_n, 99);
		st_flags = 1;
		if (is_boosted)
			st_flags = st_flags | 2;
		if (v.veh_air)
			st_flags = st_flags | 4;
		if (time >= v.gk_spin_cd && v.gk_nitro >= 18)
			st_flags = st_flags | 8;
		if (time < v.gk_shield_t)
			st_flags = st_flags | 16;
		if (autocvar_bm_kartmode > 0)
			st_flags = st_flags | 32;
		if (v.gk_drift_tier == 1)
			st_flags = st_flags | 64;
		else if (v.gk_drift_tier == 2)
			st_flags = st_flags | 128;
		else if (v.gk_drift_tier >= 3)
			st_flags = st_flags | 192;
		if (v.gk_combo_n == 2)
			st_flags = st_flags | 256;
		else if (v.gk_combo_n >= 3)
			st_flags = st_flags | 512;
		p.gk_st_flags = st_flags;
	}

	// ---- Seat Driver & Update Mario Kart Chase Camera
	setorigin (p, v.origin - Veh_Fwd (yaw1) * 9 + '0 0 18');
	GK_SyncDriverEnt (v);
	GK_DriveCamera (p, v, dt);
	return TRUE;
};

// ---------------------------------------------------------------- sv_cheats Test Impulses (136..138)

void() GK_SpawnAndEnter =
{
	local entity v;
	local vector fwd;
	local float k;

	if (self.veh_van != world || self.veh_ride != world || self.fd_head != world || self.jb_vehicle != world || self.rr_vehicle != world || self.mmt_tank != world || self.health <= 0)
		return;
	k = floor (cvar ("gokart_variant"));
	if (k < 1 || k > 6)
	{
		gokart_spawn_cycle = gokart_spawn_cycle + 1;
		if (gokart_spawn_cycle > 6)
			gokart_spawn_cycle = 1;
		k = gokart_spawn_cycle;
	}
	fwd = Veh_Fwd (self.v_angle_y);
	v = Veh_SpawnDynamic (VEH_GOKART_1 + k - 1, self.origin + fwd * 120 + '0 0 8', self.v_angle_y);
	Veh_Enter (self, v);
};

void() GK_SpawnNext =
{
	local vector fwd;
	local float k;

	gokart_spawn_cycle = gokart_spawn_cycle + 1;
	if (gokart_spawn_cycle > 6)
		gokart_spawn_cycle = 1;
	k = gokart_spawn_cycle;
	fwd = Veh_Fwd (self.v_angle_y);
	Veh_SpawnDynamic (VEH_GOKART_1 + k - 1, self.origin + fwd * 140 + '0 0 8', Veh_NormYaw (self.v_angle_y + 90));
	sprint (self, strcat ("Spawned ", Veh_DisplayName (VEH_GOKART_1 + k - 1), "\n"));
};

void() GK_SpawnAll6 =
{
	local vector fwd, rgt, base;
	local float i, row, col;

	makevectors ('0 1 0' * self.v_angle_y);
	fwd = v_forward;
	rgt = v_right;
	base = self.origin + fwd * 220 + '0 0 16';
	i = 0;
	while (i < 6)
	{
		row = floor (i / 3);
		col = i - row * 3 - 1;
		Veh_SpawnDynamic (VEH_GOKART_1 + i, base + fwd * (row * 145) + rgt * (col * 125), self.v_angle_y + 180);
		i = i + 1;
	}
	sprint (self, "Spawned all 6 Go-Karts!\n");
};
