#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
CUSTOM FLYING VEHICLES (fly_vehicles.qc)
  1. Janky Propeller Plane (FV_PLANE)
  2. Eric's Head           (FV_ERIC)
  3. Will Riding Mega Man  (FV_WILL)

Matches Winged John's 3D flight, mouse-carve speed, Shift boost, R crazy flip,
SkyPad launch, 12-round projectile dogfighting, hurt flail, AI dogfighter, and
adds an out-of-control spiraling crash sequence on shootdown!
================
*/

void() FV_IdleThink;
void(entity attacker, float take) FV_Pain;
void() FV_Die;
void() FV_CrashThink;
void() FV_DieBlast;
void() FV_ProjTouch;

void() FlyVeh_Precache =
{
	if (fv_precached)
		return;
	fv_precached = TRUE;
	Veh_PrecacheSndShared ();		// damage smoke and fire

	precache_model ("progs/fv_jankyplane.md3");
	precache_model ("progs/fv_janky_bolt.md3");
	precache_model ("progs/fv_erichead.md3");
	precache_model ("progs/fv_fourloko.md3");
	precache_model ("progs/fv_willmegaman.md3");
	precache_model ("progs/fv_minibar.md3");
	precache_model ("progs/spike.mdl");
	precache_model ("progs/player_torso.mdl");

	// Janky Propeller Plane SFX
	precache_sound ("flyvehicles/plane_putter1.wav");
	precache_sound ("flyvehicles/plane_putter2.wav");
	precache_sound ("flyvehicles/plane_putter3.wav");
	precache_sound ("flyvehicles/plane_takeoff.wav");
	precache_sound ("flyvehicles/plane_boost.wav");
	precache_sound ("flyvehicles/plane_fire.wav");
	precache_sound ("flyvehicles/plane_bolt_hit.wav");
	precache_sound ("flyvehicles/plane_hit.wav");
	precache_sound ("flyvehicles/plane_flip.wav");
	precache_sound ("flyvehicles/plane_horn.wav");
	precache_sound ("flyvehicles/plane_crash.wav");

	// Eric's Head SFX
	precache_sound ("flyvehicles/eric_flap1.wav");
	precache_sound ("flyvehicles/eric_flap2.wav");
	precache_sound ("flyvehicles/eric_flap3.wav");
	precache_sound ("flyvehicles/eric_takeoff.wav");
	precache_sound ("flyvehicles/eric_boost.wav");
	precache_sound ("flyvehicles/eric_fire.wav");
	precache_sound ("flyvehicles/eric_loko_hit.wav");
	precache_sound ("flyvehicles/eric_hit.wav");
	precache_sound ("flyvehicles/eric_flip.wav");
	precache_sound ("flyvehicles/eric_voice1.wav");
	precache_sound ("flyvehicles/eric_voice2.wav");
	precache_sound ("flyvehicles/eric_voice3.wav");
	precache_sound ("flyvehicles/eric_voice4.wav");
	precache_sound ("flyvehicles/eric_voice5.wav");
	precache_sound ("flyvehicles/eric_voice6.wav");
	precache_sound ("flyvehicles/eric_crash.wav");

	// Will Riding Mega Man SFX
	precache_sound ("flyvehicles/will_hum1.wav");
	precache_sound ("flyvehicles/will_hum2.wav");
	precache_sound ("flyvehicles/will_hum3.wav");
	precache_sound ("flyvehicles/will_takeoff.wav");
	precache_sound ("flyvehicles/will_boost.wav");
	precache_sound ("flyvehicles/will_fire.wav");
	precache_sound ("flyvehicles/will_bar_hit.wav");
	precache_sound ("flyvehicles/will_hit.wav");
	precache_sound ("flyvehicles/will_flip.wav");
	precache_sound ("flyvehicles/will_horn.wav");
	precache_sound ("flyvehicles/will_crash.wav");
};

float(entity p) FlyVeh_Flying =
{
	return p.fv_vehicle != world;
};

float(float a) FV_NormAngle =
{
	while (a > 180)
		a = a - 360;
	while (a < -180)
		a = a + 360;
	return a;
};

string(float kind) FV_KindName =
{
	if (kind == FV_PLANE) return "Janky Propeller Plane";
	if (kind == FV_ERIC)  return "Eric's Head";
	return "Will Riding Mega Man";
};

string(float kind) FV_ClassnameForKind =
{
	if (kind == FV_PLANE) return "misc_vehicle_jankyplane";
	if (kind == FV_ERIC)  return "misc_vehicle_erichead";
	return "misc_vehicle_willmegaman";
};

string(float kind) FV_ModelForKind =
{
	if (kind == FV_PLANE) return "progs/fv_jankyplane.md3";
	if (kind == FV_ERIC)  return "progs/fv_erichead.md3";
	return "progs/fv_willmegaman.md3";
};

string(float kind) FV_ProjModelForKind =
{
	if (kind == FV_PLANE) return "progs/fv_janky_bolt.md3";
	if (kind == FV_ERIC)  return "progs/fv_fourloko.md3";
	return "progs/fv_minibar.md3";
};

string(float kind) FV_SoundTakeoff =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_takeoff.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_takeoff.wav";
	return "flyvehicles/will_takeoff.wav";
};

string(float kind) FV_SoundBoost =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_boost.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_boost.wav";
	return "flyvehicles/will_boost.wav";
};

string(float kind) FV_SoundFire =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_fire.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_fire.wav";
	return "flyvehicles/will_fire.wav";
};

string(float kind) FV_SoundProjHit =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_bolt_hit.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_loko_hit.wav";
	return "flyvehicles/will_bar_hit.wav";
};

string(float kind) FV_SoundHit =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_hit.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_hit.wav";
	return "flyvehicles/will_hit.wav";
};

string(float kind) FV_SoundFlip =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_flip.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_flip.wav";
	return "flyvehicles/will_flip.wav";
};

string(float kind) FV_SoundCrash =
{
	if (kind == FV_PLANE) return "flyvehicles/plane_crash.wav";
	if (kind == FV_ERIC)  return "flyvehicles/eric_crash.wav";
	return "flyvehicles/will_crash.wav";
};

void(entity fv, float vol, float pitch_pct) FV_PlayCycleSfx =
{
	local string s;

	fv.fv_flap_idx = fv.fv_flap_idx + 1;
	if (fv.fv_flap_idx > 2)
		fv.fv_flap_idx = 0;

	if (fv.fv_kind == FV_PLANE)
	{
		if (fv.fv_flap_idx == 0)      s = "flyvehicles/plane_putter1.wav";
		else if (fv.fv_flap_idx == 1) s = "flyvehicles/plane_putter2.wav";
		else                          s = "flyvehicles/plane_putter3.wav";
	}
	else if (fv.fv_kind == FV_ERIC)
	{
		if (fv.fv_flap_idx == 0)      s = "flyvehicles/eric_flap1.wav";
		else if (fv.fv_flap_idx == 1) s = "flyvehicles/eric_flap2.wav";
		else                          s = "flyvehicles/eric_flap3.wav";
	}
	else
	{
		if (fv.fv_flap_idx == 0)      s = "flyvehicles/will_hum1.wav";
		else if (fv.fv_flap_idx == 1) s = "flyvehicles/will_hum2.wav";
		else                          s = "flyvehicles/will_hum3.wav";
	}
	sound7 (fv, CHAN_BODY, s, vol, 0.65, pitch_pct);
};

string(entity fv) FV_PickEricVoice =
{
	local float idx;

	// Cycle across Canis Lupus & internet lag clips without repeating back-to-back
	idx = floor (random () * 6);
	if (idx == fv.fv_voice_idx)
		idx = idx + 1;
	if (idx >= 6)
		idx = 0;
	fv.fv_voice_idx = idx;
	if (idx == 0) return "flyvehicles/eric_voice1.wav";	// canislupusfantasy2
	if (idx == 1) return "flyvehicles/eric_voice3.wav";	// CanisLupusFantasy
	if (idx == 2) return "flyvehicles/eric_voice4.wav";	// canislupusfantasyooooo
	if (idx == 3) return "flyvehicles/eric_voice5.wav";	// heyericwhatsup
	if (idx == 4) return "flyvehicles/eric_voice6.wav";	// internet (fed up with internet lag)
	return "flyvehicles/eric_voice2.wav";				// doppler_scream
};

void(entity fv) FV_PlayHornOrVoice =
{
	local string s;

	if (fv.fv_kind == FV_PLANE)
	{
		s = "flyvehicles/plane_horn.wav";
		fv.fv_voice_t = time + 18.0 + random () * 14.0;
	}
	else if (fv.fv_kind == FV_ERIC)
	{
		s = FV_PickEricVoice (fv);
		fv.fv_voice_t = time + 6.0 + random () * 4.0;
	}
	else
	{
		s = "flyvehicles/will_horn.wav";
		fv.fv_voice_t = time + 18.0 + random () * 14.0;
	}

	sound (fv, CHAN_VOICE, s, 1, 0.50);
};

vector(entity fv, vector ofs) FV_LocalToWorld =
{
	local vector ang;

	ang_x = 0 - fv.angles_x;
	ang_y = fv.angles_y;
	ang_z = fv.angles_z;
	makevectors (ang);
	return fv.origin + v_forward * ofs_x - v_right * ofs_y + v_up * ofs_z;
};

// ---------------------------------------------------------------- Projectiles & FX

void(entity fv, entity attacker, vector muz, vector dir, float shot_spd, float base_dmg) FV_LaunchProjectile =
{
	local entity p;
	local float fx_tr;

	sound7 (fv, CHAN_WEAPON, FV_SoundFire (fv.fv_kind), 0.92, 0.65, 95 + random () * 12);

	p = spawn ();
	p.classname = "fv_projectile";
	p.owner = fv;
	p.fv_summoner = attacker;
	p.fv_kind = fv.fv_kind;
	p.cnt = base_dmg;
	p.movetype = MOVETYPE_FLYMISSILE;
	p.solid = SOLID_BBOX;
	setmodel (p, FV_ProjModelForKind (fv.fv_kind));
	setsize (p, '-4 -4 -4', '4 4 4');
	setorigin (p, muz);
	p.velocity = dir * shot_spd;
	p.angles = vectoangles (dir);

	if (fv.fv_kind == FV_PLANE)
	{
		p.avelocity = '900 120 180';
		p.scale = 1.05;
		if (veh_fx_smoke > 0)
			p.traileffectnum = veh_fx_smoke;
	}
	else if (fv.fv_kind == FV_ERIC)
	{
		p.avelocity = '420 560 320';
		p.scale = 1.05;
		fx_tr = particleeffectnum ("jb_fx_bottle_trail");
		if (fx_tr > 0)
			p.traileffectnum = fx_tr;
	}
	else
	{
		p.avelocity = '540 240 420';
		p.scale = 1.0;
		if (veh_fx_sparks > 0)
			p.traileffectnum = veh_fx_sparks;
	}

	p.touch = FV_ProjTouch;
	p.think = SUB_Remove;
	p.nextthink = time + 3.2;
};

void(vector org, float kind) FV_SpawnImpactMarker =
{
	local entity e;
	local float fx_id;

	e = spawn ();
	e.classname = "fv_impact_pop";
	e.solid = SOLID_NOT;
	e.movetype = MOVETYPE_NONE;
	setorigin (e, org);
	sound7 (e, CHAN_AUTO, FV_SoundProjHit (kind), 0.90, 0.72, 95 + random () * 12);

	if (kind == FV_ERIC)
	{
		fx_id = particleeffectnum ("jb_fx_mist_pop");
		if (fx_id > 0)
			pointparticles (fx_id, org, '0 0 0', 1);
	}
	else if (kind == FV_WILL)
	{
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, org, '0 0 80', 2);
		WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
		WriteByte (MSG_BROADCAST, TE_SPIKE);
		WriteCoord (MSG_BROADCAST, org_x);
		WriteCoord (MSG_BROADCAST, org_y);
		WriteCoord (MSG_BROADCAST, org_z);
	}
	else
	{
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, org, '0 0 40', 1);
		if (veh_fx_smoke > 0)
			pointparticles (veh_fx_smoke, org, '0 0 24', 1);
	}

	e.think = SUB_Remove;
	e.nextthink = time + 1.2;
};

void() FV_ProjTouch =
{
	local vector org, push;
	local entity atk, head;
	local float base_dmg, hit_dmg, sp_dmg, d, is_foot;

	if (other == self.owner || (self.fv_summoner != world && other == self.fv_summoner))
		return;
	if (pointcontents (self.origin) == CONTENT_SKY)
	{
		remove (self);
		return;
	}

	if (vlen (self.velocity) > 1)
		org = self.origin - normalize (self.velocity) * 12 + '0 0 6';
	else
		org = self.origin + '0 0 6';

	atk = self.fv_summoner;
	if (atk != world && (bm_wasfreed (atk) || atk.classname != "player"))
		atk = world;
	if (atk == world)
		atk = self.owner;
	if (atk != world && bm_wasfreed (atk))
		atk = world;

	base_dmg = (self.cnt > 0) ? self.cnt : 28;
	FV_SpawnImpactMarker (org, self.fv_kind);

	if (self.fv_kind == FV_ERIC)
		JB_SpawnMistCloud (org, atk, 1.8);

	fv_inflicting = 1;
	if (other != world && other.takedamage && other.health > 0)
	{
		if (other.fv_pilot == world || other.fv_pilot != atk)
		{
			is_foot = (other.classname == "player" && other.fv_vehicle == world && other.jb_vehicle == world);
			hit_dmg = is_foot ? 6 : base_dmg;
			if (other.movetype == MOVETYPE_WALK || other.movetype == MOVETYPE_STEP || other.movetype == MOVETYPE_TOSS)
			{
				push = normalize (self.velocity);
				push_z = max (0.28, push_z);
				other.flags = other.flags - (other.flags & FL_ONGROUND);
				other.velocity = other.velocity + normalize (push) * ((self.fv_kind == FV_WILL) ? 320 : 210) + '0 0 70';
			}
			T_Damage (other, self, (atk != world) ? atk : self, hit_dmg);
			if (self.fv_kind == FV_ERIC)
				JB_ApplyStickySlow (other, 1.5);
			if (atk != world && atk.classname == "player")
				atk.jb_st_hit = atk.jb_st_hit + 1;
		}
	}

	head = findradius (org, 115);
	while (head != world)
	{
		if (head != other && head != self.owner && head.takedamage && head.health > 0)
		{
			if (head != atk && head.fv_pilot != atk && head.jb_pilot != atk)
			{
				traceline (org, (head.absmin + head.absmax) * 0.5, TRUE, self);
				if (trace_fraction >= 0.90)
				{
					d = vlen (((head.absmin + head.absmax) * 0.5) - org);
					is_foot = (head.classname == "player" && head.fv_vehicle == world && head.jb_vehicle == world);
					sp_dmg = is_foot ? 3 : floor (base_dmg * 0.65);
					sp_dmg = floor (sp_dmg * bound (0.25, 1 - d / 115, 1));
					if (sp_dmg > 0)
					{
						T_Damage (head, self, (atk != world) ? atk : self, sp_dmg);
						if (self.fv_kind == FV_ERIC)
							JB_ApplyStickySlow (head, 1.1);
						if (atk != world && atk.classname == "player")
							atk.jb_st_hit = atk.jb_st_hit + 1;
					}
				}
			}
		}
		head = head.chain;
	}
	fv_inflicting = 0;

	remove (self);
};

// ---------------------------------------------------------------- Park, Camera, Enter & Exit

void(entity fv) FV_Park =
{
	local vector start, endp;

	fv.fv_pilot = world;
	fv.fv_ai = FALSE;
	fv.fv_dying = FALSE;
	fv.fv_crashing = FALSE;
	fv.fv_boosting = FALSE;
	fv.fv_carve_spd = 0;
	fv.fv_hurt_until = 0;
	fv.fv_hurt_skin_until = 0;
	fv.fv_spin_until = 0;
	fv.fv_combat_until = 0;
	fv.fv_whip_until = 0;
	fv.movetype = MOVETYPE_TOSS;
	fv.solid = SOLID_BBOX;
	fv.takedamage = DAMAGE_AIM;
	fv.touch = SUB_Null;
	fv.velocity = fv.velocity * 0.80;
	fv.angles_x = 0;
	fv.angles_z = 0;
	fv.skin = (fv.health <= FV_LOW_HP) ? 1 : 0;
	fv.frame = 60;
	setsize (fv, FV_HULL_MIN, FV_HULL_MAX);
	setorigin (fv, fv.origin);

	fv.think = FV_IdleThink;
	fv.nextthink = time + 0.1;
};

void(entity p, vector pos, vector vel, float yaw) FV_ReleasePlayer =
{
	if (p == world)
		return;

	if (p.ishuman == 1)
	{
		p.clientcamera = p;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);
		WriteEntity (MSG_ONE, p);
	}
	p.fv_vehicle = world;
	p.effects = p.effects - (p.effects & EF_NODRAW);
	p.alpha = 1;
	if (p.health > 0 && !p.deadflag && p.classname == "player")
	{
		p.movetype = (p.fv_oldmove > 0 && p.fv_oldmove != MOVETYPE_NONE) ? p.fv_oldmove : MOVETYPE_WALK;
		p.solid = (p.fv_oldsolid > 0 && p.fv_oldsolid != SOLID_NOT) ? p.fv_oldsolid : SOLID_SLIDEBOX;
		setmodel (p, "progs/player_torso.mdl");
		setsize (p, VEC_HULL_MIN, VEC_HULL_MAX);
		setorigin (p, pos);
	}
	p.velocity = vel;
	p.flags = p.flags - (p.flags & FL_ONGROUND);
	p.angles = '0 0 0';
	p.angles_y = yaw;
	p.v_angle = '0 0 0';
	p.v_angle_y = yaw;
	p.fixangle = TRUE;
	p.jb_st_active = 0;
	p.jb_st_combat = 0;
	p.jb_st_hp = 0;
	p.jb_st_boost = 0;
	p.jb_st_ammo = 0;
	p.jb_st_ammoprog = 0;
	p.jb_st_speed = 0;
};

void(entity p, entity fv) FV_UpdateCamera =
{
	local vector cam_pos, eye, fwd;
	local float back_d, up_d;

	if (fv.fv_cam == world)
		return;

	if (p.fv_cam_mode == 1)
	{
		eye = FV_LocalToWorld (fv, '22 0 46');
		makevectors (p.v_angle);
		traceline (fv.origin + '0 0 36', eye + v_forward * 10, TRUE, fv);
		cam_pos = (trace_fraction < 1) ? (trace_endpos - v_forward * 6) : eye;
		setorigin (fv.fv_cam, cam_pos);
		fv.fv_cam.angles = p.v_angle;
		return;
	}

	makevectors (p.v_angle);
	fwd = v_forward;
	back_d = ((fv.fv_kind == FV_ERIC) ? 168 : 128) + fv.fv_cam_pull;
	up_d = ((fv.fv_kind == FV_ERIC) ? 48 : 38) + fv.fv_cam_pull * 0.25;
	cam_pos = fv.origin + '0 0 28' - fwd * back_d + '0 0 1' * up_d;

	traceline (fv.origin + '0 0 34', cam_pos, TRUE, fv);
	if (trace_fraction < 1)
		cam_pos = trace_endpos + fwd * 8;

	setorigin (fv.fv_cam, cam_pos);
	fv.fv_cam.angles = p.v_angle;
	fv.fv_cam.angles_z = 0;
};

void(entity fv, vector exit_pos, vector exit_vel, float exploding) FV_Leave =
{
	local entity p;
	local float yaw;

	p = fv.fv_pilot;
	fv.fv_pilot = world;
	if (fv.fv_cam != world)
	{
		if (p != world && p.ishuman == 1)
		{
			p.clientcamera = p;
			msg_entity = p;
			WriteByte (MSG_ONE, 5);
			WriteEntity (MSG_ONE, p);
		}
		if (!bm_wasfreed (fv.fv_cam))
			remove (fv.fv_cam);
		fv.fv_cam = world;
	}

	if (p != world && (p.classname == "player" || p.fv_vehicle == fv))
	{
		if (!exploding && fv.fv_temp && fv.fv_summoner == p)
			p.fv_cooldown_t = max (p.fv_cooldown_t, time + 0.5);
		yaw = p.v_angle_y;
		FV_ReleasePlayer (p, exit_pos, exit_vel, yaw);
	}

	if (!exploding)
	{
		if (fv.fv_temp && fv.fv_summoner != world)
		{
			fv.fv_pilot = world;
			fv.solid = SOLID_NOT;
			fv.takedamage = DAMAGE_NO;
			fv.movetype = MOVETYPE_NONE;
			setmodel (fv, "");
			fv.fv_dying = TRUE;
			fv.health = 0;
			fv.think = SUB_Remove;
			fv.nextthink = time + 0.2;
		}
		else
			FV_Park (fv);
	}
};

float(entity p, vector pos) FV_SpotClear =
{
	tracebox (pos, VEC_HULL_MIN, VEC_HULL_MAX, pos, FALSE, p);
	return !(trace_startsolid || trace_allsolid);
};

vector(entity fv, entity p) FV_FindExitPos =
{
	local vector cand;

	makevectors ('0 1 0' * fv.angles_y);
	cand = fv.origin + '0 0 30';
	if (FV_SpotClear (p, cand)) return cand;
	cand = fv.origin - v_forward * 54 + '0 0 28';
	if (FV_SpotClear (p, cand)) return cand;
	cand = fv.origin + v_right * 56 + '0 0 28';
	if (FV_SpotClear (p, cand)) return cand;
	cand = fv.origin - v_right * 56 + '0 0 28';
	if (FV_SpotClear (p, cand)) return cand;
	cand = fv.origin + '0 0 84';
	if (FV_SpotClear (p, cand)) return cand;
	return fv.origin + '0 0 24';
};

void(entity p, entity fv) FV_Enter =
{
	local entity cam, oldself;

	if (p.health <= 0 || p.fv_vehicle != world || p.jb_vehicle != world || p.rr_vehicle != world
		|| p.veh_van != world || p.veh_ride != world || p.para_on || FD_Flying (p) || EricCannon_Active (p) || MMTank_Driving (p) || WD_Active (p) || JJ_Active (p))
		return;

	KY_CamDetach (p);
	DK_ResetPlayer (p);
	GJ_ResetPlayer (p);
	RH_ResetPlayer (p);
	p.mm_pending = FALSE;
	if (p.jp_on)
	{
		oldself = self;
		self = p;
		Jetpack_Off ();
		self = oldself;
	}
	if (p.wc_charging)
	{
		p.wc_charging = 0;
		sound (p, CHAN_WEAPON, "misc/null.wav", 1, ATTN_NORM);
	}
	if (p.bn_on)
	{
		p.bn_on = FALSE;
		p.viewzoom = 0;
		centerprint (p, "");
	}

	fv.fv_pilot = p;
	fv.fv_ai = FALSE;
	fv.fv_carve_spd = 0;
	fv.fv_boost_energy = 100;
	fv.fv_boosting = FALSE;
	fv.fv_boost_snd_t = 0;
	fv.fv_cam_pull = 0;
	fv.fv_dry_snd_t = 0;
	fv.fv_combat_until = 0;
	fv.fv_whip_until = 0;
	fv.fv_hurt_until = 0;
	fv.fv_hurt_skin_until = 0;
	fv.fv_skypad_until = 0;
	fv.fv_skypad_fx_t = 0;
	fv.fv_fuel = bound (6.0, fv.fv_fuel, FV_MAX_FUEL);
	if (fv.fv_fuel <= 0)
		fv.fv_fuel = FV_MAX_FUEL;
	fv.fv_fuel_empty_t = 0;
	fv.fv_pad_scan_t = 0;
	fv.fv_spin_until = 0;
	fv.fv_spin_cd = 0;
	fv.think = FV_IdleThink;
	fv.nextthink = time + 0.1;

	p.fv_vehicle = fv;
	p.fv_oldmove = p.movetype;
	p.fv_oldsolid = p.solid;
	p.fv_prev_yaw = p.v_angle_y;
	p.fv_prev_pitch = p.v_angle_x;

	fv.movetype = MOVETYPE_NONE;
	fv.solid = SOLID_BBOX;
	fv.takedamage = DAMAGE_AIM;
	setsize (fv, FV_HULL_MIN, FV_HULL_MAX);
	tracebox (fv.origin, fv.mins, fv.maxs, fv.origin + '0 0 14', TRUE, fv);
	if (!trace_startsolid && !trace_allsolid && trace_fraction >= 1)
		setorigin (fv, fv.origin + '0 0 14');
	fv.fv_last_safe_org = fv.origin;
	fv.velocity = '0 0 160';
	fv.angles_x = 0;
	fv.angles_y = p.v_angle_y;
	fv.angles_z = 0;
	fv.fv_flap_t = time + 0.14;
	fv.fv_voice_t = (fv.fv_kind == FV_ERIC) ? (time + 2.2 + random () * 1.5) : (time + 1.2);
	fv.fv_swoop_until = 0;

	p.movetype = MOVETYPE_NONE;
	p.solid = SOLID_NOT;
	p.velocity = '0 0 0';
	p.alpha = 0.01;
	p.effects = p.effects | EF_NODRAW;
	setorigin (p, fv.origin + '0 0 20');

	cam = spawn ();
	cam.classname = "fv_cam";
	cam.movetype = MOVETYPE_NONE;
	cam.solid = SOLID_NOT;
	cam.alpha = 0.01;
	cam.scale = 0.07;		// sent in 16ths: under 1/16 it arrives as 0, and being hurt then blanks the whole view (cam matrix 1/0)
	setmodel (cam, "progs/spike.mdl");
	setsize (cam, '0 0 0', '0 0 0');
	setorigin (cam, fv.origin + '0 0 48');
	fv.fv_cam = cam;

	if (p.ishuman == 1)
	{
		p.clientcamera = cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);
		WriteEntity (MSG_ONE, cam);
	}
	FV_UpdateCamera (p, fv);

	sound (fv, CHAN_ITEM, FV_SoundTakeoff (fv.fv_kind), 1, 0.55);
	if (p.ishuman == 1 && !p.fv_hint_shown)
		sprint (p, strcat (FV_KindName (fv.fv_kind), ": WASD+Mouse fly, SPACE climb, SHIFT boost, R Crazy Flip, CLICK fire, V horn/voice, K cam, H exit\n"));
	p.fv_hint_shown = TRUE;
};

// ---------------------------------------------------------------- Collision, SlideMove & SkyPad

void(entity fv, entity pilot, entity hit) FV_CheckSwoopRam =
{
	local vector push;

	if (hit == world || hit == pilot || hit == fv)
		return;
	if (!hit.takedamage || hit.health <= 0)
		return;
	if (time < fv.fv_ram_cd)
		return;
	if (vlen (fv.velocity) < 420)
		return;
	if (time >= fv.fv_swoop_until && fv.velocity_z > -160)
		return;

	fv.fv_ram_cd = time + 0.85;
	fv.fv_ammo = min (FV_MAX_AMMO, fv.fv_ammo + 3);
	sound (fv, CHAN_AUTO, FV_SoundHit (fv.fv_kind), 1, ATTN_NORM);
	if (veh_fx_sparks > 0)
		pointparticles (veh_fx_sparks, fv.origin + '0 0 28', '0 0 60', 2);

	push = normalize (fv.velocity);
	push_z = max (0.48, push_z);
	push = normalize (push);
	if (hit.movetype == MOVETYPE_WALK || hit.movetype == MOVETYPE_STEP || hit.movetype == MOVETYPE_TOSS)
	{
		hit.flags = hit.flags - (hit.flags & FL_ONGROUND);
		hit.velocity = hit.velocity + push * 820 + '0 0 360';
	}
	fv_inflicting = 1;
	if (pilot != world)
	{
		T_Damage (hit, fv, pilot, (hit.classname == "player" && hit.fv_vehicle == world && hit.jb_vehicle == world) ? 35 : 65);
		if (pilot.classname == "player")
			pilot.jb_st_hit = pilot.jb_st_hit + 1;
	}
	else
		T_Damage (hit, fv, fv, 45);
	fv_inflicting = 0;
};

float(entity fv) FV_Depenetrate =
{
	local float r, a;
	local vector cand, dir;

	for (r = 8; r <= 64; r = r + 14)
	{
		cand = fv.origin + '0 0 1' * r;
		tracebox (cand, fv.mins, fv.maxs, cand, TRUE, fv);
		if (!trace_startsolid && !trace_allsolid)
		{
			setorigin (fv, cand);
			return TRUE;
		}
		cand = fv.origin - '0 0 1' * r;
		tracebox (cand, fv.mins, fv.maxs, cand, TRUE, fv);
		if (!trace_startsolid && !trace_allsolid)
		{
			setorigin (fv, cand);
			return TRUE;
		}
		for (a = 0; a < 360; a = a + 45)
		{
			dir_x = cos (a * 0.0174533);
			dir_y = sin (a * 0.0174533);
			dir_z = 0;
			cand = fv.origin + dir * r;
			tracebox (cand, fv.mins, fv.maxs, cand, TRUE, fv);
			if (!trace_startsolid && !trace_allsolid)
			{
				setorigin (fv, cand);
				return TRUE;
			}
		}
	}
	if (vlen (fv.fv_last_safe_org) > 0)
	{
		tracebox (fv.fv_last_safe_org, fv.mins, fv.maxs, fv.fv_last_safe_org, TRUE, fv);
		if (!trace_startsolid && !trace_allsolid)
		{
			setorigin (fv, fv.fv_last_safe_org);
			return TRUE;
		}
	}
	return FALSE;
};

void(entity fv, entity pilot, float dt) FV_SlideMove =
{
	local vector start, dest, rem, n1;
	local float vn, hit_spd;

	if (vlen (fv.velocity) < 0.5)
		return;

	start = fv.origin;
	dest = start + fv.velocity * dt;
	if (pointcontents (dest + '0 0 52') == CONTENT_SKY)
	{
		dest_z = min (dest_z, start_z);
		if (fv.velocity_z > 0)
			fv.velocity_z = 0;
	}
	tracebox (start, fv.mins, fv.maxs, dest, FALSE, fv);
	if (trace_allsolid || trace_startsolid)
	{
		if (FV_Depenetrate (fv))
		{
			start = fv.origin;
			dest = start + fv.velocity * dt;
			tracebox (start, fv.mins, fv.maxs, dest, FALSE, fv);
		}
		if (trace_allsolid || trace_startsolid)
		{
			fv.velocity = fv.velocity * 0.25;
			return;
		}
	}
	fv.fv_last_safe_org = trace_endpos;
	setorigin (fv, trace_endpos);
	if (trace_fraction >= 1)
		return;

	if (trace_ent != world)
		FV_CheckSwoopRam (fv, pilot, trace_ent);

	n1 = trace_plane_normal;
	if (n1_z > 0.7 && fv.velocity_z <= 0 && time < fv.fv_skypad_until)
		fv.fv_skypad_until = 0;
	vn = fv.velocity * n1;
	hit_spd = fabs (vn);

	// Hard wall/ground slam feedback: comical jolt + sparks + clang when slamming fast!
	if (hit_spd > 580 && time >= fv.fv_bump_t && !fv.fv_crashing)
	{
		fv.fv_bump_t = time + 0.45;
		sound7 (fv, CHAN_AUTO, FV_SoundHit (fv.fv_kind), 0.78, 0.7, 92 + random () * 16);
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, trace_endpos + '0 0 18', n1 * 90, 1);
		fv.fv_hurt_until = max (fv.fv_hurt_until, time + 0.35);
		if (pilot != world && pilot.ishuman == 1)
			pilot.punchangle_x = crandom () * 5;
	}

	if (vn < 0)
		fv.velocity = fv.velocity - n1 * vn;

	rem = fv.velocity * (dt * (1 - trace_fraction));
	if (vlen (rem) > 0.25)
	{
		tracebox (fv.origin, fv.mins, fv.maxs, fv.origin + rem, FALSE, fv);
		if (!trace_allsolid && !trace_startsolid)
		{
			setorigin (fv, trace_endpos);
			if (trace_fraction < 1)
			{
				vn = fv.velocity * trace_plane_normal;
				if (vn < 0)
					fv.velocity = fv.velocity - trace_plane_normal * vn;
			}
		}
	}
};

float(vector bmin, vector bmax, entity pad) FV_OverlapPad =
{
	if (bmin_x > pad.absmax_x || bmax_x < pad.absmin_x) return FALSE;
	if (bmin_y > pad.absmax_y || bmax_y < pad.absmin_y) return FALSE;
	if (bmin_z > pad.absmax_z || bmax_z < pad.absmin_z) return FALSE;
	return TRUE;
};

void(entity fv) FV_CheckSkyPads =
{
	local entity e;
	local vector bmin, bmax;

	if (!skypad_present || fv.health <= 0 || fv.fv_dying)
		return;
	if (time < fv.skypad_cool_t || time < fv.fv_pad_scan_t)
		return;
	fv.fv_pad_scan_t = time + 0.05;

	bmin = fv.origin + '-30 -38 -6';
	bmax = fv.origin + '30 38 58';
	e = skypad_head;
	while (e != world)
	{
		if (FV_OverlapPad (bmin, bmax, e))
		{
			SkyPad_LaunchFlyVeh (e, fv);
			return;
		}
		e = e.skypad_next;
	}
};

// ---------------------------------------------------------------- Animation & Audio Driver

void(entity fv, float dt, float thr_in, float climb_in, float firing) FV_UpdateAnimAndAudio =
{
	local float hspd, clip_start, clip_len, fps, cyc_gap, cyc_vol, cyc_pitch, idx;

	hspd = vlen (fv.velocity);
	if (fv.health <= FV_LOW_HP || time < fv.fv_hurt_skin_until)
		fv.skin = 1;
	else
		fv.skin = 0;

	if ((time < fv.fv_skypad_until || hspd >= FV_SPEED_HYPER_ANIM) && time >= fv.fv_skypad_fx_t)
	{
		fv.fv_skypad_fx_t = time + 0.06;
		if (fv.fv_kind == FV_WILL && veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, fv.origin + '0 0 24', -normalize (fv.velocity) * 60, 2);
		else if (veh_fx_smoke > 0)
			pointparticles (veh_fx_smoke, fv.origin + '0 0 24', '0 0 18', 1);
	}

	if (fv.fv_crashing)
	{
		clip_start = 164;
		clip_len = 16;
		fps = 26;
		cyc_gap = 0.14;
		cyc_vol = 0.90;
		cyc_pitch = 128;
	}
	else if (time < fv.fv_hurt_until)
	{
		clip_start = 116;
		clip_len = 16;
		fps = 28;
		cyc_gap = 0.12;
		cyc_vol = 0.95;
		cyc_pitch = 118 + crandom () * 16;
	}
	else if (time < fv.fv_spin_until)
	{
		clip_start = 148;
		clip_len = 16;
		fps = 30;
		cyc_gap = 0.16;
		cyc_vol = 0.85;
		cyc_pitch = 116 + crandom () * 8;
	}
	else if (time < fv.fv_skypad_until || hspd >= FV_SPEED_HYPER_ANIM)
	{
		clip_start = 132;
		clip_len = 16;
		fps = 30 + bound (0, (hspd - 1500) / 180, 12);
		cyc_gap = 0.13;
		cyc_vol = 0.88;
		cyc_pitch = 122 + bound (0, (hspd - 1500) * 0.008, 16);
	}
	else if (time < fv.fv_whip_until)
	{
		clip_start = 88;
		clip_len = 12;
		fps = 26;
		cyc_gap = 0.18;
		cyc_vol = 0.86;
		cyc_pitch = 112;
	}
	else if (firing || time < fv.fv_combat_until)
	{
		clip_start = 72;
		clip_len = 16;
		fps = 22;
		cyc_gap = 0.20;
		cyc_vol = 0.84;
		cyc_pitch = 108;
	}
	else if (fv.velocity_z < -420)
	{
		clip_start = 48;
		clip_len = 12;
		fps = 16;
		cyc_gap = 0.36;
		cyc_vol = 0.62;
		cyc_pitch = 114;
	}
	else if (hspd >= FV_SPEED_FAST_ANIM)
	{
		clip_start = 100;
		clip_len = 16;
		fps = 22 + bound (0, (hspd - 950) / 80, 10);
		cyc_gap = bound (0.14, 0.24 - (hspd - 950) * 0.00018, 0.24);
		cyc_vol = 0.88;
		cyc_pitch = 108 + bound (0, (hspd - 950) * 0.025, 18);
	}
	else if (climb_in > 0.2 || hspd < 230)
	{
		clip_start = 32;
		clip_len = 16;
		fps = 19;
		cyc_gap = 0.22;
		cyc_vol = 0.85;
		cyc_pitch = 108;
	}
	else if (thr_in <= 0.05 && climb_in <= 0 && hspd > 340)
	{
		clip_start = 16;
		clip_len = 16;
		fps = 12;
		cyc_gap = 0.55;
		cyc_vol = 0.45;
		cyc_pitch = 92;
	}
	else
	{
		clip_start = 0;
		clip_len = 16;
		fps = 14 + bound (0, hspd / 130, 8);
		cyc_gap = bound (0.22, 0.34 - hspd * 0.00010, 0.34);
		cyc_vol = 0.78;
		cyc_pitch = 96 + bound (0, hspd * 0.012, 14);
	}

	fv.fv_anim_clock = fv.fv_anim_clock + dt * fps;
	idx = floor (fv.fv_anim_clock);
	idx = idx - clip_len * floor (idx / clip_len);
	fv.frame = clip_start + idx;

	if (!fv.fv_crashing && time >= fv.fv_flap_t)
	{
		FV_PlayCycleSfx (fv, cyc_vol, bound (65, cyc_pitch + crandom () * 4, 150));
		fv.fv_flap_t = time + cyc_gap;
	}

	if (!fv.fv_crashing && fv.fv_kind != FV_PLANE && time >= fv.fv_voice_t)
		FV_PlayHornOrVoice (fv);

	if ((fv.health <= FV_LOW_HP || fv.fv_crashing) && veh_fx_smoke > 0 && time >= fv.fv_smoke_t)
	{
		fv.fv_smoke_t = time + (fv.fv_crashing ? 0.05 : 0.09);
		pointparticles (veh_fx_smoke, fv.origin + '0 0 32', '0 0 28', 1);
	}
	Veh_DamageFX (fv, Veh_HealthFrac (fv), fv.fv_crashing, fv.origin + '0 0 1' * ((fv.fv_kind == FV_ERIC) ? 96 : 58), fv.velocity, 2.2);
};

// ---------------------------------------------------------------- Per-Frame Player Flight Loop

float() FlyVeh_Frame =
{
	local entity fv, head, best_ram;
	local float dt, fwd_in, str_in, up_in, swooping, max_spd, yaw_rate, target_roll, k, shot_spd, best_d, d;
	local float yaw_delta, pitch_delta, ang_rate, carve_bonus, prev_carve, pull_tgt, grav, maxv;
	local float slow_mult, combat_on, c_flags, s_flags, ammo_prog;
	local vector wish, dir_ang, muz, aim_dir, aim_start, aim_pt;

	fv = self.fv_vehicle;
	if (fv == world)
		return FALSE;
	if (bm_wasfreed (fv) || fv.fv_pilot != self || fv.health <= 0 || self.health <= 0)
	{
		FV_ReleasePlayer (self, self.origin, '0 0 0', self.v_angle_y);
		return FALSE;
	}

	dt = frametime;
	if (dt < 0.001) dt = 0.001;
	if (dt > 0.05)  dt = 0.05;

	if (fv.cy_trapped_by != world)
	{
		if (bm_wasfreed (fv.cy_trapped_by) || fv.cy_trapped_by.classname != "player"
			|| fv.cy_trapped_by.health <= 0 || fv.cy_trapped_by.cy_hold_targ != fv || time >= fv.cy_trapped_end)
		{
			Cyrax_ReleaseTargetEntity (fv);
		}
		else
		{
			self.impulse = 0;
			self.button0 = 0;
			self.button2 = 0;
			self.button4 = 0;
			self.velocity = '0 0 0';
			fv.velocity = '0 0 0';
			fv.fv_boosting = FALSE;
			fv.fv_hurt_until = time + 0.12;
			setorigin (self, fv.origin + '0 0 20');
			FV_UpdateCamera (self, fv);
			FV_UpdateAnimAndAudio (fv, dt, 0, 1, FALSE);
			if (self.ishuman == 1)
			{
				self.jb_st_active = (self.fv_cam_mode == 1) ? 2 : 1;
				self.jb_st_combat = 0;
				self.jb_st_hp = max (0, ceil (fv.health));
				self.jb_st_speed = 0;
			}
			return TRUE;
		}
	}

	if (self.impulse == 86 || self.impulse == 98 || self.impulse == 147 || self.impulse == 148 || self.impulse == 149)
	{
		self.impulse = 0;
		FV_Leave (fv, FV_FindExitPos (fv, self), fv.velocity * 0.35, FALSE);
		return TRUE;
	}
	else if (self.impulse == 87)
	{
		self.fv_cam_mode = 1 - self.fv_cam_mode;
		if (self.fv_cam_mode == 1)
			sprint (self, strcat (FV_KindName (fv.fv_kind), " camera: First-Person View\n"));
		else
			sprint (self, strcat (FV_KindName (fv.fv_kind), " camera: Third-Person Chase View\n"));
		self.impulse = 0;
	}
	else if (self.impulse == 20 && time >= fv.fv_voice_manual_t)
	{
		FV_PlayHornOrVoice (fv);
		fv.fv_voice_manual_t = time + 2.5;
		self.impulse = 0;
	}
	else if (self.impulse == 41)
	{
		self.impulse = 0;
		if (time >= fv.fv_spin_cd && time >= fv.fv_hurt_until)
		{
			fv.fv_spin_until = time + FV_SPIN_ANIM_DUR;
			fv.fv_spin_cd = time + FV_SPIN_COOLDOWN;
			makevectors (self.v_angle);
			fv.velocity = fv.velocity + v_forward * 240 + '0 0 180';
			sound7 (fv, CHAN_ITEM, FV_SoundFlip (fv.fv_kind), 0.92, 0.6, 105 + crandom () * 8);
			if (fv.fv_kind == FV_ERIC && random () < 0.65)
				FV_PlayHornOrVoice (fv);
		}
	}
	else if (self.impulse >= 161 && self.impulse <= 166 && autocvar_sv_cheats)
	{
		FlyVeh_Impulse ();
	}
	self.impulse = 0;

	self.flags = self.flags - (self.flags & FL_ONGROUND);
	self.velocity = '0 0 0';

	makevectors (self.v_angle);
	fwd_in = bound (-1, self.movement_x / 200, 1);
	str_in = bound (-1, self.movement_y / 200, 1);
	up_in = 0;
	if (self.button2 || self.movement_z > 40)
		up_in = 1;
	else if (self.movement_z < -40)
		up_in = -1;

	yaw_delta = FV_NormAngle (self.v_angle_y - self.fv_prev_yaw);
	pitch_delta = FV_NormAngle (self.v_angle_x - self.fv_prev_pitch);
	self.fv_prev_yaw = self.v_angle_y;
	self.fv_prev_pitch = self.v_angle_x;
	yaw_rate = yaw_delta / dt;
	ang_rate = (fabs (yaw_delta) + fabs (pitch_delta)) / dt;

	prev_carve = fv.fv_carve_spd;
	if (ang_rate > 25 && fwd_in >= -0.2)
		fv.fv_carve_spd = min (100, fv.fv_carve_spd + bound (0, (ang_rate - 25) * 0.48, 160) * dt);
	fv.fv_carve_spd = max (0, fv.fv_carve_spd - dt * 26);

	if (prev_carve < 65 && fv.fv_carve_spd >= 65 && time >= fv.fv_carve_snd_t)
	{
		fv.fv_carve_snd_t = time + 1.1;
		sound (fv, CHAN_ITEM, FV_SoundBoost (fv.fv_kind), 0.72, 0.75);
	}

	if (self.button4)
	{
		if (fv.fv_boosting)
		{
			if (fv.fv_boost_energy <= 0)
				fv.fv_boosting = FALSE;
		}
		else if (fv.fv_boost_energy >= 15)
		{
			fv.fv_boosting = TRUE;
			if (time >= fv.fv_boost_snd_t)
			{
				fv.fv_boost_snd_t = time + 0.75;
				sound (fv, CHAN_ITEM, FV_SoundBoost (fv.fv_kind), 1, 0.6);
				if (fv.fv_kind == FV_ERIC && time >= fv.fv_voice_manual_t)
				{
					fv.fv_voice_manual_t = time + 2.5;
					FV_PlayHornOrVoice (fv);
				}
			}
		}
	}
	else
		fv.fv_boosting = FALSE;

	if (fv.fv_boosting)
	{
		fv.fv_boost_energy = max (0, fv.fv_boost_energy - dt * 36);
		fv.fv_swoop_until = time + 0.15;
		if (fv.fv_boost_energy <= 0)
			fv.fv_boosting = FALSE;
	}
	else
		fv.fv_boost_energy = min (100, fv.fv_boost_energy + dt * 28);

	carve_bonus = (fv.fv_carve_spd / 100) * FV_SPEED_CARVE_MAX;
	swooping = (fv.fv_boosting || fv.fv_carve_spd >= 60 || vlen (fv.velocity) >= 1020);
	if (swooping)
		fv.fv_swoop_until = time + 0.15;

	// Flight fuel limit: continuous flying drains fuel; resting on ground recovers
	tracebox (fv.origin, fv.mins, fv.maxs, fv.origin - '0 0 8', TRUE, fv);
	if (trace_fraction < 1 && trace_plane_normal_z > 0.7 && fv.velocity_z <= 25 && up_in <= 0)
		fv.fv_fuel = min (FV_MAX_FUEL, fv.fv_fuel + dt * FV_FUEL_RECHARGE_RATE);
	else
		fv.fv_fuel = max (0, fv.fv_fuel - dt);

	if (fv.fv_fuel <= 0)
	{
		fv.fv_boosting = FALSE;
		if (up_in > 0)
			up_in = 0;
		if (self.ishuman == 1 && time >= fv.fv_fuel_empty_t)
		{
			fv.fv_fuel_empty_t = time + 2.4;
			centerprint (self, "LOW FUEL! DESCENDING — LAND TO REFUEL!");
		}
	}

	FV_CheckSkyPads (fv);

	slow_mult = (time < fv.jb_slow_t) ? JB_BIRD_SLOW_MULT : 1.0;

	if (time < fv.fv_skypad_until || time < fv.cy_launch_until)
	{
		grav = cvar ("sv_gravity");
		if (grav <= 10) grav = 800;
		fv.velocity_z = fv.velocity_z - grav * dt;
		fv.velocity = fv.velocity + (v_forward * (fwd_in * 420) + v_right * (str_in * 460) + '0 0 1' * (up_in * 240)) * dt * slow_mult;
		maxv = cvar ("sv_maxvelocity");
		if (maxv < 6500) maxv = 6500;
		if (vlen (fv.velocity) > maxv)
			fv.velocity = normalize (fv.velocity) * maxv;
	}
	else
	{
		wish = '0 0 0';
		if (fv.fv_boosting)
		{
			wish = v_forward * (FV_SPEED_SWOOP * slow_mult) + v_right * (str_in * FV_SPEED_STRAFE * 0.7 * slow_mult);
			if (up_in > 0)
				wish_z = wish_z + FV_SPEED_CLIMB * 0.5 * slow_mult;
			max_spd = max (FV_SPEED_SWOOP, FV_SPEED_CRUISE + 140 + carve_bonus) * slow_mult;
		}
		else
		{
			if (fwd_in > 0)
				wish = wish + v_forward * (fwd_in * (FV_SPEED_CRUISE + carve_bonus) * slow_mult);
			else if (fwd_in < 0)
				wish = wish + v_forward * (fwd_in * 300 * slow_mult);
			else if (fv.fv_carve_spd > 15)
				wish = wish + v_forward * (carve_bonus * 0.65 * slow_mult);

			wish = wish + v_right * (str_in * FV_SPEED_STRAFE * slow_mult);
			if (up_in > 0)
				wish_z = wish_z + FV_SPEED_CLIMB * slow_mult;
			else if (up_in < 0)
				wish_z = wish_z - 460 * slow_mult;
			max_spd = (FV_SPEED_CRUISE + 140 + carve_bonus) * slow_mult;
		}

		if (fwd_in < -0.2 && !fv.fv_boosting)
		{
			k = bound (0, dt * 8.0, 1);
			fv.velocity = fv.velocity + (wish - fv.velocity) * k;
		}
		else if (vlen (wish) > 10)
		{
			k = bound (0, dt * (swooping ? 8.2 : 6.2), 1);
			fv.velocity = fv.velocity + (wish - fv.velocity) * k;
		}
		else
		{
			fv.velocity_x = fv.velocity_x * bound (0, 1 - dt * 2.1, 1);
			fv.velocity_y = fv.velocity_y * bound (0, 1 - dt * 2.1, 1);
			fv.velocity_z = fv.velocity_z * bound (0, 1 - dt * 2.8, 1) - 38 * dt;
		}

		if (time < fv.fv_spin_until)
			max_spd = max (max_spd, FV_SPEED_SWOOP * slow_mult);

		if (fv.fv_fuel <= 0)
		{
			max_spd = min (max_spd, FV_SPEED_CRUISE * 0.58 * slow_mult);
			fv.velocity_z = max (-460, fv.velocity_z - 320 * dt);
		}

		if (vlen (fv.velocity) > max_spd)
			fv.velocity = normalize (fv.velocity) * max_spd;
	}

	FV_SlideMove (fv, self, dt);

	if (time >= fv.fv_ram_cd && vlen (fv.velocity) >= 720 && (time < fv.fv_swoop_until || fv.velocity_z < -420))
	{
		best_ram = world;
		best_d = 78;
		head = findradius (fv.origin + '0 0 26', 78);
		while (head != world)
		{
			if (head != fv && head != self && head.takedamage && head.health > 0 && head.fv_pilot != self)
			{
				d = vlen (((head.absmin + head.absmax) * 0.5) - (fv.origin + '0 0 26'));
				if (d < best_d)
				{
					best_d = d;
					best_ram = head;
				}
			}
			head = head.chain;
		}
		if (best_ram != world)
			FV_CheckSwoopRam (fv, self, best_ram);
	}

	if (fabs (yaw_rate) < 15 && fabs (str_in) < 0.05)
		target_roll = 0;
	else
		target_roll = bound (-22, (0 - yaw_rate * 0.08) + str_in * 14, 22);

	if (vlen (fv.velocity) > 140)
	{
		dir_ang = vectoangles (fv.velocity);
		fv.angles_x = bound (-28, FV_NormAngle (dir_ang_x), 28);
	}
	else
		fv.angles_x = bound (-26, 0 - self.v_angle_x * 0.45, 26);

	fv.angles_y = self.v_angle_y;
	fv.angles_z = fv.angles_z + (target_roll - fv.angles_z) * bound (0, dt * 11.0, 1);

	pull_tgt = (time < fv.fv_skypad_until || vlen (fv.velocity) >= FV_SPEED_HYPER_ANIM) ? 34 : (fv.fv_boosting ? 18 : (fv.fv_carve_spd / 100 * 16));
	fv.fv_cam_pull = fv.fv_cam_pull + (pull_tgt - fv.fv_cam_pull) * bound (0, dt * 6.0, 1);
	setorigin (self, fv.origin + '0 0 20');
	FV_UpdateCamera (self, fv);

	ammo_prog = 0;
	if (fv.fv_ammo < FV_MAX_AMMO)
	{
		if (fv.fv_ammo_regen_t <= 0)
			fv.fv_ammo_regen_t = time + FV_AMMO_RECHARGE_TIME;
		if (time >= fv.fv_ammo_regen_t)
		{
			fv.fv_ammo = min (FV_MAX_AMMO, fv.fv_ammo + 1);
			sound7 (fv, CHAN_ITEM, "weapons/pkup.wav", 0.45, 0.8, 125);
			if (fv.fv_ammo < FV_MAX_AMMO)
				fv.fv_ammo_regen_t = time + FV_AMMO_RECHARGE_TIME;
			else
				fv.fv_ammo_regen_t = 0;
		}
		if (fv.fv_ammo < FV_MAX_AMMO && fv.fv_ammo_regen_t > time)
			ammo_prog = bound (0, floor ((1 - (fv.fv_ammo_regen_t - time) / FV_AMMO_RECHARGE_TIME) * 100), 99);
	}
	else
		fv.fv_ammo_regen_t = 0;

	combat_on = (self.button0 && fv.fv_ammo > 0);
	if (self.button0)
	{
		if (fv.fv_ammo > 0)
		{
			makevectors (self.v_angle);
			aim_start = (fv.fv_cam != world && !bm_wasfreed (fv.fv_cam)) ? fv.fv_cam.origin : (fv.origin + '0 0 36');
			muz = fv.origin + '0 0 26' + v_forward * 28;
			traceline (fv.origin + '0 0 26', muz, TRUE, fv);
			if (trace_fraction < 1.0)
				muz = trace_endpos - v_forward * 6;
			traceline (aim_start, aim_start + v_forward * 4096, FALSE, fv);
			aim_pt = trace_endpos;
			if (vlen (aim_pt - aim_start) > 120 && ((aim_pt - muz) * v_forward) > 48)
				aim_dir = normalize (aim_pt - muz);
			else
				aim_dir = v_forward;
			if (time >= fv.fv_fire_t)
			{
				fv.fv_fire_t = time + 0.24;
				fv.fv_combat_until = time + 0.40;
				fv.fv_whip_until = time + 0.22;
				fv.fv_ammo = max (0, fv.fv_ammo - 1);
				fv.fv_ammo_regen_t = time + FV_AMMO_RECHARGE_DELAY + FV_AMMO_RECHARGE_TIME;
				shot_spd = max (1580, (fv.velocity * aim_dir) + 950);
				FV_LaunchProjectile (fv, self, muz, aim_dir, shot_spd, 28);
				if (fv.fv_kind == FV_ERIC && random () < 0.25 && time >= fv.fv_voice_manual_t)
				{
					fv.fv_voice_manual_t = time + 3.0;
					FV_PlayHornOrVoice (fv);
				}
				if (fv.fv_ammo <= 0)
					fv.fv_dry_snd_t = time + 0.50;
			}
		}
		else if (time >= fv.fv_dry_snd_t)
		{
			fv.fv_dry_snd_t = time + 0.50;
			sound (fv, CHAN_WEAPON, "weapons/lock4.wav", 0.75, 0.7);
		}
	}

	FV_UpdateAnimAndAudio (fv, dt, (fwd_in > 0 ? fwd_in : 0), up_in, combat_on);

	if (self.ishuman == 1)
	{
		c_flags = 0;
		if (combat_on) c_flags = c_flags | 3;
		if (fv.fv_boosting || vlen (fv.velocity) >= FV_SPEED_FAST_ANIM) c_flags = c_flags | 16;

		s_flags = 0;
		if (time < fv.jb_slow_t) s_flags = s_flags | 1;
		if (time < fv.jb_burn_t) s_flags = s_flags | 2;
		if (fv.health <= FV_LOW_HP) s_flags = s_flags | 4;

		self.jb_st_active = (self.fv_cam_mode == 1) ? 2 : 1;
		self.jb_st_variant = 1 + fv.fv_kind; // 2=Plane, 3=Eric, 4=Will
		self.jb_st_combat = c_flags;
		self.jb_st_status = s_flags;
		self.jb_st_boost = floor (fv.fv_boost_energy);
		self.jb_st_hp = max (0, ceil (fv.health));
		self.jb_st_ammo = bound (0, fv.fv_ammo, FV_MAX_AMMO);
		self.jb_st_ammoprog = ammo_prog;
		self.jb_st_speed = floor (vlen (fv.velocity));
		self.jj_st_fuel = bound (0, floor (100 * fv.fv_fuel / FV_MAX_FUEL), 100);
	}
	return TRUE;
};

// ---------------------------------------------------------------- Idle, AI Dogfighter, Pain, Crash & Respawn

void() FV_Respawn =
{
	tracebox (self.fv_spawn_org, '-30 -38 -4', '30 38 56', self.fv_spawn_org, FALSE, self);
	if (trace_ent != world)
	{
		self.nextthink = time + 1.0;
		return;
	}
	self.fv_dying = FALSE;
	self.fv_crashing = FALSE;
	self.enemy = world;
	self.health = FV_MAX_HP;
	self.max_health = FV_MAX_HP;
	self.fv_ammo = FV_MAX_AMMO;
	self.fv_ammo_regen_t = 0;
	self.fv_hurt_until = 0;
	self.fv_hurt_skin_until = 0;
	self.fv_skypad_until = 0;
	self.fv_spin_until = 0;
	self.fv_fuel = FV_MAX_FUEL;
	self.fv_fuel_empty_t = 0;
	self.skin = 0;
	self.alpha = 1;
	self.effects = self.effects - (self.effects & EF_NODRAW);
	setmodel (self, FV_ModelForKind (self.fv_kind));
	setorigin (self, self.fv_spawn_org);
	self.angles = '0 0 0';
	self.angles_y = self.fv_spawn_yaw;
	FV_Park (self);
	sound (self, CHAN_ITEM, "items/itembk2.wav", 1, ATTN_NORM);
};

entity(entity fv) FV_AIPickTarget =
{
	local entity e, best, cand;
	local float bd, d;

	best = world;
	bd = 2400;
	e = bm_player_head;
	while (e != world)
	{
		if (e.health > 0 && !e.bm_obs && !(e.flags & FL_NOTARGET))
		{
			cand = (e.fv_vehicle != world) ? e.fv_vehicle : ((e.jb_vehicle != world) ? e.jb_vehicle : e);
			d = vlen (cand.origin - fv.origin);
			if (d < bd)
			{
				bd = d;
				best = cand;
			}
		}
		e = e.bm_player_next;
	}
	return best;
};

void() FV_AutopilotThink =
{
	local float dt, ang, rad, spd, combat_on, dist;
	local vector center, target_pos, delta, dir_ang, aim_dir, muz;
	local entity targ;

	if (self.health <= 0 || self.fv_dying || self.fv_crashing)
		return;
	if (!self.fv_ai || self.fv_pilot != world)
	{
		self.think = FV_IdleThink;
		self.nextthink = time + 0.08;
		return;
	}

	dt = 0.05;
	if (time >= self.fv_ai_scan_t)
	{
		self.fv_ai_scan_t = time + 0.45;
		self.enemy = FV_AIPickTarget (self);
	}
	targ = self.enemy;
	if (targ != world && (bm_wasfreed (targ) || targ.health <= 0 || targ.fv_dying || targ.jb_dying))
	{
		targ = world;
		self.enemy = world;
	}

	if (time >= self.fv_ai_mode_t)
	{
		self.fv_ai_mode_t = time + 3.2 + random () * 2.0;
		self.fv_ai_strafe = (random () < 0.5) ? 1 : -1;
	}
	self.fv_ai_phase = self.fv_ai_phase + dt * 92 * ((self.fv_ai_strafe != 0) ? self.fv_ai_strafe : 1);
	if (self.fv_ai_phase >= 360) self.fv_ai_phase = self.fv_ai_phase - 360;
	if (self.fv_ai_phase < 0)    self.fv_ai_phase = self.fv_ai_phase + 360;

	ang = self.fv_ai_phase;
	if (targ != world)
	{
		center = targ.origin + '0 0 110';
		rad = 380 + 140 * sin (ang * 1.5);
	}
	else
	{
		center = self.fv_spawn_org;
		rad = 320;
	}

	makevectors ('0 1 0' * ang);
	target_pos_x = center_x + v_forward_x * rad;
	target_pos_y = center_y + v_forward_y * rad * 0.85;
	makevectors ('0 1 0' * (ang * 2));
	target_pos_z = center_z + v_forward_y * 85;

	traceline (self.origin, self.origin - '0 0 110', TRUE, self);
	if (trace_fraction < 1.0)
		target_pos_z = max (target_pos_z, self.origin_z + 90);

	delta = target_pos - self.origin;
	spd = 800;
	if (vlen (delta) > 8)
		self.velocity = self.velocity + (normalize (delta) * spd - self.velocity) * bound (0, dt * 4.5, 1);

	FV_SlideMove (self, world, dt);

	combat_on = FALSE;
	if (targ != world)
	{
		dist = vlen (targ.origin - self.origin);
		if (dist < 1050)
		{
			traceline (self.origin + '0 0 36', targ.origin + '0 0 28', TRUE, self);
			if (trace_fraction >= 0.95)
			{
				combat_on = TRUE;
				aim_dir = normalize ((targ.origin + '0 0 28') - (self.origin + '0 0 36'));
				dir_ang = vectoangles (aim_dir);
				self.angles_x = bound (-42, FV_NormAngle (dir_ang_x), 42);
				self.angles_y = dir_ang_y;
				self.angles_z = (self.fv_ai_strafe >= 0) ? -22 : 22;

				muz = FV_LocalToWorld (self, '28 0 26');
				aim_dir = normalize (aim_dir + '1 0 0' * (crandom () * 0.06) + '0 1 0' * (crandom () * 0.06) + '0 0 1' * (crandom () * 0.04));
				if (time >= self.fv_ai_fire_t)
				{
					self.fv_ai_fire_t = time + 1.45 + random () * 0.45;
					self.fv_whip_until = time + 0.25;
					FV_LaunchProjectile (self, self, muz, aim_dir, 920, 22);
				}
			}
		}
	}

	if (!combat_on && vlen (self.velocity) > 40)
	{
		dir_ang = vectoangles (self.velocity);
		self.angles_x = bound (-35, FV_NormAngle (dir_ang_x), 35);
		self.angles_y = dir_ang_y;
		self.angles_z = (self.fv_ai_strafe >= 0) ? -24 : 24;
	}

	FV_UpdateAnimAndAudio (self, dt, 1.0, 0, combat_on);
	self.nextthink = time + dt;
};

void() FV_IdleThink =
{
	local entity p;
	local float idx;

	if (self.health <= 0 || self.fv_crashing)
		return;

	p = self.fv_pilot;
	if (p != world)
	{
		if (p.classname != "player" || p.health <= 0 || p.fv_vehicle != self)
			FV_Leave (self, self.origin + '0 0 28', '0 0 0', FALSE);
		self.nextthink = time + 0.1;
		return;
	}

	if (self.fv_ai)
	{
		self.think = FV_AutopilotThink;
		self.nextthink = time + 0.05;
		return;
	}

	if (self.health <= FV_LOW_HP || time < self.fv_hurt_skin_until)
		self.skin = 1;
	else
		self.skin = 0;
	Veh_DamageFX (self, Veh_HealthFrac (self), FALSE, self.origin + '0 0 1' * ((self.fv_kind == FV_ERIC) ? 96 : 58), '0 0 0', 2.2);	// parked
	self.fv_fuel = min (FV_MAX_FUEL, self.fv_fuel + 0.1 * FV_FUEL_RECHARGE_RATE);

	if (time < self.fv_hurt_until)
	{
		idx = floor (time * 28);
		idx = idx - 16 * floor (idx / 16);
		self.frame = 116 + idx;
	}
	else
	{
		idx = floor (time * 8.0);
		idx = idx - 12 * floor (idx / 12);
		self.frame = 60 + idx;
	}

	if (self.health <= FV_LOW_HP && veh_fx_smoke > 0 && time >= self.fv_smoke_t)
	{
		self.fv_smoke_t = time + 0.16;
		pointparticles (veh_fx_smoke, self.origin + '0 0 32', '0 0 18', 1);
	}
	self.nextthink = time + 0.1;
};

void(entity attacker, float take) FV_Pain =
{
	local float r_left, throttled;
	local string msg;

	if (self.fv_dying || self.fv_crashing)
		return;

	if (take > 0)
	{
		self.fv_hurt_until = time + FV_HURT_ANIM_DUR;
		self.fv_hurt_skin_until = time + FV_HURT_SKIN_FLASH;
		self.skin = 1;
		self.angles_z = bound (-32, self.angles_z + crandom () * 24, 32);
		if (self.fv_pilot != world || self.fv_ai)
			self.velocity = self.velocity + '1 0 0' * (crandom () * 90) + '0 1 0' * (crandom () * 90) + '0 0 1' * (random () * 55);
		if (self.fv_pilot != world && self.fv_pilot.ishuman == 1)
		{
			self.fv_pilot.punchangle_x = crandom () * 4;
			self.fv_pilot.punchangle_z = crandom () * 6;
		}
	}

	throttled = FALSE;
	if (time < self.fv_pain_t)
	{
		if (self.health > FV_LOW_HP)
			return;
		throttled = TRUE;
	}
	else
	{
		self.fv_pain_t = time + 0.22;
		if (veh_fx_sparks > 0)
			pointparticles (veh_fx_sparks, self.origin + '0 0 30', '0 0 60', 1);
	}
	sound (self, CHAN_AUTO, FV_SoundHit (self.fv_kind), 1, 0.55);

	if (self.health <= FV_LOW_HP)
		self.skin = 1;

	if (attacker != world && attacker.classname == "player" && attacker.ishuman == 1)
		attacker.jb_st_hit = attacker.jb_st_hit + 1;
	if (throttled)
		return;

	r_left = max (1, ceil (self.health / FV_ROCKET_DMG));
	msg = strcat (FV_KindName (self.fv_kind), " hit! [", ftos (ceil (self.health)), "/140 HP]\n");
	if (attacker != world && attacker.classname == "player" && attacker.ishuman == 1)
		sprint (attacker, msg);
	if (self.fv_pilot != world && self.fv_pilot != attacker && self.fv_pilot.ishuman == 1)
		sprint (self.fv_pilot, msg);
};

void() FV_Die =
{
	local entity pilot, killer;
	local vector eject_vel;

	if (self.fv_dying || self.fv_crashing)
		return;
	self.fv_dying = TRUE;
	self.fv_crashing = TRUE;
	self.takedamage = DAMAGE_NO;
	self.solid = SOLID_NOT;
	self.touch = SUB_Null;

	killer = damage_attacker;
	if (killer == world) killer = self.enemy;
	self.enemy = killer;

	pilot = self.fv_pilot;
	self.fv_blast_pilot = pilot;
	if (pilot != world)
	{
		pilot.fv_cooldown_t = time + (self.fv_temp ? 5.0 : 3.0);
		eject_vel = self.velocity * 0.45 + '0 0 240';
		FV_Leave (self, FV_FindExitPos (self, pilot), eject_vel, TRUE);
	}

	// Spiraling out-of-control crash descent before final boom!
	sound (self, CHAN_VOICE, FV_SoundCrash (self.fv_kind), 1, 0.40);
	self.fv_crash_until = time + 0.68;
	if (vlen (self.velocity) < 120)
	{
		makevectors ('0 1 0' * self.angles_y);
		self.velocity = v_forward * 240 - '0 0 180';
	}
	else
		self.velocity_z = min (self.velocity_z, -160);
	self.skin = 1;
	self.think = FV_CrashThink;
	self.nextthink = time + 0.04;
};

void() FV_CrashThink =
{
	local float dt;
	local vector start, dest;

	dt = 0.04;
	self.velocity_z = self.velocity_z - 420 * dt;
	self.angles_x = -26;
	self.angles_y = self.angles_y + 320 * dt;
	self.angles_z = self.angles_z + 480 * dt;
	FV_UpdateAnimAndAudio (self, dt, 0, 0, FALSE);

	start = self.origin;
	dest = start + self.velocity * dt;
	traceline (start, dest, TRUE, self);
	setorigin (self, trace_endpos);

	if (trace_fraction < 1.0 || time >= self.fv_crash_until)
	{
		FV_DieBlast ();
		return;
	}
	self.nextthink = time + dt;
};

void() FV_DieBlast =
{
	local entity pilot, killer;
	local vector boom_org;

	killer = self.enemy;
	pilot = self.fv_blast_pilot;
	self.fv_blast_pilot = world;
	self.fv_crashing = FALSE;
	boom_org = self.origin + '0 0 28';

	sound (self, CHAN_AUTO, "weapons/r_exp3.wav", 1, 0.50);
	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, boom_org_x);
	WriteCoord (MSG_BROADCAST, boom_org_y);
	WriteCoord (MSG_BROADCAST, boom_org_z);
	if (veh_fx_explode > 0)
		pointparticles (veh_fx_explode, boom_org, '0 0 0', 1);

	if (killer != world && killer.classname == "player" && killer.ishuman == 1)
		sprint (killer, strcat ("BOOM! Shot down ", FV_KindName (self.fv_kind), "!\n"));

	fv_inflicting = 1;
	if (pilot != world && pilot.classname == "player" && pilot.health > 0)
	{
		if (killer != world && killer != pilot)
			T_Damage (pilot, self, killer, 45);
		else
			T_Damage (pilot, self, self, 30);
	}
	if (killer != world)
		T_RadiusDamage (self, killer, 120, pilot);
	else
		T_RadiusDamage (self, self, 120, pilot);
	fv_inflicting = 0;

	if (self.fv_temp)
	{
		self.solid = SOLID_NOT;
		self.takedamage = DAMAGE_NO;
		self.movetype = MOVETYPE_NONE;
		setmodel (self, "");
		self.think = SUB_Remove;
		self.nextthink = time + 1.5;
	}
	else
	{
		self.solid = SOLID_NOT;
		self.takedamage = DAMAGE_NO;
		self.movetype = MOVETYPE_NONE;
		self.effects = self.effects | EF_NODRAW;
		self.velocity = '0 0 0';
		self.think = FV_Respawn;
		self.nextthink = time + 12;
	}
};

// ---------------------------------------------------------------- Spawn, Prompts, Cleanup & Impulses

entity(float kind, vector org, float yaw, float is_temp) FV_SpawnVehicle =
{
	local entity fv;

	FlyVeh_Precache ();
	fv_has_vehicles = TRUE;

	fv = spawn ();
	fv.fv_kind = kind;
	fv.classname = FV_ClassnameForKind (kind);
	fv.netname = FV_KindName (kind);
	fv.fv_temp = is_temp;
	fv.fv_pilot = world;
	fv.fv_cam = world;
	fv.enemy = world;
	fv.fv_carve_spd = 0;
	fv.fv_boost_energy = 100;
	fv.fv_boosting = FALSE;
	fv.fv_boost_snd_t = 0;
	fv.fv_ammo = FV_MAX_AMMO;
	fv.fv_ammo_regen_t = 0;
	fv.fv_hurt_until = 0;
	fv.fv_hurt_skin_until = 0;
	fv.fv_skypad_until = 0;
	fv.fv_spin_until = 0;
	fv.fv_spin_cd = 0;
	fv.fv_fuel = FV_MAX_FUEL;
	fv.fv_fuel_empty_t = 0;
	fv.health = FV_MAX_HP;
	fv.max_health = FV_MAX_HP;
	fv.skin = 0;
	fv.th_pain = FV_Pain;
	fv.th_die = FV_Die;

	setmodel (fv, FV_ModelForKind (kind));
	setorigin (fv, org);
	fv.angles = '0 0 0';
	fv.angles_y = yaw;
	fv.fv_spawn_org = org;
	fv.fv_spawn_yaw = yaw;
	FV_Park (fv);
	BM_Radar_RegisterVehicle (fv, BM_RVEH_HEAVY);
	return fv;
};

void(float kind) FV_MapInit =
{
	FlyVeh_Precache ();
	fv_has_vehicles = TRUE;
	self.fv_kind = kind;
	self.classname = FV_ClassnameForKind (kind);
	self.netname = FV_KindName (kind);
	self.fv_temp = FALSE;
	self.fv_pilot = world;
	self.fv_cam = world;
	self.fv_boost_energy = 100;
	self.fv_ammo = FV_MAX_AMMO;
	self.fv_fuel = FV_MAX_FUEL;
	self.fv_fuel_empty_t = 0;
	self.health = FV_MAX_HP;
	self.max_health = FV_MAX_HP;
	self.skin = 0;
	self.th_pain = FV_Pain;
	self.th_die = FV_Die;
	setmodel (self, FV_ModelForKind (kind));
	self.fv_spawn_org = self.origin;
	self.fv_spawn_yaw = self.angles_y;
	FV_Park (self);
	BM_Radar_RegisterVehicle (self, BM_RVEH_HEAVY);
};

void() misc_vehicle_jankyplane  = { FV_MapInit (FV_PLANE); };
void() misc_vehicle_erichead    = { FV_MapInit (FV_ERIC); };
void() misc_vehicle_willmegaman = { FV_MapInit (FV_WILL); };

float(entity e) FV_IsVehicleClass =
{
	if (e == world)
		return FALSE;
	return (e.classname == "misc_vehicle_jankyplane" || e.classname == "misc_vehicle_erichead" || e.classname == "misc_vehicle_willmegaman");
};

entity(entity p) FlyVeh_NearParked =
{
	local entity e, best;
	local float d, bd;

	if (!fv_has_vehicles)
		return world;
	best = world;
	bd = 170;
	e = findradius (p.origin, 170);
	while (e != world)
	{
		if (FV_IsVehicleClass (e) && e.health > 0 && !e.fv_dying && !e.fv_crashing && e.fv_pilot == world && !e.fv_ai)
		{
			d = vlen (e.origin - p.origin);
			if (d < bd)
			{
				bd = d;
				best = e;
			}
		}
		e = e.chain;
	}
	return best;
};

void() FlyVeh_NearPrompt =
{
	local entity fv;

	if (!fv_has_vehicles || self.ishuman != 1 || self.health <= 0 || self.fv_vehicle != world
		|| self.jb_vehicle != world || self.rr_vehicle != world || self.veh_van != world || self.veh_ride != world || self.classname != "player")
		return;
	if (time < self.fv_prompt_scan_t)
		return;
	self.fv_prompt_scan_t = time + 0.12;
	fv = FlyVeh_NearParked (self);
	if (fv == world)
	{
		if (time > self.fv_prompt_t)
			self.fv_prompt_ent = world;
		return;
	}
	if (self.fv_prompt_ent == fv && time < self.fv_prompt_t)
		return;
	self.fv_prompt_ent = fv;
	self.fv_prompt_t = time + 6.0;
	centerprint (self, strcat ("Press H to fly ", FV_KindName (fv.fv_kind)));
};

float() FlyVeh_TryEnterKey =
{
	local entity fv, jb, rr, van;
	local float df;

	if (self.health <= 0 || self.fv_vehicle != world || self.jb_vehicle != world || self.rr_vehicle != world
		|| self.veh_van != world || self.veh_ride != world || self.para_on || EricCannon_Active (self) || MMTank_Driving (self) || FD_Flying (self) || WD_Active (self) || JJ_Active (self))
		return FALSE;
	fv = FlyVeh_NearParked (self);
	if (fv == world)
		return FALSE;

	df = vlen (fv.origin - self.origin);
	jb = JohnBird_NearPerched (self);
	if (jb != world && vlen (jb.origin - self.origin) < df) return FALSE;
	rr = RocketRider_NearParked (self);
	if (rr != world && vlen (rr.origin - self.origin) < df) return FALSE;
	van = Veh_SeatOf (self);
	if (van != world && vlen (van.origin - self.origin) < df) return FALSE;

	FV_Enter (self, fv);
	return TRUE;
};

void(entity p) FlyVeh_Reset =
{
	local entity fv;

	fv = p.fv_vehicle;
	if (fv != world && !bm_wasfreed (fv) && FV_IsVehicleClass (fv) && fv.fv_pilot == p)
		FV_Leave (fv, fv.origin + '0 0 28', '0 0 0', fv.fv_dying);
	else if (fv != world)
		FV_ReleasePlayer (p, p.origin, '0 0 0', p.v_angle_y);
	p.fv_vehicle = world;
};

entity(entity p) FV_MyTemp =
{
	local entity e;

	e = p.fv_my_temp;
	if (e != world && (bm_wasfreed (e) || !FV_IsVehicleClass (e) || !e.fv_temp || e.fv_summoner != p))
	{
		p.fv_my_temp = world;
		e = world;
	}
	return e;
};

void() FlyVeh_ClientGone =
{
	local entity fv;

	fv = self.fv_vehicle;
	if (fv != world && !bm_wasfreed (fv) && fv.fv_pilot == self)
		FV_Leave (fv, fv.origin + '0 0 28', '0 0 0', FALSE);
	self.fv_vehicle = world;
	fv = FV_MyTemp (self);
	if (fv != world && fv.fv_pilot == world)
		remove (fv);
	self.fv_my_temp = world;
};

void() FV_PruneTemps =
{
	local entity e, oldest;
	local float n;

	n = 0;
	oldest = world;
	e = nextent (world);
	while (e != world)
	{
		if (FV_IsVehicleClass (e) && e.fv_temp && e.fv_pilot == world && e.health > 0)
		{
			n = n + 1;
			if (oldest == world)
				oldest = e;
		}
		e = nextent (e);
	}
	if (n > 6 && oldest != world)
		remove (oldest);
};

void() FlyVeh_DespawnIdleTemp =
{
	local entity fv;

	fv = FV_MyTemp (self);
	if (fv != world && fv.fv_pilot == world && fv.health > 0)
	{
		remove (fv);
		self.fv_my_temp = world;
	}
};

float(float kind) FlyVeh_SummonKind =
{
	local entity fv;
	local float cd_until;

	if (self.health <= 0 || self.fv_vehicle != world || self.jb_vehicle != world || self.rr_vehicle != world
		|| self.veh_van != world || self.veh_ride != world || self.fd_head != world
		|| self.para_on || EricCannon_Active (self) || MMTank_Driving (self) || WD_Active (self) || JJ_Active (self))
		return FALSE;

	cd_until = max (self.fv_cooldown_t, self.jb_cooldown_t);
	if (time < cd_until)
	{
		sprint (self, strcat (FV_KindName (kind), " recovering (", ftos (ceil (cd_until - time)), "s)...\n"));
		return FALSE;
	}

	tracebox (self.origin + '0 0 12', FV_HULL_MIN, FV_HULL_MAX, self.origin + '0 0 18', FALSE, self);
	if (trace_startsolid || trace_allsolid || trace_fraction < 1)
	{
		sprint (self, "Need open headroom to summon flying vehicle!\n");
		return FALSE;
	}

	FlyVeh_DespawnIdleTemp ();
	fv = FV_SpawnVehicle (kind, self.origin + '0 0 12', self.v_angle_y, TRUE);
	fv.fv_summoner = self;
	self.fv_my_temp = fv;
	FV_Enter (self, fv);
	return TRUE;
};

void() FlyVeh_Impulse =
{
	local entity fv;
	local vector org;
	local float kind;

	FlyVeh_NearPrompt ();

	if (self.impulse >= 147 && self.impulse <= 149)
	{
		kind = self.impulse - 146; // 1=Plane, 2=Eric, 3=Will
		self.impulse = 0;
		FlyVeh_SummonKind (kind);
		return;
	}

	if (!autocvar_sv_cheats)
		return;

	if (self.impulse >= 161 && self.impulse <= 163)
	{
		kind = self.impulse - 160;
		self.impulse = 0;
		FV_PruneTemps ();
		makevectors ('0 1 0' * self.v_angle_y);
		org = self.origin + v_forward * 180 + '0 0 18';
		fv = FV_SpawnVehicle (kind, org, FV_NormAngle (self.v_angle_y + 180), TRUE);
		fv.fv_summoner = self;
		sprint (self, strcat ("Spawned parked ", FV_KindName (kind), " (140 HP — Press H to fly!)\n"));
		return;
	}

	if (self.impulse >= 164 && self.impulse <= 166)
	{
		kind = self.impulse - 163;
		self.impulse = 0;
		FV_PruneTemps ();
		makevectors ('0 1 0' * self.v_angle_y);
		org = self.origin + v_forward * 340 + '0 0 200';
		fv = FV_SpawnVehicle (kind, org, self.v_angle_y, TRUE);
		fv.fv_summoner = self;
		fv.movetype = MOVETYPE_NONE;
		setsize (fv, FV_HULL_MIN, FV_HULL_MAX);
		fv.fv_spawn_org = org;
		fv.fv_ai = TRUE;
		fv.fv_ai_strafe = 1;
		fv.fv_ai_mode_t = time + 3.0;
		fv.fv_ai_fire_t = time + 1.0;
		fv.fv_flap_t = time + 0.1;
		fv.fv_voice_t = time + 5.0 + random () * 6.0;
		fv.think = FV_AutopilotThink;
		fv.nextthink = time + 0.05;
		sprint (self, strcat ("Launched AI Dogfighter ", FV_KindName (kind), " overhead!\n"));
		return;
	}
};
