#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
JESS JET - Power-Up, Transformers Split Sequence, 3-Variant Flying Jet, & Milky Rockets (Combat+)
================
*/

float(float a) JJ_NormAng =
{
	while (a > 180)
		a = a - 360;
	while (a < -180)
		a = a + 360;
	return a;
};

float(float a) JJ_NormYaw =
{
	while (a >= 360)
		a = a - 360;
	while (a < 0)
		a = a + 360;
	return a;
};

float(float cur, float targ, float step) JJ_Approach =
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

float(float first, float count, float fps) JJ_ModelFrame =
{
	local float f;

	f = floor (time * fps);
	return first + f - count * floor (f / count);
};

string(float jvar) JJ_RigModel =
{
	if (jvar == 2)
		return "progs/jj_rig_2.md3";
	if (jvar == 3)
		return "progs/jj_rig_3.md3";
	return "progs/jj_rig_1.md3";
};

string(float jvar) JJ_FxModel =
{
	if (jvar == 2)
		return "progs/jj_fx_2.md3";
	if (jvar == 3)
		return "progs/jj_fx_3.md3";
	return "progs/jj_fx_1.md3";
};

string(float jvar) JJ_VariantName =
{
	if (jvar == 2)
		return "MERRY-GO-ROUND TEA-CUP COPTER";
	if (jvar == 3)
		return "STRETCHED PINK BEDFRAME JET";
	return "PINK QUAD-DRONE PVC RIG";
};

vector(entity jet, vector ofs) JJ_LocalToWorld =
{
	local vector ang;

	// Entity .angles_x (+ up) is negated for makevectors (- up)
	ang_x = 0 - jet.angles_x;
	ang_y = jet.angles_y;
	ang_z = jet.angles_z;
	makevectors (ang);
	return jet.origin + v_forward * ofs_x - v_right * ofs_y + v_up * ofs_z;
};

vector(vector parent_ang, vector child_ang) JJ_ComposeAngles =
{
	local vector pf, py, pu, cf, cu, wf, wu;

	makevectors ('-1 0 0' * parent_ang_x + '0 1 0' * parent_ang_y + '0 0 1' * parent_ang_z);
	pf = v_forward;
	py = -v_right;
	pu = v_up;

	makevectors ('-1 0 0' * child_ang_x + '0 1 0' * child_ang_y + '0 0 1' * child_ang_z);
	cf = v_forward;
	cu = v_up;

	wf = pf * cf_x + py * cf_y + pu * cf_z;
	wu = pf * cu_x + py * cu_y + pu * cu_z;
	return vectoangles2 (wf, wu);
};

// ---------------------------------------------------------------- Precache & State

void() JJ_Precache =
{
	if (jj_precached)
		return;
	jj_precached = TRUE;
	Veh_PrecacheSndShared ();		// damage smoke and fire

	precache_model ("progs/jess_jet.md3");
	if (Veh_HasStatic ())
		precache_model ("progs/st_jess_jet.md3");
	precache_model ("progs/jj_aura.md3");
	precache_model ("progs/jj_rig_1.md3");
	precache_model ("progs/jj_rig_2.md3");
	precache_model ("progs/jj_rig_3.md3");
	precache_model ("progs/jj_fx_1.md3");
	precache_model ("progs/jj_fx_2.md3");
	precache_model ("progs/jj_fx_3.md3");
	precache_model ("progs/pinklady.md3");
	precache_model ("progs/spike.mdl");

	precache_sound ("jessjet/jj_pickup.wav");
	precache_sound ("jessjet/jj_magic_charge.wav");
	precache_sound ("jessjet/jj_transform.wav");
	precache_sound ("jessjet/jj_rotor_loop.wav");
	precache_sound ("jessjet/jj_fire.wav");
	precache_sound ("jessjet/jj_explode.wav");
	precache_sound ("jessjet/jj_bail.wav");
	precache_sound ("milky/song.ogg");
	precache_sound ("weapons/r_exp3.wav");
	precache_sound ("items/itembk2.wav");
	precache_sound ("bikes/spoke_ping.wav");
	precache_sound ("misc/null.wav");

	jj_fx_sparkle = particleeffectnum ("jj_fx_sparkle");
	jj_fx_magic = particleeffectnum ("jj_fx_magic");
	jj_fx_transform = particleeffectnum ("jj_fx_transform");
	jj_fx_rocket_trail = particleeffectnum ("jj_fx_rocket_trail");
	jj_fx_milk_boom = particleeffectnum ("jj_fx_milk_boom");
};

float(entity p) JJ_Active =
{
	if (!p || p == world)
		return FALSE;
	if (p.jj_onfoot || p.jj_trans_state > JJ_TRANS_NONE)
		return TRUE;
	if (p.jj_jet != world && !bm_wasfreed (p.jj_jet) && p.jj_jet.jj_pilot == p)
		return TRUE;
	return FALSE;
};

float(entity p) JJ_Hidden =
{
	return JJ_Active (p);
};

float(entity e) JJ_IsVehicle =
{
	if (e == world)
		return FALSE;
	return (e.classname == "misc_jess_jet");
};

void(entity p) JJ_HidePlayer =
{
	p.alpha = 0.01;
	p.effects = p.effects | EF_NODRAW;
	p.weaponmodel = "";
	if (!(p.flags & FL_NOTARGET))
	{
		p.flags = p.flags | FL_NOTARGET;
		p.jj_notarget = TRUE;
	}
};

void(entity p) JJ_UnhidePlayer =
{
	p.alpha = 0;
	p.effects = p.effects - (p.effects & EF_NODRAW);
	if (p.jj_notarget)
	{
		p.jj_notarget = FALSE;
		if (p.flags & FL_NOTARGET)
			p.flags = p.flags - FL_NOTARGET;
	}
};

void(entity p) JJ_ClearCamera =
{
	if (p.jj_cam != world)
	{
		if (!bm_wasfreed (p.jj_cam))
			remove (p.jj_cam);
		p.jj_cam = world;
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

void(entity p) JJ_EnsureCamera =
{
	local entity cam;

	if (p.ishuman != 1)
		return;
	p.view_ofs = '0 0 1';
	if (p.jj_cam == world || bm_wasfreed (p.jj_cam))
	{
		cam = spawn ();
		cam.classname = "jj_cam";
		cam.movetype = MOVETYPE_NONE;
		cam.solid = SOLID_NOT;
		cam.view_ofs = '0 0 0';
		cam.alpha = 0.01;
		cam.scale = 0.07;		// sent in 16ths: under 1/16 it arrives as 0, and being hurt then blanks the whole view (cam matrix 1/0)
		setmodel (cam, "progs/spike.mdl");
		setsize (cam, '0 0 0', '0 0 0');
		setorigin (cam, p.origin + '0 0 36');
		p.jj_cam = cam;
	}
	if (p.clientcamera != p.jj_cam)
	{
		p.clientcamera = p.jj_cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);
		WriteEntity (MSG_ONE, p.jj_cam);
	}
};

// ---------------------------------------------------------------- Child Sync & Jet Lifecycle

void(entity jet) JJ_RemoveChildren =
{
	if (jet.jj_fx_ent != world)
	{
		if (!bm_wasfreed (jet.jj_fx_ent))
			remove (jet.jj_fx_ent);
		jet.jj_fx_ent = world;
	}
	if (jet.jj_pod0 != world)
	{
		if (!bm_wasfreed (jet.jj_pod0))
			remove (jet.jj_pod0);
		jet.jj_pod0 = world;
	}
	if (jet.jj_pod1 != world)
	{
		if (!bm_wasfreed (jet.jj_pod1))
			remove (jet.jj_pod1);
		jet.jj_pod1 = world;
	}
	if (jet.jj_pod2 != world)
	{
		if (!bm_wasfreed (jet.jj_pod2))
			remove (jet.jj_pod2);
		jet.jj_pod2 = world;
	}
	if (jet.jj_pod3 != world)
	{
		if (!bm_wasfreed (jet.jj_pod3))
			remove (jet.jj_pod3);
		jet.jj_pod3 = world;
	}
};

entity(entity jet, string mdl, float is_fx) JJ_SpawnChild =
{
	local entity e;

	e = spawn ();
	e.classname = is_fx ? "jj_fx_child" : "jj_pod_child";
	e.owner = jet;
	e.movetype = MOVETYPE_NONE;
	e.solid = SOLID_NOT;
	e.alpha = 1;
	e.scale = JJ_SCALE;
	setmodel (e, mdl);
	setsize (e, '0 0 0', '0 0 0');
	setorigin (e, jet.origin);
	e.angles = jet.angles;
	return e;
};

void(entity jet, float f80) JJ_SyncChildren =
{
	local float jvar, k, sc;
	local entity pod;
	local vector ofs, pang;

	jvar = jet.jj_variant;
	f80 = bound (0, floor (f80), 79);
	jet.frame = f80;

	if (jet.jj_fx_ent == world || bm_wasfreed (jet.jj_fx_ent))
		jet.jj_fx_ent = JJ_SpawnChild (jet, JJ_FxModel (jvar), TRUE);
	setorigin (jet.jj_fx_ent, jet.origin);
	jet.jj_fx_ent.angles = jet.angles;
	jet.jj_fx_ent.scale = JJ_SCALE;
	jet.jj_fx_ent.frame = f80;

	if (jet.jj_pod0 == world || bm_wasfreed (jet.jj_pod0))
		jet.jj_pod0 = JJ_SpawnChild (jet, "progs/jess_jet.md3", FALSE);
	if (jet.jj_pod1 == world || bm_wasfreed (jet.jj_pod1))
		jet.jj_pod1 = JJ_SpawnChild (jet, "progs/jess_jet.md3", FALSE);
	if (jet.jj_pod2 == world || bm_wasfreed (jet.jj_pod2))
		jet.jj_pod2 = JJ_SpawnChild (jet, "progs/jess_jet.md3", FALSE);
	if (jet.jj_pod3 == world || bm_wasfreed (jet.jj_pod3))
		jet.jj_pod3 = JJ_SpawnChild (jet, "progs/jess_jet.md3", FALSE);

	k = 0;
	while (k < 4)
	{
		if (k == 0) pod = jet.jj_pod0;
		else if (k == 1) pod = jet.jj_pod1;
		else if (k == 2) pod = jet.jj_pod2;
		else pod = jet.jj_pod3;

		sc = JJ_PodScale (jvar, f80, k);
		if (sc <= 0.01)
		{
			pod.effects = pod.effects | EF_NODRAW;
			pod.scale = 0.01;
		}
		else
		{
			pod.effects = pod.effects - (pod.effects & EF_NODRAW);
			pod.scale = sc * JJ_SCALE;
			ofs = JJ_PodOffset (jvar, f80, k) * JJ_SCALE;
			pang = JJ_PodAngles (jvar, f80, k);
			setorigin (pod, JJ_LocalToWorld (jet, ofs));
			pod.angles = JJ_ComposeAngles (jet.angles, pang);
			pod.frame = JJ_PodFrame (jvar, f80, k);
		}
		k = k + 1;
	}
};

void(entity jet) JJ_UnlinkList =
{
	local entity prev, cur;

	prev = world;
	cur = jj_jet_head;
	while (cur != world)
	{
		if (cur == jet)
		{
			if (prev == world)
				jj_jet_head = cur.jj_list_next;
			else
				prev.jj_list_next = cur.jj_list_next;
			break;
		}
		prev = cur;
		cur = cur.jj_list_next;
	}
	jet.jj_list_next = world;
};

void(entity jet) JJ_StopAudio =
{
	sound (jet, CHAN_VOICE, "misc/null.wav", 1, ATTN_NORM);
	sound (jet, CHAN_BODY, "misc/null.wav", 1, ATTN_NORM);
	jet.jj_song_t = 0;
	jet.jj_rotor_snd_t = 0;
};

// ---------------------------------------------------------------- Milky Grenades (Dumbfire — No Heat-Seeking)

void(entity inf, entity atk, vector org, float dmg, float rad, entity jet, entity pilot) JJ_RadiusDamage =
{
	local entity head;
	local vector ho;
	local float pts, dist;

	BM_Radar_Ping (atk, org, BM_RPK_BLAST);
	head = findradius (org, rad);
	while (head != world)
	{
		if (head != jet && head != pilot && head.takedamage && head.bako_group == 0)
		{
			ho = head.origin + (head.mins + head.maxs) * 0.5;
			dist = vlen (org - ho);
			pts = dmg * (1.0 - 0.55 * bound (0, dist / max (1, rad), 1));
			if (pts > 0 && dist <= rad)
			{
				if (CanDamage (head, inf))
				{
					if (head.classname == "monster_shambler" || head.classname == "monster_hell_knight2")
						T_Damage (head, inf, atk, pts * 0.65);
					else
						T_Damage (head, inf, atk, pts);
				}
			}
		}
		head = head.chain;
	}
	BakoDestruct_RadiusSplash (org, rad, dmg, inf, atk, FALSE);
};

void() JJ_RocketExplode =
{
	local vector org;
	local entity atk, jet, pilot;

	if (self.classname != "jj_milky_rocket")
		return;
	if (other != world && (other == self.jj_rocket_jet || other == self.jj_shooter || other.owner == self.jj_rocket_jet))
		return;
	if (other != world && other.pc_kind > PC_KIND_NONE)
	{
		PC_HandlePair (self, other);
		return;
	}

	org = self.origin;
	self.solid = SOLID_NOT;
	self.takedamage = DAMAGE_NO;
	self.touch = SUB_Null;

	jet = self.jj_rocket_jet;
	pilot = self.jj_shooter;
	atk = (pilot != world && !bm_wasfreed (pilot)) ? pilot : ((jet != world && !bm_wasfreed (jet)) ? jet : self);

	milky_inflicting = TRUE;
	JJ_RadiusDamage (self, atk, org, JJ_ROCKET_DMG, JJ_ROCKET_RADIUS, jet, pilot);
	milky_inflicting = FALSE;

	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, org_x);
	WriteCoord (MSG_BROADCAST, org_y);
	WriteCoord (MSG_BROADCAST, org_z);

	if (jj_fx_milk_boom >= 0)
		pointparticles (jj_fx_milk_boom, org, '0 0 18', 1);
	pointsound (org, "jessjet/jj_explode.wav", 0.95, ATTN_NORM);
	pointsound (org, "weapons/r_exp3.wav", 0.85, ATTN_NORM);
	Milk_Splatter (org);

	remove (self);
};

void() JJ_RocketThink =
{
	if (time >= self.jj_born + 4.5)
	{
		remove (self);
		return;
	}
	if (self.jj_shooter != world && !bm_wasfreed (self.jj_shooter) && time >= self.jj_safe_t)
		self.owner = self.jj_shooter;

	// Dumbfire Milky Grenade: keep facing flight direction, no heat-seeking
	if (vlen (self.velocity) > 10)
	{
		self.milky_dir = normalize (self.velocity);
		self.angles = vectoangles (self.velocity);
	}
	self.nextthink = time + 0.08;
};

void(entity p, entity jet) JJ_FireRocket =
{
	local entity r, cam;
	local vector cam_org, launch_org, dir, aim_pt;
	local float cam_dist;

	makevectors (p.v_angle);
	cam = p.jj_cam;
	cam_org = (cam != world && !bm_wasfreed (cam)) ? cam.origin : (jet.origin + '0 0 58');

	launch_org = jet.origin + '0 0 36' + v_forward * 34;
	traceline (jet.origin + '0 0 36', launch_org, TRUE, jet);
	if (trace_fraction < 1.0)
		launch_org = trace_endpos - v_forward * 6;

	dir = v_forward;
	traceline (cam_org, cam_org + v_forward * 4096, FALSE, jet);
	aim_pt = trace_endpos;
	cam_dist = vlen (aim_pt - cam_org);
	if (cam_dist > 140 && vlen (aim_pt - launch_org) > 36)
		dir = normalize (aim_pt - launch_org);

	sound7 (jet, CHAN_WEAPON, "jessjet/jj_fire.wav", 0.95, ATTN_NORM, SNDSPD * (0.96 + random () * 0.08));

	r = spawn ();
	r.classname = "jj_milky_rocket";
	r.cansplash = TRUE;
	r.owner = jet;
	r.jj_shooter = p;
	r.jj_rocket_jet = jet;
	r.jj_born = time;
	r.jj_safe_t = time + 0.14;
	r.movetype = MOVETYPE_FLYMISSILE;
	r.solid = SOLID_BBOX;
	r.scale = 5.0;
	r.effects = EF_FULLBRIGHT;
	r.velocity = dir * JJ_ROCKET_SPEED;
	r.angles = vectoangles (dir);
	r.milky_owner = p;
	r.milky_dir = dir;
	r.milky_born = time - 1.0;
	r.customizeentityforclient = Milky_Customize;
	if (jj_fx_rocket_trail >= 0)
		r.traileffectnum = jj_fx_rocket_trail;
	r.touch = JJ_RocketExplode;
	r.think = JJ_RocketThink;
	r.nextthink = time + 0.08;

	setmodel (r, "progs/pinklady.md3");
	setsize (r, '-6 -6 -6', '6 6 6');
	setorigin (r, launch_org);
};

// ---------------------------------------------------------------- Cameras & Dismount / Wreck

void(entity p) JJ_UpdateOnFootCam =
{
	local vector pivot, cam_des;

	makevectors (p.v_angle);
	pivot = p.origin + '0 0 28';
	cam_des = pivot - v_forward * 136 + '0 0 20' * max (0, 1.0 - fabs (v_forward_z));
	traceline (pivot, cam_des, TRUE, p);
	if (trace_fraction < 1.0)
		cam_des = trace_endpos + normalize (pivot - trace_endpos) * 12;

	JJ_EnsureCamera (p);
	if (p.jj_cam != world)
	{
		setorigin (p.jj_cam, cam_des);
		p.jj_cam.angles = '0 0 0';
		p.jj_cam.angles_x = bound (-55, JJ_NormAng (p.v_angle_x), 85);
		p.jj_cam.angles_y = p.v_angle_y;
		p.jj_cam.angles_z = 0;
	}
};

void(entity p, entity jet) JJ_UpdateJetCam =
{
	local vector pivot, cam_des;
	local float dist, up_h;

	makevectors (p.v_angle);
	pivot = jet.origin + '0 0 54';
	if (p.jj_cam_mode == 1)
	{
		// 1st-person forward nose cam (matches John Bird K view toggle)
		cam_des = pivot + v_forward * 56 + '0 0 8';
		traceline (pivot, cam_des, TRUE, jet);
		cam_des = trace_endpos;
		if (trace_fraction < 1.0)
			cam_des = cam_des + trace_plane_normal * 8;
	}
	else
	{
		dist = 148 + min (44, vlen (jet.velocity) * 0.032);
		up_h = 34 + min (12, vlen (jet.velocity) * 0.009);
		cam_des = pivot - v_forward * dist + v_up * up_h;
		tracebox (pivot, '-6 -6 -6', '6 6 12', cam_des, TRUE, jet);
		if (trace_fraction < 1.0)
			cam_des = trace_endpos + normalize (pivot - trace_endpos) * 14;
		if (pointcontents (cam_des + '0 0 8') == CONTENT_SOLID)
			cam_des_z = cam_des_z - 16;
	}

	JJ_EnsureCamera (p);
	if (p.jj_cam != world)
	{
		setorigin (p.jj_cam, cam_des);
		p.jj_cam.angles = p.v_angle;
		p.jj_cam.angles_z = 0;
	}
};

vector(entity jet) JJ_FindExitPos =
{
	local vector fwd, rgt, cand;
	local float i;

	makevectors ('0 1 0' * jet.angles_y);
	fwd = v_forward;
	rgt = v_right;

	i = 0;
	while (i < 4)
	{
		if (i == 0) cand = jet.origin + rgt * 88 + '0 0 28';
		else if (i == 1) cand = jet.origin - rgt * 88 + '0 0 28';
		else if (i == 2) cand = jet.origin - fwd * 92 + '0 0 28';
		else cand = jet.origin + '0 0 96';
		tracebox (cand, VEC_HULL_MIN, VEC_HULL_MAX, cand, FALSE, jet);
		if (!trace_startsolid)
			return cand;
		i = i + 1;
	}
	return jet.origin + '0 0 84';
};

void(entity jet, entity p, float forced) JJ_LeaveJet =
{
	local vector exit_p;
	local float yaw_out;

	if (jet != world && !bm_wasfreed (jet))
	{
		if (jet.jj_pilot == p)
			jet.jj_pilot = world;
		jet.jj_lock_ent = world;
		jet.velocity = jet.velocity * 0.85;
		jet.movetype = MOVETYPE_TOSS;
		jet.flags = jet.flags - (jet.flags & FL_ONGROUND);
		JJ_StopAudio (jet);
	}

	if (p != world && !bm_wasfreed (p))
	{
		yaw_out = p.v_angle_y;
		p.jj_jet = world;
		p.jj_onfoot = FALSE;
		p.jj_trans_state = JJ_TRANS_NONE;
		p.jj_st_mode = 0;
		p.jj_st_variant = 0;
		p.jj_st_hp = 0;
		p.jj_st_speed = 0;
		p.jj_st_lock = 0;
		p.jj_st_reload = 0;
		p.jj_st_ammo = 0;
		p.jj_st_fuel = 0;
		p.jj_bail_safe_t = time + 2.5;
		p.skypad_safe_t = max (p.skypad_safe_t, time + 2.5);
		JJ_ClearCamera (p);
		JJ_UnhidePlayer (p);
		if (!forced && p.classname == "player" && p.health > 0)
		{
			if (jet != world && !bm_wasfreed (jet))
				exit_p = JJ_FindExitPos (jet);
			else
				exit_p = p.origin + '0 0 18';
			setorigin (p, exit_p);
			p.movetype = MOVETYPE_WALK;
			p.solid = SOLID_SLIDEBOX;
			p.takedamage = DAMAGE_AIM;
			if (jet != world && !bm_wasfreed (jet))
				p.velocity = jet.velocity * 0.35 + '0 0 260';
			else
				p.velocity = '0 0 260';
			p.angles = '0 0 0';
			p.angles_y = yaw_out;
			p.fixangle = TRUE;
			W_SetCurrentAmmo ();
			sound (p, CHAN_AUTO, "jessjet/jj_bail.wav", 0.95, ATTN_NORM);
		}
	}
};

string(float jvar) JJ_CrashQuip =
{
	if (jvar == 2)
		return "TEA-CUP SPILLED! CLEANUP ON AISLE 5!";
	if (jvar == 3)
		return "BEDFRAME CRASHED — NAP TIME!";
	return "PVC RIG DOWN! CALL A PLUMBER!";
};

void() JJ_JetThink;

void(entity jet, float forced) JJ_FinishWreck =
{
	local entity drv, atk;
	local vector org;

	if (!jet || bm_wasfreed (jet) || jet.jj_state == JJ_STATE_WRECK)
		return;

	jet.jj_state = JJ_STATE_WRECK;
	jet.jj_wreck_t = time;
	jet.takedamage = DAMAGE_NO;
	jet.solid = SOLID_NOT;
	JJ_StopAudio (jet);

	drv = jet.jj_pilot;
	atk = drv;
	if (drv != world)
	{
		JJ_LeaveJet (jet, drv, forced);
		if (!forced && !bm_wasfreed (drv) && drv.health > 0)
		{
			drv.velocity = '0 0 360';
			if (drv.ishuman == 1)
				centerprint (drv, JJ_CrashQuip (jet.jj_variant));
		}
	}

	org = jet.origin + '0 0 36';
	milky_inflicting = TRUE;
	JJ_RadiusDamage (jet, atk != world ? atk : jet, org, 100, 175, jet, drv);
	milky_inflicting = FALSE;

	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, org_x);
	WriteCoord (MSG_BROADCAST, org_y);
	WriteCoord (MSG_BROADCAST, org_z);
	if (jj_fx_milk_boom >= 0)
		pointparticles (jj_fx_milk_boom, org, '0 0 24', 1);
	pointsound (org, "jessjet/jj_explode.wav", 1.0, ATTN_NORM);
	pointsound (org, "weapons/r_exp3.wav", 0.9, ATTN_NORM);
	Milk_Splatter (org);

	jet.effects = jet.effects | EF_NODRAW;
	JJ_RemoveChildren (jet);
	jet.think = JJ_JetThink;
	jet.nextthink = time + 0.05;
};

void() JJ_JetThink =
{
	local float f80, sp_t, dt;

	if (self.jj_state == JJ_STATE_WRECK)
	{
		if (time >= self.jj_wreck_t + 0.4)
		{
			JJ_StopAudio (self);
			JJ_RemoveChildren (self);
			JJ_UnlinkList (self);
			remove (self);
			return;
		}
		self.nextthink = time + 0.05;
		return;
	}

	if (self.jj_state == JJ_STATE_SPIRAL)
	{
		dt = 0.04;
		sp_t = time - self.jj_wreck_t;
		// Comedic spinning tailspin before exploding!
		self.angles_y = JJ_NormYaw (self.angles_y + self.jj_spiral_dir * 540 * dt);
		self.angles_x = JJ_Approach (self.angles_x, 28, 95 * dt);
		self.angles_z = self.jj_spiral_dir * (24 + 14 * sin (time * 18));
		self.velocity_z = max (-420, self.velocity_z - 520 * dt);
		tracebox (self.origin, JJ_HULL_MIN, JJ_HULL_MAX, self.origin + self.velocity * dt, FALSE, self);
		if (!trace_allsolid && !trace_startsolid)
			setorigin (self, trace_endpos);
		f80 = 40 + JJ_ModelFrame (0, 40, 32);
		JJ_SyncChildren (self, f80);
		if (jj_fx_sparkle >= 0 && time >= self.jj_smoke_t)
		{
			self.jj_smoke_t = time + 0.09;
			pointparticles (jj_fx_sparkle, self.origin + '0 0 36', '0 0 60', 2);
		}
		if (time >= self.jj_rotor_snd_t)
		{
			sound7 (self, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.55, 0.70, SNDSPD * max (0.45, 0.85 - sp_t * 0.40));
			self.jj_rotor_snd_t = time + 0.28;
		}
		if (sp_t >= 0.85 || trace_fraction < 1.0)
		{
			JJ_FinishWreck (self, FALSE);
			return;
		}
		self.nextthink = time + dt;
		return;
	}

	if (self.jj_pilot != world && (bm_wasfreed (self.jj_pilot) || self.jj_pilot.jj_jet != self))
		self.jj_pilot = world;

	if (self.jj_pilot == world)
	{
		// Unmanned: fall with real gravity & momentum, settle onto floor, recharge fuel slowly on ground
		if (self.movetype != MOVETYPE_TOSS)
			self.movetype = MOVETYPE_TOSS;
		if (self.flags & FL_ONGROUND)
		{
			self.velocity_x = JJ_Approach (self.velocity_x, 0, 28);
			self.velocity_y = JJ_Approach (self.velocity_y, 0, 28);
			self.jj_fuel = min (JJ_MAX_FUEL, self.jj_fuel + JJ_FUEL_REGEN * 0.04);
		}
		else
		{
			self.velocity_x = self.velocity_x * 0.985;
			self.velocity_y = self.velocity_y * 0.985;
		}
		if (self.jj_ammo < JJ_MAX_AMMO && time >= self.jj_ammo_t)
		{
			self.jj_ammo = self.jj_ammo + 1;
			self.jj_ammo_t = time + JJ_AMMO_RECHARGE_TIME;
		}
		self.angles_x = JJ_Approach (self.angles_x, 0, 2);
		self.angles_z = JJ_Approach (self.angles_z, 0, 2);
		f80 = 40 + JJ_ModelFrame (0, 40, 24);
		JJ_SyncChildren (self, f80);
	}
	self.nextthink = time + 0.04;
};

void(entity jet, float forced) JJ_Wreck =
{
	local entity drv;

	if (!jet || bm_wasfreed (jet) || jet.jj_state == JJ_STATE_WRECK)
		return;
	if (forced || jet.jj_state == JJ_STATE_SPIRAL)
	{
		JJ_FinishWreck (jet, forced);
		return;
	}

	// Eject pilot safely on shootdown and send the contraption into a comedic 0.85s spiral crash!
	jet.jj_state = JJ_STATE_SPIRAL;
	jet.jj_wreck_t = time;
	jet.takedamage = DAMAGE_NO;
	jet.solid = SOLID_NOT;
	jet.jj_spiral_dir = (random () < 0.5) ? 1 : -1;
	jet.jj_rotor_snd_t = 0;

	drv = jet.jj_pilot;
	if (drv != world)
	{
		JJ_LeaveJet (jet, drv, FALSE);
		if (!bm_wasfreed (drv) && drv.health > 0)
		{
			drv.velocity = '0 0 360';
			if (drv.ishuman == 1)
				centerprint (drv, JJ_CrashQuip (jet.jj_variant));
		}
	}

	sound7 (jet, CHAN_VOICE, "jessjet/jj_bail.wav", 0.95, ATTN_NORM, SNDSPD * 0.72);
	jet.velocity_z = max (jet.velocity_z, 120);
	jet.think = JJ_JetThink;
	jet.nextthink = time + 0.04;
};

void(entity attacker, float damage) JJ_JetPain =
{
	if (self.health <= 0 || self.jj_state == JJ_STATE_WRECK)
		return;
	self.jj_last_inflictor = attacker;
	self.jj_last_inflictor_t = time;
};

void() JJ_JetDie =
{
	JJ_Wreck (self, FALSE);
};

entity(vector org, float yaw, float jvar, float start_frame, float is_temp) JJ_SpawnJetAt =
{
	local entity jet;

	JJ_Precache ();
	jet = spawn ();
	jet.classname = "misc_jess_jet";
	jet.netname = JJ_VariantName (jvar);
	jet.jj_variant = bound (1, floor (jvar), 3);
	jet.jj_state = JJ_STATE_IDLE;
	jet.jj_temp = is_temp;
	jet.solid = SOLID_BBOX;
	jet.movetype = MOVETYPE_NONE;
	jet.takedamage = DAMAGE_AIM;
	jet.health = autocvar_jj_hp;
	jet.max_health = autocvar_jj_hp;
	jet.jj_ammo = JJ_MAX_AMMO;
	jet.jj_fuel = JJ_MAX_FUEL;
	jet.scale = JJ_SCALE;
	// No dynamic glow on the vehicle — behaves like a real physical contraption
	setmodel (jet, JJ_RigModel (jet.jj_variant));
	setsize (jet, JJ_HULL_MIN, JJ_HULL_MAX);
	jet.angles = '0 0 0';
	jet.angles_y = JJ_NormYaw (yaw);

	tracebox (org + '0 0 8', JJ_HULL_MIN, JJ_HULL_MAX, org + '0 0 8', TRUE, jet);
	if (!trace_startsolid)
		setorigin (jet, org + '0 0 8');
	else
		setorigin (jet, org + '0 0 18');

	jet.jj_anim_t = time - (start_frame / 24.0);
	JJ_SyncChildren (jet, start_frame);

	jet.th_pain = JJ_JetPain;
	jet.th_die = JJ_JetDie;
	jet.think = JJ_JetThink;
	jet.nextthink = time + 0.04;

	jet.jj_list_next = jj_jet_head;
	jj_jet_head = jet;
	return jet;
};

void(entity p, entity jet) JJ_MountJet =
{
	local entity oldself;

	if (!p || bm_wasfreed (p) || p.health <= 0 || jet == world || bm_wasfreed (jet))
		return;
	if (jet.jj_state != JJ_STATE_IDLE || (jet.jj_pilot != world && jet.jj_pilot != p))
		return;
	if (p.veh_van != world || p.veh_ride != world || p.mmt_tank != world || p.jb_vehicle != world
		|| p.fv_vehicle != world || p.rr_vehicle != world || p.wd_dozer != world || p.wd_onfoot
		|| FD_Flying (p) || EricCannon_Active (p))
		return;

	KY_CamDetach (p);
	DK_ResetPlayer (p);
	GJ_ResetPlayer (p);
	RH_ResetPlayer (p);
	p.mm_pending = FALSE;

	if (p.para_on)
		Para_Reset (p);
	if (p.jp_on)
	{
		oldself = self;
		self = p;
		Jetpack_Off ();
		self = oldself;
	}

	jet.jj_pilot = p;
	p.jj_jet = jet;
	p.jj_btn_lock = TRUE;
	p.jj_jump_lock = TRUE;
	p.jj_prev_yaw = p.v_angle_y;
	p.jj_prev_pitch = p.v_angle_x;
	jet.jj_carve_spd = 0;
	jet.movetype = MOVETYPE_NONE;
	p.movetype = MOVETYPE_NONE;
	p.solid = SOLID_NOT;
	p.velocity = '0 0 0';
	JJ_HidePlayer (p);
	setorigin (p, jet.origin + '0 0 42');
	p.v_angle_z = 0;
	p.punchangle = '0 0 0';

	// Start "Milky Milky" theme & continuous motor hum immediately (jj_rotor_loop.wav is 0.80s)
	sound7 (jet, CHAN_VOICE, "milky/song.ogg", 0.42, 0.85, SNDSPD);
	jet.jj_song_t = time + 105.0;
	sound7 (jet, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.52, 0.70, SNDSPD * 0.95);
	jet.jj_rotor_snd_t = time + 0.74;
	jet.jj_drip_t = time + 1.5;

	JJ_UpdateJetCam (p, jet);
	if (!p.jj_hint_shown)
	{
		p.jj_hint_shown = TRUE;
		centerprint (p, strcat (JJ_VariantName (jet.jj_variant), "!\nWASD+Mouse: Fly | SPACE: Climb | C: Down | SHIFT: Boost | R: Flip | K: Cam | H/P: Exit"));
	}
};

// ---------------------------------------------------------------- Swept Flight Collision & SkyPad

float(vector bmin, vector bmax, entity pad) JJ_OverlapPad =
{
	if (bmin_x > pad.absmax_x || bmax_x < pad.absmin_x)
		return FALSE;
	if (bmin_y > pad.absmax_y || bmax_y < pad.absmin_y)
		return FALSE;
	if (bmin_z > pad.absmax_z || bmax_z < pad.absmin_z)
		return FALSE;
	return TRUE;
};

void(entity jet) JJ_CheckSkyPads =
{
	local entity e;
	local vector bmin, bmax;

	if (!skypad_present || jet.health <= 0 || jet.jj_state != JJ_STATE_IDLE)
		return;
	if (time < jet.skypad_cool_t || time < jet.jj_pad_scan_t)
		return;
	jet.jj_pad_scan_t = time + 0.05;

	bmin = jet.origin + JJ_HULL_MIN - '4 4 8';
	bmax = jet.origin + JJ_HULL_MAX + '4 4 4';
	e = skypad_head;
	while (e != world)
	{
		if (JJ_OverlapPad (bmin, bmax, e))
		{
			SkyPad_LaunchJessJet (e, jet);
			jet.jj_skypad_until = time + 1.25;
			return;
		}
		e = e.skypad_next;
	}
};

void(entity jet, float dt) JJ_SlideMove =
{
	local vector start, dest, rem, n1;
	local float vn;

	if (vlen (jet.velocity) < 0.5)
		return;

	start = jet.origin;
	dest = start + jet.velocity * dt;
	if (pointcontents (dest + '0 0 72') == CONTENT_SKY)
	{
		dest_z = min (dest_z, start_z);
		if (jet.velocity_z > 0)
			jet.velocity_z = 0;
	}

	tracebox (start, JJ_HULL_MIN, JJ_HULL_MAX, dest, FALSE, jet);
	if (trace_allsolid || trace_startsolid)
	{
		tracebox (start + '0 0 10', JJ_HULL_MIN, JJ_HULL_MAX, start + '0 0 10', TRUE, jet);
		if (!trace_startsolid)
			setorigin (jet, start + '0 0 10');
		return;
	}
	setorigin (jet, trace_endpos);
	if (trace_fraction >= 1.0)
		return;

	if (trace_ent != world)
	{
		if (trace_ent.pc_kind > PC_KIND_NONE)
			PC_HandlePair (jet, trace_ent);
		else if (trace_ent.takedamage && trace_ent.health > 0 && trace_ent != jet.jj_pilot && time >= jet.jj_ram_cd)
		{
			local float rspd;
			local vector push;
			rspd = vlen (jet.velocity);
			if (rspd >= 220 || jet.velocity_z <= -120)
			{
				jet.jj_ram_cd = time + 0.75;
				push = (rspd > 10) ? normalize (jet.velocity) : '0 0 1';
				push_z = max (0.45, push_z);
				push = normalize (push);
				if (trace_ent.movetype == MOVETYPE_WALK || trace_ent.movetype == MOVETYPE_STEP || trace_ent.movetype == MOVETYPE_TOSS)
				{
					trace_ent.flags = trace_ent.flags - (trace_ent.flags & FL_ONGROUND);
					trace_ent.velocity = trace_ent.velocity + push * 760 + '0 0 340';
				}
				milky_inflicting = TRUE;
				T_Damage (trace_ent, jet, (jet.jj_pilot != world) ? jet.jj_pilot : jet, 35);
				milky_inflicting = FALSE;
				sound7 (jet, CHAN_AUTO, "bikes/spoke_ping.wav", 0.8, ATTN_NORM, SNDSPD);
			}
		}
	}

	n1 = trace_plane_normal;
	if (n1_z > 0.7 && jet.velocity_z <= 0)
		jet.jj_skypad_until = 0;
	vn = jet.velocity * n1;
	if (vn < 0)
	{
		// Physical bump rebound (Bedframe Jet has extra mattress-spring bounce!)
		if (vn < -160 && time >= jet.jj_bump_t)
		{
			jet.jj_bump_t = time + 0.35;
			sound7 (jet, CHAN_AUTO, "bikes/spoke_ping.wav", 0.55, ATTN_NORM, SNDSPD * ((jet.jj_variant == 3) ? 0.68 : 0.52));
		}
		if (jet.jj_variant == 3 && vn < -120)
			jet.velocity = jet.velocity - n1 * (vn * 1.38);
		else
			jet.velocity = jet.velocity - n1 * (vn * 1.12);
	}

	rem = jet.velocity * (dt * (1.0 - trace_fraction));
	if (vlen (rem) > 0.25)
	{
		tracebox (jet.origin, JJ_HULL_MIN, JJ_HULL_MAX, jet.origin + rem, FALSE, jet);
		if (!trace_allsolid && !trace_startsolid)
		{
			setorigin (jet, trace_endpos);
			if (trace_fraction < 1.0)
			{
				vn = jet.velocity * trace_plane_normal;
				if (vn < 0)
					jet.velocity = jet.velocity - trace_plane_normal * vn;
			}
		}
	}
};

// ---------------------------------------------------------------- Phase 1 & 2: Power-Up, On-Foot, Transform

void(entity p) JJ_RemoveOnFootVisuals =
{
	if (p != world && !bm_wasfreed (p))
	{
		sound (p, CHAN_BODY, "misc/null.wav", 1, ATTN_NORM);
		p.jj_motor_snd_t = 0;
	}
	if (p.jj_aura != world)
	{
		if (!bm_wasfreed (p.jj_aura))
			remove (p.jj_aura);
		p.jj_aura = world;
	}
	if (p.jj_vis != world)
	{
		if (!bm_wasfreed (p.jj_vis))
			remove (p.jj_vis);
		p.jj_vis = world;
	}
};

void(entity p) JJ_EnterOnFoot =
{
	local entity vis, oldself;

	if (!p || p.ishuman != 1 || p.health <= 0 || JJ_Active (p))
		return;
	if (WD_Active (p) || EricCannon_Active (p) || MMTank_Driving (p) || p.veh_van != world || p.veh_ride != world
		|| p.jb_vehicle != world || p.rr_vehicle != world || FlyVeh_Flying (p) || FD_Flying (p))
		return;

	KY_CamDetach (p);
	DK_ResetPlayer (p);
	GJ_ResetPlayer (p);
	RH_ResetPlayer (p);
	p.mm_pending = FALSE;

	if (p.para_on)
		Para_Reset (p);
	if (p.jp_on)
	{
		oldself = self;
		self = p;
		Jetpack_Off ();
		self = oldself;
	}

	p.jj_onfoot = TRUE;
	p.jj_trans_state = JJ_TRANS_NONE;
	p.jj_btn_lock = TRUE;
	p.jj_jump_lock = TRUE;
	p.health = max (p.health, 120);
	p.armorvalue = max (p.armorvalue, 50);
	if (p.armortype < 0.6)
		p.armortype = 0.6;
	p.jj_vis_yaw = p.v_angle_y;

	JJ_HidePlayer (p);
	vis = spawn ();
	vis.classname = "jj_vis";
	vis.owner = p;
	vis.movetype = MOVETYPE_NONE;
	vis.solid = SOLID_NOT;
	setmodel (vis, "progs/jess_jet.md3");
	setsize (vis, '0 0 0', '0 0 0');
	setorigin (vis, p.origin - '0 0 24');
	vis.angles = '0 0 0';
	vis.angles_y = p.v_angle_y;
	p.jj_vis = vis;

	// Start continuous motor humming sound immediately while occupying the vehicle
	sound7 (p, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.44, 0.85, SNDSPD * 0.78);
	p.jj_motor_snd_t = time + 0.90;

	JJ_UpdateOnFootCam (p);
	sound (p, CHAN_AUTO, "jessjet/jj_pickup.wav", 1.0, 0.45);
	centerprint (p, "YOU ARE JESS! Click FIRE (M1): Deploy Copter | H: Exit Jess!");
};

void(entity p) JJ_StartTransform =
{
	local float jvar;

	if (!p || bm_wasfreed (p) || p.health <= 0 || p.jj_trans_state > JJ_TRANS_NONE)
		return;

	jvar = 1 + floor (random () * 3);
	jvar = bound (1, jvar, 3);

	p.jj_trans_state = JJ_TRANS_CHARGE;
	p.jj_trans_start = time;
	p.jj_trans_variant = jvar;
	p.jj_btn_lock = TRUE;
	p.movetype = MOVETYPE_NONE;
	p.solid = SOLID_NOT;
	p.velocity = '0 0 0';
	p.jj_vis_yaw = p.v_angle_y;

	// No glowing light or magic aura — Jess smoothly raises her arms before deploying
	sound7 (p, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.50, 0.80, SNDSPD * 1.05);
	p.jj_motor_snd_t = time + 0.68;
	sound (p, CHAN_AUTO, "jessjet/jj_magic_charge.wav", 0.85, 0.45);
	centerprint (p, strcat ("DEPLOYING: ", JJ_VariantName (jvar), "!"));
};

void() JJ_PowerupTouch =
{
	if (self.jj_respawn_at > 0)
		return;
	if (other.classname != "player" || other.ishuman != 1 || other.health <= 0 || other.deadflag)
		return;
	if (JJ_Active (other) || WD_Active (other) || MMTank_Driving (other) || other.veh_van != world
		|| other.veh_ride != world || other.jb_vehicle != world || other.rr_vehicle != world
		|| EricCannon_Active (other) || FD_Flying (other) || FlyVeh_Flying (other))
		return;

	JJ_EnterOnFoot (other);
	if (self.jj_temp)
	{
		if (self.jj_aura != world && !bm_wasfreed (self.jj_aura))
			remove (self.jj_aura);
		remove (self);
		return;
	}
	self.jj_respawn_at = time + autocvar_jj_respawn;
	self.solid = SOLID_NOT;
	self.effects = self.effects | EF_NODRAW;
	if (self.jj_aura != world && !bm_wasfreed (self.jj_aura))
		self.jj_aura.effects = self.jj_aura.effects | EF_NODRAW;
	self.nextthink = time + 0.5;
};

// 61,000 polygons, worked out again every screen frame while it moves (up to 4 ms on a slow PC, even as a speck down the
// street): only players close by are sent the animated one
float() JJ_PowerupCustomize =
{
	if (self.jj_mi_stat > 0)
	{
		if (vlen (((other.clientcamera != world) ? other.clientcamera.origin : other.origin) - self.origin) < 300)
			self.modelindex = self.jj_mi_full;
		else
			self.modelindex = self.jj_mi_stat;
	}
	return TRUE;
};

void() JJ_PowerupThink =
{
	local entity p, near_p, old_other;
	local float best_d, d, tyaw;

	if (self.jj_respawn_at > 0)
	{
		if (time < self.jj_respawn_at)
		{
			self.nextthink = time + 0.5;
			return;
		}
		self.jj_respawn_at = 0;
		self.solid = SOLID_TRIGGER;
		self.effects = self.effects - (self.effects & EF_NODRAW);
		if (self.jj_aura != world && !bm_wasfreed (self.jj_aura))
		{
			self.jj_aura.effects = self.jj_aura.effects - (self.jj_aura.effects & EF_NODRAW);
			setorigin (self.jj_aura, self.jj_home_org);
		}
		setorigin (self, self.jj_home_org);
		self.angles_y = self.jj_home_yaw;
		sound (self, CHAN_AUTO, "items/itembk2.wav", 0.9, ATTN_NORM);
	}

	self.frame = JJ_ModelFrame (0, 32, 16);
	near_p = world;
	best_d = 680;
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
		self.angles_y = JJ_NormYaw (self.angles_y + bound (-12, JJ_NormAng (tyaw - self.angles_y), 12));
		if (best_d < 56 && !JJ_Active (near_p))
		{
			old_other = other;
			other = near_p;
			JJ_PowerupTouch ();
			other = old_other;
			if (bm_wasfreed (self))
				return;
		}
	}

	if (self.jj_aura != world && !bm_wasfreed (self.jj_aura))
		setorigin (self.jj_aura, self.origin);

	if (jj_fx_sparkle >= 0 && time >= self.jj_fx_t)
	{
		self.jj_fx_t = time + 0.16;
		if (Veh_HumanNear (self, 900))		// every burst is also a light
			pointparticles (jj_fx_sparkle, self.origin + '0 0 36', '0 0 28', 1);
	}
	self.nextthink = time + 0.08;
};

entity(vector org, float yaw, float is_temp) JJ_SpawnPowerupAt =
{
	local entity w, au;

	JJ_Precache ();
	w = spawn ();
	w.classname = "misc_jess_powerup";
	w.netname = "Jess Power-Up";
	w.jj_temp = is_temp;
	w.solid = SOLID_TRIGGER;
	w.movetype = MOVETYPE_TOSS;
	w.scale = 1.0;
	if (Veh_HasStatic ())
	{
		setmodel (w, "progs/st_jess_jet.md3");
		w.jj_mi_stat = w.modelindex;
	}
	setmodel (w, "progs/jess_jet.md3");
	w.jj_mi_full = w.modelindex;
	w.customizeentityforclient = JJ_PowerupCustomize;
	setsize (w, '-28 -28 0', '28 28 72');
	w.angles = '0 0 0';
	w.angles_y = JJ_NormYaw (yaw);
	setorigin (w, org + '0 0 8');
	droptofloor ();
	w.jj_home_org = w.origin;
	w.jj_home_yaw = w.angles_y;

	au = spawn ();
	au.classname = "jj_aura";
	au.owner = w;
	au.solid = SOLID_NOT;
	au.movetype = MOVETYPE_NOCLIP;
	au.scale = 0.75;
	au.alpha = 0.55;
	au.effects = EF_FULLBRIGHT | EF_ADDITIVE;
	au.avelocity = '0 135 0';
	setmodel (au, "progs/jj_aura.md3");
	setsize (au, '0 0 0', '0 0 0');
	setorigin (au, w.origin);
	w.jj_aura = au;

	w.frame = 0;
	w.touch = JJ_PowerupTouch;
	w.think = JJ_PowerupThink;
	w.nextthink = time + 0.15;
	return w;
};

void() misc_jess_powerup =
{
	JJ_SpawnPowerupAt (self.origin, self.angles_y, FALSE);
	remove (self);
};

void() misc_jess_jet =
{
	local float jvar;

	JJ_Precache ();
	jvar = (self.jj_variant >= 1 && self.jj_variant <= 3) ? self.jj_variant : (1 + floor (random () * 3));
	JJ_SpawnJetAt (self.origin, self.angles_y, bound (1, jvar, 3), 40, FALSE);
	remove (self);
};

// ---------------------------------------------------------------- Player Frame Loop

float() JJ_Frame =
{
	local entity jet;
	local float dt, hspd, u, z_lev, f80, fwd_in, side_in, climb_in, pitch_mod, wob_x, wob_z, dmg_frac, fwd_v, side_v;
	local float dyaw, dpitch, carve_gain, spd_tgt, boost_on, on_ground, spin_t;
	local vector hv, wish, target_vel, jet_pos;

	if (self.classname != "player")
		return FALSE;

	// State 2: Smooth Arms-Up -> Deployment animation sequence (no glow)
	if (self.jj_trans_state > JJ_TRANS_NONE)
	{
		if (self.health <= 0 || self.deadflag)
		{
			JJ_Reset (self);
			return FALSE;
		}
		self.impulse = 0;
		self.disableclientprediction = 1;
		self.velocity = '0 0 0';
		self.punchangle = '0 0 0';
		JJ_HidePlayer (self);

		self.jj_st_mode = 2;
		self.jj_st_variant = self.jj_trans_variant;
		self.jj_st_hp = floor (self.health);
		self.jj_st_speed = 0;
		self.jj_st_lock = 0;
		self.jj_st_reload = 100;

		if (self.jj_trans_state == JJ_TRANS_CHARGE)
		{
			u = bound (0, (time - self.jj_trans_start) / JJ_TRANS_CHARGE_DUR, 1);
			z_lev = 12.0 * (u * u * (3.0 - 2.0 * u));
			if (self.jj_vis != world && !bm_wasfreed (self.jj_vis))
			{
				setorigin (self.jj_vis, (self.origin - '0 0 24') + '0 0 1' * z_lev);
				self.jj_vis.angles = '0 0 0';
				self.jj_vis.angles_y = self.jj_vis_yaw;
				// Smoothly play ArmsUp0..ArmsUp15 (frames 32..47) as Jess lifts her arms
				self.jj_vis.frame = bound (32, floor (32 + u * 16), 47);
			}
			JJ_UpdateOnFootCam (self);

			if (u >= 1.0)
			{
				JJ_RemoveOnFootVisuals (self);
				jet_pos = self.origin - '0 0 24';
				jet = JJ_SpawnJetAt (jet_pos, self.jj_vis_yaw, self.jj_trans_variant, 0, TRUE);
				jet.jj_pilot = self;
				self.jj_jet = jet;
				self.jj_trans_state = JJ_TRANS_SPLIT;
				self.jj_trans_start = time;
				sound (jet, CHAN_AUTO, "jessjet/jj_transform.wav", 1.0, 0.35);
				sound7 (jet, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.50, 0.70, SNDSPD * 0.92);
				jet.jj_rotor_snd_t = time + 0.75;
				if (jj_fx_transform >= 0)
					pointparticles (jj_fx_transform, jet.origin + '0 0 36', '0 0 48', 1);
			}
			return TRUE;
		}

		// JJ_TRANS_SPLIT: step deployment frames 0..39
		jet = self.jj_jet;
		if (jet == world || bm_wasfreed (jet))
		{
			JJ_Reset (self);
			return FALSE;
		}
		u = bound (0, (time - self.jj_trans_start) / JJ_TRANS_SPLIT_DUR, 1);
		f80 = bound (0, floor (u * 40), 39);
		JJ_SyncChildren (jet, f80);
		setorigin (self, jet.origin + '0 0 42');
		if (time >= jet.jj_rotor_snd_t)
		{
			sound7 (jet, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.50, 0.70, SNDSPD * (0.90 + 0.12 * u));
			jet.jj_rotor_snd_t = time + 0.72;
		}
		JJ_UpdateJetCam (self, jet);

		if (u >= 1.0)
		{
			self.jj_trans_state = JJ_TRANS_NONE;
			self.jj_onfoot = FALSE;
			jet.jj_anim_t = time - (40.0 / 24.0);
			JJ_MountJet (self, jet);
		}
		return TRUE;
	}

	// State 1: Occupied Ground Vehicle Mode (smooth vehicle inertia, banking, continuous motor hum, no glow)
	if (self.jj_onfoot)
	{
		if (self.health <= 0 || self.deadflag)
		{
			JJ_Reset (self);
			return FALSE;
		}
		if (!self.button2)
			self.jj_jump_lock = FALSE;
		if (self.impulse == 86 || self.impulse == 98)
		{
			self.impulse = 0;
			JJ_Reset (self);
			self.velocity = self.velocity * 0.5 + '0 0 180';
			self.skypad_safe_t = max (self.skypad_safe_t, time + 2.0);
			W_SetCurrentAmmo ();
			sound (self, CHAN_AUTO, "jessjet/jj_bail.wav", 0.85, ATTN_NORM);
			centerprint (self, "");
			return TRUE;
		}
		self.impulse = 0;
		if (!self.button0)
			self.jj_btn_lock = FALSE;
		if (self.button0 && !self.jj_btn_lock)
		{
			self.jj_btn_lock = TRUE;
			JJ_StartTransform (self);
			return TRUE;
		}

		dt = bound (0.001, frametime, 0.05);
		self.disableclientprediction = 1;
		JJ_HidePlayer (self);

		// Vehicle-like horizontal inertia: smooth acceleration and coasting deceleration
		fwd_in = bound (-1, self.movement_x / 160, 1);
		side_in = bound (-1, self.movement_y / 160, 1);
		makevectors ('0 1 0' * self.v_angle_y);
		wish = v_forward * fwd_in + v_right * side_in;
		wish_z = 0;
		if (vlen (wish) > 1.0)
			wish = normalize (wish);
		hv = self.velocity;
		hv_z = 0;
		if (vlen (wish) > 0.05)
		{
			target_vel = wish * JJ_ONFOOT_SPEED;
			if (self.flags & FL_ONGROUND)
			{
				hv_x = JJ_Approach (hv_x, target_vel_x, 1550 * dt);
				hv_y = JJ_Approach (hv_y, target_vel_y, 1550 * dt);
			}
			else
			{
				hv_x = JJ_Approach (hv_x, target_vel_x, 850 * dt);
				hv_y = JJ_Approach (hv_y, target_vel_y, 850 * dt);
			}
		}
		else if (self.flags & FL_ONGROUND)
		{
			// Natural vehicle coasting friction
			hv_x = JJ_Approach (hv_x, 0, 950 * dt);
			hv_y = JJ_Approach (hv_y, 0, 950 * dt);
		}
		self.velocity_x = hv_x;
		self.velocity_y = hv_y;

		hspd = vlen (hv);
		// Continuous motor humming sound scaled to vehicle speed (0.80s wav -> 0.72/pitch = seamless)
		if (time >= self.jj_motor_snd_t)
		{
			pitch_mod = 0.74 + 0.34 * bound (0, hspd / JJ_ONFOOT_SPEED, 1);
			sound7 (self, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.44 + 0.10 * bound (0, hspd / JJ_ONFOOT_SPEED, 1), 0.85, SNDSPD * pitch_mod);
			self.jj_motor_snd_t = time + (0.72 / pitch_mod);
		}

		if (self.jj_vis != world && !bm_wasfreed (self.jj_vis))
		{
			setorigin (self.jj_vis, self.origin - '0 0 24');
			self.jj_vis_yaw = JJ_NormYaw (self.jj_vis_yaw + bound (-320 * dt, JJ_NormAng (self.v_angle_y - self.jj_vis_yaw), 320 * dt));
			self.jj_vis.angles_y = self.jj_vis_yaw;
			self.jj_vis.angles_x = JJ_Approach (self.jj_vis.angles_x, -fwd_in * 7.5, 42 * dt);
			self.jj_vis.angles_z = JJ_Approach (self.jj_vis.angles_z, side_in * 11.0, 52 * dt);
			if (hspd > 55)
				self.jj_vis.frame = JJ_ModelFrame (48, 32, 24);
			else
				self.jj_vis.frame = JJ_ModelFrame (0, 32, 20);
		}

		JJ_UpdateOnFootCam (self);
		self.jj_st_mode = 1;
		self.jj_st_variant = 0;
		self.jj_st_hp = floor (self.health);
		self.jj_st_speed = floor (hspd);
		self.jj_st_lock = 0;
		self.jj_st_reload = 100;
		return TRUE;
	}

	// State 3: Flying the Jess Milky Helicopter (vehicle inertia, continuous hum, no heat-seeking, no glow)
	jet = self.jj_jet;
	if (jet == world || bm_wasfreed (jet) || jet.jj_pilot != self || jet.jj_state != JJ_STATE_IDLE)
	{
		if (self.jj_jet != world)
			JJ_Reset (self);
		return FALSE;
	}

	if (self.health <= 0 || self.deadflag)
	{
		JJ_LeaveJet (jet, self, TRUE);
		return FALSE;
	}

	if (self.impulse == 86 || self.impulse == 98)
	{
		self.impulse = 0;
		JJ_LeaveJet (jet, self, FALSE);
		return TRUE;
	}
	if (self.impulse == 41 && time >= jet.jj_spin_cd)
	{
		self.impulse = 0;
		jet.jj_spin_end = time + 0.65;
		jet.jj_spin_cd = time + 1.0;
		sound7 (jet, CHAN_AUTO, "jessjet/jj_transform.wav", 0.65, ATTN_NORM, SNDSPD * 1.25);
		if (jj_fx_sparkle >= 0)
			pointparticles (jj_fx_sparkle, jet.origin + '0 0 42', '0 0 85', 4);
	}
	if (self.impulse == 87)
	{
		self.impulse = 0;
		self.jj_cam_mode = 1 - self.jj_cam_mode;
	}
	self.impulse = 0;

	dt = bound (0.001, frametime, 0.05);
	self.disableclientprediction = 1;
	JJ_HidePlayer (self);
	self.velocity = '0 0 0';
	self.punchangle = '0 0 0';
	self.v_angle_z = 0;
	self.flags = self.flags - (self.flags & FL_ONGROUND);

	if (jet.cy_trapped_by != world)
	{
		if (bm_wasfreed (jet.cy_trapped_by) || jet.cy_trapped_by.classname != "player"
			|| jet.cy_trapped_by.health <= 0 || jet.cy_trapped_by.cy_hold_targ != jet || time >= jet.cy_trapped_end)
		{
			Cyrax_ReleaseTargetEntity (jet);
		}
		else
		{
			self.impulse = 0;
			self.button0 = 0;
			self.button2 = 0;
			self.button4 = 0;
			jet.velocity = '0 0 0';
			setorigin (self, jet.origin + '0 0 20');
			JJ_UpdateJetCam (self, jet);
			self.jj_st_mode = 3;
			self.jj_st_variant = jet.jj_variant;
			self.jj_st_hp = max (0, floor (jet.health));
			self.jj_st_speed = 0;
			self.jj_st_lock = 0;
			self.jj_st_ammo = jet.jj_ammo;
			self.jj_st_fuel = bound (0, floor (100 * jet.jj_fuel / JJ_MAX_FUEL), 100);
			return TRUE;
		}
	}

	if (!self.button0)
		self.jj_btn_lock = FALSE;

	// Flight mechanics matching John Bird: WASD + Mouse 3D flight + mouse carve speed, SPACE climb, C/M2 dive, SHIFT boost
	fwd_in = bound (-1, self.movement_x / 160, 1);
	side_in = bound (-1, self.movement_y / 160, 1);
	climb_in = 0;
	if (self.button2)
		climb_in = climb_in + 1;
	if (self.button3 || self.button5 || self.movement_z < -40)
		climb_in = climb_in - 1;
	boost_on = (self.button4 > 0 && jet.jj_fuel > 0);

	// Recharge fuel when resting on floor; drain while airborne/boosting
	on_ground = FALSE;
	traceline (jet.origin + '0 0 8', jet.origin - '0 0 18', TRUE, jet);
	if (trace_fraction < 1.0 && !trace_startsolid && climb_in <= 0 && fabs (jet.velocity_z) < 40)
		on_ground = TRUE;
	if (on_ground)
		jet.jj_fuel = min (JJ_MAX_FUEL, jet.jj_fuel + JJ_FUEL_REGEN * dt);
	else
		jet.jj_fuel = max (0, jet.jj_fuel - dt * (boost_on ? 1.45 : 1.0));

	if (jet.jj_fuel <= 0 && time >= jet.jj_fuel_empty_t)
	{
		jet.jj_fuel_empty_t = time + 2.0;
		if (self.ishuman == 1)
			centerprint (self, "LOW FUEL! TOUCH DOWN TO RECHARGE OR PRESS H/P TO EXIT!");
	}

	// Mouse carving speed boost (matching John Bird's airy mouse-carve feel)
	dyaw = fabs (JJ_NormAng (self.v_angle_y - self.jj_prev_yaw));
	dpitch = fabs (JJ_NormAng (self.v_angle_x - self.jj_prev_pitch));
	self.jj_prev_yaw = self.v_angle_y;
	self.jj_prev_pitch = self.v_angle_x;
	carve_gain = (dyaw * 2.8 + dpitch * 2.0) * (vlen (jet.velocity) > 120 ? 1.0 : 0.35);
	jet.jj_carve_spd = bound (0, jet.jj_carve_spd + carve_gain - 240 * dt, JJ_SPEED_CARVE_MAX);

	makevectors (self.v_angle);
	wish = v_forward * fwd_in + v_right * (side_in * (JJ_SPEED_STRAFE / JJ_MAX_HSPEED));
	if (boost_on && vlen (wish) < 0.05)
		wish = v_forward;
	if (vlen (wish) > 1.0)
		wish = normalize (wish);

	if (time < jet.jj_skypad_until)
	{
		jet.velocity_z = jet.velocity_z - 800 * dt;
		jet.velocity_x = jet.velocity_x + wish_x * 900 * dt;
		jet.velocity_y = jet.velocity_y + wish_y * 900 * dt;
	}
	else if (jet.jj_fuel <= 0)
	{
		target_vel = wish * (JJ_MAX_HSPEED * 0.50);
		jet.velocity_x = JJ_Approach (jet.velocity_x, target_vel_x, 1200 * dt);
		jet.velocity_y = JJ_Approach (jet.velocity_y, target_vel_y, 1200 * dt);
		jet.velocity_z = JJ_Approach (jet.velocity_z, -180, 620 * dt);
	}
	else
	{
		spd_tgt = (boost_on ? JJ_SPEED_SWOOP : JJ_MAX_HSPEED) + jet.jj_carve_spd;
		target_vel = wish * spd_tgt;
		if (climb_in != 0)
			target_vel_z = target_vel_z + climb_in * JJ_MAX_VSPEED;
		else if (vlen (wish) < 0.05 && !on_ground)
			target_vel_z = sin (time * 2.8) * 14;
		else
			target_vel_z = bound (-1150, target_vel_z, 1150);

		jet.velocity_x = JJ_Approach (jet.velocity_x, target_vel_x, (vlen (wish) > 0.05 ? 2400 : 1400) * dt);
		jet.velocity_y = JJ_Approach (jet.velocity_y, target_vel_y, (vlen (wish) > 0.05 ? 2400 : 1400) * dt);
		jet.velocity_z = JJ_Approach (jet.velocity_z, target_vel_z, 2100 * dt);
	}

	JJ_CheckSkyPads (jet);
	JJ_SlideMove (jet, dt);
	setorigin (self, jet.origin + '0 0 42');

	// Velocity-based vehicle pitch/roll + Crazy Flip stunt + damage wobble
	makevectors ('0 1 0' * jet.angles_y);
	fwd_v = bound (-1, (jet.velocity * v_forward) / JJ_MAX_HSPEED, 1);
	side_v = bound (-1, (jet.velocity * v_right) / JJ_MAX_HSPEED, 1);
	wob_x = 0;
	wob_z = 0;
	dmg_frac = 0;
	if (time < jet.jj_spin_end)
	{
		spin_t = 1.0 - bound (0, (jet.jj_spin_end - time) / 0.65, 1);
		wob_z = wob_z + sin (spin_t * 360 * 0.017453) * 35 + spin_t * 360;
	}
	Veh_DamageFX (jet, Veh_HealthFrac (jet), FALSE, jet.origin + '0 0 76', jet.velocity, 2);
	if (jet.health <= JJ_LOW_HP)
	{
		dmg_frac = 1.0 - bound (0, jet.health / max (1, JJ_LOW_HP), 1);
		wob_x = sin (time * 13.5) * (5.0 + 9.0 * dmg_frac);
		wob_z = wob_z + cos (time * 16.0) * (7.0 + 11.0 * dmg_frac);
		if (jj_fx_sparkle >= 0 && time >= jet.jj_smoke_t)
		{
			jet.jj_smoke_t = time + (0.20 - 0.10 * dmg_frac);
			pointparticles (jj_fx_sparkle, jet.origin + '0 0 44', '0 0 48', 1);
		}
	}

	jet.angles_y = JJ_NormYaw (jet.angles_y + bound (-320 * dt, JJ_NormAng (self.v_angle_y - jet.angles_y), 320 * dt));
	jet.angles_x = JJ_Approach (jet.angles_x, -fwd_v * 16.0 + wob_x, 78 * dt);
	if (time < jet.jj_spin_end)
		jet.angles_z = JJ_NormAng (wob_z);
	else
		jet.angles_z = JJ_Approach (jet.angles_z, side_v * 16.0 + wob_z, 78 * dt);

	// Loop frames 40..79 @ 24 fps seamlessly
	f80 = floor ((time - jet.jj_anim_t) * 24.0);
	f80 = 40 + (f80 - 40 * floor (f80 / 40));
	JJ_SyncChildren (jet, f80);

	// Looping Milky song & continuous gapless motor hum (pitch-shifted by thrust & damage sputter)
	if (time >= jet.jj_song_t)
	{
		sound7 (jet, CHAN_VOICE, "milky/song.ogg", 0.42, 0.85, SNDSPD);
		jet.jj_song_t = time + 105.0;
	}
	if (time >= jet.jj_rotor_snd_t)
	{
		hspd = vlen (jet.velocity);
		pitch_mod = 0.90 + 0.24 * bound (0, hspd / JJ_MAX_HSPEED, 1) + ((climb_in > 0) ? 0.10 : 0);
		if (jet.jj_variant == 1)
			pitch_mod = pitch_mod + 0.08;	// PVC drone fan buzz
		if (dmg_frac > 0)
			pitch_mod = max (0.58, pitch_mod - 0.22 * dmg_frac - 0.10 * random ());
		sound7 (jet, CHAN_BODY, "jessjet/jj_rotor_loop.wav", 0.52, 0.70, SNDSPD * pitch_mod);
		jet.jj_rotor_snd_t = time + (0.72 / pitch_mod);
	}

	// Comedic low-altitude milk-drip puddle beneath the helicopter
	if (time >= jet.jj_drip_t && milk_count < MILK_MAX)
	{
		jet.jj_drip_t = time + 1.45;
		traceline (jet.origin + '0 0 12', jet.origin - '0 0 220', TRUE, jet);
		if (trace_fraction < 1.0 && trace_plane_normal_z > 0.65)
			Milk_Splat (trace_endpos, trace_plane_normal, 0.95 + random () * 0.45);
	}

	JJ_UpdateJetCam (self, jet);

	// Recharge limited Milky Rocket rack slowly (10-shot rack like John Bird)
	if (jet.jj_ammo < JJ_MAX_AMMO && time >= jet.jj_ammo_t)
	{
		jet.jj_ammo = jet.jj_ammo + 1;
		jet.jj_ammo_t = time + JJ_AMMO_RECHARGE_TIME;
	}

	// M1 dumbfire Milky Grenades (limited ammo rack)
	if (self.button0 && !self.jj_btn_lock && time >= jet.jj_fire_t && jet.jj_ammo >= 1)
	{
		jet.jj_ammo = jet.jj_ammo - 1;
		jet.jj_fire_t = time + JJ_REFIRE;
		jet.jj_ammo_t = max (jet.jj_ammo_t, jet.jj_fire_t + JJ_AMMO_RECHARGE_DELAY);
		JJ_FireRocket (self, jet);
	}

	self.jj_st_mode = 3;
	self.jj_st_variant = jet.jj_variant;
	self.jj_st_hp = max (0, floor (jet.health));
	self.jj_st_speed = floor (vlen (jet.velocity));
	self.jj_st_lock = 0;
	self.jj_st_ammo = jet.jj_ammo;
	self.jj_st_fuel = bound (0, floor (100 * jet.jj_fuel / JJ_MAX_FUEL), 100);
	if (jet.jj_ammo <= 0)
		self.jj_st_reload = 0;
	else if (time >= jet.jj_fire_t)
		self.jj_st_reload = 100;
	else
		self.jj_st_reload = bound (0, floor (100 * (1.0 - (jet.jj_fire_t - time) / JJ_REFIRE)), 99);
	return TRUE;
};

// ---------------------------------------------------------------- Map Spawn, Impulses & Cleanup

void() JJ_MapSpawnScan =
{
	local entity spot, best;

	if (jj_spawn_scanned)
		return;
	jj_spawn_scanned = TRUE;

	if (mapname == "bakersfielddowntown" || mapname == "bakersfielddowntown_lite")
	{
		// Distinct open street corners from Will Dozer / MMTank / RocketRider
		JJ_SpawnPowerupAt ('-5620 2100 16', 180, FALSE);
		JJ_SpawnPowerupAt ('-8240 -340 16', 90, FALSE);
		return;
	}

	best = world;
	spot = find (world, classname, "item_artifact_invulnerability");
	if (spot == world)
		spot = find (world, classname, "item_armorInv");
	if (spot == world)
		spot = find (world, classname, "item_health");
	if (spot == world)
		spot = find (world, classname, "info_player_deathmatch");

	while (spot != world)
	{
		tracebox (spot.origin + '0 0 16', '-48 -48 0', '48 48 84', spot.origin + '0 0 16', TRUE, world);
		if (!trace_startsolid)
		{
			best = spot;
			break;
		}
		spot = find (spot, classname, spot.classname);
	}
	if (best == world)
		best = find (world, classname, "info_player_deathmatch");
	if (best != world)
		JJ_SpawnPowerupAt (best.origin + '36 0 12', best.angles_y, FALSE);
};

void() JJ_MapInit =
{
	JJ_Precache ();
	jj_spawn_scanned = FALSE;
	jj_jet_head = world;
};

void() JJ_StartFrame =
{
	if (!jj_spawn_scanned && time > 0.7)
		JJ_MapSpawnScan ();
};

entity(entity p) JJ_NearFreeJet =
{
	local entity j, best;
	local float bd, dist;

	best = world;
	bd = 185;
	j = jj_jet_head;
	while (j != world && !bm_wasfreed (j))
	{
		if (j.jj_state == JJ_STATE_IDLE && j.jj_pilot == world)
		{
			dist = vlen (j.origin + '0 0 36' - p.origin);
			if (dist < bd)
			{
				bd = dist;
				best = j;
			}
		}
		j = j.jj_list_next;
	}
	return best;
};

void() JJ_NearPrompt =
{
	local entity j;

	if (self.ishuman != 1 || self.health <= 0 || JJ_Active (self) || self.classname != "player")
		return;
	if (time < self.jj_prompt_t)
		return;

	j = JJ_NearFreeJet (self);
	if (j == world)
	{
		self.jj_prompt_ent = world;
		return;
	}
	if (self.jj_prompt_ent == j)
		return;
	self.jj_prompt_ent = j;
	self.jj_prompt_t = time + 4.0;
	centerprint (self, strcat ("Press H to fly ", JJ_VariantName (j.jj_variant)));
};

float() JJ_TryEnterKey =
{
	local entity j;

	if (self.health <= 0)
		return FALSE;
	if (self.jj_trans_state > JJ_TRANS_NONE)
		return TRUE;
	if (self.jj_onfoot)
	{
		JJ_StartTransform (self);
		return TRUE;
	}
	if (self.jj_jet != world && !bm_wasfreed (self.jj_jet) && self.jj_jet.jj_pilot == self)
	{
		JJ_LeaveJet (self.jj_jet, self, FALSE);
		return TRUE;
	}
	j = JJ_NearFreeJet (self);
	if (j != world)
	{
		if (self.veh_van != world || self.veh_ride != world || self.mmt_tank != world || self.jb_vehicle != world
			|| self.fv_vehicle != world || self.rr_vehicle != world || self.wd_dozer != world || self.wd_onfoot
			|| self.para_on || FD_Flying (self) || EricCannon_Active (self))
			return FALSE;
		JJ_MountJet (self, j);
		return (self.jj_jet == j);
	}
	return FALSE;
};

void() JJ_Impulse =
{
	local vector org;
	local float jvar;
	local entity j;

	JJ_NearPrompt ();
	if (self.impulse == 87 && self.jj_jet != world)
	{
		self.impulse = 0;
		self.jj_cam_mode = 1 - self.jj_cam_mode;
		return;
	}
	if (self.impulse != 184 && self.impulse != 185)
		return;
	if (!autocvar_sv_cheats)
		return;

	if (self.impulse == 184)
	{
		self.impulse = 0;
		makevectors ('0 1 0' * self.v_angle_y);
		traceline (self.origin, self.origin + v_forward * 120, TRUE, self);
		if (trace_fraction < 1.0)
			org = trace_endpos - v_forward * 28 + '0 0 8';
		else
			org = self.origin + v_forward * 110 + '0 0 8';
		JJ_SpawnPowerupAt (org, self.v_angle_y + 180, TRUE);
		sprint (self, "Spawned Jess Power-Up ahead!\n");
		return;
	}
	if (self.impulse == 185)
	{
		self.impulse = 0;
		if (self.health <= 0 || self.veh_van != world || self.veh_ride != world || self.mmt_tank != world
			|| self.jb_vehicle != world || self.fv_vehicle != world || self.rr_vehicle != world
			|| self.wd_dozer != world || self.wd_onfoot || self.para_on || FD_Flying (self) || EricCannon_Active (self))
			return;
		if (self.jj_jet != world && !bm_wasfreed (self.jj_jet))
		{
			jvar = self.jj_jet.jj_variant + 1;
			if (jvar > 3)
				jvar = 1;
			JJ_LeaveJet (self.jj_jet, self, FALSE);
		}
		else
			jvar = bound (1, 1 + floor (random () * 3), 3);

		JJ_Reset (self);
		j = JJ_SpawnJetAt (self.origin - '0 0 16', self.v_angle_y, jvar, 40, TRUE);
		JJ_MountJet (self, j);
		return;
	}
};

void(entity p) JJ_Reset =
{
	local entity j;

	if (!p || p == world)
		return;
	j = p.jj_jet;
	if (j != world && !bm_wasfreed (j) && j.jj_pilot == p)
		JJ_LeaveJet (j, p, TRUE);
	JJ_RemoveOnFootVisuals (p);
	p.jj_onfoot = FALSE;
	p.jj_trans_state = JJ_TRANS_NONE;
	p.jj_jet = world;
	p.jj_btn_lock = FALSE;
	p.jj_st_mode = 0;
	p.jj_st_variant = 0;
	p.jj_st_hp = 0;
	p.jj_st_speed = 0;
	p.jj_st_lock = 0;
	p.jj_st_reload = 0;
	p.jj_st_ammo = 0;
	p.jj_st_fuel = 0;
	JJ_ClearCamera (p);
	JJ_UnhidePlayer (p);
	if (p.health > 0 && !p.deadflag && !p.bm_obs && p.classname == "player" && p.movetype == MOVETYPE_NONE)
	{
		p.movetype = MOVETYPE_WALK;
		p.solid = SOLID_SLIDEBOX;
		p.takedamage = DAMAGE_AIM;
	}
};

void() JJ_ClientGone =
{
	JJ_Reset (self);
};
