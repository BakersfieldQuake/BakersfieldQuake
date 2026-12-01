#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
==============================================================================
PARKOUR MODE ("PARKOUR! PARKOUR!" - Pure Office Slapstick + Spider Climbing)

Toggle with ALT (impulse 110). Automatically switches to 3rd-person view
(chase_active 1), holsters weapons, lets you sprint/flip/vault/flop faster
with a chaining momentum combo, and automatically lets you walk/crawl on ANY
wall, building, car, or ceiling — and jump off anytime!

Uses 12 custom animations on progs/player_id1.mdl (build_player_parkour.py)
and 10 clipped Office "PARKOUR!" shouts in zz_parkour.pk3 (sound/parkour/).
==============================================================================
*/

vector(vector a, vector b) Parkour_Cross =
{
	local vector v;
	v_x = a_y * b_z - a_z * b_y;
	v_y = a_z * b_x - a_x * b_z;
	v_z = a_x * b_y - a_y * b_x;
	return v;
};

float pk_precached;

void() Parkour_Precache =
{
	if (pk_precached)
		return;
	pk_precached = TRUE;

	precache_sound ("sound/parkour/parkour1.wav");
	precache_sound ("sound/parkour/parkour2.wav");
	precache_sound ("sound/parkour/parkour3.wav");
	precache_sound ("sound/parkour/parkour4.wav");
	precache_sound ("sound/parkour/parkour5.wav");
	precache_sound ("sound/parkour/parkour6.wav");
	precache_sound ("sound/parkour/parkour7.wav");
	precache_sound ("sound/parkour/parkour8.wav");
	precache_sound ("sound/parkour/parkour9.wav");
	precache_sound ("sound/parkour/parkour_box.wav");
};

void(entity p, float is_hardcore, float is_box) Parkour_Shout =
{
	local float r;
	local string snd;

	if (time < p.pk_sound_t)
		return;
	p.pk_sound_t = time + 0.52;

	if (is_box)
	{
		snd = "sound/parkour/parkour_box.wav";
	}
	else if (is_hardcore || p.pk_combo >= 4)
	{
		r = floor (random () * 3);
		if (r == 0)
			snd = "sound/parkour/parkour4.wav";
		else if (r == 1)
			snd = "sound/parkour/parkour8.wav";
		else
			snd = "sound/parkour/parkour9.wav";
	}
	else
	{
		r = floor (random () * 6);
		if (r == 0)
			snd = "sound/parkour/parkour1.wav";
		else if (r == 1)
			snd = "sound/parkour/parkour2.wav";
		else if (r == 2)
			snd = "sound/parkour/parkour3.wav";
		else if (r == 3)
			snd = "sound/parkour/parkour5.wav";
		else if (r == 4)
			snd = "sound/parkour/parkour6.wav";
		else
			snd = "sound/parkour/parkour7.wav";
	}
	sound7 (p, CHAN_VOICE, snd, 1.0, ATTN_NORM, 96 + random () * 10);
};

float(entity p) Parkour_SpeedMult =
{
	local float c;
	c = p.pk_combo;
	if (c > 12)
		c = 12;
	return 1.18 + c * 0.07;
};

void(entity p, float amt) Parkour_AddCombo =
{
	p.pk_combo = p.pk_combo + amt;
	if (p.pk_combo > 99)
		p.pk_combo = 99;
	p.pk_combo_t = time + 4.0;
};

void(entity p) Parkour_ClearVis =
{
	if (p.pk_vis != world)
	{
		if (!bm_wasfreed (p.pk_vis) && p.pk_vis.owner == p)
			remove (p.pk_vis);
		p.pk_vis = world;
	}
	p.effects = p.effects - (p.effects & EF_NODRAW);
	p.alpha = 1;
};

void(entity p) Parkour_ClearCam =
{
	if (p.pk_cam != world)
	{
		if (!bm_wasfreed (p.pk_cam) && p.pk_cam.owner == p)
			remove (p.pk_cam);
		p.pk_cam = world;
	}
	if (p.ishuman == 1 && !p.bm_obs && p.clientcamera != p)
	{
		p.clientcamera = p;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);		// svc_setview
		WriteEntity (MSG_ONE, p);
	}
};

void(entity p) Parkour_UpdateCamera =
{
	local entity cam;
	local vector view_ang, pivot, pos, n;

	if (p.ishuman != 1 || p.bm_obs)
		return;

	cam = p.pk_cam;
	if (cam == world || bm_wasfreed (cam) || cam.owner != p)
	{
		cam = spawn ();
		cam.classname = "parkour_cam";
		cam.owner = p;
		cam.movetype = MOVETYPE_NONE;
		cam.solid = SOLID_NOT;
		cam.alpha = 0.01;
		cam.scale = 0.01;
		setmodel (cam, "progs/spike.mdl");
		setsize (cam, '0 0 0', '0 0 0');
		p.pk_cam = cam;
		p.clientcamera = cam;
		msg_entity = p;
		WriteByte (MSG_ONE, 5);		// svc_setview
		WriteEntity (MSG_ONE, cam);
	}

	view_ang = p.v_angle;
	makevectors (view_ang);
	n = (p.pk_wall > 0 && vlen (p.pk_wall_n) > 0.1) ? p.pk_wall_n : '0 0 1';
	pivot = p.origin + n * 16 + '0 0 10';
	pos = pivot - v_forward * 116 + v_up * 24;
	traceline (pivot, pos, TRUE, p);
	pos = trace_endpos;
	if (trace_fraction < 1)
		pos = pos + trace_plane_normal * 8;
	setorigin (cam, pos);
	cam.angles = view_ang;
};

void(entity p) Parkour_Reset =
{
	local float was_on;

	was_on = p.pk_on;
	Parkour_ClearVis (p);
	Parkour_ClearCam (p);
	p.pk_on = 0;
	p.pk_combo = 0;
	p.pk_combo_t = 0;
	p.pk_trick = 0;
	p.pk_wall = 0;
	p.pk_wall_n = '0 0 1';
	p.pk_air_jumped = 0;
	p.pk_peak_fall_z = 0;
	p.pk_st_on = 0;
	p.pk_st_combo = 0;
	p.pk_st_speed = 0;
	p.pk_st_trick = 0;

	if (was_on)
	{
		if (p.movetype == MOVETYPE_FLY)
			p.movetype = MOVETYPE_WALK;
		p.gravity = 1;
		if (p.health > 0 && !p.deadflag)
		{
			local entity oself;
			oself = self;
			self = p;
			W_SetCurrentAmmo ();
			self = oself;
		}
	}
};

float(entity p) Parkour_BlockedByOtherMode =
{
	if (p.deadflag || p.health <= 0 || p.bm_obs)
		return TRUE;
	if (p.veh_van != world || p.veh_ride != world || p.mmt_tank != world || p.para_on || p.jp_on)
		return TRUE;
	if (p.jb_vehicle != world || p.rr_vehicle != world || EricCannon_Active (p) || FD_Flying (p))
		return TRUE;
	if (p.cy_trapped_by != world)
		return TRUE;
	return FALSE;
};

void(entity p, float trick_id) Parkour_StartTrick =
{
	local float s, e;

	if (p.model != "progs/player_id1.mdl")
		return;

	if (trick_id == PK_TRICK_COUCH_FLOP)
	{
		s = PD_PK_COUCH_FLOP_START;
		e = PD_PK_COUCH_FLOP_END;
	}
	else if (trick_id == PK_TRICK_SOMERSAULT)
	{
		s = PD_PK_SOMERSAULT_START;
		e = PD_PK_SOMERSAULT_END;
	}
	else if (trick_id == PK_TRICK_CAR_THUMBSUP)
	{
		s = PD_PK_CAR_THUMBSUP_START;
		e = PD_PK_CAR_THUMBSUP_END;
	}
	else if (trick_id == PK_TRICK_LEAPFROG)
	{
		s = PD_PK_LEAPFROG_START;
		e = PD_PK_LEAPFROG_END;
	}
	else if (trick_id == PK_TRICK_GAINER_360)
	{
		s = PD_PK_GAINER_360_START;
		e = PD_PK_GAINER_360_END;
	}
	else if (trick_id == PK_TRICK_BOX_CRASH)
	{
		s = PD_PK_BOX_CRASH_START;
		e = PD_PK_BOX_CRASH_END;
	}
	else if (trick_id == PK_TRICK_SPEED_PLANK)
	{
		s = PD_PK_SPEED_PLANK_START;
		e = PD_PK_SPEED_PLANK_END;
	}
	else if (trick_id == PK_TRICK_JAZZ_STICK)
	{
		s = PD_PK_JAZZ_STICK_START;
		e = PD_PK_JAZZ_STICK_END;
	}
	else if (trick_id == PK_TRICK_PIGGYBACK)
	{
		s = PD_PK_PIGGYBACK_FAIL_START;
		e = PD_PK_PIGGYBACK_FAIL_END;
	}
	else if (trick_id == PK_TRICK_CARTWHEEL)
	{
		s = PD_PK_CARTWHEEL_FAIL_START;
		e = PD_PK_CARTWHEEL_FAIL_END;
	}
	else if (trick_id == PK_TRICK_BREAKDANCE)
	{
		s = PD_PK_BREAKDANCE_FREEZE_START;
		e = PD_PK_BREAKDANCE_FREEZE_END;
	}
	else if (trick_id == PK_TRICK_DESK_SCRAMBLE)
	{
		s = PD_PK_DESK_SCRAMBLE_START;
		e = PD_PK_DESK_SCRAMBLE_END;
	}
	else if (trick_id == PK_TRICK_MOONWALK)
	{
		s = PD_PK_MOONWALK_SLIDE_START;
		e = PD_PK_MOONWALK_SLIDE_END;
	}
	else
	{
		trick_id = PK_TRICK_BANANA_SLIP;
		s = PD_PK_BANANA_SLIP_START;
		e = PD_PK_BANANA_SLIP_END;
	}

	p.pk_trick = trick_id;
	p.pk_trick_t = time;
	p.pk_trick_start_f = s;
	p.pk_trick_end_f = e;
	makevectors ('0 1 0' * p.v_angle_y);
	p.pk_trick_dir = v_forward;
	p.frame = s;
};

void(entity p, float want_wall) Parkour_AttachSurface =
{
	p.pk_wall = want_wall;
	p.pk_trick = 0;
	p.pk_air_jumped = 0;
	p.pk_peak_fall_z = 0;
	p.movetype = MOVETYPE_FLY;
	p.gravity = 0;
	p.flags = p.flags - (p.flags & FL_ONGROUND);
	if (want_wall == 1)
	{
		p.pk_trick_dir = normalize ('0 0 1' - p.pk_wall_n * p.pk_wall_n_z);
		p.velocity = '0 0 200' - p.pk_wall_n * 35;
	}
	p.effects = p.effects | EF_NODRAW;
	p.alpha = 0.01;
	// Alternate casual upright wall-walk / ceiling-stroll with frantic spider crawl (SHIFT swaps anytime)
	p.pk_wall_style = (random () < 0.65) ? 0 : 1;
	Parkour_AddCombo (p, 1);
	Parkour_Shout (p, FALSE, FALSE);
};

void(entity p, float kick_vel) Parkour_DetachSurface =
{
	local vector n;

	n = p.pk_wall_n;
	if (vlen (n) < 0.1)
		n = '0 0 1';
	p.pk_wall = 0;
	p.pk_detach_until = time + 0.24;
	p.movetype = MOVETYPE_WALK;
	p.gravity = 1;
	Parkour_ClearVis (p);

	if (kick_vel > 0)
	{
		makevectors (p.v_angle);
		if (n_z < -0.5)
			p.velocity = n * 280 + v_forward * (280 * Parkour_SpeedMult (p));
		else
			p.velocity = n * 240 + v_forward * (260 * Parkour_SpeedMult (p)) + '0 0 330';
		Parkour_AddCombo (p, 1);
		if (random () < 0.5)
			Parkour_StartTrick (p, PK_TRICK_GAINER_360);
		else
			Parkour_StartTrick (p, PK_TRICK_SOMERSAULT);
		Parkour_Shout (p, (p.pk_combo >= 3), FALSE);
		sound7 (p, CHAN_BODY, "player/plyrjmp8.wav", 1, ATTN_NORM, p.PLR_SNDSPD);
	}
};

void() Parkour_Impulse =
{
	if (self.impulse != PK_IMPULSE)
		return;
	self.impulse = 0;

	if (Parkour_BlockedByOtherMode (self))
		return;

	if (self.pk_on)
	{
		Parkour_Reset (self);
		if (self.ishuman == 1)
			centerprint (self, "Parkour Mode OFF");
		return;
	}

	self.pk_on = 1;
	self.pk_combo = 1;
	self.pk_combo_t = time + 4.0;
	self.pk_wall = 0;
	self.pk_trick = 0;
	self.pk_air_jumped = 0;
	self.pk_last_b0 = self.button0;
	self.pk_last_b2 = self.button2;
	self.pk_last_b4 = self.button4;
	self.pk_last_crouch = (self.movement_z < -50);
	self.weaponmodel = "";
	self.v_weapon_position_helper = 0;

	if (self.ishuman == 1)
	{
		centerprint (self, "PARKOUR MODE! Walk into walls/roofs to crawl!\nM1=Tricks  SPACE=Jump/Flip  CTRL=Roll  SHIFT=Gainer  ALT=Exit");
		Parkour_UpdateCamera (self);
	}
	Parkour_StartTrick (self, PK_TRICK_CAR_THUMBSUP);
	Parkour_Shout (self, FALSE, FALSE);
};

// Launches a slapstick trick + forward/up burst
void(entity p, float trick_id, float fwd_spd, float up_spd) Parkour_LaunchTrick =
{
	local float mult;
	local vector dir;

	mult = Parkour_SpeedMult (p);
	makevectors ('0 1 0' * p.v_angle_y);
	dir = v_forward;
	p.velocity_x = dir_x * fwd_spd * mult;
	p.velocity_y = dir_y * fwd_spd * mult;
	if (up_spd > 0)
	{
		p.flags = p.flags - (p.flags & FL_ONGROUND);
		p.velocity_z = up_spd;
	}
	Parkour_StartTrick (p, trick_id);
	Parkour_AddCombo (p, 1);
	Parkour_Shout (p, (trick_id == PK_TRICK_GAINER_360 || p.pk_combo >= 4), (trick_id == PK_TRICK_BOX_CRASH));
	sound7 (p, CHAN_BODY, "player/plyrjmp8.wav", 0.85, ATTN_NORM, 108);
};

void() Parkour_Jump =
{
	if (!self.pk_on)
		return;
	if (self.pk_wall > 0)
	{
		self.button2 = 0;
		self.flags = self.flags - (self.flags & FL_JUMPRELEASED);
		Parkour_DetachSurface (self, 1);
		return;
	}
	if (!(self.flags & FL_ONGROUND))
	{
		// Mid-air Parkour double-jump anytime!
		if (!self.pk_air_jumped && (self.flags & FL_JUMPRELEASED))
		{
			local float ar, atid;
			self.pk_air_jumped = 1;
			self.flags = self.flags - (self.flags & FL_JUMPRELEASED);
			self.button2 = 0;
			ar = floor (random () * 4);
			if (ar == 0) atid = PK_TRICK_GAINER_360;
			else if (ar == 1) atid = PK_TRICK_LEAPFROG;
			else if (ar == 2) atid = PK_TRICK_CARTWHEEL;
			else atid = PK_TRICK_BREAKDANCE;
			Parkour_LaunchTrick (self, atid, 350, 320);
		}
		return;
	}
	if (!(self.flags & FL_JUMPRELEASED))
		return;

	self.flags = self.flags - (self.flags & FL_JUMPRELEASED);
	self.flags = self.flags - FL_ONGROUND;
	self.button2 = 0;
	self.pk_air_jumped = 0;

	local float r;
	r = floor (random () * 5);
	if (r == 0)
		Parkour_LaunchTrick (self, PK_TRICK_LEAPFROG, 360, 320);
	else if (r == 1)
		Parkour_LaunchTrick (self, PK_TRICK_CAR_THUMBSUP, 340, 300);
	else if (r == 2)
		Parkour_LaunchTrick (self, PK_TRICK_SPEED_PLANK, 380, 310);
	else if (r == 3)
		Parkour_LaunchTrick (self, PK_TRICK_PIGGYBACK, 370, 310);
	else
		Parkour_LaunchTrick (self, PK_TRICK_DESK_SCRAMBLE, 360, 310);
};

// Probe nearby walls, low obstacles, or ceilings when walking/jumping in Parkour Mode
void(entity p, vector wish_dir) Parkour_ProbeAttach =
{
	local vector probe_dir, hi_start, hi_end, n;
	local float spd_fwd;

	if (time < p.pk_detach_until)
		return;

	// 1. Overhead ceiling probe if rising or jumping near a ceiling
	if (!(p.flags & FL_ONGROUND) && p.velocity_z > -40)
	{
		tracebox (p.origin, VEC_HULL_MIN, VEC_HULL_MAX, p.origin + '0 0 18', FALSE, p);
		if (trace_fraction < 1 && trace_plane_normal_z < -0.6)
		{
			p.pk_wall_n = trace_plane_normal;
			Parkour_AttachSurface (p, 2);
			return;
		}
	}

	// 2. Horizontal wall / object probe along wish direction (or look forward)
	probe_dir = wish_dir;
	if (vlen (probe_dir) < 0.1)
	{
		spd_fwd = vlen ('1 0 0' * p.velocity_x + '0 1 0' * p.velocity_y);
		if (spd_fwd < 40)
			return;
		probe_dir = normalize ('1 0 0' * p.velocity_x + '0 1 0' * p.velocity_y);
	}

	tracebox (p.origin, '-16 -16 -14', '16 16 26', p.origin + probe_dir * 20, FALSE, p);
	if (trace_fraction < 1 && trace_plane_normal_z > -0.4 && trace_plane_normal_z < 0.55)
	{
		n = trace_plane_normal;
		// Pressing into the surface?
		if ((probe_dir * n) < -0.25)
		{
			// Check if it's a low waist-high obstacle (desk, car hood, crate) we can auto-vault!
			if ((p.flags & FL_ONGROUND) && time >= p.pk_vault_cd)
			{
				hi_start = p.origin + '0 0 44';
				hi_end = hi_start + probe_dir * 32;
				tracebox (hi_start, '-14 -14 -8', '14 14 20', hi_end, FALSE, p);
				if (trace_fraction == 1)
				{
					local float vr, vtid;
					p.pk_vault_cd = time + 0.45;
					vr = floor (random () * 4);
					if (vr == 0) vtid = PK_TRICK_SPEED_PLANK;
					else if (vr == 1) vtid = PK_TRICK_LEAPFROG;
					else if (vr == 2) vtid = PK_TRICK_DESK_SCRAMBLE;
					else vtid = PK_TRICK_PIGGYBACK;
					Parkour_LaunchTrick (p, vtid, 400, 290);
					return;
				}
			}

			// Tall wall, building, pillar, or mid-air obstacle: attach & crawl on it!
			p.pk_wall_n = n;
			Parkour_AttachSurface (p, 1);
		}
	}
};

// Drive movement while attached to a wall (pk_wall == 1) or ceiling (pk_wall == 2)
void(entity p) Parkour_SurfaceMove =
{
	local vector n, s_up, s_right, fwd_t, wish, probe_end, surf_n;
	local float spd, fwd_in, str_in;

	n = p.pk_wall_n;
	if (vlen (n) < 0.1)
	{
		Parkour_DetachSurface (p, 0);
		return;
	}

	// Keep stuck to the surface and follow curves/corners
	probe_end = p.origin - n * 28;
	tracebox (p.origin, VEC_HULL_MIN, VEC_HULL_MAX, probe_end, FALSE, p);
	if (trace_fraction < 1)
	{
		surf_n = trace_plane_normal;
		if (surf_n_z > 0.72)
		{
			// Reached normal walkable ground at bottom of wall
			Parkour_DetachSurface (p, 0);
			return;
		}
		p.pk_wall_n = surf_n;
		n = surf_n;
		if (n_z < -0.6)
			p.pk_wall = 2;
		else
			p.pk_wall = 1;
	}
	else
	{
		// Walked past the top edge of a building -> auto-mantle onto the roof!
		if (p.pk_wall == 1 && p.velocity_z > 10)
		{
			p.pk_wall = 0;
			p.pk_detach_until = time + 0.25;
			p.movetype = MOVETYPE_WALK;
			p.gravity = 1;
			Parkour_ClearVis (p);
			p.velocity = -n * 250 + '0 0 280';
			Parkour_StartTrick (p, PK_TRICK_CAR_THUMBSUP);
			Parkour_AddCombo (p, 1);
			Parkour_Shout (p, FALSE, FALSE);
			return;
		}
		Parkour_DetachSurface (p, 0);
		return;
	}

	// Check if walking up a wall hits an overhead ceiling -> wrap smoothly onto ceiling!
	if (p.pk_wall == 1 && p.velocity_z > 20)
	{
		tracebox (p.origin, VEC_HULL_MIN, VEC_HULL_MAX, p.origin + '0 0 12', FALSE, p);
		if (trace_fraction < 1 && trace_plane_normal_z < -0.6)
		{
			p.pk_wall = 2;
			p.pk_wall_n = trace_plane_normal;
			n = trace_plane_normal;
			Parkour_AddCombo (p, 1);
		}
	}

	// Compute intuitive tangent axes from player's view angle
	makevectors (p.v_angle);
	fwd_in = bound (-1, p.movement_x / 200, 1);
	str_in = bound (-1, p.movement_y / 200, 1);

	if (p.pk_wall == 1)
	{
		s_up = normalize ('0 0 1' - n * n_z);
		fwd_t = v_forward - n * (v_forward * n);
		// Looking straight into wall: W climbs straight up (or down if looking down)
		if (vlen (fwd_t) < 0.40)
		{
			if (v_forward_z < -0.25)
				fwd_t = -s_up;
			else
				fwd_t = s_up;
		}
		else
		{
			fwd_t = normalize (fwd_t);
		}
		s_right = v_right - n * (v_right * n);
		if (vlen (s_right) < 0.2)
			s_right = normalize (Parkour_Cross (s_up, n));
		else
			s_right = normalize (s_right);
	}
	else
	{
		// Ceiling walking: project horizontal view vectors onto ceiling plane
		fwd_t = v_forward - n * (v_forward * n);
		if (vlen (fwd_t) < 0.2)
			fwd_t = '1 0 0';
		else
			fwd_t = normalize (fwd_t);
		s_right = v_right - n * (v_right * n);
		if (vlen (s_right) < 0.2)
			s_right = normalize (Parkour_Cross (fwd_t, n));
		else
			s_right = normalize (s_right);
	}

	wish = fwd_t * fwd_in + s_right * str_in;
	spd = 300 * Parkour_SpeedMult (p);
	if (p.button4)
		spd = spd * 1.25;

	if (vlen (wish) > 0.05)
	{
		wish = normalize (wish);
		// Gentle inward suction (-n * 35) keeps feet planted on curved/angled surfaces
		p.velocity = wish * spd - n * 35;
		p.pk_trick_dir = wish;
		p.pk_combo_t = time + 4.0;
	}
	else
	{
		p.velocity = -n * 10;
	}

	// Crouch / CTRL lets go cleanly off the wall/ceiling
	if (p.movement_z < -50 && !p.pk_last_crouch)
		Parkour_DetachSurface (p, 0);
};

float() Parkour_WeaponFrame =
{
	if (!self.pk_on)
		return FALSE;

	if (Parkour_BlockedByOtherMode (self))
	{
		Parkour_Reset (self);
		return FALSE;
	}

	self.weaponmodel = "";
	Parkour_UpdateCamera (self);
	Parkour_Impulse ();
	self.impulse = 0;
	if (!self.pk_on)
		return FALSE;
	return TRUE;
};

void() Parkour_PreThink =
{
	local float b0_edge, b4_edge, cr_edge, mult, target_spd, cur_spd;
	local vector wish;

	if (!self.pk_on)
		return;
	if (Parkour_BlockedByOtherMode (self))
	{
		Parkour_Reset (self);
		return;
	}

	if (self.pk_combo > 0 && time > self.pk_combo_t)
		self.pk_combo = 0;

	b0_edge = (self.button0 && !self.pk_last_b0);
	b4_edge = (self.button4 && !self.pk_last_b4);
	cr_edge = (self.movement_z < -50 && !self.pk_last_crouch);

	// Track airborne mid-air jump (button2 edge while off ground)
	if (self.button2 && !self.pk_last_b2)
	{
		if (self.pk_wall > 0 || !(self.flags & FL_ONGROUND))
			Parkour_Jump ();
	}

	// Update wish direction on horizontal plane
	makevectors ('0 1 0' * self.v_angle_y);
	wish = v_forward * bound (-1, self.movement_x / 200, 1) + v_right * bound (-1, self.movement_y / 200, 1);
	if (vlen (wish) > 0.05)
		wish = normalize (wish);
	else
		wish = '0 0 0';

	if (self.pk_wall > 0)
	{
		if (b4_edge)
		{
			self.pk_wall_style = 1 - self.pk_wall_style;
			Parkour_Shout (self, FALSE, FALSE);
		}
		if (b0_edge)
			Parkour_DetachSurface (self, 1);
		else
			Parkour_SurfaceMove (self);
	}
	else
	{
		// Trigger slapstick tricks on M1 / CTRL / SHIFT!
		if (b0_edge)
		{
			local float tid;
			self.pk_trick_seq = self.pk_trick_seq + 1;
			if (self.pk_trick_seq > 14)
				self.pk_trick_seq = 1;
			tid = self.pk_trick_seq;
			Parkour_LaunchTrick (self, tid, 410, (tid == PK_TRICK_JAZZ_STICK || tid == PK_TRICK_MOONWALK) ? 160 : 260);
		}
		else if (cr_edge)
		{
			local float cr_r, cr_tid;
			cr_r = floor (random () * 3);
			if (cr_r == 0) cr_tid = PK_TRICK_SOMERSAULT;
			else if (cr_r == 1) cr_tid = PK_TRICK_MOONWALK;
			else cr_tid = PK_TRICK_BANANA_SLIP;
			Parkour_LaunchTrick (self, cr_tid, 450, 170);
		}
		else if (b4_edge)
		{
			local float sh_r, sh_tid;
			sh_r = floor (random () * 3);
			if (sh_r == 0) sh_tid = PK_TRICK_GAINER_360;
			else if (sh_r == 1) sh_tid = PK_TRICK_CARTWHEEL;
			else sh_tid = PK_TRICK_BREAKDANCE;
			Parkour_LaunchTrick (self, sh_tid, 420, 350);
		}

		// Apply Parkour Combo ground/air speed boost before SV_WalkMove runs
		if (vlen (wish) > 0.05)
		{
			mult = Parkour_SpeedMult (self);
			target_spd = 320 * mult;
			cur_spd = vlen ('1 0 0' * self.velocity_x + '0 1 0' * self.velocity_y);
			if (self.flags & FL_ONGROUND)
			{
				self.velocity_x = wish_x * target_spd;
				self.velocity_y = wish_y * target_spd;
			}
			else if (cur_spd < target_spd)
			{
				self.velocity_x = self.velocity_x + wish_x * 26;
				self.velocity_y = self.velocity_y + wish_y * 26;
			}
		}

		Parkour_ProbeAttach (self, wish);
	}

	// Track peak downward speed for hard-landing box-crash gag
	if (self.flags & FL_ONGROUND)
		self.pk_air_jumped = 0;
	else if (self.velocity_z < self.pk_peak_fall_z)
		self.pk_peak_fall_z = self.velocity_z;

	self.pk_last_b0 = self.button0;
	self.pk_last_b2 = self.button2;
	self.pk_last_b4 = self.button4;
	self.pk_last_crouch = (self.movement_z < -50);
};

// Keep visual Ranger proxy oriented flush onto wall/ceiling surface
void(entity p, float frame_idx) Parkour_UpdateSurfaceVisual =
{
	local entity vis;
	local vector n, fwd, ang;
	local float hull_ext, ofs;

	vis = p.pk_vis;
	if (vis == world || bm_wasfreed (vis) || vis.owner != p)
	{
		vis = spawn ();
		vis.classname = "parkour_vis";
		vis.owner = p;
		vis.solid = SOLID_NOT;
		vis.movetype = MOVETYPE_NONE;
		setmodel (vis, p.model);
		p.pk_vis = vis;
		p.pk_vis_angles = p.angles;
	}

	p.effects = p.effects | EF_NODRAW;
	p.alpha = 0.01;
	vis.colormap = p.colormap;
	vis.skin = p.skin;
	vis.scale = p.scale;
	vis.frame = frame_idx;

	n = p.pk_wall_n;
	if (vlen (n) < 0.1)
		n = '0 0 1';

	// Choose crawl forward direction perpendicular to surface normal
	fwd = p.pk_trick_dir;
	fwd = fwd - n * (fwd * n);
	if (vlen (fwd) < 0.1)
	{
		makevectors (p.v_angle);
		fwd = v_forward - n * (v_forward * n);
		if (vlen (fwd) < 0.1)
			fwd = (fabs (n_z) < 0.9) ? normalize ('0 0 1' - n * n_z) : '1 0 0';
	}
	fwd = normalize (fwd);

	ang = vectoangles2 (fwd, n);
	vis.angles = ang;

	// Offset model origin so boots (at local z=-24) plant flush onto wall/ceiling hull face
	hull_ext = fabs (n_x) * 16 + fabs (n_y) * 16 + ((n_z < 0) ? (0 - n_z) * 32 : n_z * 24);
	ofs = 24 - hull_ext;
	setorigin (vis, p.origin + n * ofs);
};

void() Parkour_PostThink =
{
	local float fi, nf, spd, f_start, f_end, loop_n, hspd;

	if (!self.pk_on)
		return;
	if (Parkour_BlockedByOtherMode (self))
	{
		Parkour_Reset (self);
		return;
	}

	self.weaponmodel = "";
	Parkour_UpdateCamera (self);

	// Hard drop onto ground triggers Andy's refrigerator-box crash gag!
	if ((self.flags & FL_ONGROUND) && !self.pk_was_onground && self.pk_wall == 0)
	{
		if (self.pk_peak_fall_z < -520)
		{
			Parkour_StartTrick (self, PK_TRICK_BOX_CRASH);
			Parkour_AddCombo (self, 1);
			Parkour_Shout (self, FALSE, TRUE);
		}
		self.pk_peak_fall_z = 0;
	}
	self.pk_was_onground = (self.flags & FL_ONGROUND) ? 1 : 0;

	// Update HUD stats (161..164)
	self.pk_st_on = (self.pk_wall == 2) ? 3 : ((self.pk_wall == 1) ? 2 : 1);
	self.pk_st_combo = self.pk_combo;
	self.pk_st_speed = floor (vlen (self.velocity) + 0.5);
	self.pk_st_trick = self.pk_trick;

	if (self.model != "progs/player_id1.mdl")
		return;

	// 1. Wall / Ceiling crawling visual
	if (self.pk_wall > 0)
	{
		spd = vlen (self.velocity);
		if (self.pk_wall == 2)
		{
			if (self.pk_wall_style == 1)
			{
				f_start = PD_PK_SPIDER_CRAWL_START;
				f_end = PD_PK_SPIDER_CRAWL_END;
				self.pk_st_trick = 21;
			}
			else
			{
				f_start = PD_PK_CEIL_STROLL_START;
				f_end = PD_PK_CEIL_STROLL_END;
				self.pk_st_trick = 22;
			}
		}
		else if (self.pk_wall_style == 1)
		{
			f_start = PD_PK_SPIDER_CRAWL_START;
			f_end = PD_PK_SPIDER_CRAWL_END;
			self.pk_st_trick = 21;
		}
		else
		{
			f_start = PD_PK_WALL_STRUT_START;
			f_end = PD_PK_WALL_STRUT_END;
			self.pk_st_trick = 20;
		}

		loop_n = (f_end - f_start) + 1;
		if (spd > 35)
		{
			fi = floor (time * 22);
			fi = fi - loop_n * floor (fi / loop_n);
		}
		else
		{
			fi = 0;
		}
		self.frame = f_start + fi;
		Parkour_UpdateSurfaceVisual (self, self.frame);
		return;
	}

	Parkour_ClearVis (self);

	// 2. Active Parkour trick animation (20 fps)
	if (self.pk_trick > 0)
	{
		fi = floor ((time - self.pk_trick_t) * 20);
		nf = self.pk_trick_end_f - self.pk_trick_start_f;
		if (fi > nf)
		{
			self.pk_trick = 0;
		}
		else
		{
			self.frame = self.pk_trick_start_f + fi;
			return;
		}
	}

	// 3. Running on ground in Parkour Mode -> overconfident Office sprint!
	hspd = vlen ('1 0 0' * self.velocity_x + '0 1 0' * self.velocity_y);
	if (hspd > 50)
	{
		loop_n = (PD_PK_SPRINT_END - PD_PK_SPRINT_START) + 1;
		fi = floor (time * 22);
		fi = fi - loop_n * floor (fi / loop_n);
		self.frame = PD_PK_SPRINT_START + fi;
		self.pk_st_trick = 23;
	}
};
