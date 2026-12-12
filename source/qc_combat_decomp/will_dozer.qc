#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
WILL DOZER - Character Power-Up, 3D Tank Bulldozer, & Magnetic Vortex (Combat+)
================
*/

float(float deg) WD_Sin =
{
	local float r, s;
	r = deg * 0.01745329;
	s = sin (r);
	return s;
};

float(float deg) WD_Cos =
{
	local float r, c;
	r = deg * 0.01745329;
	c = cos (r);
	return c;
};

float(float a) WD_NormAng =
{
	while (a > 180)
		a = a - 360;
	while (a < -180)
		a = a + 360;
	return a;
};

float(float a) WD_NormYaw =
{
	while (a >= 360)
		a = a - 360;
	while (a < 0)
		a = a + 360;
	return a;
};

float(float cur, float targ, float step) WD_Approach =
{
	if (cur < targ)
	{
		cur = cur + step;
		if (cur > targ)
			cur = targ;
	}
	else
	{
		cur = cur - step;
		if (cur < targ)
			cur = targ;
	}
	return cur;
};

float(float rise, float run) WD_RiseAngle =
{
	local vector d, a;
	local float p;

	d = '0 0 0';
	d_x = run;
	d_z = rise;
	a = vectoangles (d);
	p = a_x;
	if (p > 180)
		p = p - 360;
	return p;
};

// ---------------------------------------------------------------- Voice Catalog (24 Curated Will Clips)

string(float idx) WD_ClipPath =
{
	if (idx == 0)  return "will_dozer/v_chicken_milk.wav";
	if (idx == 1)  return "will_dozer/v_duck_butter.wav";
	if (idx == 2)  return "will_dozer/v_squirty.wav";
	if (idx == 3)  return "will_dozer/v_tastes_good.wav";
	if (idx == 4)  return "will_dozer/v_i_slap_him.wav";
	if (idx == 5)  return "will_dozer/v_bakoland.wav";
	if (idx == 6)  return "will_dozer/v_terminator_sushi.wav";
	if (idx == 7)  return "will_dozer/v_is_it_sweet.wav";
	if (idx == 8)  return "will_dozer/v_how_hot.wav";
	if (idx == 9)  return "will_dozer/v_cold_one.wav";
	if (idx == 10) return "will_dozer/v_look_up_duck_butter.wav";
	if (idx == 11) return "will_dozer/v_where_come_out.wav";
	if (idx == 12) return "will_dozer/v_explain_chicken_milk.wav";
	if (idx == 13) return "will_dozer/v_how_t800_makes.wav";
	if (idx == 14) return "will_dozer/v_nine_inch_sausage.wav";
	if (idx == 15) return "will_dozer/v_sausage_biscuits.wav";
	if (idx == 16) return "will_dozer/v_sausage_butter.wav";
	if (idx == 17) return "will_dozer/v_two_spigots.wav";
	if (idx == 18) return "will_dozer/v_warm_cold_spigots.wav";
	if (idx == 19) return "will_dozer/v_slap_grease.wav";
	if (idx == 20) return "will_dozer/v_buttered_chicken_water.wav";
	if (idx == 21) return "will_dozer/v_making_up_movie.wav";
	if (idx == 22) return "will_dozer/v_stanky_muffin.wav";
	return "will_dozer/v_movie_pitch.wav";
};

float(float idx) WD_ClipDur =
{
	if (idx == 0)  return 0.45;
	if (idx == 1)  return 0.48;
	if (idx == 2)  return 0.48;
	if (idx == 3)  return 1.25;
	if (idx == 4)  return 0.72;
	if (idx == 5)  return 2.02;
	if (idx == 6)  return 1.18;
	if (idx == 7)  return 0.66;
	if (idx == 8)  return 1.40;
	if (idx == 9)  return 1.12;
	if (idx == 10) return 1.70;
	if (idx == 11) return 1.30;
	if (idx == 12) return 1.96;
	if (idx == 13) return 1.92;
	if (idx == 14) return 1.75;
	if (idx == 15) return 2.70;
	if (idx == 16) return 3.45;
	if (idx == 17) return 3.78;
	if (idx == 18) return 2.90;
	if (idx == 19) return 6.30;
	if (idx == 20) return 7.35;
	if (idx == 21) return 9.50;
	if (idx == 22) return 9.80;
	return 17.00;
};

void(entity speaker, float pool, float force_now) WD_Say =
{
	local float idx, r;
	local string path;

	if (!speaker || bm_wasfreed (speaker))
		return;
	if (!force_now && time < speaker.wd_voice_until)
		return;

	r = random ();
	if (pool == 0)
	{
		// Proximity / approach pool: punchy memorable hooks
		idx = floor (r * 14);
		if (idx >= 14)
			idx = 13;
	}
	else if (pool == 1)
	{
		// Short quip pool (transform, spawn, absorb, launch)
		idx = floor (r * 10);
		if (idx >= 10)
			idx = 9;
	}
	else
	{
		// Full driving pool: mix of short punchlines and glorious weird rants
		idx = floor (r * 24);
		if (idx >= 24)
			idx = 23;
	}

	path = WD_ClipPath (idx);
	sound7 (speaker, CHAN_VOICE, path, 1.0, 0.45, SNDSPD * (0.98 + random () * 0.04));
	if (pool == 2)
		speaker.wd_voice_until = time + WD_ClipDur (idx) + 6.5 + random () * 6.5;
	else if (pool == 0)
		speaker.wd_voice_until = time + WD_ClipDur (idx) + 3.5 + random () * 3.0;
	else
		speaker.wd_voice_until = time + WD_ClipDur (idx) + 2.0 + random () * 2.0;
};

// ---------------------------------------------------------------- Precache

void() WD_Precache =
{
	local float i;

	if (wd_precached)
		return;
	wd_precached = TRUE;

	precache_model ("progs/will_player.spr32");
	precache_model ("progs/will_aura.md3");
	precache_model ("progs/will_dozer.md3");
	precache_model ("progs/spike.mdl");
	precache_model ("progs/s_spike.mdl");

	i = 0;
	while (i < 24)
	{
		precache_sound (WD_ClipPath (i));
		i = i + 1;
	}

	precache_sound ("will_dozer/sfx_dozer_idle.wav");
	precache_sound ("will_dozer/sfx_dozer_drive.wav");
	precache_sound ("will_dozer/sfx_dozer_spawn.wav");
	precache_sound ("will_dozer/sfx_dozer_horn.wav");
	precache_sound ("will_dozer/sfx_mag_start.wav");
	precache_sound ("will_dozer/sfx_mag_loop.wav");
	precache_sound ("will_dozer/sfx_mag_suck1.wav");
	precache_sound ("will_dozer/sfx_mag_suck2.wav");
	precache_sound ("will_dozer/sfx_mag_suck3.wav");
	precache_sound ("will_dozer/sfx_mag_launch.wav");
	precache_sound ("will_dozer/sfx_dozer_wreck.wav");
	precache_sound ("will_dozer/sfx_will_transform.wav");
	precache_sound ("will_dozer/sfx_dozer_jump.wav");
	precache_sound ("will_dozer/sfx_wall_smash.wav");
	precache_sound ("items/itembk2.wav");

	wd_fx_vortex = particleeffectnum ("wd_magnet_vortex");
	wd_fx_kirby_wind = particleeffectnum ("wd_kirby_wind");
	wd_fx_suck = particleeffectnum ("wd_magnet_suck");
	wd_fx_launch = particleeffectnum ("wd_magnet_launch");
	wd_fx_exhaust = particleeffectnum ("wd_dozer_exhaust");
	wd_fx_sparkle = particleeffectnum ("wd_will_sparkle");
	wd_fx_wall_smash = particleeffectnum ("wd_wall_smash");
};

// ---------------------------------------------------------------- State Helpers

float(entity p) WD_Active =
{
	if (!p || p == world)
		return FALSE;
	if (p.wd_onfoot)
		return TRUE;
	if (p.wd_dozer != world && !bm_wasfreed (p.wd_dozer) && p.wd_dozer.wd_driver == p)
		return TRUE;
	return FALSE;
};

float(entity p) WD_Hidden =
{
	return WD_Active (p);
};

void(entity p) WD_HidePlayer =
{
	p.alpha = 0.01;
	p.effects = p.effects | EF_NODRAW;
	p.weaponmodel = "";
	if (!(p.flags & FL_NOTARGET))
	{
		p.flags = p.flags | FL_NOTARGET;
		p.wd_notarget = TRUE;
	}
};

void(entity p) WD_UnhidePlayer =
{
	p.alpha = 0;
	p.effects = p.effects - (p.effects & EF_NODRAW);
	if (p.wd_notarget)
	{
		p.wd_notarget = FALSE;
		if (p.flags & FL_NOTARGET)
			p.flags = p.flags - FL_NOTARGET;
	}
};

void(entity p) WD_ClearCamera =
{
	if (p.wd_cam != world)
	{
		if (!bm_wasfreed (p.wd_cam))
			remove (p.wd_cam);
		p.wd_cam = world;
	}
	if (p.ishuman == 1 && (p.classname == "player" || p.clientcamera != p))
	{
		p.clientcamera = p;
		p.view_ofs = '0 0 22';
		msg_entity = p;
		WriteByte (MSG_ONE, 5);	// svc_setview
		WriteEntity (MSG_ONE, p);
	}
};

void(entity p) WD_EnsureCamera =
{
	local entity cam;

	if (p.ishuman != 1)
		return;
	p.view_ofs = '0 0 1';
	if (p.wd_cam == world || bm_wasfreed (p.wd_cam))
	{
		cam = spawn ();
		cam.classname = "wd_cam";
		cam.movetype = MOVETYPE_NONE;
		cam.solid = SOLID_NOT;
		cam.view_ofs = '0 0 0';
		cam.alpha = 0.01;
		cam.scale = 0.01;
		setmodel (cam, "progs/spike.mdl");
		setsize (cam, '0 0 0', '0 0 0');
		setorigin (cam, p.origin + '0 0 36');
		p.wd_cam = cam;
	}
	if (p.clientcamera != p.wd_cam)
	{
		p.clientcamera = p.wd_cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);
		WriteEntity (MSG_ONE, p.wd_cam);
	}
};

// ---------------------------------------------------------------- 16-Dir x 3-Pitch HD Will Sprite Customize

float(entity viewer) WD_Dir16 =
{
	local vector eye, v;
	local float rel, d;

	if (viewer.clientcamera != world && viewer.clientcamera != viewer && !bm_wasfreed (viewer.clientcamera))
		eye = viewer.clientcamera.origin;
	else
		eye = viewer.origin;
	v = eye - self.origin;
	v_z = 0;
	if (vlen (v) < 1)
		return 0;
	rel = vectoyaw (v) - self.angles_y;
	rel = WD_NormYaw (rel);
	d = floor ((rel + 11.25) / 22.5);
	if (d >= 16)
		d = 0;
	return d;
};

float(entity viewer) WD_PitchRingBase =
{
	local vector eye, v;
	local float hd, dz;

	if (viewer.clientcamera != world && viewer.clientcamera != viewer && !bm_wasfreed (viewer.clientcamera))
		eye = viewer.clientcamera.origin;
	else
		eye = viewer.origin;
	v = eye - (self.origin + '0 0 46');
	dz = v_z;
	v_z = 0;
	hd = vlen (v);
	if (hd < 8)
		return (dz >= 0) ? 336 : 448;
	// 5 elevation rings: +82 Top-Down (336), +54 Steep-Above (224), +26 Above (112), 0 Eye (0), -24 Below (448)
	if (dz > hd * 2.15)
		return 336;
	if (dz > hd * 0.85)
		return 224;
	if (dz > hd * 0.28)
		return 112;
	if (dz < -hd * 0.20)
		return 448;
	return 0;
};

float() WD_WillSpriteCustomize =
{
	local float d, ring_base, spd, rf;

	// Standing pickup power-up: clean zero-glow idle spin frames (560..575)
	if (self.classname == "misc_will_powerup")
	{
		rf = floor (time * 10);
		rf = rf - 16 * floor (rf / 16);
		self.frame = 560 + rf;
		return TRUE;
	}

	if (self.owner != world && !bm_wasfreed (self.owner) && self.owner.classname == "player")
	{
		if (self.owner.health <= 0 || self.owner.deadflag)
			return FALSE;
		if (time < self.owner.wd_trans_t)
		{
			rf = floor (time * 20);
			rf = rf - 16 * floor (rf / 16);
			self.frame = 560 + rf;
			return TRUE;
		}
		spd = vlen (self.owner.velocity - '0 0 1' * self.owner.velocity_z);
	}
	else
	{
		spd = 0;
	}

	d = WD_Dir16 (other);
	ring_base = WD_PitchRingBase (other);
	if (spd > 28)
	{
		rf = floor (time * 13);
		rf = rf - 6 * floor (rf / 6);
		self.frame = ring_base + 16 + d * 6 + rf;
	}
	else
	{
		self.frame = ring_base + d;
	}
	return TRUE;
};

// ---------------------------------------------------------------- Orbit / Magnetized Object Cleanup & Launch

void(entity e) WD_DetachFromOrbit =
{
	local entity dz, prev, cur;

	dz = e.wd_orb_owner;
	if (dz != world && !bm_wasfreed (dz))
	{
		prev = world;
		cur = dz.wd_orb_head;
		while (cur != world)
		{
			if (cur == e)
			{
				if (prev == world)
					dz.wd_orb_head = cur.wd_orb_next;
				else
					prev.wd_orb_next = cur.wd_orb_next;
				break;
			}
			prev = cur;
			cur = cur.wd_orb_next;
		}
		if (dz.wd_orb_count > 0)
			dz.wd_orb_count = dz.wd_orb_count - 1;
	}
	e.wd_orb_owner = world;
	e.wd_orb_next = world;
};

void(entity v, float allow_solid) WD_RestoreVehicleClips =
{
	local entity c;

	c = v.veh_clip_head;
	while (c != world && !bm_wasfreed (c))
	{
		if (allow_solid)
		{
			c.solid = SOLID_BBOX;
			c.effects = c.effects - (c.effects & EF_NODRAW);
		}
		else
		{
			c.solid = SOLID_NOT;
			c.effects = c.effects | EF_NODRAW;
		}
		c = c.enemy;
	}
};

float() WD_LaunchedSkipTouch =
{
	if (other == self.owner)
		return TRUE;
	if (time < self.wd_launch_safe_t)
	{
		if (other == self.wd_launch_dozer || other == self.wd_launch_atk || other == self.wd_yeeted_by)
			return TRUE;
		if (other != world && self.wd_launch_salvo > 0 && other.wd_launch_salvo == self.wd_launch_salvo)
			return TRUE;
		if (other == world && time < self.wd_yeet_born + 0.05)
			return TRUE;
	}
	return FALSE;
};

void() WD_MagBulletTouch =
{
	local entity atk;

	if (WD_LaunchedSkipTouch ())
		return;
	atk = (self.wd_launch_atk != world && !bm_wasfreed (self.wd_launch_atk)) ? self.wd_launch_atk : self.owner;
	if (other.takedamage)
	{
		wd_inflicting = 4;
		T_Damage (other, self, atk, 28);
		wd_inflicting = 0;
	}
	te_gunshot (self.origin);
	remove (self);
};

void() WD_GenericProjTouch =
{
	local entity atk;

	if (WD_LaunchedSkipTouch ())
		return;
	if (pointcontents (self.origin) == CONTENT_SKY)
	{
		remove (self);
		return;
	}
	atk = (self.wd_launch_atk != world && !bm_wasfreed (self.wd_launch_atk)) ? self.wd_launch_atk : self.owner;
	wd_inflicting = 1;
	T_RadiusDamage (self, atk, 125, self.wd_launch_dozer);
	wd_inflicting = 0;
	if (other.takedamage)
	{
		wd_inflicting = 1;
		T_Damage (other, self, atk, 85);
		wd_inflicting = 0;
	}
	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, self.origin_x);
	WriteCoord (MSG_BROADCAST, self.origin_y);
	WriteCoord (MSG_BROADCAST, self.origin_z);
	remove (self);
};

void() WD_LaunchedProjTouch =
{
	local void() fn;

	if (WD_LaunchedSkipTouch ())
		return;
	fn = self.wd_saved_touch;
	if (fn && fn != SUB_Null)
		fn ();
	else
		WD_GenericProjTouch ();
};

void() WD_ItemProjTouch =
{
	local entity atk;

	if (WD_LaunchedSkipTouch ())
		return;
	if (other == world && time < self.wd_yeet_born + 0.10)
		return;
	if (pointcontents (self.origin) == CONTENT_SKY)
	{
		remove (self);
		return;
	}
	atk = (self.wd_launch_atk != world && !bm_wasfreed (self.wd_launch_atk)) ? self.wd_launch_atk : self.owner;
	wd_inflicting = 1;
	T_RadiusDamage (self, atk, 145, self.wd_launch_dozer);
	wd_inflicting = 0;
	if (other.takedamage)
	{
		wd_inflicting = 1;
		T_Damage (other, self, atk, 95);
		wd_inflicting = 0;
	}
	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, self.origin_x);
	WriteCoord (MSG_BROADCAST, self.origin_y);
	WriteCoord (MSG_BROADCAST, self.origin_z);
	sound7 (self, CHAN_AUTO, "weapons/r_exp3.wav", 0.9, ATTN_NORM, 108);
	remove (self);
};

void(entity v, entity atk, vector org) WD_DetonateLaunchedVehicle =
{
	local entity inf;

	inf = spawn ();
	inf.classname = "wd_veh_blast";
	inf.wd_launch_dozer = v.wd_launch_dozer;
	inf.wd_launch_atk = atk;
	inf.wd_launch_safe_t = time + 0.35;
	setorigin (inf, org);
	wd_inflicting = 2;
	T_RadiusDamage (inf, atk, 230, world);
	wd_inflicting = 0;
	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, org_x);
	WriteCoord (MSG_BROADCAST, org_y);
	WriteCoord (MSG_BROADCAST, org_z);
	sound (inf, CHAN_AUTO, "will_dozer/sfx_dozer_wreck.wav", 1.0, 0.35);
	remove (inf);

	// Restore or trigger native vehicle wreck/respawn cleanly
	if (v != world && !bm_wasfreed (v))
	{
		v.wd_yeeted_by = world;
		v.wd_yeet_t = 0;
		if (v.wd_saved_scale > 0)
			v.scale = v.wd_saved_scale;
		else
			v.scale = 1;
		if (v.veh_kind > 0)
		{
			v.movetype = v.wd_saved_move;
			v.solid = v.wd_saved_solid;
			v.takedamage = v.wd_saved_takedmg;
			v.touch = v.wd_saved_touch;
			v.think = v.wd_saved_think;
			v.nextthink = time + 0.1;
			WD_RestoreVehicleClips (v, TRUE);
			T_Damage (v, atk, atk, v.health + 500);
		}
		else if (v.classname == "misc_mm_tank")
		{
			v.movetype = v.wd_saved_move;
			v.solid = v.wd_saved_solid;
			v.takedamage = v.wd_saved_takedmg;
			v.touch = v.wd_saved_touch;
			v.think = v.wd_saved_think;
			v.nextthink = time + 0.1;
			T_Damage (v, atk, atk, v.health + 500);
		}
		else
		{
			v.movetype = v.wd_saved_move;
			v.solid = v.wd_saved_solid;
			v.takedamage = v.wd_saved_takedmg;
			v.touch = v.wd_saved_touch;
			if (v.wd_saved_think && v.wd_saved_think != SUB_Null)
			{
				v.think = v.wd_saved_think;
				v.nextthink = time + 0.1;
			}
			else
			{
				v.think = SUB_Null;
				v.nextthink = 0;
			}
			v.velocity = '0 0 180';
		}
	}
};

void(entity v) WD_RestoreLaunchedClean =
{
	if (v == world || bm_wasfreed (v))
		return;
	v.wd_yeeted_by = world;
	v.wd_yeet_t = 0;
	v.wd_launch_salvo = 0;
	if (v.wd_saved_scale > 0)
		v.scale = v.wd_saved_scale;
	else
		v.scale = 1;
	v.movetype = v.wd_saved_move;
	v.solid = v.wd_saved_solid;
	v.takedamage = v.wd_saved_takedmg;
	v.touch = v.wd_saved_touch;
	if (v.wd_saved_think && v.wd_saved_think != SUB_Null)
	{
		v.think = v.wd_saved_think;
		v.nextthink = time + 0.1;
	}
	else
	{
		v.think = SUB_Null;
		v.nextthink = 0;
	}
	if (v.veh_kind > 0)
		WD_RestoreVehicleClips (v, TRUE);
};

void() WD_ThrownVehTouch =
{
	local entity atk;

	if (WD_LaunchedSkipTouch ())
		return;
	if (other == world && time < self.wd_yeet_born + 0.12)
		return;
	atk = self.wd_yeeted_by;
	if (atk == world || bm_wasfreed (atk))
		atk = self;
	WD_DetonateLaunchedVehicle (self, atk, self.origin + '0 0 24');
};

void() WD_ThrownVehThink =
{
	// Only restore cleanly on timeout; explosions trigger strictly on real impact in WD_ThrownVehTouch
	if (time >= self.wd_yeet_t)
	{
		WD_RestoreLaunchedClean (self);
		return;
	}
	if (wd_fx_exhaust >= 0)
		pointparticles (wd_fx_exhaust, self.origin, -self.velocity * 0.2, 1);
	self.angles_x = self.angles_x + 12;
	self.angles_y = self.angles_y + 18;
	self.nextthink = time + 0.05;
};

void(entity dozer, float drop_only) WD_ReleaseOrbitAll =
{
	local entity e, nxt, atk, cur, b, jb;
	local vector vcent, aim, dir, spread, launch_org, spawn_p, fwd_flat, rgt_flat, aim_ang;
	local float i, idx, lane, row, salvo, vpitch, n_bul, fwd_spd, p_spd;

	atk = dozer.wd_driver;
	if (atk == world || bm_wasfreed (atk))
		atk = dozer;
	vcent = dozer.wd_vortex_pos;
	if (vlen (vcent) < 1)
		vcent = dozer.origin + '0 0 54';

	// Always launch horizontally along Dozer's facing yaw; mouse only controls up/down pitch!
	if (atk != world && atk.classname == "player")
		vpitch = bound (-60, WD_NormAng (atk.v_angle_x), 60);
	else
		vpitch = 0;
	makevectors ('0 1 0' * dozer.angles_y);
	fwd_flat = normalize (v_forward);
	rgt_flat = normalize (v_right);
	aim_ang_x = vpitch;
	aim_ang_y = dozer.angles_y;
	aim_ang_z = 0;
	makevectors (aim_ang);
	aim = normalize (v_forward);

	wd_salvo_seq = wd_salvo_seq + 1;
	salvo = wd_salvo_seq;
	fwd_spd = max (0, dozer.wd_fwd_spd);

	// Launch cleanly ahead of blade (vertical pitch lifts launch_org slightly when aiming up)
	launch_org = dozer.origin + fwd_flat * (152 + fwd_spd * 0.16) + '0 0 64' + aim * 24;
	tracebox (dozer.origin + '0 0 64', '-12 -12 -12', '12 12 12', launch_org, TRUE, dozer);
	if (trace_fraction < 1.0)
		launch_org = trace_endpos - aim * 12;

	e = dozer.wd_orb_head;
	dozer.wd_orb_head = world;
	dozer.wd_orb_count = 0;
	idx = 0;

	while (e != world)
	{
		nxt = e.wd_orb_next;
		e.wd_orb_next = world;
		e.wd_orb_owner = world;
		if (!bm_wasfreed (e))
		{
			if (e.wd_saved_scale > 0)
				e.scale = e.wd_saved_scale;
			else if (e.wd_orb_kind != WD_ORB_BULLET)
				e.scale = 1;

			// Non-overlapping staggered 5x3 salvo fan so sibling projectiles separate before colliding
			lane = idx - 5 * floor (idx / 5);
			row = floor (idx / 5);
			spawn_p = launch_org + rgt_flat * ((lane - 2) * 28) + fwd_flat * (row * 26) + '0 0 1' * ((row - 1) * 14);
			tracebox (launch_org, '-10 -10 -10', '10 10 10', spawn_p, TRUE, dozer);
			if (trace_fraction < 1.0)
				spawn_p = trace_endpos;
			idx = idx + 1;

			if (e.wd_orb_kind == WD_ORB_BULLET)
			{
				if (drop_only)
				{
					remove (e);
				}
				else
				{
					spread = rgt_flat * ((lane - 2) * 0.025 + (random () - 0.5) * 0.04) + '0 0 1' * ((random () - 0.5) * 0.05);
					dir = normalize (aim + spread);
					e.owner = dozer;
					e.wd_launch_atk = atk;
					e.wd_launch_dozer = dozer;
					e.wd_launch_salvo = salvo;
					e.wd_yeet_born = time;
					e.wd_launch_safe_t = time + 0.55;
					setorigin (e, spawn_p);
					e.movetype = MOVETYPE_FLYMISSILE;
					e.solid = SOLID_BBOX;
					e.velocity = dir * (2100 + fwd_spd);
					e.angles = vectoangles (e.velocity);
					e.touch = WD_MagBulletTouch;
					e.think = SUB_Remove;
					e.nextthink = time + 2.5;
				}
			}
			else if (e.wd_orb_kind == WD_ORB_ITEM)
			{
				if (drop_only)
				{
					remove (e);
				}
				else if (e.wd_item_cn == "item_powerup_johnbomb")
				{
					spread = rgt_flat * ((lane - 2) * 0.025) + '0 0 1' * ((random () - 0.5) * 0.04);
					dir = normalize (aim + spread);
					JBM_SpawnBomb (atk, spawn_p, dir * (1260 + fwd_spd) + '0 0 130', 1.8);
					jb = find (world, classname, "jbm_bomb");
					while (jb != world)
					{
						if (jb.owner == atk && jb.jbm_t0 == time)
						{
							jb.owner = dozer;
							jb.wd_launch_atk = atk;
							jb.wd_launch_dozer = dozer;
							jb.wd_launch_salvo = salvo;
							jb.wd_yeet_born = time;
							jb.wd_launch_safe_t = time + 0.55;
							jb.wd_saved_touch = jb.touch;
							jb.touch = WD_LaunchedProjTouch;
							break;
						}
						jb = find (jb, classname, "jbm_bomb");
					}
					remove (e);
				}
				else
				{
					spread = rgt_flat * ((lane - 2) * 0.03 + (random () - 0.5) * 0.04) + '0 0 1' * ((random () - 0.5) * 0.05);
					dir = normalize (aim + spread);
					e.owner = dozer;
					e.wd_launch_atk = atk;
					e.wd_launch_dozer = dozer;
					e.wd_launch_salvo = salvo;
					e.wd_yeet_born = time;
					e.wd_launch_safe_t = time + 0.55;
					setorigin (e, spawn_p);
					e.movetype = MOVETYPE_BOUNCE;
					e.solid = SOLID_BBOX;
					e.velocity = dir * (1460 + fwd_spd) + '0 0 110';
					e.avelocity = '180 280 120';
					e.touch = WD_ItemProjTouch;
					e.think = SUB_Remove;
					e.nextthink = time + 4.0;
				}
			}
			else if (e.wd_orb_kind == WD_ORB_PROJ)
			{
				if (drop_only)
				{
					e.movetype = e.wd_saved_move;
					e.solid = e.wd_saved_solid;
					e.touch = e.wd_saved_touch;
					if (e.wd_saved_think && e.wd_saved_think != SUB_Null)
					{
						e.think = e.wd_saved_think;
						e.nextthink = time + 0.1;
					}
					else
					{
						e.think = SUB_Null;
						e.nextthink = 0;
					}
				}
				else
				{
					spread = rgt_flat * ((lane - 2) * 0.03 + (random () - 0.5) * 0.04) + '0 0 1' * ((random () - 0.5) * 0.05);
					dir = normalize (aim + spread);
					e.owner = dozer;
					e.milky_owner = atk;
					e.wd_launch_atk = atk;
					e.wd_launch_dozer = dozer;
					e.wd_launch_salvo = salvo;
					e.wd_yeet_born = time;
					e.wd_launch_safe_t = time + 0.55;
					setorigin (e, spawn_p);
					p_spd = 1520 + fwd_spd;
					if (e.classname == "jbm_bomb")
					{
						e.movetype = MOVETYPE_BOUNCE;
						e.solid = SOLID_BBOX;
						e.velocity = dir * (1260 + fwd_spd) + '0 0 140';
						e.attack_finished = time + 1.8;
						e.jbm_rise_t = time + 1.3;
						e.touch = WD_LaunchedProjTouch;
						e.think = e.wd_saved_think;
						e.nextthink = time + 0.05;
					}
					else
					{
						e.movetype = MOVETYPE_FLYMISSILE;
						e.solid = SOLID_BBOX;
						e.velocity = dir * p_spd;
						e.angles = vectoangles (e.velocity);
						e.touch = WD_LaunchedProjTouch;
						e.think = SUB_Remove;
						e.nextthink = time + 4.0;
					}
				}
			}
			else if (e.wd_orb_kind == WD_ORB_VEH)
			{
				if (drop_only)
				{
					e.movetype = e.wd_saved_move;
					e.solid = e.wd_saved_solid;
					e.takedamage = e.wd_saved_takedmg;
					e.touch = e.wd_saved_touch;
					if (e.wd_saved_think && e.wd_saved_think != SUB_Null)
					{
						e.think = e.wd_saved_think;
						e.nextthink = time + 0.1;
					}
					else
					{
						e.think = SUB_Null;
						e.nextthink = 0;
					}
					e.velocity = '0 0 80';
					if (e.veh_kind > 0)
						WD_RestoreVehicleClips (e, TRUE);
				}
				else
				{
					spread = rgt_flat * ((lane - 2) * 0.03) + '0 0 1' * ((random () - 0.5) * 0.04);
					dir = normalize (aim + spread);
					e.owner = dozer;
					e.wd_launch_atk = atk;
					e.wd_launch_dozer = dozer;
					e.wd_launch_salvo = salvo;
					e.wd_launch_safe_t = time + 0.55;
					e.wd_yeeted_by = atk;
					e.wd_yeet_born = time;
					e.wd_yeet_t = time + 2.8;
					e.flags = e.flags - (e.flags & FL_ONGROUND);
					setorigin (e, spawn_p);
					e.movetype = MOVETYPE_BOUNCE;
					e.solid = SOLID_BBOX;
					e.takedamage = DAMAGE_NO;
					e.velocity = dir * (1260 + fwd_spd * 0.85) + '0 0 130';
					e.touch = WD_ThrownVehTouch;
					e.think = WD_ThrownVehThink;
					e.nextthink = time + 0.05;
				}
			}
			else if (e.wd_orb_kind == WD_ORB_ACTOR)
			{
				e.wd_st_flags = e.wd_st_flags - (e.wd_st_flags & 1);
				e.movetype = e.wd_saved_move;
				if (e.movetype == MOVETYPE_NONE)
					e.movetype = (e.classname == "player") ? MOVETYPE_WALK : MOVETYPE_STEP;
				e.solid = e.wd_saved_solid;
				if (e.solid == SOLID_NOT)
					e.solid = SOLID_SLIDEBOX;
				e.takedamage = e.wd_saved_takedmg;
				e.flags = e.flags - (e.flags & FL_ONGROUND);
				setorigin (e, spawn_p);
				if (drop_only)
				{
					e.velocity = '0 0 140';
				}
				else
				{
					spread = rgt_flat * ((lane - 2) * 0.035) + '0 0 1' * ((random () - 0.5) * 0.04);
					dir = normalize (aim + spread);
					if (e.classname != "player" && !(e.flags & FL_MONSTER))
						e.movetype = MOVETYPE_TOSS;
					e.velocity = dir * (1320 + fwd_spd * 0.75) + '0 0 210';
					e.wd_launch_dozer = dozer;
					e.wd_launch_salvo = salvo;
					e.wd_launch_safe_t = time + 0.55;
					e.wd_yeeted_by = atk;
					e.wd_yeet_born = time;
					e.wd_yeet_t = time + 2.6;
					// Link into yeet impact tracker
					cur = wd_yeet_head;
					while (cur != world && cur != e)
						cur = cur.wd_yeet_next;
					if (cur == world)
					{
						e.wd_yeet_next = wd_yeet_head;
						wd_yeet_head = e;
					}
				}
			}
		}
		e = nxt;
	}

	// Launch banked hitscan bullets!
	if (!drop_only && dozer.wd_bullet_bank > 0)
	{
		n_bul = min (28, dozer.wd_bullet_bank);
		i = 0;
		while (i < n_bul)
		{
			spread = rgt_flat * ((random () - 0.5) * 0.14) + '0 0 1' * ((random () - 0.5) * 0.12);
			dir = normalize (aim + spread);
			b = spawn ();
			b.classname = "wd_mag_bullet";
			b.owner = dozer;
			b.wd_launch_atk = atk;
			b.wd_launch_dozer = dozer;
			b.wd_launch_salvo = salvo;
			b.wd_yeet_born = time;
			b.wd_launch_safe_t = time + 0.55;
			b.movetype = MOVETYPE_FLYMISSILE;
			b.solid = SOLID_BBOX;
			b.scale = 1.8;
			setmodel (b, "progs/s_spike.mdl");
			setsize (b, '0 0 0', '0 0 0');
			setorigin (b, launch_org + dir * (16 + random () * 32) + '0 0 1' * ((random () - 0.5) * 24));
			b.velocity = dir * (1950 + fwd_spd + random () * 400);
			b.angles = vectoangles (b.velocity);
			b.touch = WD_MagBulletTouch;
			b.think = SUB_Remove;
			b.nextthink = time + 2.2;
			i = i + 1;
		}
	}
	dozer.wd_bullet_bank = 0;
};

void(entity dozer, entity target, float kind) WD_CaptureIntoOrbit =
{
	local float idx, r;

	if (!target || bm_wasfreed (target) || target.wd_orb_owner != world)
		return;
	if (dozer.wd_orb_count >= WD_MAX_ORBIT)
		return;

	target.wd_orb_owner = dozer;
	target.wd_orb_kind = kind;
	target.wd_saved_move = target.movetype;
	target.wd_saved_solid = target.solid;
	target.wd_saved_takedmg = target.takedamage;
	target.wd_saved_scale = target.scale;
	target.wd_saved_touch = target.touch;
	target.wd_saved_think = target.think;
	target.wd_saved_nextthink = target.nextthink;
	target.wd_saved_owner = target.owner;

	idx = dozer.wd_orb_count;
	target.wd_orb_idx = idx;
	target.wd_orb_ang = random () * 360;
	target.wd_orb_rad = 42 + random () * 76;
	target.wd_orb_z = (random () - 0.5) * 64;

	target.wd_orb_next = dozer.wd_orb_head;
	dozer.wd_orb_head = target;
	dozer.wd_orb_count = dozer.wd_orb_count + 1;

	target.movetype = MOVETYPE_NONE;
	target.solid = SOLID_NOT;
	target.velocity = '0 0 0';

	if (kind == WD_ORB_PROJ)
	{
		target.touch = SUB_Null;
		if (!target.think)
			target.think = SUB_Null;
		target.nextthink = (target.think != SUB_Null) ? (time + 30) : 0;
	}
	else if (kind == WD_ORB_ITEM)
	{
		target.touch = SUB_Null;
		if (!target.think)
			target.think = SUB_Null;
		target.nextthink = (target.think != SUB_Null) ? (time + 30) : 0;
	}
	else if (kind == WD_ORB_VEH)
	{
		// Eject any driver/pilot safely before lifting the vehicle into orbit
		if (target.veh_driver != world && !bm_wasfreed (target.veh_driver))
		{
			Veh_DriverBail (target);
			Veh_AllPassengersBail (target, FALSE);
		}
		if (target.classname == "misc_mm_tank" && target.mmt_driver != world && !bm_wasfreed (target.mmt_driver))
			MMT_Leave (target, target.mmt_driver, FALSE);
		if (target.fv_pilot != world && !bm_wasfreed (target.fv_pilot))
		{
			target.fv_pilot.velocity = '0 0 260';
			target.fv_pilot = world;
		}
		if (target.veh_kind > 0)
			WD_RestoreVehicleClips (target, FALSE);
		target.touch = SUB_Null;
		if (!target.think)
			target.think = SUB_Null;
		target.nextthink = (target.think != SUB_Null) ? (time + 30) : 0;
		target.takedamage = DAMAGE_NO;
		if (target.scale <= 0 || target.scale == 1)
			target.scale = 0.72;
	}
	else if (kind == WD_ORB_ACTOR)
	{
		target.flags = target.flags - (target.flags & FL_ONGROUND);
		target.wd_st_flags = target.wd_st_flags | 1;
	}

	r = random ();
	if (r < 0.33)
		sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_mag_suck1.wav", 0.9, 0.5, 96 + random () * 14);
	else if (r < 0.66)
		sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_mag_suck2.wav", 0.9, 0.5, 96 + random () * 14);
	else
		sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_mag_suck3.wav", 0.9, 0.5, 96 + random () * 14);
};

float(entity dozer, entity attacker, entity inflictor, float damage) WD_CheckMagnetAbsorb =
{
	local entity b;

	if (!dozer || bm_wasfreed (dozer) || dozer.classname != "misc_will_dozer")
		return FALSE;
	if (!dozer.wd_mag_on || dozer.wd_state == WD_STATE_WRECK)
		return FALSE;
	if (attacker == dozer.wd_driver || attacker == dozer)
		return FALSE;
	// Intercept hitscan bullets, pellets, and fast small projectiles directed at the magnetized Will Dozer
	if (inflictor == attacker || (inflictor != world && (inflictor.classname == "player" || inflictor.classname == "spike" || inflictor.classname == "laser")))
	{
		if (damage > 85)
			return FALSE;
		if (dozer.wd_bullet_bank < WD_MAX_BULLETS)
			dozer.wd_bullet_bank = dozer.wd_bullet_bank + 1;
		// Spawn a visible metallic bullet slug prop into orbit (up to orbit cap)
		if (dozer.wd_orb_count < WD_MAX_ORBIT && (dozer.wd_bullet_bank <= 10 || random () < 0.25))
		{
			b = spawn ();
			b.classname = "wd_orb_bullet_vis";
			b.scale = 2.0;
			setmodel (b, "progs/s_spike.mdl");
			setsize (b, '0 0 0', '0 0 0');
			setorigin (b, dozer.wd_vortex_pos + ('0 0 1' * ((random () - 0.5) * 40)));
			WD_CaptureIntoOrbit (dozer, b, WD_ORB_BULLET);
		}
		if (wd_fx_suck >= 0)
			pointparticles (wd_fx_suck, dozer.wd_vortex_pos, '0 0 0', 1);
		return TRUE;
	}
	return FALSE;
};

// ---------------------------------------------------------------- Magnetic Scan & Orbit Update

float(entity e) WD_ClassifyTarget =
{
	local string cn, p4, p5, p7;

	cn = e.classname;
	if (cn == "" || cn == string_null || cn == "worldspawn" || cn == "misc_will_powerup" || cn == "will_vis"
		|| cn == "will_aura" || cn == "wd_cam" || cn == "wd_orb_item" || cn == "wd_orb_bullet_vis")
		return WD_ORB_NONE;

	if (cn == "missile" || cn == "grenade" || cn == "spike" || cn == "laser" || cn == "hiplaser" || cn == "playershot"
		|| cn == "wizspike" || cn == "knightspike" || cn == "knight2spike" || cn == "gruntspike" || cn == "afritspike"
		|| cn == "furyspike" || cn == "jimrocket" || cn == "carniv_projectile" || cn == "slimeball" || cn == "ShalrathMissile"
		|| cn == "Reiver_fireball" || cn == "ghost_follower" || cn == "shamblerbeam" || cn == "MiniGrenade"
		|| cn == "hknight2_homing" || cn == "yakman_projectile" || cn == "skull" || cn == "skull_fly"
		|| cn == "mm_tank_bar" || cn == "proximity_grenade" || cn == "netsend_disk"
		|| cn == "dookie_shot" || cn == "dookie_glob" || cn == "robdob" || cn == "wc_shot" || cn == "kyle_proj"
		|| cn == "megaman" || cn == "milky" || cn == "greenjar_proj" || cn == "greenguy_mini" || cn == "pickle"
		|| cn == "bigbanana" || cn == "minibanana" || cn == "fv_projectile" || cn == "jb_bottle_proj"
		|| cn == "jb_aerosol_bomb" || cn == "jb_whip_proj" || cn == "jb_spray_glob" || cn == "cyrax_net_proj"
		|| cn == "jbm_bomb" || cn == "jbm_can" || cn == "jbm_headgren")
		return WD_ORB_PROJ;

	if (e.veh_kind > 0 && e.veh_state != VEH_STATE_WRECK)
		return WD_ORB_VEH;
	if (cn == "misc_mm_tank" && e.mmt_state != MMT_STATE_WRECK)
		return WD_ORB_VEH;
	if (cn == "misc_vehicle_rocketrider" || cn == "misc_vehicle_johnbird" || (e.fv_kind > 0 && e.health > 0))
		return WD_ORB_VEH;
	if (cn == "misc_traffic_car" || cn == "spruce_schoolbus" || e.bike_kind > 0)
		return WD_ORB_VEH;
	if (cn == "lan_prop" || cn == "lol_prop" || cn == "wd_prop" || cn == "jb_prop"
		|| cn == "bako_boulder" || cn == "bako_boulder_piece" || cn == "bako_wall_chunk"
		|| cn == "misc_explobox" || cn == "misc_explobox2")
		return WD_ORB_VEH;

	if (cn == "player" && !e.bm_obs && e.health > 0 && !e.deadflag)
		return WD_ORB_ACTOR;
	if ((e.flags & FL_MONSTER) && e.health > 0 && !e.deadflag)
		return WD_ORB_ACTOR;
	p4 = substring (cn, 0, 4);
	if (p4 == "npc_" && e.health > 0 && !e.npc_dead && e.solid != SOLID_NOT)
		return WD_ORB_ACTOR;
	if (e.solid == SOLID_SLIDEBOX && e.takedamage && e.health > 0 && e.movetype != MOVETYPE_NONE)
		return WD_ORB_ACTOR;

	p5 = substring (cn, 0, 5);
	p7 = substring (cn, 0, 7);
	if ((e.flags & FL_ITEM) || p5 == "item_" || p7 == "weapon_")
	{
		if (e.solid != SOLID_NOT && !(e.effects & EF_NODRAW) && e.model != "" && e.model != string_null)
			return WD_ORB_ITEM;
	}

	return WD_ORB_NONE;
};

void(entity dozer, entity item) WD_CapturePickupClone =
{
	local entity cl;

	if (!item || bm_wasfreed (item) || item.solid == SOLID_NOT)
		return;

	cl = spawn ();
	cl.classname = "wd_orb_item";
	cl.wd_item_cn = item.classname;
	cl.skin = item.skin;
	cl.scale = (item.scale > 0) ? item.scale : 1.0;
	if (item.model != "" && item.model != string_null)
		setmodel (cl, item.model);
	else
		setmodel (cl, "progs/s_spike.mdl");
	setsize (cl, '0 0 0', '0 0 0');
	setorigin (cl, item.origin + '0 0 12');

	// Hide original map pickup on normal respawn timer instead of deleting permanently!
	item.solid = SOLID_NOT;
	item.effects = item.effects | EF_NODRAW;
	if (item.classname == "item_powerup_johnbomb")
		item.think = JBM_ItemRespawn;
	else
		item.think = SUB_regen;
	item.nextthink = time + 20.0;

	WD_CaptureIntoOrbit (dozer, cl, WD_ORB_ITEM);
};

void(entity dozer, float dt) WD_MagnetTick =
{
	local entity e, cand, nxt, drv, cur;
	local vector vcent, to_t, fwd_flat, rgt_flat, opos, wind_p, wind_v;
	local float k, dist, dot_f, ang, rad, wi, orb_expand, pull_vz;

	drv = dozer.wd_driver;
	// Strictly anchor magnetized cluster DIRECTLY IN FRONT of Dozer hull yaw (ignores mouse look/pan!)
	makevectors ('0 1 0' * dozer.angles_y);
	fwd_flat = v_forward;
	fwd_flat_z = 0;
	fwd_flat = normalize (fwd_flat);
	rgt_flat_x = 0 - fwd_flat_y;
	rgt_flat_y = fwd_flat_x;
	rgt_flat_z = 0;

	orb_expand = min (28, dozer.wd_orb_count * 0.90);
	vcent = dozer.origin + fwd_flat * (150 + orb_expand) + '0 0 54';
	dozer.wd_vortex_pos = vcent;

	// Wide Kirby airflow suction cone: visible wind streamlines flowing straight INTO the blade!
	if (time >= dozer.wd_fx_t)
	{
		dozer.wd_fx_t = time + 0.05;
		if (wd_fx_vortex >= 0)
			pointparticles (wd_fx_vortex, dozer.origin + fwd_flat * 116 + '0 0 42', fwd_flat * -260, 1);
		if (wd_fx_kirby_wind >= 0)
		{
			wi = 0;
			while (wi < 8)
			{
				wind_p = dozer.origin + fwd_flat * (215 + random () * 270)
					+ rgt_flat * ((random () - 0.5) * 320)
					+ '0 0 1' * (30 + random () * 116);
				wind_v = normalize ((dozer.origin + fwd_flat * 114 + '0 0 50') - wind_p) * (600 + random () * 260);
				pointparticles (wd_fx_kirby_wind, wind_p, wind_v, 1);
				wi = wi + 1;
			}
		}
	}

	// Magnet loop sound
	if (time >= dozer.wd_mag_snd_t)
	{
		sound7 (dozer, CHAN_ITEM, "will_dozer/sfx_mag_loop.wav", 0.90, 0.35, 100);
		dozer.wd_mag_snd_t = time + 0.78;
	}

	// Scan for new targets around vortex if room in orbit
	if (dozer.wd_orb_count < WD_MAX_ORBIT)
	{
		cand = world;
		e = findradius (vcent, autocvar_wd_mag_range);
		while (e != world)
		{
			if (e != dozer && e != drv && e.wd_orb_owner == world)
			{
				k = WD_ClassifyTarget (e);
				if (k != WD_ORB_NONE)
				{
					// Skip teammates on actor capture
					if (k == WD_ORB_ACTOR && drv != world && (teamplay || CTF_ENABLED) && drv.team > 0 && e.team == drv.team)
					{
						e = e.chain;
						continue;
					}
					// Skip actors currently riding inside another Will Dozer
					if (k == WD_ORB_ACTOR && e.wd_dozer != world)
					{
						e = e.chain;
						continue;
					}
					to_t = e.origin - dozer.origin;
					dist = vlen (to_t);
					if (dist < 280)
						dot_f = 1.0;
					else
						dot_f = normalize (to_t) * fwd_flat;

					if (dot_f >= 0.10)
					{
						e.wd_orb_next = cand;
						e.wd_orb_kind = k;
						cand = e;
					}
				}
			}
			e = e.chain;
		}

		// Pull distant targets toward vortex, capture close ones into orbit
		cur = cand;
		while (cur != world)
		{
			nxt = cur.wd_orb_next;
			cur.wd_orb_next = world;
			k = cur.wd_orb_kind;
			cur.wd_orb_kind = WD_ORB_NONE;
			if (!bm_wasfreed (cur))
			{
				dist = vlen (vcent - cur.origin);
				if (dist < 235 || k == WD_ORB_PROJ)
				{
					if (k == WD_ORB_ITEM)
						WD_CapturePickupClone (dozer, cur);
					else
						WD_CaptureIntoOrbit (dozer, cur, k);
					if (k == WD_ORB_ACTOR || k == WD_ORB_VEH)
						WD_Say (dozer, 1, FALSE);
				}
				else
				{
					// Strong visible pull toward the magnetic blade at vortex height!
					to_t = normalize (vcent - cur.origin);
					if (k == WD_ORB_ACTOR)
					{
						cur.flags = cur.flags - (cur.flags & FL_ONGROUND);
						pull_vz = bound (-140, (vcent_z - cur.origin_z) * 4.5, 160);
						cur.velocity = cur.velocity * 0.55 + to_t * 620;
						cur.velocity_z = pull_vz;
						if (wd_fx_suck >= 0 && random () < 0.45)
							pointparticles (wd_fx_suck, cur.origin + '0 0 24', to_t * 280, 1);
					}
					else if (k == WD_ORB_ITEM)
					{
						setorigin (cur, cur.origin + to_t * min (dist, 560 * dt));
						if (wd_fx_suck >= 0 && random () < 0.45)
							pointparticles (wd_fx_suck, cur.origin + '0 0 16', to_t * 280, 1);
					}
					else if (k == WD_ORB_VEH)
					{
						setorigin (cur, cur.origin + to_t * min (dist, 460 * dt) + '0 0 1' * bound (-120 * dt, (vcent_z - cur.origin_z) * 4 * dt, 120 * dt));
						if (wd_fx_suck >= 0 && random () < 0.45)
							pointparticles (wd_fx_suck, cur.origin + '0 0 32', to_t * 280, 1);
					}
				}
			}
			cur = nxt;
		}
	}

	// Spin all captured entities in one floating Katamari ball DEAD IN FRONT of the blade!
	cur = dozer.wd_orb_head;
	while (cur != world)
	{
		nxt = cur.wd_orb_next;
		if (bm_wasfreed (cur) || (cur.wd_orb_kind == WD_ORB_ACTOR && (cur.health <= 0 || cur.deadflag)))
		{
			WD_DetachFromOrbit (cur);
		}
		else
		{
			cur.wd_orb_ang = WD_NormYaw (cur.wd_orb_ang + dt * (240 + cur.wd_orb_idx * 16));
			ang = cur.wd_orb_ang;
			rad = min (42, cur.wd_orb_rad * 0.46);
			opos = vcent + rgt_flat * (WD_Cos (ang) * rad) + fwd_flat * (WD_Sin (ang) * (rad * 0.38)) + '0 0 1' * bound (-18, WD_Sin (ang * 1.3) * 14 + cur.wd_orb_z * 0.18, 22);
			setorigin (cur, opos);
			cur.angles_y = WD_NormYaw (cur.angles_y + dt * 360);
			if (cur.wd_orb_kind == WD_ORB_PROJ || cur.wd_orb_kind == WD_ORB_VEH || cur.wd_orb_kind == WD_ORB_ITEM)
				cur.nextthink = time + 20;
		}
		cur = nxt;
	}
};

// ---------------------------------------------------------------- Dozer Ground, Hull Collision & Driving Physics

void(entity dozer, vector test_org, vector step_vec) WD_CheckGroundAt =
{
	local float avg_z, rise, z_fl, z_fr, z_rl, z_rr;
	local vector p_fl, p_fr, p_rl, p_rr, fwd, rgt;

	if (dozer.wd_vz > 0)
	{
		dozer.wd_air = TRUE;
		return;
	}

	makevectors ('0 1 0' * dozer.angles_y);
	fwd = v_forward;
	rgt = v_right;

	p_fl = test_org + fwd * 44 - rgt * 34;
	p_fr = test_org + fwd * 44 + rgt * 34;
	p_rl = test_org - fwd * 44 - rgt * 34;
	p_rr = test_org - fwd * 44 + rgt * 34;

	traceline (p_fl + '0 0 38', p_fl - '0 0 42', TRUE, dozer);
	z_fl = trace_endpos_z;
	traceline (p_fr + '0 0 38', p_fr - '0 0 42', TRUE, dozer);
	z_fr = trace_endpos_z;
	traceline (p_rl + '0 0 38', p_rl - '0 0 42', TRUE, dozer);
	z_rl = trace_endpos_z;
	traceline (p_rr + '0 0 38', p_rr - '0 0 42', TRUE, dozer);
	z_rr = trace_endpos_z;

	avg_z = (z_fl + z_fr + z_rl + z_rr) * 0.25;
	rise = ((z_fl + z_fr) - (z_rl + z_rr)) * 0.5;
	dozer.wd_air = (test_org_z - avg_z > 10);
	if (!dozer.wd_air)
	{
		dozer.origin_z = WD_Approach (test_org_z, avg_z, 22);
		setorigin (dozer, dozer.origin);
		dozer.angles_x = WD_Approach (WD_NormAng (dozer.angles_x), bound (-28, WD_RiseAngle (rise, 88), 28), 6);
		dozer.angles_z = 0;
	}
};

void(entity dozer, entity hit, float spd) WD_RamHit =
{
	local entity atk;
	local vector dir;
	local float dmg;

	if (!hit || bm_wasfreed (hit) || !hit.takedamage || hit == dozer || hit == dozer.wd_driver)
		return;
	if (time < hit.wd_hit_t)
		return;
	hit.wd_hit_t = time + 0.30;

	atk = dozer.wd_driver;
	if (atk == world || bm_wasfreed (atk))
		atk = dozer;
	dir = hit.origin - dozer.origin;
	dir_z = 0;
	if (vlen (dir) < 1)
	{
		makevectors ('0 1 0' * dozer.angles_y);
		dir = v_forward;
	}
	else
		dir = normalize (dir);

	dmg = 90 + spd * 0.45;
	if ((hit.flags & FL_CLIENT) || (hit.flags & FL_MONSTER))
	{
		hit.velocity = hit.velocity + dir * (320 + spd * 1.1) + '0 0 240';
		hit.flags = hit.flags - (hit.flags & FL_ONGROUND);
	}
	wd_inflicting = 3;
	T_Damage (hit, dozer, atk, dmg);
	wd_inflicting = 0;
	sound7 (hit, CHAN_AUTO, "will_dozer/sfx_mag_suck1.wav", 0.9, 0.5, 78);
};

void(entity dozer) WD_CheckEnvPads =
{
	local entity pad, e;
	local vector pv;

	if (time < dozer.wd_pad_t)
		return;

	if (skypad_present && skypad_head != world)
	{
		pad = skypad_head;
		while (pad != world)
		{
			if (!(dozer.absmax_x < pad.absmin_x || dozer.absmin_x > pad.absmax_x
				|| dozer.absmax_y < pad.absmin_y || dozer.absmin_y > pad.absmax_y
				|| dozer.absmax_z < pad.absmin_z - 16 || dozer.absmin_z > pad.absmax_z + 16))
			{
				SkyPad_LaunchWillDozer (pad, dozer);
				return;
			}
			pad = pad.skypad_next;
		}
	}

	e = findradius (dozer.origin + '0 0 28', 110);
	while (e != world)
	{
		if (e.classname == "trigger_push" && e.solid != SOLID_NOT)
		{
			if (!(dozer.absmax_x < e.absmin_x || dozer.absmin_x > e.absmax_x
				|| dozer.absmax_y < e.absmin_y || dozer.absmin_y > e.absmax_y
				|| dozer.absmax_z < e.absmin_z || dozer.absmin_z > e.absmax_z))
			{
				dozer.wd_pad_t = time + 0.45;
				pv = (e.speed * e.movedir) * 10;
				dozer.wd_ext_vel_x = pv_x;
				dozer.wd_ext_vel_y = pv_y;
				dozer.wd_ext_vel_z = 0;
				dozer.wd_vz = max (dozer.wd_vz, max (420, pv_z));
				dozer.wd_air = TRUE;
				setorigin (dozer, dozer.origin + '0 0 8');
				if (!(e.spawnflags & 1))
					sound7 (dozer, CHAN_AUTO, "ambience/windfly.wav", 0.78, ATTN_NORM, SNDSPD);
				return;
			}
		}
		e = e.chain;
	}
};

void(entity dozer, float dt) WD_MoveHull =
{
	local vector fwd, move, start, end, step_start, step_end, nrm, hmin, hmax;
	local float spd, tries;
	local entity hit;

	hmin = '-36 -36 8';
	hmax = '36 36 88';
	makevectors ('0 1 0' * dozer.angles_y);
	fwd = v_forward;
	spd = dozer.wd_fwd_spd;
	move = (fwd * spd + dozer.wd_ext_vel) * dt;
	dozer.wd_ext_vel = dozer.wd_ext_vel * (1.0 - min (0.95, (dozer.wd_air ? 0.42 : 3.6) * dt));

	// Escape tiny corner clips cleanly before sweeping
	tracebox (dozer.origin, hmin, hmax, dozer.origin, FALSE, dozer);
	if (trace_startsolid)
	{
		tracebox (dozer.origin + '0 0 18', hmin, hmax, dozer.origin + '0 0 18', TRUE, dozer);
		if (!trace_startsolid)
			setorigin (dozer, trace_endpos);
	}

	if (vlen (move) > 0.05)
	{
		start = dozer.origin;
		end = start + move;
		tracebox (start, hmin, hmax, end, FALSE, dozer);
		if (trace_fraction >= 0.99)
		{
			setorigin (dozer, trace_endpos);
		}
		else
		{
			hit = trace_ent;
			if (hit != world)
			{
				BakoCity_OnRam (dozer, hit, max (fabs (spd), 220));
				if (hit.takedamage && fabs (spd) > 120)
					WD_RamHit (dozer, hit, fabs (spd));
			}

			// Try stepping up curbs, stairs & rubble up to 38u
			step_start = start + '0 0 38';
			step_end = end + '0 0 38';
			tracebox (step_start, hmin, hmax, step_end, FALSE, dozer);
			if (trace_fraction > 0.45 && !trace_startsolid)
			{
				tracebox (trace_endpos, hmin, hmax, trace_endpos - '0 0 40', FALSE, dozer);
				setorigin (dozer, trace_endpos);
			}
			else
			{
				// Clean 2-pass wall-normal slide so tracks never snag on corners or doorways
				tries = 0;
				while (tries < 2 && vlen (move) > 0.05)
				{
					nrm = trace_plane_normal;
					nrm_z = 0;
					if (vlen (nrm) < 0.05)
						break;
					nrm = normalize (nrm);
					move = move - nrm * (move * nrm);
					tracebox (dozer.origin, hmin, hmax, dozer.origin + move, FALSE, dozer);
					setorigin (dozer, trace_endpos);
					if (trace_fraction >= 0.98)
						break;
					if (trace_ent != world)
						BakoCity_OnRam (dozer, trace_ent, max (fabs (spd), 220));
					tries = tries + 1;
				}
				dozer.wd_fwd_spd = dozer.wd_fwd_spd * 0.85;
			}
		}
	}

	WD_CheckEnvPads (dozer);
	WD_CheckGroundAt (dozer, dozer.origin, move);
	if (dozer.wd_air)
	{
		dozer.wd_vz = dozer.wd_vz - 800 * dt;
		tracebox (dozer.origin, hmin - '0 0 8', hmax, dozer.origin + '0 0 1' * (dozer.wd_vz * dt), TRUE, dozer);
		setorigin (dozer, trace_endpos);
		if (trace_fraction < 1 && dozer.wd_vz < 0)
		{
			dozer.wd_vz = 0;
			dozer.wd_air = FALSE;
		}
	}
	else
	{
		dozer.wd_vz = 0;
	}
};

// ---------------------------------------------------------------- Dozer Camera & Aim

void(entity p, entity dozer) WD_UpdateDozerCam =
{
	local vector pivot, back_dir, cam_des, aim_ang;
	local float dist, up_h, vpitch;

	makevectors (p.v_angle);

	pivot = dozer.origin + '0 0 68';
	if (p.wd_cam_mode == 1)
	{
		dist = 425;
		up_h = 94;
	}
	else
	{
		dist = 330;
		up_h = 66;
	}

	back_dir = -v_forward;
	cam_des = pivot + back_dir * dist + '0 0 1' * up_h;
	tracebox (pivot, '-6 -6 -6', '6 6 18', cam_des, TRUE, dozer);
	if (trace_fraction < 1.0)
		cam_des = trace_endpos + normalize (pivot - trace_endpos) * 16;
	if (pointcontents (cam_des + '0 0 10') == CONTENT_SOLID)
		cam_des_z = cam_des_z - 18;

	WD_EnsureCamera (p);
	if (p.wd_cam != world)
	{
		setorigin (p.wd_cam, cam_des);
		p.wd_cam.angles = '0 0 0';
		p.wd_cam.angles_x = bound (-55, WD_NormAng (p.v_angle_x), 75);
		p.wd_cam.angles_y = p.v_angle_y;
		p.wd_cam.angles_z = 0;
	}

	// Launch direction always matches Dozer facing yaw + mouse vertical pitch only
	vpitch = bound (-60, WD_NormAng (p.v_angle_x), 60);
	aim_ang_x = vpitch;
	aim_ang_y = dozer.angles_y;
	aim_ang_z = 0;
	makevectors (aim_ang);
	dozer.wd_aim_dir = normalize (v_forward);
	dozer.wd_aim_end = dozer.origin + '0 0 64' + dozer.wd_aim_dir * 2048;
};

void(entity p) WD_UpdateOnFootCam =
{
	local vector pivot, cam_des;

	makevectors (p.v_angle);
	pivot = p.origin + '0 0 24';
	cam_des = pivot - v_forward * 132 + '0 0 18' * max (0, 1.0 - fabs (v_forward_z));
	traceline (pivot, cam_des, TRUE, p);
	if (trace_fraction < 1.0)
		cam_des = trace_endpos + normalize (pivot - trace_endpos) * 12;

	WD_EnsureCamera (p);
	if (p.wd_cam != world)
	{
		setorigin (p.wd_cam, cam_des);
		p.wd_cam.angles = '0 0 0';
		p.wd_cam.angles_x = bound (-55, WD_NormAng (p.v_angle_x), 85);
		p.wd_cam.angles_y = p.v_angle_y;
		p.wd_cam.angles_z = 0;
	}

	if (p.wd_vis != world && !bm_wasfreed (p.wd_vis))
	{
		setorigin (p.wd_vis, p.origin - '0 0 24');
		p.wd_vis.angles = '0 0 0';
		p.wd_vis.angles_y = p.v_angle_y;
	}
};

// ---------------------------------------------------------------- Dozer Enter / Exit / Think / Wreck

vector(entity dozer, entity p) WD_FindExitPos =
{
	local vector fwd, rgt, cand;
	local float i;

	makevectors ('0 1 0' * dozer.angles_y);
	fwd = v_forward;
	rgt = v_right;

	i = 0;
	while (i < 4)
	{
		if (i == 0) cand = dozer.origin + rgt * 104 + '0 0 36';
		else if (i == 1) cand = dozer.origin - rgt * 104 + '0 0 36';
		else if (i == 2) cand = dozer.origin - fwd * 116 + '0 0 36';
		else cand = dozer.origin + '0 0 156';
		tracebox (cand, VEC_HULL_MIN, VEC_HULL_MAX, cand, FALSE, dozer);
		if (!trace_startsolid)
			return cand;
		i = i + 1;
	}
	return dozer.origin + '0 0 144';
};

void(entity dozer, entity p, float forced) WD_LeaveDozer =
{
	local vector exit_p;
	local float yaw_out;

	if (dozer.wd_mag_on)
	{
		dozer.wd_mag_on = FALSE;
		WD_ReleaseOrbitAll (dozer, TRUE);
	}
	if (dozer.wd_driver == p)
		dozer.wd_driver = world;
	dozer.wd_fwd_spd = dozer.wd_fwd_spd * 0.15;
	dozer.wd_yawrate = 0;
	dozer.wd_eng_mode = 0;

	sound (dozer, CHAN_BODY, "misc/null.wav", 1, ATTN_NORM);
	sound (dozer, CHAN_ITEM, "misc/null.wav", 1, ATTN_NORM);

	if (p != world && !bm_wasfreed (p))
	{
		yaw_out = p.v_angle_y;
		p.wd_dozer = world;
		p.wd_st_mode = 0;
		p.wd_st_hp = 0;
		p.wd_st_count = 0;
		p.wd_bail_safe_t = time + 1.5;
		WD_ClearCamera (p);
		WD_UnhidePlayer (p);
		if (!forced && p.classname == "player" && p.health > 0)
		{
			exit_p = WD_FindExitPos (dozer, p);
			setorigin (p, exit_p);
			p.movetype = MOVETYPE_WALK;
			p.solid = SOLID_SLIDEBOX;
			p.velocity = '0 0 0';
			p.angles = '0 0 0';
			p.angles_y = yaw_out;
			p.fixangle = TRUE;
			W_SetCurrentAmmo ();
			sound (dozer, CHAN_AUTO, "items/itembk2.wav", 0.85, ATTN_NORM);
		}
	}
};

void(entity p, entity dozer) WD_EnterDozer =
{
	local entity oldself;

	if (p.health <= 0 || p.wd_dozer != world || EricCannon_Active (p) || MMTank_Driving (p)
		|| p.veh_van != world || p.veh_ride != world || p.jb_vehicle != world || p.rr_vehicle != world || FlyVeh_Flying (p) || FD_Flying (p))
		return;
	if (dozer.wd_state == WD_STATE_WRECK || dozer.wd_driver != world)
		return;

	if (p.para_on)
		Para_Reset (p);
	if (p.jp_on)
	{
		oldself = self;
		self = p;
		Jetpack_Off ();
		self = oldself;
	}
	if (p.wd_vis != world && !bm_wasfreed (p.wd_vis))
	{
		remove (p.wd_vis);
		p.wd_vis = world;
	}
	p.wd_onfoot = FALSE;

	dozer.wd_driver = p;
	p.wd_dozer = dozer;
	p.wd_btn_lock = TRUE;
	p.wd_oldmove = p.movetype;
	p.wd_oldsolid = p.solid;

	p.movetype = MOVETYPE_NONE;
	p.solid = SOLID_NOT;
	p.velocity = '0 0 0';
	WD_HidePlayer (p);
	setorigin (p, dozer.origin + '0 0 84');

	p.angles = '0 0 0';
	p.angles_y = dozer.angles_y;
	p.v_angle = '14 0 0';
	p.v_angle_y = dozer.angles_y;
	p.punchangle = '0 0 0';
	p.fixangle = TRUE;

	WD_UpdateDozerCam (p, dozer);
	dozer.wd_eng_t = time + 0.05;
	dozer.wd_eng_mode = 0;

	WD_Say (dozer, 2, TRUE);
	if (!p.wd_hint_shown)
	{
		p.wd_hint_shown = TRUE;
		centerprint (p, "WILL DOZER!\nHold FIRE (M1): Kirby Suck EVERYTHING  |  Release: LAUNCH!\nW/S: Drive  A/D: Turn  SPACE: Jump  SHIFT: Boost+Horn  K: Cam  H: Exit");
	}
};

void() WD_DozerThink =
{
	local float base_f, n_f, step_f, want_mode;

	if (self.wd_state == WD_STATE_WRECK)
	{
		self.frame = 36 + min (3, floor ((time - self.wd_wreck_t) * 6));
		if (time >= self.wd_wreck_t + 6.0)
		{
			// Clean up wrecked dozer; power-up respawns on its own timer
			if (self.wd_driver != world)
				WD_LeaveDozer (self, self.wd_driver, TRUE);
			remove (self);
			return;
		}
		self.nextthink = time + 0.1;
		return;
	}

	// Animate MD3 frames smoothly based on state
	if (time < self.wd_launch_anim_end)
	{
		base_f = 30; n_f = 6; step_f = 18;
	}
	else if (self.wd_mag_on)
	{
		base_f = 20; n_f = 10; step_f = 16;
	}
	else if (fabs (self.wd_fwd_spd) > 25 || fabs (self.wd_yawrate) > 15)
	{
		base_f = 8; n_f = 12; step_f = 16;
	}
	else
	{
		base_f = 0; n_f = 8; step_f = 10;
	}
	self.wd_anim = floor (time * step_f);
	self.wd_anim = self.wd_anim - n_f * floor (self.wd_anim / n_f);
	self.frame = base_f + self.wd_anim;

	// Exhaust smoke puff (aligned to GLB exhaust stack tip)
	if (wd_fx_exhaust >= 0 && time >= self.wd_smoke_t)
	{
		self.wd_smoke_t = time + (self.wd_driver != world ? 0.12 : 0.35);
		makevectors ('0 1 0' * self.angles_y);
		pointparticles (wd_fx_exhaust, self.origin + v_forward * 8 + v_right * 18 + '0 0 126', '0 0 42', 1);
	}

	// If parked with no driver, damp speed and stop loops
	if (self.wd_driver == world)
	{
		self.wd_fwd_spd = WD_Approach (self.wd_fwd_spd, 0, 35);
		if (self.wd_eng_mode != 0)
		{
			self.wd_eng_mode = 0;
			sound (self, CHAN_BODY, "misc/null.wav", 1, ATTN_NORM);
			sound (self, CHAN_ITEM, "misc/null.wav", 1, ATTN_NORM);
		}
	}
	else
	{
		// Continuous diesel loop & relentless Will voice chatter while driving!
		want_mode = (fabs (self.wd_fwd_spd) > 35 || fabs (self.wd_yawrate) > 20) ? 2 : 1;
		if (time >= self.wd_eng_t || want_mode != self.wd_eng_mode)
		{
			self.wd_eng_mode = want_mode;
			sound7 (self, CHAN_BODY, (want_mode == 2) ? "will_dozer/sfx_dozer_drive.wav" : "will_dozer/sfx_dozer_idle.wav", 0.55, 0.55, 100);
			self.wd_eng_t = time + 1.15;
		}
		WD_Say (self, 2, FALSE);
	}

	self.nextthink = time + 0.05;
};

void(entity dozer, float forced) WD_Wreck =
{
	local entity inf, atk, drv;

	if (!dozer || bm_wasfreed (dozer) || dozer.wd_state == WD_STATE_WRECK)
		return;

	WD_ReleaseOrbitAll (dozer, TRUE);
	dozer.wd_mag_on = FALSE;
	dozer.wd_state = WD_STATE_WRECK;
	dozer.wd_wreck_t = time;
	dozer.takedamage = DAMAGE_NO;
	dozer.solid = SOLID_NOT;
	dozer.skin = 1;
	dozer.frame = 36;

	drv = dozer.wd_driver;
	atk = drv;
	if (drv != world)
	{
		WD_LeaveDozer (dozer, drv, FALSE);
		if (!forced && drv.health > 0)
			drv.velocity = '0 0 380';
	}

	inf = spawn ();
	inf.classname = "wd_wreck_boom";
	setorigin (inf, dozer.origin + '0 0 48');
	wd_inflicting = 3;
	T_RadiusDamage (inf, atk != world ? atk : dozer, 180, drv);
	wd_inflicting = 0;
	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, dozer.origin_x);
	WriteCoord (MSG_BROADCAST, dozer.origin_y);
	WriteCoord (MSG_BROADCAST, dozer.origin_z + 48);
	sound (dozer, CHAN_AUTO, "will_dozer/sfx_dozer_wreck.wav", 1.0, 0.30);
	remove (inf);

	dozer.think = WD_DozerThink;
	dozer.nextthink = time + 0.05;
};

void(entity attacker, float damage) WD_DozerPain =
{
	if (self.health <= 0 || self.wd_state == WD_STATE_WRECK)
		return;
	if (self.health < autocvar_wd_hp * 0.45 && self.wd_state == WD_STATE_IDLE)
	{
		self.wd_state = WD_STATE_FIRE;
		self.skin = 1;
	}
};

void() WD_DozerDie =
{
	WD_Wreck (self, FALSE);
};

entity(vector org, float yaw, float is_temp) WD_SpawnDozerAt =
{
	local entity d;

	d = spawn ();
	d.classname = "misc_will_dozer";
	d.netname = "WILL DOZER";
	d.wd_temp = is_temp;
	d.wd_state = WD_STATE_IDLE;
	d.solid = SOLID_BBOX;
	d.movetype = MOVETYPE_NONE;
	d.takedamage = DAMAGE_AIM;
	d.health = autocvar_wd_hp;
	d.max_health = autocvar_wd_hp;
	d.skin = 0;
	setmodel (d, "progs/will_dozer.md3");
	setsize (d, '-66 -66 0', '66 66 124');
	d.angles = '0 0 0';
	d.angles_y = WD_NormYaw (yaw);
	setorigin (d, org);
	traceline (org + '0 0 64', org - '0 0 256', TRUE, d);
	if (trace_fraction < 1)
		setorigin (d, trace_endpos);

	d.th_pain = WD_DozerPain;
	d.th_die = WD_DozerDie;
	d.think = WD_DozerThink;
	d.nextthink = time + 0.05;

	d.wd_list_next = wd_dozer_head;
	wd_dozer_head = d;
	return d;
};

void(entity p) WD_SummonDozer =
{
	local vector spawn_org, fwd;
	local entity d;

	if (!p || bm_wasfreed (p) || p.health <= 0)
		return;

	makevectors ('0 1 0' * p.v_angle_y);
	fwd = v_forward;
	fwd_z = 0;
	if (vlen (fwd) > 0.1)
		fwd = normalize (fwd);
	else
		fwd = '1 0 0';

	// Nudge spawn clear of tight walls
	spawn_org = p.origin - '0 0 24';
	tracebox (spawn_org + '0 0 8', '-66 -66 0', '66 66 124', spawn_org + '0 0 8', TRUE, p);
	if (trace_startsolid)
	{
		tracebox (spawn_org + fwd * 48 + '0 0 16', '-66 -66 0', '66 66 124', spawn_org + fwd * 48 + '0 0 16', TRUE, p);
		if (!trace_startsolid)
			spawn_org = trace_endpos;
	}

	d = WD_SpawnDozerAt (spawn_org, p.v_angle_y, TRUE);
	d.wd_summoner = p;
	sound (d, CHAN_AUTO, "will_dozer/sfx_dozer_spawn.wav", 1.0, 0.35);
	if (wd_fx_launch >= 0)
		pointparticles (wd_fx_launch, d.origin + '0 0 24', '0 0 160', 1);

	WD_EnterDozer (p, d);
};

// ---------------------------------------------------------------- Phase 1: Standing Will Power-Up & On-Foot Will

void(entity p) WD_EnterWillOnFoot =
{
	local entity vis, oldself;

	if (!p || p.ishuman != 1 || p.health <= 0 || WD_Active (p))
		return;
	if (EricCannon_Active (p) || MMTank_Driving (p) || p.veh_van != world || p.veh_ride != world
		|| p.jb_vehicle != world || p.rr_vehicle != world || FlyVeh_Flying (p) || FD_Flying (p))
		return;

	if (p.para_on)
		Para_Reset (p);
	if (p.jp_on)
	{
		oldself = self;
		self = p;
		Jetpack_Off ();
		self = oldself;
	}

	p.wd_onfoot = TRUE;
	p.wd_btn_lock = TRUE;
	p.wd_trans_t = time + 0.85;
	p.health = max (p.health, 250);
	p.armorvalue = max (p.armorvalue, 150);
	p.armortype = 0.8;

	WD_HidePlayer (p);
	vis = spawn ();
	vis.classname = "will_vis";
	vis.owner = p;
	vis.movetype = MOVETYPE_NONE;
	vis.solid = SOLID_NOT;
	vis.scale = 0.50;
	vis.effects = 0;
	setmodel (vis, "progs/will_player.spr32");
	setsize (vis, '0 0 0', '0 0 0');
	setorigin (vis, p.origin - '0 0 24');
	vis.angles = '0 0 0';
	vis.angles_y = p.v_angle_y;
	vis.customizeentityforclient = WD_WillSpriteCustomize;
	p.wd_vis = vis;

	WD_UpdateOnFootCam (p);
	sound (p, CHAN_AUTO, "will_dozer/sfx_will_transform.wav", 1.0, 0.45);
	WD_Say (p, 1, TRUE);
	centerprint (p, "YOU TRANSFORMED INTO WILL!\nWalk around, then click FIRE (M1) or press H to summon the WILL DOZER!");
};

void() WD_PowerupThink;

void() WD_PowerupTouch =
{
	if (self.wd_respawn_at > 0)
		return;
	if (other.classname != "player" || other.ishuman != 1 || other.health <= 0 || other.deadflag)
		return;
	if (WD_Active (other) || MMTank_Driving (other) || other.veh_van != world || other.veh_ride != world
		|| other.jb_vehicle != world || other.rr_vehicle != world || EricCannon_Active (other) || FD_Flying (other))
		return;

	WD_EnterWillOnFoot (other);
	if (self.wd_temp)
	{
		if (self.wd_aura != world && !bm_wasfreed (self.wd_aura))
			remove (self.wd_aura);
		remove (self);
		return;
	}
	self.wd_respawn_at = time + autocvar_wd_respawn;
	self.solid = SOLID_NOT;
	self.effects = self.effects | EF_NODRAW;
	if (self.wd_aura != world && !bm_wasfreed (self.wd_aura))
		self.wd_aura.effects = self.wd_aura.effects | EF_NODRAW;
	self.nextthink = time + 0.5;
};

void() WD_PowerupThink =
{
	local entity p, near_p, old_other;
	local float best_d, d, tyaw;

	if (self.wd_respawn_at > 0)
	{
		if (time < self.wd_respawn_at)
		{
			self.nextthink = time + 0.5;
			return;
		}
		self.wd_respawn_at = 0;
		self.solid = SOLID_TRIGGER;
		self.effects = self.effects - (self.effects & EF_NODRAW);
		if (self.wd_aura != world && !bm_wasfreed (self.wd_aura))
		{
			self.wd_aura.effects = self.wd_aura.effects - (self.wd_aura.effects & EF_NODRAW);
			setorigin (self.wd_aura, self.wd_home_org);
		}
		setorigin (self, self.wd_home_org);
		self.angles_y = self.wd_home_yaw;
		sound (self, CHAN_AUTO, "items/itembk2.wav", 0.9, ATTN_NORM);
	}

	// Find closest live human player to face & talk nonsense to!
	near_p = world;
	best_d = 760;
	p = bm_player_head;
	while (p != world)
	{
		if (p.ishuman == 1 && !p.bm_obs && p.health > 0)
		{
			d = vlen (p.origin - self.origin);
			if (d < best_d)
			{
				best_d = d;
				near_p = p;
			}
		}
		p = p.bm_player_next;
	}

	if (near_p != world)
	{
		tyaw = vectoyaw (near_p.origin - self.origin);
		self.angles_y = WD_NormYaw (self.angles_y + bound (-12, WD_NormAng (tyaw - self.angles_y), 12));
		if (best_d < 680 && time >= self.wd_prox_t)
		{
			WD_Say (self, 0, FALSE);
			self.wd_prox_t = time + 2.8 + random () * 2.0;
		}
		// Walk-up trigger fallback (reliable even if solid/velocity misses touch)
		if (best_d < 60 && !WD_Active (near_p))
		{
			old_other = other;
			other = near_p;
			WD_PowerupTouch ();
			other = old_other;
			if (bm_wasfreed (self))
				return;
		}
	}

	if (self.wd_aura != world && !bm_wasfreed (self.wd_aura))
		setorigin (self.wd_aura, self.origin);

	self.nextthink = time + 0.10;
};

entity(vector org, float yaw, float is_temp) WD_SpawnPowerupAt =
{
	local entity w;

	WD_Precache ();
	w = spawn ();
	w.classname = "misc_will_powerup";
	w.netname = "Will Power-Up";
	w.wd_temp = is_temp;
	w.solid = SOLID_TRIGGER;
	w.movetype = MOVETYPE_TOSS;
	w.scale = 0.58;
	w.effects = 0;
	setmodel (w, "progs/will_player.spr32");
	setsize (w, '-28 -28 0', '28 28 88');
	w.angles = '0 0 0';
	w.angles_y = WD_NormYaw (yaw);
	setorigin (w, org + '0 0 8');
	droptofloor ();
	w.wd_home_org = w.origin;
	w.wd_home_yaw = w.angles_y;
	w.wd_aura = world;

	w.customizeentityforclient = WD_WillSpriteCustomize;
	w.touch = WD_PowerupTouch;
	w.think = WD_PowerupThink;
	w.nextthink = time + 0.2;
	return w;
};

void() misc_will_powerup =
{
	WD_SpawnPowerupAt (self.origin, self.angles_y, FALSE);
	remove (self);
};

void() misc_will_dozer =
{
	WD_Precache ();
	WD_SpawnDozerAt (self.origin, self.angles_y, FALSE);
	remove (self);
};

// ---------------------------------------------------------------- Driving & On-Foot Frame Loop

float() WD_Frame =
{
	local entity dozer;
	local float dt, thr, steer, top_f, top_r, targ_spd, acc;

	if (self.classname != "player")
		return FALSE;

	// Phase 1: Walking around as Will in 3rd-person
	if (self.wd_onfoot)
	{
		if (self.health <= 0 || self.deadflag)
		{
			WD_Reset (self);
			return FALSE;
		}
		if (self.impulse == 86 || (self.impulse == 183 && autocvar_sv_cheats))
		{
			self.impulse = 0;
			WD_SummonDozer (self);
			return TRUE;
		}
		self.wd_st_mode = 1;
		self.wd_st_hp = floor (self.health);
		self.wd_st_count = 0;

		WD_HidePlayer (self);
		WD_UpdateOnFootCam (self);
		WD_Say (self, 0, FALSE);

		if (!self.button0)
			self.wd_btn_lock = FALSE;

		if (self.button0 && !self.wd_btn_lock)
		{
			self.wd_btn_lock = TRUE;
			WD_SummonDozer (self);
			return TRUE;
		}
		// Allow normal MOVETYPE_WALK movement while suppressing weapon firing
		return TRUE;
	}

	// Phase 2: Driving the 3D Will Dozer
	dozer = self.wd_dozer;
	if (dozer == world || bm_wasfreed (dozer) || dozer.wd_driver != self || dozer.wd_state == WD_STATE_WRECK)
	{
		if (self.wd_dozer != world)
			WD_Reset (self);
		return FALSE;
	}

	if (self.health <= 0 || self.deadflag)
	{
		WD_LeaveDozer (dozer, self, TRUE);
		return FALSE;
	}

	if (self.impulse == 86)
	{
		self.impulse = 0;
		WD_LeaveDozer (dozer, self, FALSE);
		return TRUE;
	}
	if (self.impulse == 87)
	{
		self.impulse = 0;
		self.wd_cam_mode = 1 - self.wd_cam_mode;
	}
	self.impulse = 0;

	dt = bound (0.001, frametime, 0.05);
	WD_HidePlayer (self);
	self.velocity = '0 0 0';
	self.punchangle = '0 0 0';
	self.v_angle_z = 0;
	self.flags = self.flags - (self.flags & FL_ONGROUND);
	setorigin (self, dozer.origin + '0 0 84');

	if (!self.button0)
		self.wd_btn_lock = FALSE;

	// Driving inputs
	thr = bound (-1, self.movement_x / 160, 1);
	steer = bound (-1, self.movement_y / 160, 1);

	// SPACE (button2) = Hydraulic Tank Jump!
	if (self.button2)
	{
		if (!self.wd_jump_held && !dozer.wd_air)
		{
			self.wd_jump_held = TRUE;
			dozer.wd_vz = 475;
			dozer.wd_air = TRUE;
			setorigin (dozer, dozer.origin + '0 0 6');
			sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_dozer_jump.wav", 1.0, 0.35, 100);
		}
	}
	else
	{
		self.wd_jump_held = FALSE;
	}

	// SHIFT (button4) = Horn + Turbo Ram Boost!
	if (self.button4)
	{
		if (time >= dozer.wd_horn_t)
		{
			sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_dozer_horn.wav", 1.0, 0.25, 100);
			dozer.wd_horn_t = time + 0.95;
		}
		dozer.wd_boost_t = time + 0.15;
		if (thr >= 0)
			thr = 1.0;
	}

	top_f = (time < dozer.wd_boost_t) ? (autocvar_wd_speed * 1.48) : autocvar_wd_speed;
	top_r = autocvar_wd_rev;

	if (thr > 0.05)
	{
		targ_spd = thr * top_f;
		acc = (dozer.wd_fwd_spd < 0) ? 950 : 620;
	}
	else if (thr < -0.05)
	{
		targ_spd = thr * top_r;
		acc = (dozer.wd_fwd_spd > 0) ? 950 : 480;
	}
	else
	{
		targ_spd = 0;
		acc = 520;
	}
	dozer.wd_fwd_spd = WD_Approach (dozer.wd_fwd_spd, targ_spd, acc * dt);
	// Note: Quake movement_y > 0 is strafe RIGHT -> decrease yaw
	dozer.wd_yawrate = -steer * autocvar_wd_turn;
	dozer.angles_y = WD_NormYaw (dozer.angles_y + dozer.wd_yawrate * dt);

	WD_MoveHull (dozer, dt);
	WD_UpdateDozerCam (self, dozer);

	// Magnetic Absorption (Hold M1) / Launch (Release M1)
	if (self.button0 && !self.wd_btn_lock)
	{
		if (!dozer.wd_mag_on)
		{
			dozer.wd_mag_on = TRUE;
			sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_mag_start.wav", 0.95, 0.35, 100);
			dozer.wd_mag_snd_t = time + 0.35;
		}
		WD_MagnetTick (dozer, dt);
	}
	else if (dozer.wd_mag_on)
	{
		dozer.wd_mag_on = FALSE;
		sound (dozer, CHAN_ITEM, "misc/null.wav", 1, ATTN_NORM);
		if (dozer.wd_orb_count > 0 || dozer.wd_bullet_bank > 0)
		{
			sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_mag_launch.wav", 1.0, 0.25, 100);
			WD_Say (dozer, 1, TRUE);
			dozer.wd_launch_anim_end = time + 0.38;
			if (wd_fx_launch >= 0)
				pointparticles (wd_fx_launch, dozer.wd_vortex_pos, dozer.wd_aim_dir * 420, 1);
			WD_ReleaseOrbitAll (dozer, FALSE);
		}
	}

	self.wd_st_mode = dozer.wd_mag_on ? 3 : 2;
	self.wd_st_hp = max (0, floor (dozer.health));
	self.wd_st_count = dozer.wd_orb_count + dozer.wd_bullet_bank;
	return TRUE;
};

// ---------------------------------------------------------------- Global Frame & Yeeted Actor Splat

void() WD_TickYeetedActors =
{
	local entity e, prev, nxt, atk, inf, victim, scan;
	local float spd, wall_hit;
	local vector dir;

	prev = world;
	e = wd_yeet_head;
	while (e != world)
	{
		nxt = e.wd_yeet_next;
		if (bm_wasfreed (e) || e.health <= 0 || e.deadflag || time >= e.wd_yeet_t || e.wd_yeeted_by == world)
		{
			if (!bm_wasfreed (e))
			{
				e.wd_yeeted_by = world;
				e.wd_yeet_next = world;
			}
			if (prev == world)
				wd_yeet_head = nxt;
			else
				prev.wd_yeet_next = nxt;
			e = nxt;
			continue;
		}

		spd = vlen (e.velocity);
		victim = world;
		if (spd > 280)
		{
			scan = findradius (e.origin, 64);
			while (scan != world)
			{
				if (scan != e && scan != e.wd_yeeted_by && scan != e.wd_yeeted_by.wd_dozer
					&& !(e.wd_launch_salvo > 0 && scan.wd_launch_salvo == e.wd_launch_salvo && time < e.wd_launch_safe_t)
					&& scan.takedamage)
				{
					victim = scan;
					break;
				}
				scan = scan.chain;
			}
		}

		if (time < e.wd_yeet_born + 0.16)
		{
			prev = e;
			e = nxt;
			continue;
		}

		wall_hit = FALSE;
		if (spd > 220)
		{
			dir = normalize (e.velocity);
			traceline (e.origin, e.origin + dir * 28, FALSE, e);
			if (trace_fraction < 1.0 && (trace_ent == world || (trace_ent != e.wd_launch_dozer && !(e.wd_launch_salvo > 0 && trace_ent.wd_launch_salvo == e.wd_launch_salvo && time < e.wd_launch_safe_t))))
				wall_hit = TRUE;
		}

		if (victim != world || wall_hit)
		{
			atk = e.wd_yeeted_by;
			if (atk == world || bm_wasfreed (atk))
				atk = e;
			e.wd_yeeted_by = world;
			e.wd_yeet_next = world;
			if (prev == world)
				wd_yeet_head = nxt;
			else
				prev.wd_yeet_next = nxt;

			inf = spawn ();
			inf.classname = "wd_yeet_splat";
			inf.wd_launch_dozer = atk.wd_dozer;
			inf.wd_launch_atk = atk;
			inf.wd_launch_safe_t = time + 0.35;
			setorigin (inf, e.origin);
			wd_inflicting = 1;
			if (victim != world)
				T_Damage (victim, inf, atk, 95);
			T_Damage (e, inf, atk, 35);
			T_RadiusDamage (inf, atk, 90, e);
			wd_inflicting = 0;
			WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
			WriteByte (MSG_BROADCAST, TE_EXPLOSION);
			WriteCoord (MSG_BROADCAST, e.origin_x);
			WriteCoord (MSG_BROADCAST, e.origin_y);
			WriteCoord (MSG_BROADCAST, e.origin_z);
			remove (inf);
			e = nxt;
			continue;
		}

		prev = e;
		e = nxt;
	}
};

void() WD_MapSpawnScan =
{
	local entity spot, best;
	local float ok;

	if (wd_spawn_scanned)
		return;
	wd_spawn_scanned = TRUE;

	if (mapname == "bakersfielddowntown" || mapname == "bakersfielddowntown_lite")
	{
		// Curated open street corners distinct from MMTank spots
		WD_SpawnPowerupAt ('-10820 2100 12', 180, FALSE);
		WD_SpawnPowerupAt ('-380 2860 12', 270, FALSE);
		return;
	}

	// On other DM maps, pick a roomy item or spawn spot with clearance for a bulldozer later
	best = world;
	spot = find (world, classname, "item_artifact_super_damage");
	if (spot == world)
		spot = find (world, classname, "item_health");
	if (spot == world)
		spot = find (world, classname, "info_player_deathmatch");

	while (spot != world)
	{
		tracebox (spot.origin + '0 0 16', '-48 -48 0', '48 48 96', spot.origin + '0 0 16', TRUE, world);
		ok = !trace_startsolid;
		if (ok)
		{
			best = spot;
			break;
		}
		spot = find (spot, classname, spot.classname);
	}
	if (best == world)
		best = find (world, classname, "info_player_deathmatch");
	if (best != world)
		WD_SpawnPowerupAt (best.origin + '24 0 12', best.angles_y, FALSE);
};

void() WD_MapInit =
{
	WD_Precache ();
	wd_spawn_scanned = FALSE;
	wd_dozer_head = world;
	wd_yeet_head = world;
};

void() WD_StartFrame =
{
	if (!wd_spawn_scanned && time > 0.6)
		WD_MapSpawnScan ();
	if (wd_yeet_head != world)
		WD_TickYeetedActors ();
};

// ---------------------------------------------------------------- Entry Keys, Impulses & Cleanup

entity(entity p) WD_NearFreeDozer =
{
	local entity d, best;
	local float bd, dist;

	best = world;
	bd = 185;
	d = wd_dozer_head;
	while (d != world && !bm_wasfreed (d))
	{
		if (d.wd_state != WD_STATE_WRECK && d.wd_driver == world)
		{
			dist = vlen (d.origin + '0 0 42' - p.origin);
			if (dist < bd)
			{
				bd = dist;
				best = d;
			}
		}
		d = d.wd_list_next;
	}
	return best;
};

void() WD_NearPrompt =
{
	local entity d;

	if (self.ishuman != 1 || self.health <= 0 || WD_Active (self) || self.classname != "player")
		return;
	if (time < self.wd_prompt_t)
		return;

	d = WD_NearFreeDozer (self);
	if (d == world)
	{
		self.wd_prompt_ent = world;
		return;
	}
	if (self.wd_prompt_ent == d)
		return;
	self.wd_prompt_ent = d;
	self.wd_prompt_t = time + 4.0;
	centerprint (self, "Press H to drive WILL DOZER");
};

float() WD_TryEnterKey =
{
	local entity d;

	if (self.health <= 0)
		return FALSE;
	if (self.wd_onfoot)
	{
		WD_SummonDozer (self);
		return TRUE;
	}
	if (self.wd_dozer != world && !bm_wasfreed (self.wd_dozer) && self.wd_dozer.wd_driver == self)
	{
		WD_LeaveDozer (self.wd_dozer, self, FALSE);
		return TRUE;
	}
	d = WD_NearFreeDozer (self);
	if (d != world)
	{
		WD_EnterDozer (self, d);
		return TRUE;
	}
	return FALSE;
};

void() WD_Impulse =
{
	local vector org;
	local entity t;

	WD_NearPrompt ();
	if (self.impulse == 87 && self.wd_dozer != world)
	{
		self.impulse = 0;
		self.wd_cam_mode = 1 - self.wd_cam_mode;
		return;
	}
	if (self.impulse != 182 && self.impulse != 183)
		return;
	if (!autocvar_sv_cheats)
		return;

	if (self.impulse == 182)
	{
		self.impulse = 0;
		makevectors ('0 1 0' * self.v_angle_y);
		traceline (self.origin, self.origin + v_forward * 120, TRUE, self);
		if (trace_fraction < 1.0)
			org = trace_endpos - v_forward * 28 + '0 0 8';
		else
			org = self.origin + v_forward * 110 + '0 0 8';
		t = WD_SpawnPowerupAt (org, self.v_angle_y + 180, TRUE);
		sprint (self, "Spawned Will Power-Up ahead!\n");
		return;
	}
	if (self.impulse == 183)
	{
		self.impulse = 0;
		if (self.health <= 0 || self.wd_dozer != world)
			return;
		WD_SummonDozer (self);
		return;
	}
};

void(entity p) WD_Reset =
{
	local entity d;

	if (!p || p == world)
		return;
	d = p.wd_dozer;
	if (d != world && !bm_wasfreed (d) && d.wd_driver == p)
		WD_LeaveDozer (d, p, TRUE);
	if (p.wd_vis != world)
	{
		if (!bm_wasfreed (p.wd_vis))
			remove (p.wd_vis);
		p.wd_vis = world;
	}
	p.wd_onfoot = FALSE;
	p.wd_dozer = world;
	p.wd_btn_lock = FALSE;
	p.wd_st_mode = 0;
	p.wd_st_hp = 0;
	p.wd_st_count = 0;
	p.wd_st_flags = 0;
	WD_ClearCamera (p);
	WD_UnhidePlayer (p);
};

void() WD_ClientGone =
{
	WD_Reset (self);
};
