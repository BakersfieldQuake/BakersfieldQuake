/*
================
ARCADE ANTI-STUCK FOR GROUND VEHICLES (veh_unstick.qc, audit 2026-12-10)

Vans/trucks/buses (Veh_DriveFrame), karts (GK_DriveFrame) and the Mega Man tank (MMTank_DriveFrame) all move by
sweeping their footprint and setorigin, so anything taller than their step (20-26u) used to be a dead stop, and a
van dropped on a roof with a parapet could never leave. Three layers fix that, all arcade, none realistic:

1. Ledge hop: blocked by world/brush geometry whose top is at most VEH_HOP_MAX above the step -> the vehicle
   bounces up and over it, keeping its speed (Veh_HopCheck, called where each drive frame finds its sweep blocked).
2. Stuck watch: a pedal held but the vehicle has gone nowhere for ~1.1 s -> an unstick hop toward where the driver
   wants to go, higher each time (Veh_StuckWatch / MMT_StuckWatch, called after each drive frame's move).
3. Recovery: still stuck after that hop -> the vehicle is set down on open ground nearby, lowest first, so a van
   stuck on a roof comes back down to the street.

kind: 0 = van path, 1 = kart, 2 = tank.
================
*/

float	VEH_HOP_MAX		= 64;		// tallest ledge a moving vehicle bounces over by itself

// Room above org for the body to rise into, up to want units (0 if it starts embedded in a ceiling)
float(entity v, vector org, float want, float kind) Veh_HeadRoom =
{
	local vector mn, mx, st;

	if (kind == 2)
	{
		mn = '-84 -84 0';
		mx = '84 84 106';
		st = org + '0 0 26';
	}
	else if (kind == 1)
	{
		mn = '-16 -16 0';
		mx = '16 16 20';
		st = org + '0 0 22';
	}
	else
	{
		mn = '-16 -16 0';
		mx = '16 16 0' + '0 0 1' * max (36, Veh_BodyHeight (v.veh_kind) - 20);
		st = org + '0 0 20';
	}
	tracebox (st, mn, mx, st + '0 0 1' * want, TRUE, v);
	if (trace_startsolid)
		return want;			// already inside something: the sweeps ignore it, so rising is what gets it out
	return want * trace_fraction;
};

// Lowest lift (16..VEH_HOP_MAX) at which the blocked footprint sweep from org0 to org1 comes clear; 0 = a real wall
float(entity v, vector org0, float yaw0, vector org1, float yaw1, float kind) Veh_LedgeLift =
{
	local float h, ok, reach, zb;
	local vector up, sv_norm, sv_pos, dir, st;
	local entity sv_ent;

	sv_norm = vd_hitnorm;
	sv_pos = vd_hitpos;
	sv_ent = vd_hitent;
	h = 16;
	ok = FALSE;
	while (h <= VEH_HOP_MAX && !ok)
	{
		up = '0 0 1' * h;
		if (kind == 1)
			ok = GK_Sweep (v, org0 + up, yaw0, org1 + up, yaw1, 22);
		else if (kind == 2)
			ok = MMT_DriveSweep (v, org0 + up, org1 + up);
		else
			ok = Veh_DriveSweep (v, org0 + up, yaw0, org1 + up, yaw1);
		if (!ok)
			h = h + 16;
	}
	vd_hitnorm = sv_norm;
	vd_hitpos = sv_pos;
	vd_hitent = sv_ent;
	if (!ok)
		return 0;
	if (Veh_HeadRoom (v, org0, h + 8, kind) < h + 8)
		return 0;
	// the gap has to be real: a line just over the lip reaches well past the nose (a sill or a slanted facade
	// can make the raised sweep start inside the wall, which the sweeps ignore)
	dir = org1 - org0;
	dir_z = 0;
	if (vlen (dir) < 0.5)
		return 0;
	dir = normalize (dir);
	if (kind == 2)
	{
		reach = 104;
		zb = 26;
	}
	else
	{
		reach = Veh_HalfLen (v.veh_kind);
		zb = 20;
	}
	st = org0 + '0 0 1' * (zb + h + 4);
	traceline (st, st + dir * (reach + 48), TRUE, v);
	if (trace_fraction < 1 || trace_startsolid)
		return 0;
	return h;
};

void(entity v, float lift, float kind) Veh_StartHop =
{
	local float vz;

	vz = sqrt (1600 * (lift + 14));		// g = 800: clears the lip with a little to spare
	if (kind == 2)
	{
		v.mmt_air = TRUE;
		v.mmt_vz = vz;
	}
	else
	{
		v.veh_air = TRUE;
		v.veh_vz = vz;
		v.gk_air_t = -1;				// a hop is not airtime: no kart landing boost for bouncing a kerb
	}
	v.veh_hop_t = time + 0.8;
	sound7 (v, CHAN_BODY, "bikes/tire_bounce.wav", 0.75, ATTN_NORM, 96 + random () * 16);
};

/*
Called where a drive frame's footprint sweep from org0 to org1 came back blocked (vd_hit* describe the hit).
TRUE = handled: veh_hop_hold says keep org0's x/y this frame (the vehicle is rising past the lip, its speed kept).
*/
float(entity v, vector org0, float yaw0, vector org1, float yaw1, vector vel, float kind) Veh_HopCheck =
{
	local float lift, in_air;

	veh_hop_hold = FALSE;
	if (vd_hitent != world && vd_hitent.solid != SOLID_BSP)
		return FALSE;					// players, props and other vehicles keep their own crash/ram rules
	if (time < v.veh_hop_t)
	{
		veh_hop_hold = TRUE;
		return TRUE;
	}
	if (kind == 2)
		in_air = v.mmt_air;
	else
		in_air = v.veh_air;
	if (in_air || vel * vd_hitnorm > -40 || time < v.veh_hop_t + 0.7)
		return FALSE;					// (a hop that did not make it: bounce off normally for a moment)
	lift = Veh_LedgeLift (v, org0, yaw0, org1, yaw1, kind);
	if (lift <= 0)
		return FALSE;
	Veh_StartHop (v, lift, kind);
	if (kind == 2)
	{
		v.mmt_has_air_vel = TRUE;
		v.mmt_air_vel = vel;
		v.mmt_pad_cool = time + 0.25;
	}
	veh_hop_hold = TRUE;
	return TRUE;
};

// Is spot (a point near the ground) a fair place to set the vehicle down? Sets recov_org on success.
vector	recov_org;
float(entity v, vector from, vector spot, float kind) Veh_RecoverSpot =
{
	local float r, h;
	local vector mn, mx;

	if (kind == 2)
	{
		r = 104;
		h = 132;
	}
	else
	{
		r = max (Veh_HalfLen (v.veh_kind), Veh_HalfWid (v.veh_kind));
		h = max (40, Veh_BodyHeight (v.veh_kind));
	}
	// reachable by sight from where it is stuck, so it never lands inside a closed building
	traceline (from + '0 0 64', spot + '0 0 64', TRUE, v);
	if (trace_fraction < 1 || trace_startsolid)
		return FALSE;
	mn = '-1 -1 0' * r;
	mx = '1 1 0' * r + '0 0 1' * h;
	tracebox (spot + '0 0 64', mn, mx, spot - '0 0 2048', TRUE, v);
	if (trace_startsolid || trace_allsolid || trace_fraction >= 1 || trace_plane_normal_z < 0.7)
		return FALSE;
	if (trace_ent != world && trace_ent.solid != SOLID_BSP)
		return FALSE;
	recov_org = trace_endpos + '0 0 2';
	if (pointcontents (recov_org + '0 0 8') != CONTENT_EMPTY || pointcontents (recov_org + '0 0 1' * (h - 4)) != CONTENT_EMPTY)
		return FALSE;			// water, slime, lava or sky
	// nobody (player, bot, other vehicle) already parked there
	tracebox (recov_org, mn, mx, recov_org, FALSE, v);
	if (trace_startsolid || trace_allsolid)
		return FALSE;
	return TRUE;
};

// Put a hopelessly stuck vehicle down on open ground nearby (lowest spot wins); FALSE if nowhere fits
float(entity v, entity p, float kind) Veh_Recover =
{
	local float r, a, best_z, found;
	local vector best, from;

	from = v.origin;
	found = FALSE;
	best_z = 0;
	best = '0 0 0';
	r = 160;
	while (r <= 640)
	{
		a = 0;
		while (a < 360)
		{
			if (Veh_RecoverSpot (v, from, from + Veh_Fwd (a + r * 0.1) * r, kind))
			{
				if (!found || (recov_org_z < best_z - 8))
				{
					best = recov_org;
					best_z = recov_org_z;
					found = TRUE;
				}
			}
			a = a + 45;
		}
		r = r + 160;
	}
	if (!found && v.veh_safe_t > 0 && vlen (v.veh_safe_org - from) > 96 && Veh_RecoverSpot (v, v.veh_safe_org + '0 0 16', v.veh_safe_org, kind))
	{
		best = recov_org;
		found = TRUE;
	}
	if (!found)
	{
		if (autocvar_veh_debug)
			dprint ("veh recover: no open ground nearby\n");
		return FALSE;
	}

	te_teleport (from + '0 0 24');
	setorigin (v, best);
	v.angles_y = vectoyaw (best - from);		// face away from whatever trapped it, into the open it was found by
	v.angles_x = 0;
	v.angles_z = 0;
	te_teleport (best + '0 0 24');
	sound (v, CHAN_AUTO, "misc/r_tele1.wav", 0.8, ATTN_NORM);
	v.velocity = '0 0 0';
	v.veh_hop_t = 0;
	if (kind == 2)
	{
		v.mmt_air = TRUE;
		v.mmt_vz = 0;
		v.mmt_fwd_spd = 0;
		v.mmt_has_air_vel = FALSE;
		v.mmt_air_vel = '0 0 0';
		setsize (v, '-104 -104 0', '104 104 132');
	}
	else
	{
		v.veh_air = TRUE;
		v.veh_vz = 0;
		v.veh_yawrate = 0;
		v.gk_air_t = -1;
		Veh_DriveBounds (v);
	}
	if (p != world && p.ishuman == 1)
		centerprint (p, "^3UNSTUCK!^7 back on open ground");
	return TRUE;
};

// Unstick hop: straight up as far as the room allows (higher each try), pushed the way the driver is pressing
void(entity v, float dir, float n, float kind) Veh_UnstickHop =
{
	local float lift;
	local vector push;

	lift = Veh_HeadRoom (v, v.origin, 56 + 56 * min (n, 3), kind) - 8;
	if (lift < 20)
		lift = 20;
	Veh_StartHop (v, lift, kind);
	v.veh_hop_t = time + 1.1;
	push = Veh_Fwd (v.angles_y) * (dir * 240);
	if (kind == 2)
	{
		v.mmt_has_air_vel = TRUE;
		v.mmt_air_vel = push;
		v.mmt_pad_cool = time + 0.25;
	}
	else
	{
		v.velocity = push;
		v.veh_yawrate = 0;
	}
	if (veh_fx_smoke > 0)
		pointparticles (veh_fx_smoke, v.origin + '0 0 8', '0 0 60', 3);
};

/*
Run after each drive frame's move. dir: +1 the driver holds forward, -1 reverse, 0 no pedal (or a burnout/brake).
A vehicle that should be going somewhere and has not moved 48u in 1 s gets an unstick hop; the second time in a
row (within 6 s) it is recovered onto open ground instead (or, if nowhere fits, hops higher).
*/
void(entity v, entity p, float dir, float kind) Veh_StuckWatchKind =
{
	local float in_air;

	if (kind == 2)
		in_air = v.mmt_air;
	else
		in_air = v.veh_air;
	if (dir == 0 || v.veh_stk_t == 0 || vlen (v.origin - v.veh_stk_org) > 48)
	{
		if (vlen (v.origin - v.veh_stk_org) > 48 && !in_air && time >= v.veh_safe_t)
		{
			v.veh_safe_org = v.origin;
			v.veh_safe_t = time + 0.5;
		}
		v.veh_stk_t = time;
		v.veh_stk_org = v.origin;
		v.veh_stk_yaw = v.angles_y;
		return;
	}
	if (time < v.veh_stk_t + 1.0)
		return;
	if (time < v.veh_stk_t + 2.2 && fabs (Veh_AngDelta (v.angles_y, v.veh_stk_yaw)) > 18)
		return;					// swinging its nose along a wall (Veh_WallPeel): that gets it out, give it the time (ledge hops that keep failing in place do not stop this: they do not move it 48u)
	if (in_air && time < v.veh_stk_t + 2.5)
		return;					// falling or flying: only a vehicle hung in the air for a while counts

	if (time > v.veh_stk_last + 6)
		v.veh_stk_n = 0;
	v.veh_stk_n = v.veh_stk_n + 1;
	v.veh_stk_last = time;
	v.veh_stk_t = time;
	v.veh_stk_org = v.origin;
	if (autocvar_veh_debug)
		dprint (strcat ("veh unstick #", ftos (v.veh_stk_n), " at ", vtos (v.origin), "\n"));
	if (v.veh_stk_n >= 2 && Veh_Recover (v, p, kind))
	{
		v.veh_stk_n = 0;
		v.veh_stk_t = time;
		v.veh_stk_org = v.origin;
		return;
	}
	Veh_UnstickHop (v, dir, v.veh_stk_n, kind);
	v.veh_stk_t = time + 0.6;	// let the hop land before judging it
};

void(entity v, entity p, float dir) Veh_StuckWatch =
{
	if (v.gk_para_on || v.veh_state == VEH_STATE_WRECK)
		dir = 0;
	Veh_StuckWatchKind (v, p, dir, (Veh_IsKart (v.veh_kind) ? 1 : 0));
};

void(entity tank, entity p, float dir) MMT_StuckWatch =
{
	if (tank.mmt_para_on || tank.mmt_state == MMT_STATE_WRECK)
		dir = 0;
	Veh_StuckWatchKind (tank, p, dir, 2);
};
