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

	precache_model ("progs/will_player.md3");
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
	Veh_PrecacheSndShared ();
	precache_sound ("vehsnd/crash_heavy.ogg");
	precache_sound ("vehsnd/dozer_skid.ogg");
	precache_sound ("vehsnd/boom_heavy1.ogg");
	precache_sound ("vehsnd/boom_heavy2.ogg");
	precache_sound ("will_dozer/sfx_mag_chunk.wav");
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
	wd_fx_jbm_tornado = particleeffectnum ("jbm_tornado_deep");
	wd_fx_jbm_sparks = particleeffectnum ("jbm_fuse_sparks");
	wd_fx_jbm_levitate = particleeffectnum ("jbm_levitate");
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
		cam.scale = 0.07;		// sent in 16ths: under 1/16 it arrives as 0, and being hurt then blanks the whole view (cam matrix 1/0)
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

// Animated MD3, soles at origin. Frame ranges match build_will_player.py.
// Server poses are shared by all viewers. The mesh supplies the viewing angle.
float(float first, float count, float fps) WD_ModelFrame =
{
	local float f;
	f = floor (time * fps);
	return first + f - count * floor (f / count);
};

// ---------------------------------------------------------------- Magnet cargo cleanup, release and landing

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
		dz.wd_slot_gap = TRUE;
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

void(entity jet, float allow_draw) WD_RestoreJessJetChildren =
{
	if (allow_draw)
	{
		if (jet.jj_fx_ent && !bm_wasfreed (jet.jj_fx_ent))
			jet.jj_fx_ent.effects = jet.jj_fx_ent.effects - (jet.jj_fx_ent.effects & EF_NODRAW);
		if (jet.jj_pod0 && !bm_wasfreed (jet.jj_pod0))
			jet.jj_pod0.effects = jet.jj_pod0.effects - (jet.jj_pod0.effects & EF_NODRAW);
		if (jet.jj_pod1 && !bm_wasfreed (jet.jj_pod1))
			jet.jj_pod1.effects = jet.jj_pod1.effects - (jet.jj_pod1.effects & EF_NODRAW);
		if (jet.jj_pod2 && !bm_wasfreed (jet.jj_pod2))
			jet.jj_pod2.effects = jet.jj_pod2.effects - (jet.jj_pod2.effects & EF_NODRAW);
		if (jet.jj_pod3 && !bm_wasfreed (jet.jj_pod3))
			jet.jj_pod3.effects = jet.jj_pod3.effects - (jet.jj_pod3.effects & EF_NODRAW);
		JJ_SyncChildren (jet, jet.frame);
	}
	else
	{
		if (jet.jj_fx_ent && !bm_wasfreed (jet.jj_fx_ent))
			jet.jj_fx_ent.effects = jet.jj_fx_ent.effects | EF_NODRAW;
		if (jet.jj_pod0 && !bm_wasfreed (jet.jj_pod0))
			jet.jj_pod0.effects = jet.jj_pod0.effects | EF_NODRAW;
		if (jet.jj_pod1 && !bm_wasfreed (jet.jj_pod1))
			jet.jj_pod1.effects = jet.jj_pod1.effects | EF_NODRAW;
		if (jet.jj_pod2 && !bm_wasfreed (jet.jj_pod2))
			jet.jj_pod2.effects = jet.jj_pod2.effects | EF_NODRAW;
		if (jet.jj_pod3 && !bm_wasfreed (jet.jj_pod3))
			jet.jj_pod3.effects = jet.jj_pod3.effects | EF_NODRAW;
	}
};

// ---------------------------------------------------------------- John Bomb Capture, Flight & Resume Helpers

float(entity e) WD_IsJbmClass =
{
	local string cn;

	cn = e.classname;
	return (cn == "jbm_bomb" || cn == "jbm_head" || cn == "jbm_float" || cn == "jbm_tornado"
		|| cn == "jbm_cycle" || cn == "jbm_folder" || cn == "jbm_headgren"
		|| cn == "jbm_spiral" || cn == "jbm_can" || cn == "jbm_bill");
};

entity(entity e) WD_FindJbmSeq =
{
	local string cn;
	local entity seq;

	cn = e.classname;
	if (cn == "jbm_head" || cn == "jbm_float")
	{
		seq = find (world, classname, "jbm_seq");
		while (seq != world)
		{
			if (seq.jbm_head == e)
				return seq;
			seq = find (seq, classname, "jbm_seq");
		}
		return world;
	}
	if (cn == "jbm_tornado" || cn == "jbm_cycle" || cn == "jbm_folder" || cn == "jbm_headgren")
	{
		if (e.owner != world && !bm_wasfreed (e.owner) && e.owner.classname == "jbm_seq")
			return e.owner;
	}
	return world;
};

void(entity seq, vector anchor_org) WD_ResumeJbmSeq =
{
	local float dt;
	local vector floor_org;

	if (!seq || bm_wasfreed (seq) || seq.classname != "jbm_seq")
		return;
	traceline (anchor_org + '0 0 24', anchor_org - '0 0 260', TRUE, seq);
	floor_org = (trace_fraction < 1 && !trace_startsolid) ? trace_endpos : anchor_org;
	seq.jbm_center = floor_org;
	setorigin (seq, floor_org + '0 0 24');
	if (!seq.wd_jbm_paused)
		return;
	dt = max (0, time - seq.wd_jbm_hold_t);
	seq.wd_jbm_paused = FALSE;
	seq.wd_jbm_hold_t = 0;
	seq.jbm_t0 = seq.jbm_t0 + dt;
	if (seq.jbm_cres_t) seq.jbm_cres_t = seq.jbm_cres_t + dt;
	if (seq.jbm_end_t) seq.jbm_end_t = seq.jbm_end_t + dt;
	if (seq.jbm_swell_t) seq.jbm_swell_t = seq.jbm_swell_t + dt;
	if (seq.jbm_army_t) seq.jbm_army_t = seq.jbm_army_t + dt;
	if (seq.jbm_next) seq.jbm_next = seq.jbm_next + dt;
	if (seq.jbm_think_t) seq.jbm_think_t = seq.jbm_think_t + dt;
	if (seq.jbm_crazy_t) seq.jbm_crazy_t = seq.jbm_crazy_t + dt;
	seq.nextthink = time + 0.05;
};

void(entity e, float is_drop) WD_RestoreJbmEntity =
{
	local entity seq;
	local string cn;
	local float dt;

	if (!e || bm_wasfreed (e))
		return;
	cn = e.classname;
	dt = max (0, time - e.wd_pull_time);
	e.wd_dmg = 0;

	if (cn == "jbm_bomb")
	{
		e.jbm_t0 = e.jbm_t0 + dt;
		e.jbm_rise_t = e.jbm_rise_t + dt;
		e.attack_finished = e.attack_finished + dt;
		if (e.jbm_swell_t) e.jbm_swell_t = e.jbm_swell_t + dt;
		if (e.jbm_act_t) e.jbm_act_t = e.jbm_act_t + dt;
		// Guarantee a readable post-launch arc before blowing up at its new spot
		if (!is_drop)
		{
			if (e.attack_finished < time + 1.8)
				e.attack_finished = time + 1.8;
			if (e.jbm_rise_t < time + 0.85)
				e.jbm_rise_t = time + 0.85;
			e.jbm_swell_t = e.attack_finished - JBM_SWELL;
			if (e.jbm_swell_t < time)
				e.jbm_swell_t = 0;
		}
		e.owner = e.wd_saved_owner;
		e.gravity = e.wd_saved_gravity;
		e.scale = (e.wd_saved_scale > 0) ? e.wd_saved_scale : 0.32;
		e.avelocity = e.wd_saved_spin;
		if (is_drop)
			e.velocity = '0 0 0';
		else
			e.velocity = e.velocity * 0.45;
		e.movetype = MOVETYPE_BOUNCE;
		e.solid = SOLID_BBOX;
		e.touch = JBM_BombTouch;
		e.think = JBM_BombThink;
		e.nextthink = time + 0.05;
		e.wd_jbm_seq = world;
		e.wd_yeeted_by = world;
		e.wd_launch_dozer = world;
		e.wd_launch_atk = world;
		setorigin (e, e.origin);
		return;
	}

	seq = e.wd_jbm_seq;
	if (seq != world && !bm_wasfreed (seq) && seq.classname == "jbm_seq")
	{
		if (seq.wd_jbm_paused)
		{
			if (cn == "jbm_tornado" || (seq.jbm_tor == world && (cn == "jbm_head" || cn == "jbm_float"))
				|| is_drop || time >= e.wd_yeet_t)
				WD_ResumeJbmSeq (seq, e.origin);
		}
		else if (cn == "jbm_tornado" && !is_drop && seq.jbm_tor == e)
		{
			traceline (e.origin + '0 0 24', e.origin - '0 0 260', TRUE, e);
			seq.jbm_center = (trace_fraction < 1 && !trace_startsolid) ? trace_endpos : e.origin;
			setorigin (seq, seq.jbm_center + '0 0 24');
		}

		e.owner = e.wd_saved_owner;
		e.gravity = e.wd_saved_gravity;
		e.scale = (e.wd_saved_scale > 0) ? e.wd_saved_scale : 1;
		e.velocity = '0 0 0';
		e.avelocity = e.wd_saved_spin;
		e.movetype = e.wd_saved_move;
		e.solid = e.wd_saved_solid;
		e.takedamage = e.wd_saved_takedmg;
		e.touch = e.wd_saved_touch;
		e.think = e.wd_saved_think;
		if (e.jbm_t0) e.jbm_t0 = e.jbm_t0 + dt;
		if (e.jbm_cres_t) e.jbm_cres_t = e.jbm_cres_t + dt;
		if (e.jbm_next) e.jbm_next = e.jbm_next + dt;
		if (e.jbm_think_t) e.jbm_think_t = e.jbm_think_t + dt;
		if (e.jbm_dive_t) e.jbm_dive_t = e.jbm_dive_t + dt;
		if (e.jbm_dive_next) e.jbm_dive_next = e.jbm_dive_next + dt;
		if (e.jbm_chase_t) e.jbm_chase_t = e.jbm_chase_t + dt;
		if (e.jbm_hit_t) e.jbm_hit_t = e.jbm_hit_t + dt;
		e.jbm_last = time;

		if (cn == "jbm_head")
			setorigin (e, seq.jbm_center + '0 0 13');
		else if (cn == "jbm_float")
		{
			e.jbm_center = seq.jbm_center;
			traceline (seq.jbm_center + '0 0 16', seq.jbm_center + '0 0 600', TRUE, e);
			e.jbm_top = max (24, trace_endpos_z - seq.jbm_center_z - 40);
			e.jbm_rise = bound (16, e.jbm_top - 10, JBM_FLOAT_H);
			setorigin (e, seq.jbm_center + '0 0 40');
		}
		else if (cn == "jbm_tornado")
			setorigin (e, seq.jbm_center - '0 0 4');
		else if (cn == "jbm_cycle")
		{
			e.jbm_fly_t = 0;
			e.jbm_dive_t = 0;
			setorigin (e, e.origin);
		}
		else
			setorigin (e, e.origin);

		e.wd_jbm_seq = world;
		e.wd_yeeted_by = world;
		e.wd_launch_dozer = world;
		e.wd_launch_atk = world;
		if (e.think && e.think != SUB_Null)
			e.nextthink = time + 0.05;
		else
			e.nextthink = 0;
		return;
	}

	// Standalone / orphaned John Bomb pieces
	if (cn == "jbm_cycle" && e.jbm_chase_t > 0)
	{
		e.jbm_chase_t = e.jbm_chase_t + dt;
		e.jbm_last = time;
		e.owner = e.wd_saved_owner;
		e.gravity = e.wd_saved_gravity;
		e.scale = (e.wd_saved_scale > 0) ? e.wd_saved_scale : JBM_RIDER_SCALE;
		e.velocity = '0 0 0';
		e.avelocity = e.wd_saved_spin;
		e.movetype = e.wd_saved_move;
		e.solid = e.wd_saved_solid;
		e.takedamage = e.wd_saved_takedmg;
		e.touch = e.wd_saved_touch;
		e.think = e.wd_saved_think;
		e.nextthink = time + 0.05;
		e.wd_jbm_seq = world;
		e.wd_yeeted_by = world;
		e.wd_launch_dozer = world;
		e.wd_launch_atk = world;
		setorigin (e, e.origin);
		return;
	}
	if (cn == "jbm_headgren" && !is_drop)
	{
		e.wd_jbm_seq = world;
		e.wd_yeeted_by = world;
		e.wd_launch_dozer = world;
		e.wd_launch_atk = world;
		e.think = JBM_HeadGrenPop;
		e.nextthink = time + 0.01;
		return;
	}
	if (cn == "jbm_bill")
	{
		e.jbm_t0 = e.jbm_t0 + dt;
		e.owner = e.wd_saved_owner;
		e.gravity = e.wd_saved_gravity;
		e.scale = (e.wd_saved_scale > 0) ? e.wd_saved_scale : 0.24;
		e.movetype = e.wd_saved_move;
		e.solid = e.wd_saved_solid;
		e.touch = e.wd_saved_touch;
		e.think = e.wd_saved_think;
		e.nextthink = time + 0.05;
		e.wd_jbm_seq = world;
		e.wd_yeeted_by = world;
		e.wd_launch_dozer = world;
		e.wd_launch_atk = world;
		return;
	}
	remove (e);
};

void() WD_JbmFlyThink;
void(entity dozer, entity seq) WD_CaptureJbmShow;

// ---------------------------------------------------------------- Fired cargo: a weapon, never an explosive

vector(entity e) WD_Centre =
{
	return e.origin + (e.mins + e.maxs) * 0.5 * ((e.scale > 0) ? e.scale : 1);
};

// Only the living and whatever they are sitting in: smashing parked cars would blow them up.
float(entity t) WD_IsEnemyBody =
{
	if (t.classname == "player" || (t.flags & FL_MONSTER) || substring (t.classname, 0, 4) == "npc_")
		return TRUE;
	return (t.veh_driver != world || t.mmt_driver != world || t.fv_pilot != world || t.wd_driver != world);
};

// Sweep the path flown since last frame and club the first enemy in it.
// Each fired object hits once, then drops where it hit.
void(entity c) WD_CargoStrike =
{
	local entity t, atk, dz;
	local vector a, b, seg, tc, near, off, dir;
	local float len2, f, rad, vehicle;

	if (c.wd_dmg <= 0)
		return;
	a = c.wd_prev;
	b = WD_Centre (c);
	c.wd_prev = b;
	seg = b - a;
	len2 = seg * seg;
	// judged by the path flown too: the engine stops a thrown body dead against another
	if (vlen (c.velocity) < 500 && vlen (seg) < 500 * frametime)
		return;
	vehicle = (c.wd_orb_kind == WD_ORB_VEH);
	rad = vehicle ? 36 : 16;
	dz = c.wd_launch_dozer;
	atk = c.wd_launch_atk;
	if (!atk || bm_wasfreed (atk))
		atk = dz;

	t = findradius ((a + b) * 0.5, vlen (seg) * 0.5 + 96);
	while (t != world)
	{
		if (t != c && t != dz && t != atk && t.takedamage && t.health > 0 && !t.deadflag && !t.bm_obs
			&& t.wd_launch_dozer != dz && t.wd_orb_owner == world && WD_IsEnemyBody (t))
		{
			tc = WD_Centre (t);
			f = (len2 > 0) ? bound (0, ((tc - a) * seg) / len2, 1) : 0;
			near = a + seg * f;
			off = tc - near;
			if (fabs (off_z) < 40 + rad)
			{
				off_z = 0;
				if (vlen (off) < 20 + rad)
				{
					traceline (near, tc, TRUE, c);
					if (trace_fraction == 1)
						break;
				}
			}
		}
		t = t.chain;
	}
	if (t == world)
		return;

	dir = seg;
	dir_z = 0;
	dir = normalize (dir);
	wd_inflicting = vehicle ? 2 : ((c.wd_orb_kind == WD_ORB_BULLET) ? 4 : 1);
	T_Damage (t, c, atk, c.wd_dmg);
	wd_inflicting = 0;
	SpawnBlood (WD_Centre (t), dir * 200, c.wd_dmg);
	sound7 (t, CHAN_AUTO, "will_dozer/sfx_mag_chunk.wav", 1, 0.5, 70 + random () * 20);
	if (!bm_wasfreed (t) && (t.movetype == MOVETYPE_WALK || t.movetype == MOVETYPE_STEP))
	{
		t.flags = t.flags - (t.flags & FL_ONGROUND);
		t.velocity = dir * 800 + '0 0 380';
	}
	c.wd_dmg = 0;
	c.velocity = c.velocity * 0.2;
};

// A thrown enemy takes the slam once: when it lands or when it hits someone.
void(entity e) WD_ActorSlam =
{
	local entity atk, inf;
	local float dmg;

	dmg = e.wd_dmg;
	e.wd_dmg = 0;
	if (dmg <= 0 || bm_wasfreed (e) || e.health <= 0)
		return;
	atk = e.wd_launch_atk;
	if (!atk || bm_wasfreed (atk))
		atk = e;
	inf = spawn ();
	inf.classname = "wd_yeet_splat";
	inf.wd_launch_dozer = e.wd_launch_dozer;
	inf.wd_launch_atk = atk;
	setorigin (inf, e.origin);
	wd_inflicting = 1;
	T_Damage (e, inf, atk, dmg);
	wd_inflicting = 0;
	SpawnBlood (e.origin, '0 0 120', dmg);
	remove (inf);
};

// Props and vehicles bounce as inert cargo until they land. Never invoke their
// destructive touch callbacks in flight. Restore the original entity in place.
void() WD_CargoLand =
{
	WD_CargoStrike (self);
	if (!(self.flags & FL_ONGROUND) && time < self.wd_yeet_t)
	{
		self.nextthink = time + 0.01;
		return;
	}
	self.wd_dmg = 0;
	self.gravity = self.wd_saved_gravity;
	self.angles = self.wd_rest_angles;
	self.velocity = '0 0 0';
	self.avelocity = self.wd_saved_spin;
	self.owner = self.wd_saved_owner;
	self.movetype = self.wd_saved_move;
	self.solid = self.wd_saved_solid;
	self.touch = self.wd_saved_touch;
	self.takedamage = self.wd_saved_takedmg;
	self.think = self.wd_saved_think;
	self.nextthink = 0;
	if (self.think && self.think != SUB_Null && self.wd_saved_nextthink > 0)
		self.nextthink = time + 0.1;
	self.wd_yeeted_by = world;
	self.wd_launch_dozer = world;
	self.wd_launch_atk = world;
	setorigin (self, self.origin);
	if (self.classname == "misc_mm_tank")
		MMT_SyncAttachments (self);
	if (self.classname == "misc_jess_jet")
		WD_RestoreJessJetChildren (self, TRUE);
	if (self.veh_kind > 0)
		WD_RestoreVehicleClips (self, TRUE);
	if (self.movetype == MOVETYPE_PUSH && self.think && self.think != SUB_Null)
		self.nextthink = self.ltime + 0.1;
};

// Flying John Bomb troupe (tornado, head, BMX Johns, folders, head grenades, cans, bills, lit bomb)
void() WD_JbmFlyThink =
{
	local string cn;
	local float min_air;
	local entity t, atk, dz;

	cn = self.classname;
	WD_CargoStrike (self);

	// Comedic midair animation, particles & flying-tornado vortex sweep!
	if (cn == "jbm_tornado")
	{
		self.frame = floor (time * 20) - 16 * floor (floor (time * 20) / 16);
		self.angles_y = anglemod (self.angles_y + 28);
		if (wd_fx_jbm_tornado >= 0)
			pointparticles (wd_fx_jbm_tornado, self.origin + '0 0 12', self.velocity * 0.18 + '0 0 90', 1);
		if (time >= self.wd_fx_t)
		{
			self.wd_fx_t = time + 0.10;
			dz = self.wd_launch_dozer;
			atk = self.wd_launch_atk;
			if (!atk || bm_wasfreed (atk))
				atk = self;
			t = findradius (self.origin + '0 0 36', 195);
			while (t != world)
			{
				if (t != self && t != dz && t != atk && t.takedamage && t.health > 0 && !t.deadflag && !t.bm_obs
					&& t.wd_orb_owner == world && t.wd_dozer != dz && WD_IsEnemyBody (t))
				{
					if (t.classname == "player")
					{
						JBM_Knock (t, self.origin, 440);
						JBM_Spray (t);
					}
					else if (t.movetype == MOVETYPE_WALK || t.movetype == MOVETYPE_STEP)
					{
						t.flags = t.flags - (t.flags & FL_ONGROUND);
						t.velocity = normalize (t.origin - self.origin + '0 0 64') * 460 + '0 0 280';
					}
					fg_inflicting = FG_JOHNBOMB;
					T_Damage (t, self, atk, 6);
					fg_inflicting = 0;
				}
				t = t.chain;
			}
		}
		min_air = 0.45;
	}
	else if (cn == "jbm_head" || cn == "jbm_float")
	{
		self.jbm_spin = self.jbm_spin + 34;
		if (cn == "jbm_float" && wd_fx_jbm_levitate >= 0 && random () < 0.5)
			pointparticles (wd_fx_jbm_levitate, self.origin - '0 0 8', '0 0 30', 1);
		min_air = 0.35;
	}
	else if (cn == "jbm_bomb")
	{
		self.jbm_spin = self.jbm_spin + 38;
		if (wd_fx_jbm_sparks >= 0)
			pointparticles (wd_fx_jbm_sparks, self.origin + '0 0 22', '0 0 0', 1);
		min_air = 0.35;
	}
	else
	{
		if (cn == "jbm_cycle" && random () < 0.04)
			sound7 (self, CHAN_AUTO, "bikes/bell_ring.wav", 0.85, ATTN_NORM * 0.6, 85 + random () * 35);
		min_air = 0.30;
	}

	if (time >= self.wd_yeet_t || (time > self.wd_yeet_born + min_air && (self.flags & FL_ONGROUND)))
	{
		WD_RestoreJbmEntity (self, FALSE);
		return;
	}
	self.nextthink = time + 0.04;
};

// Pickups and spent rounds only bounce and vanish.
void() WD_JunkFly =
{
	WD_CargoStrike (self);
	if (time >= self.wd_yeet_t)
	{
		remove (self);
		return;
	}
	self.nextthink = time + 0.01;
};

void(entity dozer, float drop_only) WD_ReleaseOrbitAll =
{
	local entity e, nxt, atk;
	local vector forward, side, dir, vel, pos;
	local float lane, speed, dmg, fired_jbm, fired_tor;
	local string cn;

	atk = dozer.wd_driver;
	if (!atk || bm_wasfreed (atk))
		atk = dozer;
	makevectors ('0 1 0' * dozer.angles_y);
	forward = v_forward;
	side = v_right;
	speed = autocvar_wd_launch + max (0, dozer.wd_fwd_spd);
	fired_jbm = FALSE;
	fired_tor = FALSE;
	e = dozer.wd_orb_head;
	dozer.wd_orb_head = world;
	dozer.wd_orb_count = 0;
	dozer.wd_slot_gap = FALSE;
	dozer.wd_bullet_bank = 0;

	while (e != world)
	{
		nxt = e.wd_orb_next;
		e.wd_orb_next = world;
		e.wd_orb_owner = world;
		e.wd_latched = FALSE;
		if (bm_wasfreed (e))
		{
			e = nxt;
			continue;
		}
		cn = e.classname;
		e.scale = e.wd_saved_scale;
		if (e.wd_orb_kind == WD_ORB_JBM && cn == "jbm_tornado")
			e.scale = max (0.75, (e.wd_saved_scale > 0) ? e.wd_saved_scale : 1);
		e.flags = e.flags - (e.flags & FL_ONGROUND);
		// Stagger columns on successive rows so restored full-size props separate.
		lane = (e.origin - dozer.origin) * side / 64;
		lane = bound (-1.25, lane + 0.19 * floor (e.wd_orb_idx / 5), 1.25);
		dir = normalize (forward + side * (lane * ((e.wd_orb_kind == WD_ORB_JBM) ? 0.18 : 0.08))
			+ '0 0 1' * bound (-0.08, dozer.wd_aim_dir_z, 0.72));
		// Flat and hard, rows converging on the aim line. Uneven speeds keep restored props apart.
		vel = dir * (speed + random () * 250)
			+ '0 0 1' * (50 + random () * 40 - 3 * (e.origin_z - dozer.origin_z - 34));
		dmg = (e.wd_orb_kind == WD_ORB_VEH) ? 150 : ((e.wd_orb_kind == WD_ORB_BULLET) ? 35 : 75);
		if (e.wd_orb_kind == WD_ORB_ACTOR)
			dmg = 60;
		if (e.wd_orb_kind == WD_ORB_JBM)
		{
			if (cn == "jbm_head" || cn == "jbm_float") dmg = 60;
			else if (cn == "jbm_tornado") dmg = 45;
			else if (cn == "jbm_cycle" || cn == "jbm_headgren") dmg = 35;
			else if (cn == "jbm_bomb") dmg = 25;
			else if (cn == "jbm_bill") dmg = 0;
			else dmg = 15;
		}
		e.wd_saved_gravity = e.gravity;
		if (drop_only)
		{
			vel = forward * 95 + '0 0 90';
			dmg = 0;
		}
		else if (e.wd_orb_kind == WD_ORB_JBM)
		{
			if (cn == "jbm_tornado") e.gravity = 0.22;
			else if (cn == "jbm_head" || cn == "jbm_float") e.gravity = 0.28;
			else if (cn == "jbm_folder") e.gravity = 0.26;
			else if (cn == "jbm_bill") e.gravity = 0.14;
			else e.gravity = 0.34;
		}
		else
			e.gravity = 0.35;
		e.wd_dmg = dmg;
		e.wd_launch_safe_t = time + 0.65;
		e.wd_launch_atk = atk;
		e.wd_launch_dozer = dozer;
		// Start at the actual contact point, not one shared point inside the stack.
		pos = e.origin;
		if (pos_z + e.mins_z < dozer.origin_z + 3)
			pos_z = dozer.origin_z + 3 - e.mins_z;
		setorigin (e, pos);
		e.velocity = vel;
		e.wd_prev = WD_Centre (e);
		if (e.wd_orb_kind == WD_ORB_JBM)
		{
			if (drop_only)
				WD_RestoreJbmEntity (e, TRUE);
			else
			{
				fired_jbm = TRUE;
				if (cn == "jbm_tornado")
					fired_tor = TRUE;
				e.owner = dozer;
				e.movetype = MOVETYPE_BOUNCE;
				e.solid = SOLID_TRIGGER;
				e.touch = SUB_Null;
				e.takedamage = DAMAGE_NO;
				if (cn == "jbm_tornado")
					e.avelocity = '0 540 0';
				else if (cn == "jbm_headgren" || cn == "jbm_can" || cn == "jbm_spiral")
					e.avelocity = '200 440 160';
				else if (cn == "jbm_folder")
					e.avelocity = '160 360 120';
				e.wd_yeeted_by = atk;
				e.wd_yeet_born = time;
				e.wd_yeet_t = time + ((cn == "jbm_bill") ? 2.6 : ((cn == "jbm_tornado" || cn == "jbm_head" || cn == "jbm_float") ? 2.3 : 2.0));
				e.wd_fx_t = time + 0.05;
				e.think = WD_JbmFlyThink;
				e.nextthink = time + 0.04;
			}
		}
		else if (e.wd_orb_kind == WD_ORB_ACTOR)
		{
			e.wd_st_flags = e.wd_st_flags - (e.wd_st_flags & 1);
			e.movetype = e.wd_saved_move;
			e.solid = e.wd_saved_solid;
			e.takedamage = e.wd_saved_takedmg;
			e.avelocity = e.wd_saved_spin;
			if (e.classname != "player")
			{
				e.think = e.wd_saved_think;
				e.nextthink = (e.think && e.wd_saved_nextthink > 0) ? time + 0.65 : 0;
			}
			e.wd_yeeted_by = atk;
			e.wd_yeet_born = time;
			e.wd_yeet_t = time + 2.6;
			e.wd_yeet_next = wd_yeet_head;
			wd_yeet_head = e;
		}
		else if (e.wd_orb_kind == WD_ORB_VEH)
		{
			e.owner = dozer;
			e.movetype = MOVETYPE_BOUNCE;
			e.solid = SOLID_TRIGGER;
			e.touch = SUB_Null;
			e.takedamage = DAMAGE_NO;
			e.avelocity = '75 190 55';
			e.wd_yeeted_by = atk;
			e.wd_yeet_t = time + 3;
			e.think = WD_CargoLand;
			e.nextthink = time + 0.01;
		}
		else if (drop_only)
			remove (e);
		else
		{
			// Pickups, spent rounds and intercepted projectiles are only bouncing
			// models. Do not restart fuses or invoke the original impact handlers.
			e.owner = dozer;
			e.movetype = MOVETYPE_BOUNCE;
			e.solid = SOLID_TRIGGER;
			e.touch = SUB_Null;
			e.takedamage = DAMAGE_NO;
			e.avelocity = '180 280 120';
			e.wd_yeet_t = time + 3.5;
			e.think = WD_JunkFly;
			e.nextthink = time + 0.01;
		}
		e = nxt;
	}
	if (!drop_only && fired_jbm)
	{
		if (fired_tor)
			sound7 (dozer, CHAN_AUTO, "johnbomb/wave.wav", 1.0, 0.35, SNDSPD * 1.1);
		else
			sound7 (dozer, CHAN_AUTO, JBM_VoiceLine (), 1.0, 0.40, SNDSPD * (0.95 + random () * 0.15));
	}
};

void(entity dozer, entity target, float kind) WD_CaptureIntoOrbit =
{
	local float idx, r;
	local entity check;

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

	// Use a free slot even if an actor disconnected from the middle of the list.
	idx = dozer.wd_orb_count;
	if (dozer.wd_slot_gap)
	{
		idx = 0;
		check = dozer.wd_orb_head;
		while (check != world)
		{
			if (check.wd_orb_idx == idx)
			{
				idx = idx + 1;
				check = dozer.wd_orb_head;
			}
			else
				check = check.wd_orb_next;
		}
	}
	target.wd_orb_idx = idx;
	target.wd_pull_start = target.origin;
	target.wd_pull_time = time;
	target.wd_pull_duration = bound (0.48, 0.37 + vlen (target.origin - dozer.wd_vortex_pos) / 515, 1.76);
	target.wd_latched = FALSE;
	target.wd_attach_yaw = dozer.angles_y;
	target.wd_rest_angles = target.angles;
	target.wd_saved_spin = target.avelocity;
	target.avelocity = '0 0 0';

	target.wd_orb_next = dozer.wd_orb_head;
	dozer.wd_orb_head = target;
	dozer.wd_orb_count = dozer.wd_orb_count + 1;

	target.movetype = MOVETYPE_NONE;
	target.solid = SOLID_NOT;
	target.velocity = '0 0 0';

	if (target.classname != "player")
	{
		target.think = SUB_Null;
		target.nextthink = 0;
	}
	if (kind != WD_ORB_ACTOR)
	{
		target.touch = SUB_Null;
		target.takedamage = DAMAGE_NO;
	}
	if (kind == WD_ORB_VEH)
	{
		// Eject any driver/pilot & passengers safely before lifting the vehicle
		if (target.veh_driver != world && !bm_wasfreed (target.veh_driver))
			Veh_DriverBail (target);
		if (target.veh_kind > 0)
			Veh_AllPassengersBail (target, FALSE);
		if (target.classname == "misc_mm_tank" && target.mmt_driver != world && !bm_wasfreed (target.mmt_driver))
			MMT_Leave (target, target.mmt_driver, FALSE);
		if (target.fv_pilot != world && !bm_wasfreed (target.fv_pilot))
			FV_Leave (target, FV_FindExitPos (target, target.fv_pilot), '0 0 260', TRUE);
		if (target.classname == "misc_vehicle_johnbird" && target.jb_pilot != world && !bm_wasfreed (target.jb_pilot))
			JB_Leave (target, JB_FindExitPos (target, target.jb_pilot), '0 0 260', TRUE);
		if (target.classname == "misc_vehicle_rocketrider" && target.rr_pilot != world && !bm_wasfreed (target.rr_pilot))
			RR_Leave (target, RR_FindExitPos (target, target.rr_pilot), '0 0 260', TRUE);
		if (target.classname == "misc_jess_jet" && target.jj_pilot != world && !bm_wasfreed (target.jj_pilot))
			JJ_LeaveJet (target, target.jj_pilot, FALSE);
		// No orphaned tank / jet accessories while the body is being carried.
		if (target.classname == "misc_mm_tank")
		{
			if (target.mmt_turret) target.mmt_turret.effects = target.mmt_turret.effects | EF_NODRAW;
			if (target.mmt_bar_prop) target.mmt_bar_prop.effects = target.mmt_bar_prop.effects | EF_NODRAW;
			if (target.mmt_wheelman) target.mmt_wheelman.effects = target.mmt_wheelman.effects | EF_NODRAW;
		}
		if (target.classname == "misc_jess_jet")
			WD_RestoreJessJetChildren (target, FALSE);
		if (target.veh_kind > 0)
			WD_RestoreVehicleClips (target, FALSE);
		// Scale wide vehicles down enough to read individual objects on the plate.
		target.scale = min (target.wd_saved_scale > 0 ? target.wd_saved_scale : 1, 44 / max (44, vlen (target.size)));
	}
	else if (kind == WD_ORB_JBM)
	{
		local entity jseq, pl;
		local string jcn;

		jcn = target.classname;
		jseq = WD_FindJbmSeq (target);
		target.wd_jbm_seq = jseq;
		if (jcn == "jbm_tornado")
		{
			target.scale = min (target.wd_saved_scale > 0 ? target.wd_saved_scale : 0.85, 0.20);
			pl = find (world, classname, "player");
			while (pl != world)
			{
				if (pl.jbm_tor_ent == target)
					JBM_TornadoRelease (pl, FALSE);
				pl = find (pl, classname, "player");
			}
		}
		else if (jcn == "jbm_head" || jcn == "jbm_float")
			target.scale = min (target.wd_saved_scale > 0 ? target.wd_saved_scale : 0.24, 0.26);
		else if (jcn == "jbm_cycle")
			target.scale = min (target.wd_saved_scale > 0 ? target.wd_saved_scale : 0.55, 0.44);
		else if (jcn == "jbm_bomb")
			target.scale = min (target.wd_saved_scale > 0 ? target.wd_saved_scale : 0.32, 0.32);

		if (jseq != world && !jseq.wd_jbm_paused)
			WD_CaptureJbmShow (dozer, jseq);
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

// Cascade-capture an entire activated John Bomb show (head, tornado, BMX Johns, folders, head grenades, cans)!
void(entity dozer, entity seq) WD_CaptureJbmShow =
{
	local entity e, pl;
	local float grabbed_cans;

	if (!dozer || bm_wasfreed (dozer) || !seq || bm_wasfreed (seq) || seq.classname != "jbm_seq")
		return;
	if (seq.wd_jbm_paused)
		return;

	seq.wd_jbm_paused = TRUE;
	seq.wd_jbm_hold_t = time;

	// Release any players caught in the tornado or dragged toward the head
	pl = find (world, classname, "player");
	while (pl != world)
	{
		if (seq.jbm_tor != world && pl.jbm_tor_ent == seq.jbm_tor)
			JBM_TornadoRelease (pl, FALSE);
		if (pl.jbm_suck_ent == seq)
		{
			pl.jbm_suck_t = 0;
			pl.jbm_suck_ent = world;
		}
		pl = find (pl, classname, "player");
	}

	// Priority 1: the big John head
	if (seq.jbm_head != world && !bm_wasfreed (seq.jbm_head) && seq.jbm_head.wd_orb_owner == world)
		WD_CaptureIntoOrbit (dozer, seq.jbm_head, WD_ORB_JBM);
	// Priority 2: the water tornado
	if (seq.jbm_tor != world && !bm_wasfreed (seq.jbm_tor) && seq.jbm_tor.wd_orb_owner == world)
		WD_CaptureIntoOrbit (dozer, seq.jbm_tor, WD_ORB_JBM);
	// Priority 3: all BMX John characters
	e = find (world, classname, "jbm_cycle");
	while (e != world)
	{
		if (e.owner == seq && !e.jbm_die_t && e.wd_orb_owner == world)
			WD_CaptureIntoOrbit (dozer, e, WD_ORB_JBM);
		e = find (e, classname, "jbm_cycle");
	}
	// Priority 4: floating Win98 BABES FOLDERs
	e = find (world, classname, "jbm_folder");
	while (e != world)
	{
		if (e.owner == seq && e.wd_orb_owner == world)
			WD_CaptureIntoOrbit (dozer, e, WD_ORB_JBM);
		e = find (e, classname, "jbm_folder");
	}
	// Priority 5: floating 3D John head grenades
	e = find (world, classname, "jbm_headgren");
	while (e != world)
	{
		if (e.owner == seq && !e.jbm_die_t && e.wd_orb_owner == world)
			WD_CaptureIntoOrbit (dozer, e, WD_ORB_JBM);
		e = find (e, classname, "jbm_headgren");
	}
	// Priority 6: nearby spiral / ricocheting hairspray cans (up to 8 each while room)
	grabbed_cans = 0;
	e = find (world, classname, "jbm_spiral");
	while (e != world && grabbed_cans < 8 && dozer.wd_orb_count < WD_MAX_ORBIT)
	{
		if (e.wd_orb_owner == world && vlen (e.origin - seq.jbm_center) < 420)
		{
			WD_CaptureIntoOrbit (dozer, e, WD_ORB_JBM);
			grabbed_cans = grabbed_cans + 1;
		}
		e = find (e, classname, "jbm_spiral");
	}
	grabbed_cans = 0;
	e = find (world, classname, "jbm_can");
	while (e != world && grabbed_cans < 8 && dozer.wd_orb_count < WD_MAX_ORBIT)
	{
		if (e.wd_orb_owner == world && vlen (e.origin - seq.jbm_center) < 320)
		{
			WD_CaptureIntoOrbit (dozer, e, WD_ORB_JBM);
			grabbed_cans = grabbed_cans + 1;
		}
		e = find (e, classname, "jbm_can");
	}

	sound7 (dozer, CHAN_AUTO, "johnbomb/floating.wav", 1.0, 0.40, SNDSPD * 1.15);
	WD_Say (dozer, 1, TRUE);
	if (dozer.wd_driver != world && dozer.wd_driver.ishuman == 1)
	{
		if (seq.jbm_tor != world && !bm_wasfreed (seq.jbm_tor))
			centerprint (dozer.wd_driver, "JOHN BOMB TORNADO CAPTURED!\nRelease FIRE (M1) to LAUNCH THE TORNADO & WHOLE GANG!");
		else
			centerprint (dozer.wd_driver, "JOHN BOMB CAPTURED!\nRelease FIRE (M1) to LAUNCH THE WHOLE GANG!");
	}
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
		// Spawn a visible metallic bullet slug prop on the magnet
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

// ---------------------------------------------------------------- Magnetic scan and plate attachment

float(entity e) WD_ClassifyTarget =
{
	local string cn, p4, p5, p7;

	cn = e.classname;
	if (cn == "" || cn == string_null || cn == "worldspawn" || cn == "misc_will_powerup" || cn == "misc_will_dozer"
		|| cn == "will_vis" || cn == "will_aura" || cn == "wd_cam" || cn == "wd_orb_item" || cn == "wd_orb_bullet_vis"
		|| cn == "jbm_seq" || cn == "jbm_vis")
		return WD_ORB_NONE;

	// John Bomb: lit bomb, head, floating head, water tornado, BMX John riders, folders, head grenades, cans & money!
	if (WD_IsJbmClass (e))
	{
		if ((cn == "jbm_cycle" || cn == "jbm_headgren") && e.jbm_die_t > 0)
			return WD_ORB_NONE;
		return WD_ORB_JBM;
	}

	if (cn == "missile" || cn == "grenade" || cn == "spike" || cn == "laser" || cn == "hiplaser" || cn == "playershot"
		|| cn == "wizspike" || cn == "knightspike" || cn == "knight2spike" || cn == "gruntspike" || cn == "gruntshot"
		|| cn == "spit" || cn == "lavaman_ball" || cn == "fireball" || cn == "afritspike"
		|| cn == "furyspike" || cn == "jimrocket" || cn == "carniv_projectile" || cn == "slimeball" || cn == "ShalrathMissile"
		|| cn == "Reiver_fireball" || cn == "ghost_follower" || cn == "shamblerbeam" || cn == "MiniGrenade"
		|| cn == "hknight2_homing" || cn == "yakman_projectile" || cn == "skull" || cn == "skull_fly"
		|| cn == "mm_tank_bar" || cn == "proximity_grenade" || cn == "netsend_disk" || cn == "netsend_laser"
		|| cn == "dookie_shot" || cn == "dookie_glob" || cn == "robdob" || cn == "wc_shot" || cn == "kyle_proj"
		|| cn == "megaman" || cn == "milky" || cn == "greenjar_proj" || cn == "greenguy_mini" || cn == "pickle"
		|| cn == "bigbanana" || cn == "minibanana" || cn == "fv_projectile" || cn == "jb_bottle_proj"
		|| cn == "jb_aerosol_bomb" || cn == "jb_whip_proj" || cn == "jb_spray_glob" || cn == "cyrax_net_proj"
		|| cn == "cyrax_crumb" || cn == "milk_crumb" || cn == "goo" || cn == "gooshot"
		|| cn == "jj_milky_rocket" || cn == "eric_cannon_nuke")
		return WD_ORB_PROJ;

	// Loose debris, gibs, wheels, money, feathers & clutter (bounce and vanish after launch)
	if (cn == "bako_chunk" || cn == "bako_glass_shard" || cn == "debris" || cn == "bike_debris" || cn == "bike_wheel"
		|| cn == "lan_debris" || cn == "veh_debris" || cn == "veh_wheel" || cn == "mmdebris" || cn == "mmt_debris"
		|| cn == "ec_debris" || cn == "wc_debris" || cn == "mud_chunk" || cn == "rubble" || cn == "rubble1"
		|| cn == "rubble2" || cn == "rubble3" || cn == "pkgib" || cn == "gib" || cn == "kyle_scissor_gib"
		|| cn == "kyle_cash" || cn == "fh_dead" || cn == "fh_death_part" || cn == "fh_mini" || cn == "jb_feather"
		|| cn == "netsend_floppy_debris" || cn == "netsend_pc" || cn == "mmtire" || cn == "mmrubber" || cn == "mmbar"
		|| cn == "goo_chunk" || cn == "milk_glob")
	{
		if (e.model != "" && e.model != string_null)
			return WD_ORB_PROJ;
	}

	if (e.veh_kind > 0 && e.veh_state != VEH_STATE_WRECK)
		return WD_ORB_VEH;
	if (cn == "misc_mm_tank" && e.mmt_state != MMT_STATE_WRECK)
		return WD_ORB_VEH;
	if (cn == "misc_jess_jet" && e.jj_state != JJ_STATE_WRECK)
		return WD_ORB_VEH;
	if (cn == "misc_vehicle_rocketrider" || cn == "misc_vehicle_johnbird" || (e.fv_kind > 0 && e.health > 0))
		return WD_ORB_VEH;
	if (cn == "misc_traffic_car" || cn == "spruce_schoolbus" || cn == "bk_cruiser" || e.bike_kind > 0)
		return WD_ORB_VEH;
	if (cn == "lan_prop" || cn == "lol_prop" || cn == "wd_prop" || cn == "jb_prop"
		|| cn == "bako_boulder" || cn == "bako_boulder_piece" || cn == "bako_wall_chunk"
		|| cn == "misc_explobox" || cn == "misc_explobox2" || cn == "explo_box"
		|| cn == "daniel_prop" || cn == "daniel_ccc" || cn == "prop_daniel_poster"
		|| cn == "misc_babes_folder" || cn == "babes_folder_showcase"
		|| cn == "ud_pinata" || cn == "ud_balloon"
		|| (cn == "bk_trashcan" && e.model != "" && e.model != string_null))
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

	if (!item || bm_wasfreed (item) || item.solid == SOLID_NOT || dozer.wd_orb_count >= WD_MAX_ORBIT)
		return;

	cl = spawn ();
	cl.classname = "wd_orb_item";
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
	local float k, dist, dot_f, wi, u, depth, row, col, layer, sway;

	drv = dozer.wd_driver;
	makevectors ('0 1 0' * dozer.angles_y);
	fwd_flat = v_forward;
	rgt_flat = v_right;
	vcent = dozer.origin + fwd_flat * 118 + '0 0 38';
	dozer.wd_vortex_pos = vcent;

	// Kirby airflow suction cone: visible wind streamlines flowing straight INTO the blade!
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
				wind_p = dozer.origin + fwd_flat * (250 + random () * 255)
					+ rgt_flat * ((random () - 0.5) * 200)
					+ '0 0 1' * (48 + random () * 96);
				wind_v = normalize ((dozer.origin + fwd_flat * 116 + '0 0 58') - wind_p) * (720 + random () * 275);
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

	// Scan for new targets while the plate has room
	if (dozer.wd_orb_count < WD_MAX_ORBIT)
	{
		cand = world;
		e = findradius (vcent, autocvar_wd_mag_range);
		while (e != world)
		{
			if (e != dozer && e != drv && e.wd_orb_owner == world && e.wd_yeeted_by == world
				&& time >= e.wd_launch_safe_t && e.wd_launch_dozer == world)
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

					// Only pull through open space, never through a wall.
					// Lift trace target slightly for floor-hugging John Bomb heads/tornadoes.
					traceline (vcent, e.origin + (e.mins + e.maxs) * 0.5 + ((k == WD_ORB_JBM) ? '0 0 18' : '0 0 0'), TRUE, dozer);
					if (dot_f >= 0.10 && trace_fraction == 1 && !trace_startsolid)
					{
						e.wd_orb_next = cand;
						e.wd_orb_kind = k;
						cand = e;
					}
				}
			}
			e = e.chain;
		}

		// Reserve capacity before hiding a pickup or freezing any actor.
		cur = cand;
		while (cur != world)
		{
			nxt = cur.wd_orb_next;
			cur.wd_orb_next = world;
			k = cur.wd_orb_kind;
			cur.wd_orb_kind = WD_ORB_NONE;
			if (!bm_wasfreed (cur) && dozer.wd_orb_count < WD_MAX_ORBIT)
			{
				if (k == WD_ORB_ITEM)
					WD_CapturePickupClone (dozer, cur);
				else
					WD_CaptureIntoOrbit (dozer, cur, k);
			}
			cur = nxt;
		}
	}

	// Stack from the centre out in plate-local space. The eased pull ends
	// at full speed so the last frame reads as a hard mechanical stop.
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
			row = floor (cur.wd_orb_idx / 5);
			col = cur.wd_orb_idx - row * 5;
			layer = floor (row / 3);
			row = row - layer * 3;
			if (col == 1) col = -1;
			else if (col == 2) col = 1;
			else if (col == 3) col = -2;
			else if (col == 4) col = 2;
			depth = 12 + layer * 32;
			opos = vcent + fwd_flat * depth + rgt_flat * (col * 30) + '0 0 1' * (row * 31);
			if (cur.wd_orb_kind == WD_ORB_VEH)
			{
				opos = opos - (cur.mins + cur.maxs) * (0.5 * cur.scale);
			}
			else if (cur.wd_orb_kind == WD_ORB_JBM && cur.classname == "jbm_tornado")
			{
				opos = opos + '0 0 8';
			}
			u = bound (0, (time - cur.wd_pull_time) / cur.wd_pull_duration, 1);
			sway = 0;
			if (u < 1)
			{
				// Lift each piece, tug it sideways, then snap it onto its fixed slot.
				// Both offsets vanish at contact so the clamped stack stays still.
				sway = WD_Sin (u * 450 + cur.wd_orb_idx * 137) * u * (1-u);
				opos = cur.wd_pull_start + (opos - cur.wd_pull_start) * (u * (0.32 + 0.68*u*u))
					+ '0 0 1' * (118 * u * (1-u)) + rgt_flat * (36 * sway);
			}
			else if (!cur.wd_latched)
			{
				cur.wd_latched = TRUE;
				if (time >= dozer.wd_chunk_time)
				{
					sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_mag_chunk.wav", 1, 0.3, 86 + random () * 16);
					dozer.wd_chunk_time = time + 0.065;
				}
				if (wd_fx_suck >= 0)
					pointparticles (wd_fx_suck, opos, -fwd_flat * 105, 1);
			}
			if (cur.wd_orb_kind == WD_ORB_JBM)
			{
				if (cur.classname == "jbm_tornado")
				{
					cur.frame = floor (time * 20) - 16 * floor (floor (time * 20) / 16);
					cur.angles_y = anglemod (cur.angles_y + 420 * dt);
					if (wd_fx_jbm_tornado >= 0 && random () < 0.35)
						pointparticles (wd_fx_jbm_tornado, opos + '0 0 6', -fwd_flat * 60 + '0 0 50', 1);
				}
				else if (cur.classname == "jbm_head" || cur.classname == "jbm_float")
				{
					cur.jbm_spin = cur.jbm_spin + 420 * dt;
					if (cur.classname == "jbm_float" && wd_fx_jbm_levitate >= 0 && random () < 0.25)
						pointparticles (wd_fx_jbm_levitate, opos - '0 0 6', '0 0 25', 1);
				}
				else if (cur.classname == "jbm_bomb")
				{
					cur.jbm_spin = cur.jbm_spin + 480 * dt;
					if (wd_fx_jbm_sparks >= 0)
						pointparticles (wd_fx_jbm_sparks, opos + '0 0 20', '0 0 0', 1);
				}
				else if (cur.classname == "jbm_cycle")
					cur.angles_y = dozer.angles_y + 180 + 45 * sin (time * 8 + cur.wd_orb_idx);
				else
					cur.angles_y = anglemod (cur.angles_y + 360 * dt);
			}
			else if (cur.wd_orb_kind != WD_ORB_ACTOR)
				cur.angles_y = cur.wd_rest_angles_y + dozer.angles_y - cur.wd_attach_yaw
					+ 84 * sway;
			cur.velocity = '0 0 0';
			setorigin (cur, opos);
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
		hit.velocity = hit.velocity + dir * (620 + spd * 1.6) + '0 0 340';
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
				pv = Veh_PadClamp (pv, fabs (dozer.wd_fwd_spd));
				dozer.wd_ext_vel_x = pv_x;
				dozer.wd_ext_vel_y = pv_y;
				dozer.wd_ext_vel_z = 0;
				dozer.wd_vz = max (dozer.wd_vz, max (420, pv_z));
				dozer.wd_air = TRUE;
				dozer.wd_fwd_spd = 0;				// the pad's throw is all of it: an engine pushing a turning nose flies in circles
				Veh_SpinStart (dozer, dozer.wd_vz);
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
	local vector fwd, move, start, end, step_start, step_end, nrm, hmin, hmax, wn;
	local float spd, tries, imp;
	local entity hit;

	hmin = '-36 -36 8';
	hmax = '36 36 88';
	makevectors ('0 1 0' * dozer.angles_y);
	fwd = v_forward;
	spd = dozer.wd_fwd_spd;
	move = (fwd * spd + dozer.wd_ext_vel) * dt;
	dozer.wd_ext_vel = dozer.wd_ext_vel * (1.0 - min (0.95, (dozer.wd_air ? (dozer.veh_padflight ? 0 : 0.42) : ((time < dozer.veh_slick_t) ? 0.7 : 3.2)) * dt));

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
				wn = '0 0 0';
				tries = 0;
				while (tries < 2 && vlen (move) > 0.05)
				{
					nrm = trace_plane_normal;
					nrm_z = 0;
					if (vlen (nrm) < 0.05)
						break;
					nrm = normalize (nrm);
					if (tries == 0)
						wn = nrm;
					move = move - nrm * (move * nrm);
					tracebox (dozer.origin, hmin, hmax, dozer.origin + move, FALSE, dozer);
					setorigin (dozer, trace_endpos);
					if (trace_fraction >= 0.98)
						break;
					if (trace_ent != world)
						BakoCity_OnRam (dozer, trace_ent, max (fabs (spd), 220));
					tries = tries + 1;
				}
				// one crash is one event: bounce off a square hit, lose a little on a glancing one (it was *0.85 per frame: stuck)
				imp = 0 - (fwd * spd) * wn;
				if (imp > 0 && !dozer.wd_air)
				{
					if (time >= dozer.veh_wall_t)
					{
						if (imp > 150)
						{
							Veh_CrashSound (dozer, imp, dozer.origin);
							if (veh_fx_sparks > 0)
								pointparticles (veh_fx_sparks, dozer.origin - wn * 40 + '0 0 30', wn * 60, 2);
							if (dozer.wd_driver != world)
								Veh_AddShake (dozer.wd_driver, bound (1.5, imp / 70, 6), 0.3);
						}
						if (imp > 150 && imp > fabs (spd) * 0.7)
						{
							dozer.wd_ext_vel = dozer.wd_ext_vel + wn * min (300, imp * 0.8);
							dozer.wd_fwd_spd = spd * 0.1;
							dozer.veh_stun_t = time + 0.35;
						}
						else
							dozer.wd_fwd_spd = spd * (1 - 0.3 * imp / max (1, fabs (spd)));
					}
					dozer.veh_wall_t = time + 0.15;
					if (fabs (spd) > 20)
						Veh_WallPeel (dozer, wn, dozer.angles_y, 0, (spd < 0));
				}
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
		if (dozer.veh_pad_spin)
			dozer.angles_y = WD_NormYaw (dozer.angles_y + dozer.veh_spin_yaw * dt);
		if (trace_fraction < 1 && dozer.wd_vz < 0)
		{
			imp = 0 - dozer.wd_vz;
			if (dozer.veh_padflight)
			{
				// back on its tracks: the speed along the nose is the engine's again, the rest slides
				fwd = Veh_Fwd (dozer.angles_y);
				dozer.wd_fwd_spd = bound (-autocvar_wd_speed, dozer.wd_ext_vel * fwd, autocvar_wd_speed * 1.8);
				dozer.wd_ext_vel = dozer.wd_ext_vel - fwd * dozer.wd_fwd_spd;
			}
			Veh_ResetPadStunt (dozer);
			dozer.wd_vz = Veh_Touchdown (dozer, imp, 2, 50);
			dozer.wd_air = (dozer.wd_vz > 0);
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
	local vector pivot, back_dir, cam_des, drive_dir, camera_angle;
	local float dist, up_h, amount;

	makevectors (p.v_angle);
	drive_dir = v_forward;
	dozer.wd_aim_dir = drive_dir;
	// Sweep around the cab during suction so the blade and its load are visible.
	// Keep the release in shot before easing back. Bit 0 remains the caught HUD flag.
	if (dozer.wd_mag_on || (dozer.wd_launch_anim_end > 0 && time < dozer.wd_launch_anim_end + 0.34))
		dozer.wd_mag_camera = min (1, dozer.wd_mag_camera + frametime * 1.6);
	else
		dozer.wd_mag_camera = max (0, dozer.wd_mag_camera - frametime * 1.45);
	amount = dozer.wd_mag_camera;
	amount = amount * amount * (3 - 2 * amount);
	p.wd_st_flags = (p.wd_st_flags & 1) + 2 * floor (amount * 100 + 0.5);
	camera_angle = p.v_angle + '0 108 0' * amount;
	makevectors ('0 1 0' * dozer.angles_y);
	pivot = dozer.origin + '0 0 64' + v_forward * (92 * amount);
	makevectors (camera_angle);
	dist = (p.wd_cam_mode == 1) ? 425 : 325;
	up_h = (p.wd_cam_mode == 1) ? 128 : 92;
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
		p.wd_cam.angles = p.v_angle;
		p.wd_cam.angles_x = bound (-45, WD_NormAng (p.v_angle_x) + 7, 65);
		p.wd_cam.angles_z = 0;
	}

	// Camera orbit never changes launch direction.
	dozer.wd_aim_end = dozer.origin + drive_dir * 4096;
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
		if (time < p.wd_trans_t)
			p.wd_vis.angles_y += (p.wd_trans_t - time) * (360 / 0.85);
		if (vlen (p.velocity - '0 0 1' * p.velocity_z) > 28)
			p.wd_vis.frame = WD_ModelFrame (36, 14, 12);
		else
			p.wd_vis.frame = WD_ModelFrame (0, 36, 12);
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
	makevectors ('0 1 0' * dozer.angles_y);
	dozer.wd_ext_vel = v_forward * (dozer.wd_fwd_spd * 0.70);
	dozer.wd_ext_vel_z = 0;
	dozer.wd_air = TRUE;
	dozer.wd_mag_camera = 0;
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
		p.wd_st_flags = 0;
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
		|| p.veh_van != world || p.veh_ride != world || p.jb_vehicle != world || p.rr_vehicle != world || FlyVeh_Flying (p) || FD_Flying (p) || JJ_Active (p))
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
		centerprint (p, "WILL DOZER!\nHold FIRE (M1): Pull and clamp  |  Release: Reverse polarity!\nW/S: Drive  A/D: Turn  SPACE: Jump  SHIFT: Boost+Horn  K: Cam  H: Exit");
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
			// Unlink from wd_dozer_head before removing so remaining dozers stay traversable!
			local entity prev_d, cur_d;
			if (self.wd_driver != world && !bm_wasfreed (self.wd_driver))
				WD_LeaveDozer (self, self.wd_driver, TRUE);
			if (wd_dozer_head == self)
				wd_dozer_head = self.wd_list_next;
			else
			{
				prev_d = wd_dozer_head;
				cur_d = (prev_d != world) ? prev_d.wd_list_next : world;
				while (cur_d != world && !bm_wasfreed (cur_d))
				{
					if (cur_d == self)
					{
						prev_d.wd_list_next = self.wd_list_next;
						break;
					}
					prev_d = cur_d;
					cur_d = cur_d.wd_list_next;
				}
			}
			self.wd_list_next = world;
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
	if (base_f == 30)
		self.wd_anim = bound (0, floor ((time + 0.38 - self.wd_launch_anim_end) * 16), 5);
	self.frame = base_f + self.wd_anim;

	// Exhaust smoke puff (aligned to GLB exhaust stack tip)
	if (wd_fx_exhaust >= 0 && time >= self.wd_smoke_t)
	{
		self.wd_smoke_t = time + (self.wd_driver != world ? 0.12 : 0.35);
		makevectors ('0 1 0' * self.angles_y);
		pointparticles (wd_fx_exhaust, self.origin + v_forward * 8 + v_right * 18 + '0 0 126', '0 0 42', 1);
	}

	// smoke and flames as the health goes (it still only breaks down, it does not blow up)
	want_mode = Veh_HealthFrac (self);
	if (want_mode < 0.85)
	{
		Veh_CharPaint (self, want_mode, '1 1 1');
		Veh_DamageFX (self, want_mode, (want_mode < 0.3), self.origin - Veh_Fwd (self.angles_y) * 20 + '0 0 74', '0 0 0', 1.2);
	}

	// If parked with no driver, apply falling physics/gravity & damp speed cleanly
	if (self.wd_driver == world)
	{
		if (self.wd_air)
			WD_MoveHull (self, 0.05);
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
	// the same heavy blast and far rumble as the other big vehicles
	sound (dozer, CHAN_VOICE, (random () < 0.5) ? "vehsnd/boom_heavy1.ogg" : "vehsnd/boom_heavy2.ogg", 1.0, 0.25);
	sound (dozer, CHAN_BODY, "vehsnd/boom_far.ogg", 1.0, 0.10);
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
		|| p.jb_vehicle != world || p.rr_vehicle != world || FlyVeh_Flying (p) || FD_Flying (p) || JJ_Active (p))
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
	setmodel (vis, "progs/will_player.md3");
	setsize (vis, '0 0 0', '0 0 0');
	setorigin (vis, p.origin - '0 0 24');
	vis.angles = '0 0 0';
	vis.angles_y = p.v_angle_y;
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

	// Wave once per six seconds when approached. Keep the pickup trigger and aura stationary.
	self.frame = WD_ModelFrame (0, 36, 12);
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
		if (best_d < 420 && WD_ModelFrame (0, 72, 12) < 30)
			self.frame = 50 + WD_ModelFrame (0, 72, 12);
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

	if (wd_fx_sparkle >= 0 && time >= self.wd_fx_t)
	{
		self.wd_fx_t = time + 0.16;
		if (Veh_HumanNear (self, 900))		// every burst is also a light
			pointparticles (wd_fx_sparkle, self.origin + '0 0 42', '0 0 36', 1);
	}
	self.nextthink = time + 0.10;
};

entity(vector org, float yaw, float is_temp) WD_SpawnPowerupAt =
{
	local entity w, au;

	WD_Precache ();
	w = spawn ();
	w.classname = "misc_will_powerup";
	w.netname = "Will Power-Up";
	w.wd_temp = is_temp;
	w.solid = SOLID_TRIGGER;
	w.movetype = MOVETYPE_TOSS;
	w.scale = 1.16;
	setmodel (w, "progs/will_player.md3");
	setsize (w, '-28 -28 0', '28 28 88');
	w.angles = '0 0 0';
	w.angles_y = WD_NormYaw (yaw);
	setorigin (w, org + '0 0 8');
	droptofloor ();
	w.wd_home_org = w.origin;
	w.wd_home_yaw = w.angles_y;

	au = spawn ();
	au.classname = "will_aura";
	au.owner = w;
	au.solid = SOLID_NOT;
	au.movetype = MOVETYPE_NOCLIP;
	au.scale = 0.36;
	au.alpha = 0.18;
	au.effects = EF_FULLBRIGHT | EF_ADDITIVE;
	au.avelocity = '0 135 0';
	setmodel (au, "progs/will_aura.md3");
	setsize (au, '0 0 0', '0 0 0');
	setorigin (au, w.origin);
	w.wd_aura = au;

	w.frame = WD_ModelFrame (0, 36, 12);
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

	if (dozer.cy_trapped_by != world)
	{
		if (bm_wasfreed (dozer.cy_trapped_by) || dozer.cy_trapped_by.classname != "player"
			|| dozer.cy_trapped_by.health <= 0 || dozer.cy_trapped_by.cy_hold_targ != dozer || time >= dozer.cy_trapped_end)
		{
			Cyrax_ReleaseTargetEntity (dozer);
		}
		else
		{
			self.impulse = 0;
			self.button0 = 0;
			self.button2 = 0;
			self.button4 = 0;
			dozer.velocity = '0 0 0';
			dozer.wd_fwd_spd = 0;
			dozer.wd_yawrate = 0;
			setorigin (self, dozer.origin + '0 0 36');
			WD_UpdateDozerCam (self, dozer);
			self.wd_st_mode = dozer.wd_mag_on ? 3 : 2;
			self.wd_st_hp = max (0, floor (dozer.health));
			self.wd_st_count = dozer.wd_orb_count;
			return TRUE;
		}
	}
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

	// SHIFT (+button4 OR +speed) = Horn + Turbo Speed Boost!
	local float boost_held;
	boost_held = (self.button4 || fabs (self.movement_x) > 420 || fabs (self.movement_y) > 420);
	if (boost_held)
	{
		if (time >= dozer.wd_horn_t)
		{
			sound7 (dozer, CHAN_AUTO, "will_dozer/sfx_dozer_horn.wav", 1.0, 0.25, 100);
			dozer.wd_horn_t = time + 0.95;
		}
		dozer.wd_boost_t = time + 0.15;
		if (thr >= 0)
			thr = 1.0;
		if (wd_fx_exhaust >= 0 && random () < 0.45)
		{
			makevectors ('0 1 0' * dozer.angles_y);
			pointparticles (wd_fx_exhaust, dozer.origin - v_forward * 44 + '0 0 24', -v_forward * 140 + '0 0 40', 1);
		}
	}

	top_f = (time < dozer.wd_boost_t) ? (autocvar_wd_speed * 1.8) : autocvar_wd_speed;
	top_r = (time < dozer.wd_boost_t) ? (autocvar_wd_rev * 1.65) : autocvar_wd_rev;

	if (thr > 0.05)
	{
		targ_spd = thr * top_f;
		acc = (dozer.wd_fwd_spd < 0) ? 1350 : ((time < dozer.wd_boost_t) ? 1450 : 680);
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
	local float slick, yr, k, y0;
	local vector o0;
	slick = Veh_Slick (dozer, dozer.wd_air, 40, dozer.wd_yawrate, fabs (dozer.wd_fwd_spd));
	if (dozer.wd_air && dozer.veh_padflight)
		acc = 0;
	else if (slick || time < dozer.veh_stun_t)
		acc = acc * 0.2;
	dozer.wd_fwd_spd = WD_Approach (dozer.wd_fwd_spd, targ_spd, acc * dt);
	// Note: Quake movement_y > 0 is strafe RIGHT -> decrease yaw
	yr = -steer * autocvar_wd_turn;
	if (slick)
		yr = yr * 0.5 + dozer.veh_slick_dir * 130;
	else if (time < dozer.veh_peel_t && steer == 0)
		yr = dozer.veh_peel_dir * 60;
	dozer.wd_yawrate = yr;
	y0 = dozer.angles_y;
	o0 = dozer.origin;
	dozer.angles_y = WD_NormYaw (dozer.angles_y + dozer.wd_yawrate * dt);
	if (!dozer.wd_air)
	{
		// the weight keeps going the old way: a push sideways, more at boost speed and on milk
		k = slick ? 0.9 : ((time < dozer.wd_boost_t) ? 0.55 : 0.18);
		dozer.wd_ext_vel = dozer.wd_ext_vel + (Veh_Fwd (y0) - Veh_Fwd (dozer.angles_y)) * (dozer.wd_fwd_spd * k);
		k = fabs (dozer.wd_ext_vel * Veh_Lft (dozer.angles_y));
		if (k > 75 && time >= dozer.veh_skid_t)
		{
			dozer.veh_skid_t = time + 0.3;
			sound7 (dozer, VD_SOUND_CH, slick ? "vehsnd/slide_wet.ogg" : "vehsnd/dozer_skid.ogg", bound (0.35, k / 200, 0.9), 0.7, 92 + random () * 12);
		}
	}

	WD_MoveHull (dozer, dt);
	if (dozer.veh_pad_spin)
		Veh_RoofFling (dozer, '0 0 320');
	else
		Veh_RoofCarry (dozer, self, o0, y0, (dozer.origin - o0) * (1 / dt), 66, 66);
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
			dozer.wd_fwd_spd = dozer.wd_fwd_spd - 340;
			dozer.wd_launch_anim_end = time + 0.38;
			makevectors ('0 1 0' * dozer.angles_y);
			if (wd_fx_suck >= 0)
			{
				pointparticles (wd_fx_suck, dozer.wd_vortex_pos, v_forward * 700, 1);
				pointparticles (wd_fx_suck, dozer.wd_vortex_pos + v_forward * 60, v_forward * 1300, 1);
				pointparticles (wd_fx_suck, dozer.wd_vortex_pos + v_forward * 140, v_forward * 1900, 1);
			}
			WD_ReleaseOrbitAll (dozer, FALSE);
		}
	}

	self.wd_st_mode = dozer.wd_mag_on ? 3 : 2;
	self.wd_st_hp = max (0, floor (dozer.health));
	self.wd_st_count = dozer.wd_orb_count;
	return TRUE;
};

// Keep bots from steering while airborne. Landing only restores control.
void() WD_TickYeetedActors =
{
	local entity e, prev, nxt;
	prev = world;
	e = wd_yeet_head;
	while (e != world)
	{
		nxt = e.wd_yeet_next;
		// a thrown enemy that clubs someone takes the slam too
		if (!bm_wasfreed (e) && e.wd_dmg > 0)
		{
			WD_CargoStrike (e);
			if (e.wd_dmg <= 0)
			{
				e.wd_dmg = 60;
				WD_ActorSlam (e);
			}
		}
		if (bm_wasfreed (e) || e.health <= 0 || e.deadflag || time >= e.wd_yeet_t
			|| (time > e.wd_yeet_born + 0.2 && (e.flags & FL_ONGROUND)))
		{
			if (prev == world)
				wd_yeet_head = nxt;
			else
				prev.wd_yeet_next = nxt;
			if (!bm_wasfreed (e))
			{
				WD_ActorSlam (e);
				e.gravity = e.wd_saved_gravity;
				e.wd_yeeted_by = world;
				e.wd_yeet_next = world;
				e.wd_launch_dozer = world;
				e.wd_launch_atk = world;
			}
		}
		else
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
		if (self.veh_van != world || self.veh_ride != world || self.mmt_tank != world || self.jb_vehicle != world
			|| self.fv_vehicle != world || self.rr_vehicle != world || self.jj_jet != world || self.jj_onfoot
			|| self.para_on || FD_Flying (self) || EricCannon_Active (self))
			return FALSE;
		WD_EnterDozer (self, d);
		return (self.wd_dozer == d);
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
		if (self.health <= 0 || self.wd_dozer != world || self.veh_van != world || self.veh_ride != world
			|| self.mmt_tank != world || self.jb_vehicle != world || self.fv_vehicle != world
			|| self.rr_vehicle != world || self.jj_jet != world || self.jj_onfoot || self.para_on
			|| FD_Flying (self) || EricCannon_Active (self))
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
	if (p.wd_orb_owner != world)
		WD_DetachFromOrbit (p);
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
	if (p.health > 0 && !p.deadflag && !p.bm_obs && p.classname == "player" && p.movetype == MOVETYPE_NONE)
	{
		p.movetype = MOVETYPE_WALK;
		p.solid = SOLID_SLIDEBOX;
		p.takedamage = DAMAGE_AIM;
	}
};

void() WD_ClientGone =
{
	if (self.wd_orb_owner != world)
		WD_DetachFromOrbit (self);
	if (self.wd_yeeted_by != world)
	{
		self.wd_yeet_t = 0;
		WD_TickYeetedActors ();
	}
	WD_Reset (self);
};
