/*
================
FLY-BY SOUNDS (flyby.qc)

When a shot only just misses you, you hear it rush past, like the rocket in an arena shooter. Only you hear it, from
where it passed, and you never hear your own shots. Shots register with FB_Register when they are spawned; every
frame FB_Frame sweeps each one from where it was to where it is now and tests that path against each real player's
eyes. Hitscan guns call FB_Line with the path of the bullet instead. The sound goes out as a short-lived entity that
only the missed player is sent (ENT_FLYBY), and csqc/flyby_csqc.qc plays it at the point of the miss.

  bm_flyby 0|1            turn it off and on (default 1)
  bm_flyby_radius N       how close to your eyes a shot must pass (default 80, about a player's width)
================
*/

float	FB_QUIET	= 0.12;		// shortest time between two fly-bys for one player
float	FB_QUIET_SNAP	= 0.22;		// the chaingun fires 17 rounds a second: an occasional snap, not a buzz

.float	fb_kind;		// shot: FB_* kind, 0 once it is not a registered shot
.float	fb_reg;			// shot: linked into fb_head
.string	fb_cls;			// shot: classname when registered (a reused edict has another)
.vector	fb_prev;		// shot: centre last frame
.float	fb_heard;		// shot: bit per player slot that has heard it pass
.entity	fb_next;
.float	fb_quiet;		// player: no fly-by until this time

entity	fb_head;

void() FB_Precache =
{
	registercvar ("bm_flyby", "1");
	registercvar ("bm_flyby_radius", "80");
};

void(entity e, float kind) FB_Register =
{
	if (!e || e == world)
		return;
	e.fb_kind = kind;
	e.fb_cls = e.classname;
	e.fb_prev = e.origin + (e.mins + e.maxs) * 0.5;
	e.fb_heard = 0;
	if (!e.fb_reg)
	{
		e.fb_reg = TRUE;
		e.fb_next = fb_head;
		fb_head = e;
	}
};

float(entity e) FB_Gone =
{
	return (bm_wasfreed (e) || e.fb_kind == 0 || e.classname != e.fb_cls || e.solid == SOLID_NOT);
};

float(entity e) FB_Flying =
{
	if (e.fb_kind == FB_DASH)
		return (e.fd_charging && !e.fd_boom && !e.fd_blowing && e.health > 0);
	if (e.fb_kind == FB_PICKLE)
		return (e.pk_state == 1);
	if (e.fb_kind == FB_NET)
		return (e.movetype == MOVETYPE_FLYMISSILE);
	return TRUE;
};

float(entity to, float sendflags) FB_Send =
{
	WriteByte (MSG_ENTITY, ENT_FLYBY);
	WriteByte (MSG_ENTITY, self.style);
	WriteByte (MSG_ENTITY, self.cnt);
	WriteCoord (MSG_ENTITY, self.origin_x);
	WriteCoord (MSG_ENTITY, self.origin_y);
	WriteCoord (MSG_ENTITY, self.origin_z);
	return TRUE;
};

float() FB_Customize =
{
	return (other == self.enemy);
};

void(entity p, float kind, vector at, float near) FB_Emit =
{
	local entity relay;

	relay = spawn ();
	relay.classname = "flyby_relay";
	relay.style = kind;
	relay.enemy = p;
	relay.cnt = rint (255 * (1 - 0.5 * near));		// the closer it passed, the louder
	setmodel (relay, "progs/s_smoke.spr");
	relay.alpha = 0.001;
	setsize (relay, VEC_ORIGIN, VEC_ORIGIN);
	setorigin (relay, at);
	relay.SendEntity = FB_Send;
	relay.customizeentityforclient = FB_Customize;
	relay.think = SUB_Remove;
	relay.nextthink = time + 0.1;
	dprint ("flyby: ", ftos (kind), " past ", p.netname, "\n");
};

vector(vector p0, vector p1, vector q) FB_Closest =
{
	local vector ab;
	local float len2, t;

	ab = p1 - p0;
	len2 = ab * ab;
	if (len2 <= 0.0001)
		return p0;
	t = bound (0, ((q - p0) * ab) / len2, 1);
	return p0 + ab * t;
};

// src is the shot (world for a hitscan bullet), owner never hears it, struck was hit by it and hears the hit instead.
void(vector p0, vector p1, entity src, entity owner, entity struck, float kind) FB_Sweep =
{
	local entity p;
	local float r2, d2, slot, bit;
	local vector eye, at;

	if (vlen (p1 - p0) < 2)
		return;		// hardly moving: a parked shot makes no rush of air
	r2 = autocvar_bm_flyby_radius * autocvar_bm_flyby_radius;
	p = bm_player_head;		// this frame's player list (bm_match.qc); a classname find walked every edict per shot per frame
	while (p)
	{
		if (p != owner && p != struck && p.health > 0 && !p.deadflag && !p.bm_obs && time >= p.fb_quiet
			&& clienttype (p) == FD_CLIENTTYPE_REAL)
		{
			bit = 0;
			slot = num_for_edict (p);
			slot = slot - 1;
			if (src != world && slot < 24)
			{
				bit = 1;
				while (slot > 0)
				{
					bit = bit * 2;
					slot = slot - 1;
				}
			}
			if (!(src.fb_heard & bit))
			{
				eye = p.origin + p.view_ofs;
				at = FB_Closest (p0, p1, eye);
				d2 = (at - eye) * (at - eye);
				if (d2 <= r2)
				{
					traceline (at, eye, TRUE, p);
					if (trace_fraction == 1)
					{
						if (src != world)
							src.fb_heard = src.fb_heard | bit;
						p.fb_quiet = time + ((kind == FB_SNAP) ? FB_QUIET_SNAP : FB_QUIET);
						FB_Emit (p, kind, at, sqrt (d2 / r2));
					}
				}
			}
		}
		p = p.bm_player_next;
	}
};

void(vector start, vector end, entity attacker, entity struck, float kind) FB_Line =
{
	if (autocvar_bm_flyby)
		FB_Sweep (start, end, world, attacker, struck, kind);
};

void() FB_Frame =
{
	local entity e, prev, nxt;
	local vector c;

	// Prune every frame, even while switched off, so a freed edict is dropped before the engine reuses it.
	prev = world;
	e = fb_head;
	while (e)
	{
		nxt = e.fb_next;
		if (FB_Gone (e))
		{
			if (!bm_wasfreed (e))
			{
				e.fb_reg = FALSE;
				e.fb_next = world;
			}
			if (prev)
				prev.fb_next = nxt;
			else
				fb_head = nxt;
		}
		else
			prev = e;
		e = nxt;
	}

	e = fb_head;
	while (e)
	{
		c = e.origin + (e.mins + e.maxs) * 0.5;
		if (autocvar_bm_flyby && FB_Flying (e))
			FB_Sweep (e.fb_prev, c, e, PC_GetOwner (e), world, e.fb_kind);
		e.fb_prev = c;
		e = e.fb_next;
	}
};
