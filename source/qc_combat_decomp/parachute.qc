#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
SKY-PARACHUTE SPAWN SYSTEM (parachute.qc)

Spawns players & bots high in the sky over Bakersfield Downtown holding a
ram-air parachute (on foot, inside a Go-Kart, LAN Van, or Mega Man Tank)
in 3rd-person view, with Fortnite-style cut/skydive/re-deploy controls,
strafe carve speed buildup, and seamless touchdown.
================
*/

float	para_pick_yaw;
float	para_out_state;
float	para_out_open_t;
float	para_out_wind_t;
float	para_out_pitch;
float	para_out_roll;
vector	para_out_wish;

void() Para_Precache =
{
	if (para_precached)
		return;
	para_precached = TRUE;

	precache_model ("progs/parachute.md3");
	precache_model ("progs/parachute_kart.md3");
	precache_model ("progs/para_ranger.md3");
	precache_model ("progs/spike.mdl");

	precache_sound ("parachute/open.wav");
	precache_sound ("parachute/cut.wav");
	precache_sound ("parachute/wind.wav");
	precache_sound ("misc/null.wav");

	if (Para_IsDowntown ())
	{
		Veh_PrecacheKind (VEH_VAN);
		MMTank_Precache ();
	}

	para_fx_smoke = particleeffectnum ("veh_smoke");
};

float() Para_IsDowntown =
{
	return (mapname == "bakersfielddowntown" || world.model == "maps/bakersfielddowntown.bsp");
};

float(entity p) Para_Active =
{
	return (p != world && p.para_on);
};

float(float a, float b) Para_AngDelta =
{
	local float d;

	d = b - a;
	while (d > 180)
		d = d - 360;
	while (d < -180)
		d = d + 360;
	return d;
};

float(float a) Para_NormYaw =
{
	while (a >= 360)
		a = a - 360;
	while (a < 0)
		a = a + 360;
	return a;
};

// Shared canopy animation frame picker for on-foot & all vehicle parachutes
float(float state, float open_t, float flaring) Para_CanopyFrame =
{
	local float elapsed;

	if (state == PARA_DIVE)
		return 32;
	elapsed = time - open_t;
	if (elapsed >= 0 && elapsed < 0.34)
		return bound (0, floor ((elapsed / 0.34) * 8), 7);
	if (flaring)
		return 24 + (floor (time * 12) & 7);
	return 8 + (floor (time * 12) & 15);
};

// Active combat centroid so sky-drops glide cleanly toward the action
vector(entity p, entity ground_spot) Para_CombatTarget =
{
	local entity e;
	local vector cen;
	local float n;

	cen = '0 0 0';
	n = 0;
	e = bm_player_head;
	while (e != world)
	{
		if (e != p && e.health > 0 && !e.deadflag)
		{
			cen = cen + e.origin;
			n = n + 1;
		}
		e = e.bm_player_next;
	}
	if (n > 0)
		return cen * (1 / n);
	if (ground_spot != world)
		return ground_spot.origin;
	return '-5800 -600 100';
};

// Verify (x, y, z) has open headroom for the canopy and >= 1,300u of clear sky drop below
// size_mode: 0 = foot, 1 = kart, 2 = van / mega tank
float(vector org, float size_mode) Para_SkySpotValid =
{
	local vector mins, maxs, up_end, dn_end;
	local float top_need;

	if (pointcontents (org) != CONTENT_EMPTY)
		return FALSE;
	if (size_mode >= 2)
	{
		mins = '-96 -96 -14';
		maxs = '96 96 240';
		top_need = 250;
	}
	else if (size_mode == 1)
	{
		mins = '-34 -34 -20';
		maxs = '34 34 182';
		top_need = 185;
	}
	else
	{
		mins = '-20 -20 -26';
		maxs = '20 20 138';
		top_need = 142;
	}

	// FALSE: also refuse a spot inside another player or a vehicle that is dropping there already
	tracebox (org, mins, maxs, org, FALSE, world);
	if (trace_startsolid || trace_allsolid)
		return FALSE;

	up_end = org + '0 0 1' * top_need;
	traceline (org, up_end, TRUE, world);
	if (trace_startsolid || trace_fraction < 1)
		return FALSE;

	dn_end = org - '0 0 1800';
	tracebox (org, '-32 -32 -24', '32 32 32', dn_end, TRUE, world);
	if (trace_startsolid || trace_fraction < 0.72)
		return FALSE;

	return TRUE;
};

// Pick a high sky origin offset around the active combat area, facing toward the fight
vector(entity p, entity ground_spot, float size_mode) Para_PickSkyOrigin =
{
	local vector tgt, cand, dir;
	local float i, ang, dist, z;

	tgt = Para_CombatTarget (p, ground_spot);
	i = 0;
	while (i < 18)
	{
		ang = random () * 360;
		dist = 750 + random () * 700;
		makevectors ('0 1 0' * ang);
		cand = tgt + v_forward * dist;
		cand_x = bound (-12400, cand_x, -1400);
		cand_y = bound (-5400, cand_y, 3600);
		// 2100-2350: well clear of the tallest building (z 1632) but a 9-13 s glide instead of 15-21 s.
		// (2660-2960 left players hanging in the sky, unable to shoot, for up to half a minute)
		z = 2100 + random () * 250;
		cand_z = z;
		if (Para_SkySpotValid (cand, size_mode))
		{
			dir = tgt - cand;
			dir_z = 0;
			para_pick_yaw = (vlen (dir) > 16) ? Para_NormYaw (vectoyaw (dir)) : Para_NormYaw (ang + 180);
			return cand;
		}
		i = i + 1;
	}

	if (ground_spot != world)
	{
		cand = ground_spot.origin;
		z = 2350;
		while (z >= 1830)
		{
			cand_z = z;
			if (Para_SkySpotValid (cand, size_mode))
			{
				dir = tgt - cand;
				dir_z = 0;
				para_pick_yaw = (vlen (dir) > 16) ? Para_NormYaw (vectoyaw (dir)) : ground_spot.angles_y;
				return cand;
			}
			z = z - 260;
		}
		para_pick_yaw = ground_spot.angles_y;
		return ground_spot.origin + '0 0 1';
	}
	para_pick_yaw = 0;
	return '-5800 -600 2350';
};

void() Para_EntityWatchdog =
{
	local entity own;

	own = self.owner;
	if (own == world || bm_wasfreed (own) || own.health <= 0 || own.deadflag)
	{
		remove (self);
		return;
	}
	if (self.classname == "para_kart_chute")
	{
		if ((own.classname != "misc_gokart" && own.classname != "misc_vehicle") || !own.gk_para_on)
		{
			remove (self);
			return;
		}
	}
	else if (self.classname == "para_tank_chute")
	{
		if (own.classname != "misc_mm_tank" || !own.mmt_para_on)
		{
			remove (self);
			return;
		}
	}
	else if (!own.para_on)
	{
		remove (self);
		return;
	}
	self.nextthink = time + 0.15;
};

entity(entity own, string cls, string mdl, float sc, vector org, vector ang) Para_SpawnModelEnt =
{
	local entity e;

	e = spawn ();
	e.classname = cls;
	e.owner = own;
	e.movetype = MOVETYPE_NONE;
	e.solid = SOLID_NOT;
	e.takedamage = DAMAGE_NO;
	e.scale = sc;
	setmodel (e, mdl);
	setsize (e, '0 0 0', '0 0 0');
	setorigin (e, org);
	e.angles = ang;
	e.think = Para_EntityWatchdog;
	e.nextthink = time + 0.15;
	return e;
};

void(entity p) Para_ClearEntities =
{
	if (p.para_body != world)
	{
		if (!bm_wasfreed (p.para_body))
			remove (p.para_body);
		p.para_body = world;
	}
	if (p.para_chute != world)
	{
		if (!bm_wasfreed (p.para_chute))
			remove (p.para_chute);
		p.para_chute = world;
	}
	if (p.para_cam != world)
	{
		if (!bm_wasfreed (p.para_cam))
			remove (p.para_cam);
		p.para_cam = world;
	}
};

void(entity p) Para_RestoreView =
{
	if (clienttype (p) == FD_CLIENTTYPE_REAL)
	{
		p.clientcamera = p;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);		// svc_setview
		WriteEntity (MSG_ONE, p);
		sound (p, PARA_CHUTE_CHAN, "misc/null.wav", 1, ATTN_NORM);
	}
};

void(entity p) Para_Reset =
{
	local float was_on;

	was_on = p.para_on;
	Para_ClearEntities (p);
	p.para_on = FALSE;
	p.para_state = PARA_NONE;
	p.para_open_t = 0;
	p.para_spawn_t = 0;
	p.para_safe_t = 0;
	p.para_jump_prev = FALSE;
	p.para_crouch_prev = FALSE;
	p.para_bank = 0;
	p.para_pitch = 0;
	p.para_wind_t = 0;
	p.para_hint_t = 0;
	p.para_carve_spd = 0;
	if (was_on)
	{
		Para_RestoreView (p);
		if (p.health > 0 && !p.deadflag && !CL_InVehicleHidden (p))
		{
			p.effects = p.effects - (p.effects & EF_NODRAW);
			p.alpha = 1;
			p.movetype = MOVETYPE_WALK;
			p.gravity = 1;
		}
	}
};

void(entity p) Para_UpdateCamera =
{
	local entity cam;
	local vector ang, pivot, pos;
	local float want_dist, pitch;

	cam = p.para_cam;
	if (cam == world || bm_wasfreed (cam))
		return;

	want_dist = (p.para_state == PARA_DIVE) ? 148 : 204;
	if (p.para_cam_dist < 60)
		p.para_cam_dist = want_dist;
	p.para_cam_dist = p.para_cam_dist + (want_dist - p.para_cam_dist) * min (1, frametime * 6);

	pitch = bound (-55, p.v_angle_x + 8, 78);
	ang = '0 0 0';
	ang_x = pitch;
	ang_y = p.v_angle_y;
	makevectors (ang);

	// Pivot near chest/shoulders so the full canopy above, Ranger hanging below, and Downtown ahead are all framed
	pivot = p.origin + '0 0 44';
	pos = pivot - v_forward * p.para_cam_dist + v_up * 8;
	traceline (pivot, pos, 3, p);
	pos = trace_endpos;
	if (trace_fraction < 1)
		pos = pos + trace_plane_normal * 10;
	setorigin (cam, pos);
	cam.angles = ang;
};

void(entity p) Para_SyncVisuals =
{
	local float flaring;
	local vector vang;

	vang = '0 0 0';
	vang_x = p.para_pitch;
	vang_y = p.para_yaw;
	vang_z = p.para_bank;
	flaring = (p.para_state == PARA_GLIDE && (p.movement_x < -40 || p.v_angle_x < -12));

	if (p.para_body != world && !bm_wasfreed (p.para_body))
	{
		setorigin (p.para_body, p.origin);
		p.para_body.angles = vang;
		if (p.para_state == PARA_DIVE)
			p.para_body.frame = 16 + (floor (time * 16) & 15);
		else
			p.para_body.frame = floor (time * 12) & 15;
	}
	if (p.para_chute != world && !bm_wasfreed (p.para_chute))
	{
		setorigin (p.para_chute, p.origin);
		p.para_chute.angles = vang;
		p.para_chute.frame = Para_CanopyFrame (p.para_state, p.para_open_t, flaring);
	}
	Para_UpdateCamera (p);
};

float(entity p, vector sky_org, float yaw, vector vel0) Para_StartFootDrop =
{
	local entity cam;
	local vector ang;

	Para_Reset (p);
	Para_Precache ();

	setorigin (p, sky_org);
	setsize (p, VEC_HULL_MIN, VEC_HULL_MAX);
	p.velocity = vel0;
	p.movetype = (p.ishuman == 1) ? MOVETYPE_FLY : MOVETYPE_NONE;
	p.solid = SOLID_SLIDEBOX;
	p.flags = p.flags - (p.flags & FL_ONGROUND);
	p.gravity = 1;
	p.jump_flag = 0;
	p.weaponmodel = "";
	p.effects = p.effects | EF_NODRAW;
	p.alpha = 0.01;
	p.para_on = TRUE;
	p.para_state = PARA_GLIDE;
	p.para_open_t = time;
	p.para_spawn_t = time;
	p.para_safe_t = time + 2.0;
	p.para_jump_prev = (p.button2 != 0);
	p.para_crouch_prev = (p.movement_z < -50);
	p.para_yaw = Para_NormYaw (yaw);
	p.para_bank = 0;
	p.para_pitch = 0;
	p.para_cam_dist = 204;
	p.para_wind_t = 0;
	p.para_hint_t = 0;
	p.para_carve_spd = 0;
	p.para_bot_tgt = Para_CombatTarget (p, world);

	ang = '0 0 0';
	ang_x = 18;
	ang_y = p.para_yaw;
	p.angles = ang;
	p.v_angle = ang;
	p.fixangle = TRUE;

	p.para_body = Para_SpawnModelEnt (p, "para_body", "progs/para_ranger.md3", 1.0, p.origin, '0 1 0' * p.para_yaw);
	p.para_chute = Para_SpawnModelEnt (p, "para_chute", "progs/parachute.md3", 1.0, p.origin, '0 1 0' * p.para_yaw);

	if (clienttype (p) == FD_CLIENTTYPE_REAL)
	{
		cam = Para_SpawnModelEnt (p, "para_cam", "progs/spike.mdl", 0.01, p.origin + '0 0 44', ang);
		cam.alpha = 0.01;
		p.para_cam = cam;
		p.clientcamera = cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);		// svc_setview
		WriteEntity (MSG_ONE, cam);

		sound7 (p, CHAN_VOICE, "parachute/open.wav", 0.95, ATTN_NORM, 100);
		centerprint (p, "PARACHUTE DROP\nWASD+Mouse: Glide & Carve   SPACE: Cut / Re-deploy");
		p.para_hint_t = time + 2.4;
	}
	Para_SyncVisuals (p);
	return TRUE;
};

void(entity p) Para_FootLand =
{
	local entity oldself;

	Para_ClearEntities (p);
	p.para_on = FALSE;
	p.para_state = PARA_NONE;
	p.para_carve_spd = 0;
	p.para_safe_t = time + 1.0;
	p.jump_flag = 0;
	p.movetype = MOVETYPE_WALK;
	p.gravity = 1;
	p.velocity_z = max (p.velocity_z, -120);
	p.flags = p.flags - (p.flags & FL_ONGROUND);
	p.effects = p.effects - (p.effects & EF_NODRAW);
	p.alpha = 1;
	p.attack_finished = time + 0.15;
	Para_RestoreView (p);

	sound7 (p, CHAN_VOICE, "parachute/cut.wav", 0.72, ATTN_NORM, 94);
	if (para_fx_smoke > 0)
		pointparticles (para_fx_smoke, p.origin - '0 0 18', '0 0 35', 2);

	oldself = self;
	self = p;
	W_SetCurrentAmmo ();
	self = oldself;
	if (clienttype (p) == FD_CLIENTTYPE_REAL)
		centerprint (p, "");
};

// Called by FrikBot frame loop & Para_Frame so parachuting bots steer round walls and never hang in the sky
void() Para_BotSteer =
{
	local vector dir, tgt, fwd, cand;
	local float want_yaw, d, off, best_yaw, best_f, f, gdist;

	if (!self.para_on && self.veh_van == world && self.mmt_tank == world)
		return;
	tgt = Para_CombatTarget (self, world);
	if (vlen (tgt - self.origin) < 120)
	{
		if (vlen (self.para_bot_tgt) > 16)
			tgt = self.para_bot_tgt;
	}
	dir = tgt - self.origin;
	dir_z = 0;
	if (vlen (dir) > 16)
		want_yaw = Para_NormYaw (vectoyaw (dir));
	else
		want_yaw = self.v_angle_y;

	// Steer clear of tall Downtown buildings ahead instead of pressing into facades
	makevectors ('0 1 0' * want_yaw);
	tracebox (self.origin, VEC_HULL_MIN, VEC_HULL_MAX, self.origin + v_forward * 180, TRUE, self);
	if (trace_fraction < 1 || trace_startsolid)
	{
		best_yaw = want_yaw;
		best_f = trace_fraction;
		for (off = 35; off <= 140; off = off + 35)
		{
			makevectors ('0 1 0' * (want_yaw + off));
			tracebox (self.origin, VEC_HULL_MIN, VEC_HULL_MAX, self.origin + v_forward * 180, TRUE, self);
			f = trace_fraction;
			if (!trace_startsolid && f > best_f)
			{
				best_f = f;
				best_yaw = want_yaw + off;
			}
			makevectors ('0 1 0' * (want_yaw - off));
			tracebox (self.origin, VEC_HULL_MIN, VEC_HULL_MAX, self.origin + v_forward * 180, TRUE, self);
			f = trace_fraction;
			if (!trace_startsolid && f > best_f)
			{
				best_f = f;
				best_yaw = want_yaw - off;
			}
		}
		want_yaw = Para_NormYaw (best_yaw);
	}

	d = Para_AngDelta (self.v_angle_y, want_yaw);
	self.v_angle_y = Para_NormYaw (self.v_angle_y + bound (-180 * frametime, d, 180 * frametime));
	self.v_angle_x = 18;
	self.movement_x = 400;
	self.movement_y = 0;
	self.movement_z = 0;
	self.button0 = 0;
	// Cut chute to dive down fast when high up over the fight or lingering > 6s
	self.button2 = 0;
	if (self.para_on && self.para_state == PARA_GLIDE && time > self.para_spawn_t + 3.0)
	{
		gdist = Para_GroundDistHull (self, '-16 -16 -24', '16 16 32');
		if (gdist > 300 && (vlen (dir) < 900 || time > self.para_spawn_t + 6.0))
			self.button2 = 1;
	}
};

// Check ground proximity for auto-redeploy or landing
float(entity ent, vector mins, vector maxs) Para_GroundDistHull =
{
	tracebox (ent.origin, mins, maxs, ent.origin - '0 0 320', TRUE, ent);
	if (trace_startsolid)
		return 0;
	if (trace_fraction >= 1)
		return 320;
	return trace_fraction * 320;
};

float() Para_Frame =
{
	local float dt, spc, spc_edge, cr, cr_edge, fwd_in, str_in, pitch_fac;
	local float target_spd, target_vz, bank_tgt, pitch_tgt, d_yaw, gdist;
	local vector flat_fwd, flat_rgt, wish_xy, vel_xy;

	if (!self.para_on)
		return FALSE;

	if (self.health <= 0 || self.deadflag || self.veh_van != world || self.veh_ride != world || self.mmt_tank != world
		|| self.jb_vehicle != world || self.rr_vehicle != world || self.fv_vehicle != world
		|| WD_Active (self) || JJ_Active (self) || FD_Flying (self) || EricCannon_Active (self))
	{
		Para_Reset (self);
		return FALSE;
	}

	dt = bound (0.001, frametime, 0.05);

	if (self.ishuman != 1)
		Para_BotSteer ();

	self.movetype = (self.ishuman == 1) ? MOVETYPE_FLY : MOVETYPE_NONE;
	self.solid = SOLID_SLIDEBOX;
	self.effects = self.effects | EF_NODRAW;
	self.alpha = 0.01;
	self.weaponmodel = "";
	self.para_safe_t = time + 1.0;
	self.jump_flag = 0;

	// Check touchdown (after brief 0.20s spawn grace). Never hang for good: after PARA_MAX_AIR seconds drop the
	// chute and fall normally (fall damage is off) - a net, a ledge or anything else that stops the glide
	gdist = Para_GroundDistHull (self, '-16 -16 -24', '16 16 32');
	if (time > self.para_spawn_t + 0.20)
	{
		if ((self.flags & FL_ONGROUND) || self.waterlevel >= 2 || gdist <= 4 || time > self.para_spawn_t + PARA_MAX_AIR)
		{
			Para_FootLand (self);
			return FALSE;
		}
	}

	spc = (self.button2 != 0);
	spc_edge = (spc && !self.para_jump_prev);
	self.para_jump_prev = spc;
	cr = (self.movement_z < -50);
	cr_edge = (cr && !self.para_crouch_prev);
	self.para_crouch_prev = cr;

	// Toggle cut / re-deploy on SPACE or Crouch
	if (spc_edge || cr_edge)
	{
		if (self.para_state == PARA_GLIDE)
		{
			self.para_state = PARA_DIVE;
			sound7 (self, CHAN_AUTO, "parachute/cut.wav", 0.92, ATTN_NORM, 102);
		}
		else if (gdist > 250)
		{
			self.para_state = PARA_GLIDE;
			self.para_open_t = time;
			self.velocity_z = max (self.velocity_z, -240);
			sound7 (self, CHAN_AUTO, "parachute/open.wav", 0.95, ATTN_NORM, 104);
		}
	}

	// Auto-redeploy safety ~250u above street/roof while skydiving
	if (self.para_state == PARA_DIVE && gdist <= 250)
	{
		self.para_state = PARA_GLIDE;
		self.para_open_t = time;
		self.velocity_z = max (self.velocity_z, -240);
		sound7 (self, CHAN_AUTO, "parachute/open.wav", 0.95, ATTN_NORM, 104);
	}

	// Wind loop sound + subtle HUD prompt
	if (clienttype (self) == FD_CLIENTTYPE_REAL)
	{
		if (time >= self.para_wind_t)
		{
			self.para_wind_t = time + 1.45;
			if (self.para_state == PARA_DIVE)
				sound7 (self, PARA_CHUTE_CHAN, "parachute/wind.wav", 0.72, ATTN_NORM, 122 + min (20, self.para_carve_spd * 0.06));
			else
				sound7 (self, PARA_CHUTE_CHAN, "parachute/wind.wav", 0.52, ATTN_NORM, 96 + min (28, self.para_carve_spd * 0.08));
		}
		if (time >= self.para_hint_t)
		{
			self.para_hint_t = time + 1.2;
			if (self.para_state == PARA_DIVE)
				centerprint (self, "SKYDIVING\nSPACE: Re-deploy Parachute");
			else
				centerprint (self, "PARACHUTING\nWASD+Mouse: Glide & Carve   SPACE: Skydive");
		}
	}

	// Flight steering & strafe carve speed buildup
	makevectors ('0 1 0' * self.v_angle_y);
	flat_fwd = v_forward;
	flat_rgt = v_right;
	fwd_in = bound (-1, self.movement_x / 160, 1);
	str_in = bound (-1, self.movement_y / 160, 1);
	pitch_fac = bound (-1, self.v_angle_x / 45, 1);

	if (fabs (str_in) > 0.15)
		self.para_carve_spd = min (280, self.para_carve_spd + 300 * dt);
	else
		self.para_carve_spd = max (0, self.para_carve_spd - 150 * dt);

	if (self.para_state == PARA_GLIDE)
	{
		if (fwd_in > 0.1)
			target_spd = 430 + 130 * max (0, pitch_fac) + self.para_carve_spd * 0.85;
		else if (fwd_in < -0.1)
			target_spd = 140 + self.para_carve_spd * 0.45;
		else
			target_spd = 260 + 70 * max (0, pitch_fac) + self.para_carve_spd * 0.80;

		target_vz = -180 - 90 * max (0, pitch_fac);
		if (fwd_in < -0.1)
			target_vz = -110;

		wish_xy = flat_fwd * (fwd_in >= -0.1 ? target_spd : target_spd * 0.6) + flat_rgt * (str_in * (270 + self.para_carve_spd * 0.90));
		if (fwd_in <= 0.1 && fwd_in >= -0.1 && fabs (str_in) < 0.1)
			wish_xy = flat_fwd * (220 + self.para_carve_spd * 0.70);

		bank_tgt = str_in * 26;
		pitch_tgt = (fwd_in < -0.1) ? 10 : (-8 * max (0, pitch_fac) - 4 * max (0, fwd_in));
	}
	else
	{
		target_spd = 440 + 100 * max (0, pitch_fac) + self.para_carve_spd * 0.80;
		target_vz = -660;
		wish_xy = flat_fwd * (fwd_in * target_spd + ((fabs (fwd_in) < 0.1) ? (260 + self.para_carve_spd * 0.65) : 0)) + flat_rgt * (str_in * (300 + self.para_carve_spd * 0.85));
		bank_tgt = str_in * 30;
		pitch_tgt = 0;
	}

	vel_xy = self.velocity;
	vel_xy_z = 0;
	vel_xy = vel_xy + (wish_xy - vel_xy) * min (1, dt * 4.5);
	self.velocity_x = vel_xy_x;
	self.velocity_y = vel_xy_y;
	self.velocity_z = self.velocity_z + (target_vz - self.velocity_z) * min (1, dt * (self.para_state == PARA_DIVE ? 4.0 : 6.0));
	self.flags = self.flags - (self.flags & FL_ONGROUND);

	d_yaw = Para_AngDelta (self.para_yaw, self.v_angle_y);
	self.para_yaw = Para_NormYaw (self.para_yaw + d_yaw * min (1, dt * 8.0));
	self.para_bank = self.para_bank + (bank_tgt - self.para_bank) * min (1, dt * 7.0);
	self.para_pitch = self.para_pitch + (pitch_tgt - self.para_pitch) * min (1, dt * 7.0);
	self.angles = '0 0 0';
	self.angles_y = self.para_yaw;
	self.button0 = 0;

	if (self.ishuman != 1)
	{
		if (Para_AirSlideMove (self, VEC_HULL_MIN, VEC_HULL_MAX, 0, dt) && time > self.para_spawn_t + 0.25)
		{
			Para_FootLand (self);
			return FALSE;
		}
	}

	Para_SyncVisuals (self);
	return TRUE;
};

// ================================================================
// SHARED VEHICLE PARACHUTE AIR GUIDANCE (Go-Kart, LAN Van, Mega Tank)
// ================================================================

string(float kind) Para_FunnyCallout =
{
	local float r;

	r = floor (random () * 3);
	if (kind == 2)
	{
		if (r == 0) return "AIRBORNE LAN VAN!!\nWHO GAVE THE DELIVERY VAN A PARACHUTE?!";
		if (r == 1) return "EXPRESS BAKO DELIVERY!\n3,000 FT DROP TO DAGNY'S! (M1: Honk  H: Bail)";
		return "FLYING LAN VAN!\nWASD: Carve   M1: Honk   SPACE: Cut   H: Bail";
	}
	if (kind == 3)
	{
		if (r == 0) return "TACTICAL TANK DROP!!\nPHYSICS HAS LEFT THE CHAT (M1: Fire  H: Bail)";
		if (r == 1) return "10 TONS ON ONE PARACHUTE!\nPRAY FOR THE SUSPENSION LINES!";
		return "ORBITAL MEGA MAN TANK!\nM1: Rain Chaos   SPACE: Cut   H: Bail";
	}
	if (r == 0) return "MARIO KART AIRLINES!\nWASD: Carve   SHIFT: Nitro   SPACE: Cut   H: Bail";
	if (r == 1) return "ORBITAL GO-KART DROP!\nHIT SHIFT TO BECOME A METEOR";
	return "RAINBOW ROAD IS BELOW YOU!\nWASD: Carve   SHIFT: Nitro   SPACE: Cut   H: Bail";
};

// Shared air-drop cut/re-deploy, wind, strafe carve speed, bank & velocity target
void(entity p, entity ent, float yaw1, float thr, float brk, float steer_in, float spc_edge, float crouch_edge, float boost_spd, float gdist, float dt, float state_in, float open_in, float wind_in) Para_AirStepState =
{
	local float target_spd, target_vz;
	local vector fwd;

	para_out_state = state_in;
	para_out_open_t = open_in;
	para_out_wind_t = wind_in;

	if (spc_edge || crouch_edge)
	{
		if (para_out_state == PARA_GLIDE)
		{
			para_out_state = PARA_DIVE;
			sound7 (ent, CHAN_AUTO, "parachute/cut.wav", 0.92, ATTN_NORM, 98);
		}
		else if (gdist > 260)
		{
			para_out_state = PARA_GLIDE;
			para_out_open_t = time;
			sound7 (ent, CHAN_AUTO, "parachute/open.wav", 0.95, ATTN_NORM, 100);
		}
	}

	if (para_out_state == PARA_DIVE && gdist <= 260)
	{
		para_out_state = PARA_GLIDE;
		para_out_open_t = time;
		sound7 (ent, CHAN_AUTO, "parachute/open.wav", 0.95, ATTN_NORM, 100);
	}

	if (fabs (steer_in) > 0.15)
		p.para_carve_spd = min (280, p.para_carve_spd + 300 * dt);
	else
		p.para_carve_spd = max (0, p.para_carve_spd - 150 * dt);

	if (clienttype (p) == FD_CLIENTTYPE_REAL && time >= para_out_wind_t)
	{
		para_out_wind_t = time + 1.45;
		sound7 (ent, PARA_CHUTE_CHAN, "parachute/wind.wav", (para_out_state == PARA_DIVE) ? 0.75 : 0.56, ATTN_NORM, (para_out_state == PARA_DIVE ? 120 : 98) + min (26, p.para_carve_spd * 0.08));
	}

	fwd = Veh_Fwd (yaw1);
	if (para_out_state == PARA_GLIDE)
	{
		target_spd = ((brk > 0.1) ? 180 : (360 + 240 * thr)) + p.para_carve_spd;
		if (boost_spd > 0)
			target_spd = boost_spd + p.para_carve_spd * 0.75;
		target_vz = (brk > 0.1) ? -125 : (-185 - 50 * thr);
		para_out_pitch = (brk > 0.1) ? 8 : (-6 * thr);
		para_out_roll = steer_in * 22;
	}
	else
	{
		target_spd = ((boost_spd > 0) ? (boost_spd + 60) : (440 + 220 * thr)) + p.para_carve_spd;
		target_vz = -680;
		para_out_pitch = -20;
		para_out_roll = steer_in * 28;
	}

	para_out_wish = fwd * target_spd + Veh_Lft (yaw1) * (-steer_in * (150 + p.para_carve_spd * 0.55));
	para_out_wish_z = target_vz;
};

// ================================================================
// GO-KART & LAN VAN SKY-DROP
// ================================================================

// Move an airborne parachute vehicle by its velocity: sideways first, sliding along walls, then straight down.
// The old move was one trace that stopped everything, descent included, as soon as the box touched a wall; the
// glide then kept steering back into the wall and the vehicle hung on the building side for the whole drop.
// Returns TRUE when it is resting on something below (the street, a roof, a parked car, another vehicle).
float(entity v, vector mins, vector maxs, float zofs, float dt) Para_AirSlideMove =
{
	local vector o, mv, n, end;
	local float i, d, rest;

	o = v.origin + '0 0 1' * zofs;
	mv = v.velocity * dt;
	mv_z = 0;
	i = 0;
	while (i < 3 && vlen (mv) > 0.1)
	{
		end = o + mv;
		tracebox (o, mins, maxs, end, FALSE, v);
		if (trace_startsolid || trace_allsolid)
			break;		// wedged against something: skip the sideways part, still come down
		o = trace_endpos;
		if (trace_fraction >= 1)
			break;
		n = trace_plane_normal;
		n_z = 0;
		if (vlen (n) < 0.01)
			break;		// a floor or ceiling plane: nothing to slide along sideways
		n = normalize (n);
		mv = mv * (1 - trace_fraction);
		d = mv * n;
		mv = mv - n * d;
		d = v.velocity * n;
		if (d < 0)
		{
			v.velocity_x = v.velocity_x - n_x * d;	// drop only the speed going into the wall
			v.velocity_y = v.velocity_y - n_y * d;
		}
		i = i + 1;
	}

	rest = FALSE;
	d = v.velocity_z * dt;
	if (d != 0)
	{
		end = o + '0 0 1' * d;
		tracebox (o, mins, maxs, end, FALSE, v);
		if (trace_startsolid || trace_allsolid)
		{
			// inside another entity (a vehicle, a prop): let the world alone decide
			tracebox (o, mins, maxs, end, TRUE, v);
			if (trace_startsolid || trace_allsolid)
				rest = (d < 0);		// wedged in the world: call it landed and let the ground physics sort it out
			else
			{
				o = trace_endpos;
				if (trace_fraction < 1 && d < 0)
					rest = TRUE;
			}
		}
		else
		{
			o = trace_endpos;
			if (trace_fraction < 1 && d < 0)
				rest = TRUE;
		}
	}
	setorigin (v, o - '0 0 1' * zofs);
	return rest;
};

void(entity v) Para_KartSync =
{
	local float flaring;
	local vector ofs;

	if (!v.gk_para_on)
		return;
	if (v.gk_para_ent == world || bm_wasfreed (v.gk_para_ent))
		return;
	ofs = (v.veh_kind == VEH_VAN) ? '0 0 56' : '0 0 0';
	setorigin (v.gk_para_ent, v.origin + ofs);
	v.gk_para_ent.angles = v.angles;
	flaring = (v.gk_para_state == PARA_GLIDE && v.veh_driver != world && v.veh_driver.movement_x < -40);
	v.gk_para_ent.frame = Para_CanopyFrame (v.gk_para_state, v.gk_para_open_t, flaring);
};

void(entity v, float land_fx) Para_KartDetach =
{
	if (v.gk_para_ent != world)
	{
		if (!bm_wasfreed (v.gk_para_ent))
			remove (v.gk_para_ent);
		v.gk_para_ent = world;
	}
	if (v.gk_para_on)
	{
		v.gk_para_on = FALSE;
		v.gk_para_state = PARA_NONE;
		v.gk_para_hop_guard = time + 0.25;
		if (v.veh_driver != world)
			v.veh_driver.para_carve_spd = 0;
		if (land_fx)
		{
			sound7 (v, PARA_CHUTE_CHAN, "parachute/cut.wav", 0.78, ATTN_NORM, 94);
			if (v.veh_kind == VEH_VAN)
				sound7 (v, CHAN_BODY, "vehicles/tire_thud2.wav", 0.95, ATTN_NORM, 80);
			if (para_fx_smoke > 0)
				pointparticles (para_fx_smoke, v.origin + '0 0 36', '0 0 40', 4);
		}
	}
};

void(entity p, entity v) Para_KartBailToChute =
{
	local vector exit_org, exit_vel;
	local float yaw;

	yaw = v.angles_y;
	exit_org = v.origin + ((v.veh_kind == VEH_VAN) ? '0 0 112' : '0 0 38');
	exit_vel = v.velocity * 0.75 + '0 0 110';

	v.veh_driver = world;
	v.veh_drive_mode = FALSE;
	v.veh_coast_until = time + 3.0;
	v.nextthink = time + 0.04;
	sound (v, VD_MUSIC_CH, "misc/null.wav", 1, ATTN_NORM);
	if (v.veh_cament != world)
	{
		remove (v.veh_cament);
		v.veh_cament = world;
	}
	if (v.veh_driverent != world)
	{
		remove (v.veh_driverent);
		v.veh_driverent = world;
	}
	p.veh_van = world;
	p.veh_last_van = v;
	p.veh_bail_safe_t = time + 1.2;
	p.gk_st_mode = 0;
	p.gk_st_prog = 0;
	p.gk_st_nitro = 0;
	p.gk_st_lock = 0;
	p.gk_st_speed = 0;
	p.gk_st_flags = 0;
	p.gk_st_spin = 0;
	p.gk_st_combo = 0;

	Para_KartDetach (v, FALSE);
	Para_StartFootDrop (p, exit_org, yaw, exit_vel);
};

// Returns TRUE while the kart or van is still airborne under parachute control; FALSE once landed & detached
float(entity p, entity v, float dt, float thr, float brk, float steer_in, float spc_edge, float crouch_edge, float is_boosted) Para_KartDriveStep =
{
	local float gdist, turn_deg, yaw1, is_van, boost_spd;
	local vector hmin, hmax, wish_xy, vel_xy;

	if (!v.gk_para_on)
		return FALSE;

	is_van = (v.veh_kind == VEH_VAN);
	hmin = is_van ? '-44 -44 0' : '-24 -24 -16';
	hmax = is_van ? '44 44 86' : '24 24 24';

	if (p.ishuman != 1)
	{
		Para_BotSteer ();
		thr = bound (0, p.movement_x / 160, 1);
		brk = 0;
		steer_in = bound (-1, Para_AngDelta (v.angles_y, p.v_angle_y) / -45, 1);
		spc_edge = FALSE;
		crouch_edge = FALSE;
	}

	gdist = Para_GroundDistHull (v, hmin, hmax);
	if (time > v.gk_para_spawn_t + 0.25)
	{
		tracebox (v.origin + '0 0 12', is_van ? '-42 -42 -12' : '-22 -22 -12', is_van ? '42 42 84' : '22 22 24', v.origin - '0 0 6', TRUE, v);
		if (pointcontents (v.origin) == CONTENT_WATER || (!trace_startsolid && trace_fraction < 1)
			|| v.gk_para_rest || time > v.gk_para_spawn_t + PARA_MAX_AIR)
		{
			v.gk_para_rest = FALSE;
			Para_KartDetach (v, TRUE);
			v.veh_vz = max (v.veh_vz, -120);
			if (clienttype (p) == FD_CLIENTTYPE_REAL)
				centerprint (p, is_van ? "VAN LANDED! NO REFUNDS!" : "TOUCHDOWN! Go-Kart ready!");
			return FALSE;
		}
	}

	turn_deg = (v.gk_para_state == PARA_DIVE) ? 105 : 120;
	yaw1 = Para_NormYaw (v.angles_y - steer_in * turn_deg * dt);
	boost_spd = is_boosted ? 960 : 0;

	Para_AirStepState (p, v, yaw1, thr, brk, steer_in, spc_edge, crouch_edge, boost_spd, gdist, dt, v.gk_para_state, v.gk_para_open_t, v.gk_para_wind_t);
	if (para_out_state == PARA_GLIDE && v.gk_para_state == PARA_DIVE)
		v.veh_vz = max (v.veh_vz, -260);
	v.gk_para_state = para_out_state;
	v.gk_para_open_t = para_out_open_t;
	v.gk_para_wind_t = para_out_wind_t;

	wish_xy = para_out_wish;
	wish_xy_z = 0;
	vel_xy = v.velocity;
	vel_xy_z = 0;
	vel_xy = vel_xy + (wish_xy - vel_xy) * min (1, dt * 4.2);
	v.veh_vz = v.veh_vz + (para_out_wish_z - v.veh_vz) * min (1, dt * (v.gk_para_state == PARA_DIVE ? 4.2 : 6.0));
	v.velocity_x = vel_xy_x;
	v.velocity_y = vel_xy_y;
	v.velocity_z = v.veh_vz;
	v.gk_speed = vlen (vel_xy);

	// resting on something the world-only touchdown check can't see (a car, a prop): land next frame
	v.gk_para_rest = Para_AirSlideMove (v, is_van ? '-44 -44 -14' : '-24 -24 -14', is_van ? '44 44 86' : '24 24 24', 18, dt);
	v.angles_y = yaw1;
	v.angles_x = v.angles_x + (para_out_pitch - v.angles_x) * min (1, dt * 6.0);
	v.angles_z = v.angles_z + (para_out_roll - v.angles_z) * min (1, dt * 7.0);
	v.veh_air = TRUE;

	if (!is_van)
		GK_ThinkAnim (v);
	Para_KartSync (v);
	Veh_DriveBounds (v);
	setorigin (p, v.origin + '0 0 16');
	p.velocity = '0 0 0';
	if (is_van)
		Veh_DriveCamera (p, v, dt);
	else
	{
		GK_DriveCamera (p, v, dt);
		if (p.ishuman == 1)
		{
			p.gk_st_speed = floor (v.gk_speed + 0.5);
			p.gk_st_nitro = floor (bound (0, v.gk_nitro, 100) + 0.5);
			p.gk_st_flags = 1 | 4 | (is_boosted ? 2 : 0);
		}
	}
	return TRUE;
};

float(entity p, entity ground_spot, float veh_kind) Para_StartVehDrop =
{
	local float is_van;
	local vector sky_org, ch_ofs;
	local entity v;

	Para_Precache ();
	is_van = (veh_kind == VEH_VAN);
	sky_org = Para_PickSkyOrigin (p, ground_spot, is_van ? 2 : 1);
	v = Veh_SpawnDynamic (veh_kind, sky_org, para_pick_yaw);
	if (v == world)
		return FALSE;
	v.gk_spawned = TRUE;

	Veh_Enter (p, v);
	p.para_bot_tgt = Para_CombatTarget (p, ground_spot);
	p.veh_camera = 1;
	p.veh_cam_dist = is_van ? 385 : 225;
	p.para_carve_spd = 0;
	v.gk_para_on = TRUE;
	v.gk_para_state = PARA_GLIDE;
	v.gk_para_open_t = time;
	v.gk_para_spawn_t = time;
	v.gk_para_wind_t = 0;
	v.veh_air = TRUE;
	v.veh_vz = -110;
	v.velocity = Veh_Fwd (para_pick_yaw) * 320 + '0 0 -110';

	ch_ofs = is_van ? '0 0 56' : '0 0 0';
	v.gk_para_ent = Para_SpawnModelEnt (v, "para_kart_chute", "progs/parachute_kart.md3", is_van ? 1.65 : 1.0, v.origin + ch_ofs, v.angles);
	Para_KartSync (v);
	if (is_van)
	{
		Veh_DriveCamera (p, v, 0.02);
		v.veh_music_t = time + VD_MUSIC_LEN;
		sound (v, VD_MUSIC_CH, "vehicles/lanvan.wav", 0.65, ATTN_NORM);
	}
	else
		GK_DriveCamera (p, v, 0.02);

	sound7 (v, PARA_CHUTE_CHAN, "parachute/open.wav", 0.95, ATTN_NORM, is_van ? 86 : 98);
	if (clienttype (p) == FD_CLIENTTYPE_REAL)
		centerprint (p, Para_FunnyCallout (is_van ? 2 : 1));
	return TRUE;
};

float(entity p, entity ground_spot) Para_StartKartDrop =
{
	local float k;

	k = Spawn_KartKind ();
	if (k < 0)
		return FALSE;
	return Para_StartVehDrop (p, ground_spot, k);
};

float(entity p, entity ground_spot) Para_StartVanDrop =
{
	return Para_StartVehDrop (p, ground_spot, VEH_VAN);
};

// ================================================================
// MEGA MAN TANK SKY-DROP
// ================================================================

void(entity tank) Para_TankSync =
{
	local float flaring;

	if (!tank.mmt_para_on)
		return;
	if (tank.mmt_para_ent == world || bm_wasfreed (tank.mmt_para_ent))
		return;
	setorigin (tank.mmt_para_ent, tank.origin + '0 0 58');
	tank.mmt_para_ent.angles = tank.angles;
	flaring = (tank.mmt_para_state == PARA_GLIDE && tank.mmt_driver != world && tank.mmt_driver.movement_x < -40);
	tank.mmt_para_ent.frame = Para_CanopyFrame (tank.mmt_para_state, tank.mmt_para_open_t, flaring);
};

void(entity tank, float land_fx) Para_TankDetach =
{
	if (tank.mmt_para_ent != world)
	{
		if (!bm_wasfreed (tank.mmt_para_ent))
			remove (tank.mmt_para_ent);
		tank.mmt_para_ent = world;
	}
	if (tank.mmt_para_on)
	{
		tank.mmt_para_on = FALSE;
		tank.mmt_para_state = PARA_NONE;
		if (tank.mmt_driver != world)
			tank.mmt_driver.para_carve_spd = 0;
		if (land_fx)
		{
			sound7 (tank, PARA_CHUTE_CHAN, "parachute/cut.wav", 0.85, ATTN_NORM, 88);
			sound7 (tank, CHAN_BODY, "vehicles/tire_thud2.wav", 1.0, ATTN_NORM, 72);
			if (para_fx_smoke > 0)
				pointparticles (para_fx_smoke, tank.origin + '0 0 36', '0 0 60', 6);
		}
	}
};

void(entity p, entity tank) Para_TankBailToChute =
{
	local vector exit_org, exit_vel;
	local float yaw;

	yaw = tank.angles_y;
	exit_org = tank.origin + '0 0 138';
	exit_vel = tank.velocity * 0.65 + '0 0 150';

	if (tank.mmt_driver == p)
		tank.mmt_driver = world;
	tank.mmt_fwd_spd = tank.mmt_fwd_spd * 0.2;
	tank.mmt_yawrate = 0;
	sound (tank, CHAN_BODY, "misc/null.wav", 1, ATTN_NORM);
	sound (tank, CHAN_ITEM, "misc/null.wav", 1, ATTN_NORM);
	if (tank.mmt_cam != world && !bm_wasfreed (tank.mmt_cam))
	{
		remove (tank.mmt_cam);
		tank.mmt_cam = world;
	}
	p.mmt_tank = world;
	p.mmt_st_active = 0;
	MMT_UnhidePlayer (p);

	Para_TankDetach (tank, FALSE);
	Para_StartFootDrop (p, exit_org, yaw, exit_vel);
};

float(entity p, entity tank, float dt, float thr, float steer_in, float spc_edge, float crouch_edge) Para_TankDriveStep =
{
	local float gdist, yaw1, brk;
	local vector wish_xy, vel_xy;

	if (!tank.mmt_para_on)
		return FALSE;

	if (p.ishuman != 1)
	{
		Para_BotSteer ();
		thr = bound (0, p.movement_x / 160, 1);
		steer_in = bound (-1, Para_AngDelta (tank.angles_y, p.v_angle_y) / -45, 1);
		spc_edge = FALSE;
		crouch_edge = FALSE;
	}

	gdist = Para_GroundDistHull (tank, '-104 -104 0', '104 104 132');
	if (time > tank.mmt_para_spawn_t + 0.25)
	{
		tracebox (tank.origin + '0 0 18', '-96 -96 -18', '96 96 130', tank.origin - '0 0 8', TRUE, tank);
		if (pointcontents (tank.origin) == CONTENT_WATER || (!trace_startsolid && trace_fraction < 1)
			|| tank.gk_para_rest || time > tank.mmt_para_spawn_t + PARA_MAX_AIR)
		{
			tank.gk_para_rest = FALSE;
			Para_TankDetach (tank, TRUE);
			tank.mmt_air = FALSE;
			tank.mmt_vz = 0;
			tank.angles_z = 0;
			if (clienttype (p) == FD_CLIENTTYPE_REAL)
				centerprint (p, "TANK TOUCHDOWN! CRUSH EVERYTHING!");
			return FALSE;
		}
	}

	brk = (thr < -0.1) ? (0 - thr) : 0;
	thr = max (0, thr);
	yaw1 = Para_NormYaw (tank.angles_y - steer_in * 96 * dt);

	Para_AirStepState (p, tank, yaw1, thr, brk, steer_in, spc_edge, crouch_edge, 0, gdist, dt, tank.mmt_para_state, tank.mmt_para_open_t, tank.mmt_para_wind_t);
	if (para_out_state == PARA_GLIDE && tank.mmt_para_state == PARA_DIVE)
		tank.mmt_para_vz = max (tank.mmt_para_vz, -260);
	tank.mmt_para_state = para_out_state;
	tank.mmt_para_open_t = para_out_open_t;
	tank.mmt_para_wind_t = para_out_wind_t;

	wish_xy = para_out_wish;
	wish_xy_z = 0;
	vel_xy = tank.velocity;
	vel_xy_z = 0;
	vel_xy = vel_xy + (wish_xy - vel_xy) * min (1, dt * 3.6);
	tank.mmt_para_vz = tank.mmt_para_vz + (para_out_wish_z - tank.mmt_para_vz) * min (1, dt * (tank.mmt_para_state == PARA_DIVE ? 4.2 : 5.5));
	tank.velocity_x = vel_xy_x;
	tank.velocity_y = vel_xy_y;
	tank.velocity_z = tank.mmt_para_vz;

	tank.gk_para_rest = Para_AirSlideMove (tank, '-98 -98 -20', '98 98 132', 24, dt);
	setsize (tank, '-104 -104 0', '104 104 132');
	tank.angles_y = yaw1;
	tank.angles_x = tank.angles_x + (para_out_pitch - tank.angles_x) * min (1, dt * 5.0);
	tank.angles_z = tank.angles_z + (para_out_roll - tank.angles_z) * min (1, dt * 6.0);
	tank.mmt_air = TRUE;
	tank.mmt_vz = tank.mmt_para_vz;

	Para_TankSync (tank);
	MMT_UpdateCameraAndAim (p, tank);
	MMT_SyncAttachments (tank);
	setorigin (p, tank.origin + '0 0 72');
	p.velocity = '0 0 0';

	if (p.button0 && !p.mmt_btn && time >= tank.mmt_reload_end)
	{
		p.mmt_btn = TRUE;
		MMT_FireBar (tank, p);
	}
	return TRUE;
};

float(entity p, entity ground_spot) Para_StartTankDrop =
{
	local vector sky_org;
	local entity tank;

	Para_Precache ();
	sky_org = Para_PickSkyOrigin (p, ground_spot, 2);
	tank = MMT_SpawnTemp (p, sky_org, para_pick_yaw);
	if (tank == world)
		return FALSE;

	MMT_Enter (p, tank);
	p.para_bot_tgt = Para_CombatTarget (p, ground_spot);
	p.mmt_cam_mode = 1;		// wide chase camera so tank + canopy + Downtown fit cleanly
	p.para_carve_spd = 0;
	tank.mmt_para_on = TRUE;
	tank.mmt_para_state = PARA_GLIDE;
	tank.mmt_para_open_t = time;
	tank.mmt_para_spawn_t = time;
	tank.mmt_para_wind_t = 0;
	tank.mmt_para_vz = -130;
	tank.mmt_air = TRUE;
	tank.velocity = Veh_Fwd (para_pick_yaw) * 280 + '0 0 -130';

	tank.mmt_para_ent = Para_SpawnModelEnt (tank, "para_tank_chute", "progs/parachute_kart.md3", 1.80, tank.origin + '0 0 58', tank.angles);
	Para_TankSync (tank);
	MMT_UpdateCameraAndAim (p, tank);
	MMT_SyncAttachments (tank);

	sound7 (tank, PARA_CHUTE_CHAN, "parachute/open.wav", 0.98, ATTN_NORM, 78);
	if (clienttype (p) == FD_CLIENTTYPE_REAL)
		centerprint (p, Para_FunnyCallout (3));
	return TRUE;
};

// Pick 1=Go-Kart, 2=LAN Van, or 3=Mega Man Tank
float() Para_PickVehKind =
{
	local float k;

	k = floor (autocvar_bm_paraveh_kind);
	if (k >= 1 && k <= 3)
		return k;
	return 1 + floor (random () * 3);
};

float(entity p, entity ground_spot) Para_LaunchVehChoice =
{
	local float vk;

	vk = Para_PickVehKind ();
	if (vk == 2)
		return Para_StartVanDrop (p, ground_spot);
	if (vk == 3)
		return Para_StartTankDrop (p, ground_spot);
	return Para_StartKartDrop (p, ground_spot);
};

// Spawn dispatcher called from PutClientInServer (replaces Spawn_CheckKart on Downtown)
void(entity p, entity ground_spot) Para_CheckSpawn =
{
	local float r, veh_share;
	local vector sky_org;

	if (!Para_IsDowntown () || autocvar_bm_paraspawn <= 0 || CTF_ENABLED || intermission_running || cvar ("bm_kartmode") > 0)
	{
		Spawn_CheckKart (p, ground_spot);
		return;
	}

	if (p.ishuman == 1)
	{
		r = random ();
		veh_share = bound (0, autocvar_bm_parakart, 1.0);
		// Default (bm_parakart 0.27): ~15% street kart, ~27% sky vehicle (kart / van / tank), ~58% on-foot parachute;
		// setting bm_parakart >= 1 forces 100% sky-vehicle drops.
		if (veh_share < 1.0 && r < 0.15)
		{
			if (!gk_spawn_scanned)
				Spawn_KartScan ();
			if (ground_spot != world && Spawn_KartYaw (ground_spot) >= 0)
			{
				Spawn_CheckKart (p, ground_spot);
				return;
			}
		}
		else if (veh_share >= 1.0 || r < 0.15 + veh_share)
		{
			if (Para_LaunchVehChoice (p, ground_spot))
				return;
		}
		sky_org = Para_PickSkyOrigin (p, ground_spot, 0);
		Para_StartFootDrop (p, sky_org, para_pick_yaw, Veh_Fwd (para_pick_yaw) * 280 + '0 0 -80');
		return;
	}

	// Bots: ~45% parachute in from the sky (20% of those in a sky-kart / van / tank)
	if (random () < bound (0, autocvar_bm_parabot, 1))
	{
		if (random () < 0.20 && Para_LaunchVehChoice (p, ground_spot))
			return;
		sky_org = Para_PickSkyOrigin (p, ground_spot, 0);
		Para_StartFootDrop (p, sky_org, para_pick_yaw, Veh_Fwd (para_pick_yaw) * 280 + '0 0 -80');
		return;
	}
	Spawn_CheckKart (p, ground_spot);
};
