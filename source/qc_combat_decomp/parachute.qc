#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
SKY-PARACHUTE SPAWN SYSTEM (parachute.qc)

Spawns players & bots high in the sky over Bakersfield Downtown holding a
ram-air parachute (on foot or inside a Go-Kart) in 3rd-person view, with
Fortnite-style cut/skydive/re-deploy controls and seamless touchdown.
================
*/

float	para_pick_yaw;

void() Para_Precache =
{
	if (para_precached)
		return;
	para_precached = TRUE;

	precache_model ("progs/parachute.md3");
	precache_model ("progs/parachute_kart.md3");
	precache_model ("progs/para_ranger.md3");
	precache_model ("progs/spike.mdl");

	// Reuse already-precached sounds (0 extra sound precache slots on bakersfielddowntown)
	precache_sound ("jetpack/swoosh.wav");
	precache_sound ("john_bird/swoop.wav");
	precache_sound ("eric_cannon/sky_wind.wav");
	precache_sound ("ambience/windfly.wav");
	precache_sound ("misc/null.wav");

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

// Shared canopy animation frame picker for both on-foot & Go-Kart parachutes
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

// Verify (x, y, z) has open headroom for the canopy and >= 1,000u of clear sky drop below
float(vector org, float is_kart) Para_SkySpotValid =
{
	local vector mins, maxs, up_end, dn_end;
	local float top_need;

	if (pointcontents (org) != CONTENT_EMPTY)
		return FALSE;
	mins = is_kart ? '-34 -34 -20' : '-20 -20 -26';
	maxs = is_kart ? '34 34 182' : '20 20 138';
	top_need = is_kart ? 185 : 142;

	tracebox (org, mins, maxs, org, TRUE, world);
	if (trace_startsolid || trace_allsolid)
		return FALSE;

	up_end = org + '0 0 1' * top_need;
	traceline (org, up_end, TRUE, world);
	if (trace_startsolid || trace_fraction < 1)
		return FALSE;

	dn_end = org - '0 0 1200';
	tracebox (org, '-28 -28 -24', '28 28 32', dn_end, TRUE, world);
	if (trace_startsolid || trace_fraction < 0.78)
		return FALSE;

	return TRUE;
};

// Pick a high sky origin offset around the active combat area, facing toward the fight
vector(entity p, entity ground_spot, float is_kart) Para_PickSkyOrigin =
{
	local vector tgt, cand, dir;
	local float i, ang, dist, z;

	tgt = Para_CombatTarget (p, ground_spot);
	i = 0;
	while (i < 18)
	{
		ang = random () * 360;
		dist = 650 + random () * 700;
		makevectors ('0 1 0' * ang);
		cand = tgt + v_forward * dist;
		cand_x = bound (-12600, cand_x, -1200);
		cand_y = bound (-5600, cand_y, 3800);
		z = 1780 + random () * 340;
		cand_z = z;
		if (Para_SkySpotValid (cand, is_kart))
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
		cand_z = 1850;
		if (Para_SkySpotValid (cand, is_kart))
		{
			dir = tgt - cand;
			dir_z = 0;
			para_pick_yaw = (vlen (dir) > 16) ? Para_NormYaw (vectoyaw (dir)) : ground_spot.angles_y;
			return cand;
		}
		para_pick_yaw = ground_spot.angles_y;
		return ground_spot.origin + '0 0 1';
	}
	para_pick_yaw = 0;
	return '-5800 -600 1850';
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
		if (own.classname != "misc_gokart" || !own.gk_para_on)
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
	local entity b, ch, cam;
	local vector ang;

	Para_Reset (p);
	Para_Precache ();

	setorigin (p, sky_org);
	setsize (p, VEC_HULL_MIN, VEC_HULL_MAX);
	p.velocity = vel0;
	p.movetype = MOVETYPE_FLY;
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
	p.para_cam_dist = 164;
	p.para_wind_t = 0;
	p.para_hint_t = 0;
	p.para_bot_tgt = Para_CombatTarget (p, world);

	ang = '0 0 0';
	ang_x = 18;		// slight downward gaze toward Downtown below
	ang_y = p.para_yaw;
	p.angles = ang;
	p.v_angle = ang;
	p.fixangle = TRUE;

	b = spawn ();
	b.classname = "para_body";
	b.owner = p;
	b.movetype = MOVETYPE_NONE;
	b.solid = SOLID_NOT;
	b.takedamage = DAMAGE_NO;
	setmodel (b, "progs/para_ranger.md3");
	setsize (b, '0 0 0', '0 0 0');
	setorigin (b, p.origin);
	b.angles = '0 1 0' * p.para_yaw;
	b.think = Para_EntityWatchdog;
	b.nextthink = time + 0.15;
	p.para_body = b;

	ch = spawn ();
	ch.classname = "para_chute";
	ch.owner = p;
	ch.movetype = MOVETYPE_NONE;
	ch.solid = SOLID_NOT;
	ch.takedamage = DAMAGE_NO;
	setmodel (ch, "progs/parachute.md3");
	setsize (ch, '0 0 0', '0 0 0');
	setorigin (ch, p.origin);
	ch.angles = '0 1 0' * p.para_yaw;
	ch.think = Para_EntityWatchdog;
	ch.nextthink = time + 0.15;
	p.para_chute = ch;

	if (clienttype (p) == FD_CLIENTTYPE_REAL)
	{
		cam = spawn ();
		cam.classname = "para_cam";
		cam.owner = p;
		cam.movetype = MOVETYPE_NONE;
		cam.solid = SOLID_NOT;
		cam.alpha = 0.01;
		cam.scale = 0.01;
		setmodel (cam, "progs/spike.mdl");
		setsize (cam, '0 0 0', '0 0 0');
		setorigin (cam, p.origin + '0 0 36');
		cam.think = Para_EntityWatchdog;
		cam.nextthink = time + 0.15;
		p.para_cam = cam;
		p.clientcamera = cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);		// svc_setview
		WriteEntity (MSG_ONE, cam);

		sound7 (p, CHAN_VOICE, "jetpack/swoosh.wav", 0.9, ATTN_NORM, 125);
		centerprint (p, "PARACHUTE DROP\nWASD+Mouse: Glide   SPACE: Cut / Re-deploy");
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
	p.para_safe_t = time + 1.0;
	p.jump_flag = 0;
	p.movetype = MOVETYPE_WALK;
	p.gravity = 1;
	p.effects = p.effects - (p.effects & EF_NODRAW);
	p.alpha = 1;
	p.attack_finished = time + 0.15;
	Para_RestoreView (p);

	sound7 (p, CHAN_VOICE, "jetpack/swoosh.wav", 0.55, ATTN_NORM, 92);
	if (para_fx_smoke > 0)
		pointparticles (para_fx_smoke, p.origin - '0 0 18', '0 0 35', 2);

	oldself = self;
	self = p;
	W_SetCurrentAmmo ();
	self = oldself;
	if (clienttype (p) == FD_CLIENTTYPE_REAL)
		centerprint (p, "");
};

// Called by FrikBot frame loop so parachuting bots steer smoothly toward the fight
void() Para_BotSteer =
{
	local vector dir, tgt;
	local float want_yaw, d;

	if (!self.para_on && self.veh_van == world)
		return;
	tgt = Para_CombatTarget (self, world);
	if (vlen (tgt - self.origin) < 120)
		tgt = self.para_bot_tgt;
	dir = tgt - self.origin;
	dir_z = 0;
	if (vlen (dir) > 16)
	{
		want_yaw = Para_NormYaw (vectoyaw (dir));
		d = Para_AngDelta (self.v_angle_y, want_yaw);
		self.v_angle_y = Para_NormYaw (self.v_angle_y + bound (-160 * frametime, d, 160 * frametime));
	}
	self.v_angle_x = 18;
	self.movement_x = 400;
	self.movement_y = 0;
	self.movement_z = 0;
	self.button0 = 0;
	self.button2 = 0;
};

// Check ground proximity for auto-redeploy or landing
float(entity p, float is_kart) Para_GroundDist =
{
	local vector mins, maxs;

	mins = is_kart ? '-24 -24 -16' : '-16 -16 -24';
	maxs = is_kart ? '24 24 24' : '16 16 32';
	tracebox (p.origin, mins, maxs, p.origin - '0 0 300', TRUE, p);
	if (trace_startsolid)
		return 0;
	if (trace_fraction >= 1)
		return 300;
	return trace_fraction * 300;
};

float() Para_Frame =
{
	local float dt, spc, spc_edge, cr, cr_edge, fwd_in, str_in, pitch_fac;
	local float target_spd, target_vz, bank_tgt, pitch_tgt, d_yaw, gdist;
	local vector flat_fwd, flat_rgt, wish_xy, vel_xy;

	if (!self.para_on)
		return FALSE;

	if (self.health <= 0 || self.deadflag || self.veh_van != world || self.mmt_tank != world || self.jb_vehicle != world || self.rr_vehicle != world || EricCannon_Active (self))
	{
		Para_Reset (self);
		return FALSE;
	}

	dt = frametime;
	if (dt < 0.001) dt = 0.001;
	if (dt > 0.05) dt = 0.05;

	if (self.ishuman != 1)
		Para_BotSteer ();

	self.movetype = MOVETYPE_FLY;
	self.solid = SOLID_SLIDEBOX;
	self.effects = self.effects | EF_NODRAW;
	self.alpha = 0.01;
	self.weaponmodel = "";
	self.para_safe_t = time + 1.0;
	self.jump_flag = 0;

	// Check touchdown (after brief 0.20s spawn grace)
	gdist = Para_GroundDist (self, FALSE);
	if (time > self.para_spawn_t + 0.20)
	{
		if ((self.flags & FL_ONGROUND) || self.waterlevel >= 2 || gdist <= 4)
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
			sound7 (self, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.85, ATTN_NORM, 80);
		}
		else if (gdist > 250)
		{
			self.para_state = PARA_GLIDE;
			self.para_open_t = time;
			self.velocity_z = max (self.velocity_z, -240);
			sound7 (self, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.95, ATTN_NORM, 125);
			sound7 (self, CHAN_AUTO, "john_bird/swoop.wav", 0.65, ATTN_NORM, 115);
		}
	}

	// Auto-redeploy safety ~250u above street/roof while skydiving
	if (self.para_state == PARA_DIVE && gdist <= 250)
	{
		self.para_state = PARA_GLIDE;
		self.para_open_t = time;
		self.velocity_z = max (self.velocity_z, -240);
		sound7 (self, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.95, ATTN_NORM, 125);
	}

	// Wind loop sound + subtle HUD prompt
	if (clienttype (self) == FD_CLIENTTYPE_REAL)
	{
		if (time >= self.para_wind_t)
		{
			self.para_wind_t = time + 1.35;
			if (self.para_state == PARA_DIVE)
				sound7 (self, PARA_CHUTE_CHAN, "eric_cannon/sky_wind.wav", 0.65, ATTN_NORM, 112);
			else
				sound7 (self, PARA_CHUTE_CHAN, "ambience/windfly.wav", 0.45, ATTN_NORM, 100);
		}
		if (time >= self.para_hint_t)
		{
			self.para_hint_t = time + 1.2;
			if (self.para_state == PARA_DIVE)
				centerprint (self, "SKYDIVING\nSPACE: Re-deploy Parachute");
			else
				centerprint (self, "PARACHUTING\nWASD+Mouse: Glide   SPACE: Skydive");
		}
	}

	// Flight steering
	makevectors ('0 1 0' * self.v_angle_y);
	flat_fwd = v_forward;
	flat_rgt = v_right;
	fwd_in = bound (-1, self.movement_x / 160, 1);
	str_in = bound (-1, self.movement_y / 160, 1);
	pitch_fac = bound (-1, self.v_angle_x / 45, 1);		// +1 looking down, -1 looking up

	if (self.para_state == PARA_GLIDE)
	{
		if (fwd_in > 0.1)
			target_spd = 430 + 130 * max (0, pitch_fac);
		else if (fwd_in < -0.1)
			target_spd = 140;
		else
			target_spd = 260 + 70 * max (0, pitch_fac);

		target_vz = -145 - 85 * max (0, pitch_fac);
		if (fwd_in < -0.1)
			target_vz = -95;

		wish_xy = flat_fwd * (fwd_in >= -0.1 ? target_spd : target_spd * 0.6) + flat_rgt * (str_in * 240);
		if (fwd_in <= 0.1 && fwd_in >= -0.1 && fabs (str_in) < 0.1)
			wish_xy = flat_fwd * 220;

		bank_tgt = -str_in * 22;
		pitch_tgt = (fwd_in < -0.1) ? 10 : (-8 * max (0, pitch_fac) - 4 * max (0, fwd_in));
	}
	else
	{
		// Fast belly-down skydive
		target_spd = 440 + 100 * max (0, pitch_fac);
		target_vz = -660;
		wish_xy = flat_fwd * (fwd_in * target_spd + ((fabs (fwd_in) < 0.1) ? 260 : 0)) + flat_rgt * (str_in * 280);
		bank_tgt = -str_in * 26;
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

	Para_SyncVisuals (self);
	return TRUE;
};

// ================================================================
// GO-KART + PARACHUTE SKY-DROP
// ================================================================

void(entity v) Para_KartSync =
{
	local float flaring;

	if (!v.gk_para_on)
		return;
	if (v.gk_para_ent == world || bm_wasfreed (v.gk_para_ent))
		return;
	setorigin (v.gk_para_ent, v.origin);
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
		if (land_fx)
		{
			sound7 (v, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.7, ATTN_NORM, 92);
			if (para_fx_smoke > 0)
				pointparticles (para_fx_smoke, v.origin + '0 0 36', '0 0 40', 3);
		}
	}
};

void(entity p, entity v) Para_KartBailToChute =
{
	local vector exit_org, exit_vel;
	local float yaw;

	yaw = v.angles_y;
	exit_org = v.origin + '0 0 38';
	exit_vel = v.velocity * 0.75 + '0 0 110';

	// Release driver from the kart cleanly without forcing ground exit spot checks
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

// Returns TRUE while the kart is still airborne under parachute control; FALSE once landed & detached
float(entity p, entity v, float dt, float thr, float brk, float steer_in, float spc_edge, float crouch_edge, float is_boosted) Para_KartDriveStep =
{
	local float gdist, target_spd, target_vz, turn_deg, yaw1, pitch_tgt, roll_tgt;
	local vector fwd, wish_xy, vel_xy, org1;

	if (!v.gk_para_on)
		return FALSE;

	if (p.ishuman != 1)
	{
		Para_BotSteer ();
		thr = bound (0, p.movement_x / 160, 1);
		brk = 0;
		steer_in = bound (-1, Para_AngDelta (v.angles_y, p.v_angle_y) / -45, 1);
		spc_edge = FALSE;
		crouch_edge = FALSE;
	}

	gdist = Para_GroundDist (v, TRUE);
	if (time > v.gk_para_spawn_t + 0.25)
	{
		tracebox (v.origin + '0 0 12', '-22 -22 -12', '22 22 24', v.origin - '0 0 6', TRUE, v);
		if (pointcontents (v.origin) == CONTENT_WATER || (!trace_startsolid && trace_fraction < 1))
		{
			Para_KartDetach (v, TRUE);
			v.veh_vz = max (v.veh_vz, -120);
			if (clienttype (p) == FD_CLIENTTYPE_REAL)
				centerprint (p, "TOUCHDOWN! Go-Kart ready!");
			return FALSE;
		}
	}

	// SPACE or Crouch cuts/re-deploys the kart parachute
	if (spc_edge || crouch_edge)
	{
		if (v.gk_para_state == PARA_GLIDE)
		{
			v.gk_para_state = PARA_DIVE;
			sound7 (v, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.9, ATTN_NORM, 78);
		}
		else if (gdist > 260)
		{
			v.gk_para_state = PARA_GLIDE;
			v.gk_para_open_t = time;
			v.veh_vz = max (v.veh_vz, -260);
			sound7 (v, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.95, ATTN_NORM, 122);
		}
	}

	// Auto-redeploy safety ~260u above street/roof while diving
	if (v.gk_para_state == PARA_DIVE && gdist <= 260)
	{
		v.gk_para_state = PARA_GLIDE;
		v.gk_para_open_t = time;
		v.veh_vz = max (v.veh_vz, -260);
		sound7 (v, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.95, ATTN_NORM, 122);
	}

	// Wind audio & compact HUD hint
	if (clienttype (p) == FD_CLIENTTYPE_REAL && time >= v.gk_para_wind_t)
	{
		v.gk_para_wind_t = time + 1.35;
		sound7 (v, PARA_CHUTE_CHAN, (v.gk_para_state == PARA_DIVE) ? "eric_cannon/sky_wind.wav" : "ambience/windfly.wav", 0.55, ATTN_NORM, 104);
		centerprint (p, (v.gk_para_state == PARA_DIVE)
			? "SKY-KART DIVING\nSPACE: Re-deploy   H: Bail Out"
			: "SKY-KART DROP\nWASD: Steer   SHIFT: Nitro   SPACE: Cut   H: Bail");
	}

	// Steering & bank
	turn_deg = (v.gk_para_state == PARA_DIVE) ? 105 : 120;
	yaw1 = Para_NormYaw (v.angles_y - steer_in * turn_deg * dt);
	fwd = Veh_Fwd (yaw1);

	if (v.gk_para_state == PARA_GLIDE)
	{
		target_spd = (brk > 0.1) ? 180 : (360 + 240 * thr);
		if (is_boosted)
			target_spd = 960;
		target_vz = (brk > 0.1) ? -105 : (-155 - 55 * thr);
		pitch_tgt = (brk > 0.1) ? 8 : (-6 * thr);
		roll_tgt = -steer_in * 18;
	}
	else
	{
		target_spd = is_boosted ? 1020 : (440 + 220 * thr);
		target_vz = -680;
		pitch_tgt = -20;
		roll_tgt = -steer_in * 24;
	}

	wish_xy = fwd * target_spd;
	vel_xy = v.velocity;
	vel_xy_z = 0;
	vel_xy = vel_xy + (wish_xy - vel_xy) * min (1, dt * 4.2);
	v.veh_vz = v.veh_vz + (target_vz - v.veh_vz) * min (1, dt * (v.gk_para_state == PARA_DIVE ? 4.2 : 6.0));
	v.velocity_x = vel_xy_x;
	v.velocity_y = vel_xy_y;
	v.velocity_z = v.veh_vz;
	v.gk_speed = vlen (vel_xy);

	// Swept collision move so the sky-kart never clips inside skyscrapers
	org1 = v.origin + v.velocity * dt;
	tracebox (v.origin + '0 0 18', '-24 -24 -14', '24 24 24', org1 + '0 0 18', FALSE, v);
	if (trace_startsolid || trace_fraction < 1)
	{
		org1 = trace_endpos - '0 0 18';
		if (trace_plane_normal_z < 0.7)
		{
			v.velocity_x = v.velocity_x * 0.25;
			v.velocity_y = v.velocity_y * 0.25;
		}
	}
	setorigin (v, org1);
	v.angles_y = yaw1;
	v.angles_x = v.angles_x + (pitch_tgt - v.angles_x) * min (1, dt * 6.0);
	v.angles_z = v.angles_z + (roll_tgt - v.angles_z) * min (1, dt * 7.0);
	v.veh_air = TRUE;

	GK_ThinkAnim (v);
	Para_KartSync (v);
	Veh_DriveBounds (v);
	setorigin (p, v.origin + '0 0 16');
	p.velocity = '0 0 0';
	GK_DriveCamera (p, v, dt);
	if (p.ishuman == 1)
	{
		p.gk_st_speed = floor (v.gk_speed + 0.5);
		p.gk_st_nitro = floor (bound (0, v.gk_nitro, 100) + 0.5);
		p.gk_st_flags = 1 | 4 | (is_boosted ? 2 : 0);
	}
	return TRUE;
};

float(entity p, entity ground_spot) Para_StartKartDrop =
{
	local float k;
	local vector sky_org;
	local entity v, ch;

	k = Spawn_KartKind ();
	if (k < 0)
		return FALSE;

	Para_Precache ();
	sky_org = Para_PickSkyOrigin (p, ground_spot, TRUE);
	v = Veh_SpawnDynamic (k, sky_org, para_pick_yaw);
	if (v == world)
		return FALSE;
	v.gk_spawned = TRUE;

	Veh_Enter (p, v);
	p.veh_camera = 1;			// force 3rd-person view so parachute + kart + downtown are visible
	p.veh_cam_dist = 205;
	v.gk_para_on = TRUE;
	v.gk_para_state = PARA_GLIDE;
	v.gk_para_open_t = time;
	v.gk_para_spawn_t = time;
	v.gk_para_wind_t = 0;
	v.veh_air = TRUE;
	v.veh_vz = -110;
	v.velocity = Veh_Fwd (para_pick_yaw) * 320 + '0 0 -110';

	ch = spawn ();
	ch.classname = "para_kart_chute";
	ch.owner = v;
	ch.movetype = MOVETYPE_NONE;
	ch.solid = SOLID_NOT;
	ch.takedamage = DAMAGE_NO;
	setmodel (ch, "progs/parachute_kart.md3");
	setsize (ch, '0 0 0', '0 0 0');
	setorigin (ch, v.origin);
	ch.angles = v.angles;
	ch.think = Para_EntityWatchdog;
	ch.nextthink = time + 0.15;
	v.gk_para_ent = ch;

	Para_KartSync (v);
	GK_DriveCamera (p, v, 0.02);
	sound7 (v, PARA_CHUTE_CHAN, "jetpack/swoosh.wav", 0.95, ATTN_NORM, 120);
	if (clienttype (p) == FD_CLIENTTYPE_REAL)
		centerprint (p, "SKY-KART DROP!\nWASD: Steer   SHIFT: Nitro   SPACE: Cut   H: Bail");
	return TRUE;
};

// Spawn dispatcher called from PutClientInServer (replaces Spawn_CheckKart on Downtown)
void(entity p, entity ground_spot) Para_CheckSpawn =
{
	local float r, kart_share;
	local vector sky_org;

	if (!Para_IsDowntown () || autocvar_bm_paraspawn <= 0 || CTF_ENABLED || intermission_running || cvar ("bm_kartmode") > 0)
	{
		Spawn_CheckKart (p, ground_spot);
		return;
	}

	if (p.ishuman == 1)
	{
		r = random ();
		kart_share = bound (0, autocvar_bm_parakart, 1.0);
		// Default (bm_parakart 0.20): 20% street kart, 20% sky-kart parachute, 60% on-foot parachute;
		// setting bm_parakart >= 1 forces 100% sky-kart drops.
		if (kart_share < 1.0 && r < 0.20)
		{
			if (!gk_spawn_scanned)
				Spawn_KartScan ();
			if (ground_spot != world && Spawn_KartYaw (ground_spot) >= 0)
			{
				Spawn_CheckKart (p, ground_spot);
				return;
			}
			// Spot has no kart room: give them a sky parachute instead
		}
		else if (kart_share >= 1.0 || r < 0.20 + kart_share)
		{
			if (Para_StartKartDrop (p, ground_spot))
				return;
		}
		sky_org = Para_PickSkyOrigin (p, ground_spot, FALSE);
		Para_StartFootDrop (p, sky_org, para_pick_yaw, Veh_Fwd (para_pick_yaw) * 280 + '0 0 -80');
		return;
	}

	// Bots: ~45% parachute in from the sky (15% of those in a sky-kart), ~55% normal ground/kart spawn
	if (random () < bound (0, autocvar_bm_parabot, 1))
	{
		if (random () < 0.15 && Para_StartKartDrop (p, ground_spot))
			return;
		sky_org = Para_PickSkyOrigin (p, ground_spot, FALSE);
		Para_StartFootDrop (p, sky_org, para_pick_yaw, Veh_Fwd (para_pick_yaw) * 280 + '0 0 -80');
		return;
	}
	Spawn_CheckKart (p, ground_spot);
};
