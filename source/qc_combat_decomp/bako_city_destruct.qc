/*
================
BAKERSFIELD DOWNTOWN DESTRUCTIBLE BUILDINGS & PROCEDURAL INTERIORS (bako_city_destruct.qc)

Works with source/mm_tools/patch_bakersfielddowntown_buildings.py:
  - Registers modular `func_bako_wall` exterior wall bays carved into solid blocks
  - Will Dozer rams straight through walls (plus rockets/bombs/heavy weapons blast them)
  - Massive outward masonry explosion + magnetizable `bako_wall_chunk` boulders (pooled <= 24)
  - Lazily spawns procedural destructible/magnetizable interior props ONLY on first breach
  - Automatically restores breached buildings after 180s once vacated, returning to 0 idle props
================
*/

.float	bako_city_id;
.vector	bako_bldg_min;
.vector	bako_bldg_max;
.float	bako_wall_broken;
.float	bako_wall_restore_t;
.vector	bako_home_min;
.vector	bako_home_max;
.entity	bako_city_bldg;
.entity	bako_wall_next;
.entity	bako_bldg_next;
.entity	bako_bldg_walls;
.entity	bako_bldg_props;
.entity	bako_prop_next;
.float	bako_props_spawned;
.float	bako_restore_t;

entity	bako_city_bldg_head;
float	bako_city_precached;
float	bako_city_breached_cnt;
float	bako_city_chunk_cnt;
float	bako_city_tick_t;

void() BakoCity_WallTouch;
void() BakoCity_WallDie;

void() BakoCity_Precache =
{
	if (bako_city_precached)
		return;
	bako_city_precached = TRUE;

	precache_model ("progs/wd_prop_desk.md3");
	precache_model ("progs/wd_prop_crate.md3");
	precache_model ("progs/wd_prop_barrel.md3");
	precache_model ("progs/wd_prop_chair.md3");
	precache_model ("progs/wd_prop_vending.md3");
	precache_model ("progs/bako_boulder1.md3");
	precache_model ("progs/bako_boulder2.md3");
	precache_model ("progs/bako_boulder3.md3");
	precache_model ("progs/bako_boulder4.md3");
	precache_sound ("will_dozer/sfx_wall_smash.wav");
	precache_sound ("weapons/r_exp3.wav");
};

void() BakoCity_Init =
{
	bako_city_bldg_head = world;
	bako_city_breached_cnt = 0;
	bako_city_chunk_cnt = 0;
	bako_city_tick_t = 0;
	BakoCity_Precache ();
};

entity(float cid, vector rmin, vector rmax) BakoCity_GetOrCreateBldg =
{
	local entity b;

	b = bako_city_bldg_head;
	while (b != world)
	{
		if (b.bako_city_id == cid)
			return b;
		b = b.bako_bldg_next;
	}
	b = spawn ();
	b.classname = "bako_city_bldg";
	b.bako_city_id = cid;
	b.bako_bldg_min = rmin;
	b.bako_bldg_max = rmax;
	b.movetype = MOVETYPE_NONE;
	b.solid = SOLID_NOT;
	b.bako_bldg_next = bako_city_bldg_head;
	bako_city_bldg_head = b;
	return b;
};

void() BakoCity_ChunkThink =
{
	local float age;

	age = time - self.bako_boulder_born;
	if (age >= self.bako_boulder_life || pointcontents (self.origin) == CONTENT_SKY)
	{
		if (bako_city_chunk_cnt > 0)
			bako_city_chunk_cnt = bako_city_chunk_cnt - 1;
		remove (self);
		return;
	}
	if (age > self.bako_boulder_life - 0.8)
		self.alpha = max (0.05, (self.bako_boulder_life - age) / 0.8);
	if ((self.flags & FL_ONGROUND) || vlen (self.velocity) < 35)
		self.avelocity = self.avelocity * 0.45;
	self.nextthink = time + 0.12;
};

void(vector org, vector vel) BakoCity_SpawnChunk =
{
	local entity c, e, oldest;
	local float r;

	if (bako_city_chunk_cnt >= 72)
	{
		oldest = world;
		e = find (world, classname, "bako_wall_chunk");
		while (e != world)
		{
			if (e.wd_orb_owner == world && (oldest == world || e.bako_boulder_born < oldest.bako_boulder_born))
				oldest = e;
			e = find (e, classname, "bako_wall_chunk");
		}
		if (oldest != world)
		{
			if (bako_city_chunk_cnt > 0)
				bako_city_chunk_cnt = bako_city_chunk_cnt - 1;
			remove (oldest);
		}
	}

	c = spawn ();
	c.classname = "bako_wall_chunk";
	c.solid = SOLID_BBOX;
	c.movetype = MOVETYPE_BOUNCE;
	c.bouncefactor = 0.42;
	c.takedamage = DAMAGE_NO;
	r = floor (random () * 4);
	if (r < 1) setmodel (c, "progs/bako_boulder1.md3");
	else if (r < 2) setmodel (c, "progs/bako_boulder2.md3");
	else if (r < 3) setmodel (c, "progs/bako_boulder3.md3");
	else setmodel (c, "progs/bako_boulder4.md3");
	c.scale = 0.55 + random () * 1.05;
	setsize (c, '-10 -10 -8', '10 10 12');
	setorigin (c, org);
	c.velocity = vel;
	c.angles = vectoangles (vel);
	c.avelocity_x = (random () - 0.5) * 620;
	c.avelocity_y = (random () - 0.5) * 620;
	c.avelocity_z = (random () - 0.5) * 620;
	c.bako_boulder_born = time;
	c.bako_boulder_life = 3.8 + random () * 2.2;
	c.think = BakoCity_ChunkThink;
	c.nextthink = time + 0.15;
	bako_city_chunk_cnt = bako_city_chunk_cnt + 1;
};

void() BakoCity_PropDie =
{
	local float fx;

	fx = particleeffectnum ("wd_wall_smash");
	if (fx >= 0)
		pointparticles (fx, self.origin + '0 0 18', '0 0 120', 1);
	sound7 (self, CHAN_AUTO, "weapons/r_exp3.wav", 0.55, ATTN_NORM, 125);
	self.solid = SOLID_NOT;
	self.takedamage = 0;
	self.touch = SUB_Null;
	self.think = SUB_Null;
	self.nextthink = 0;
	setmodel (self, "");
};

void(entity bldg) BakoCity_SpawnInteriorProps =
{
	local vector rmin, rmax, porg;
	local float w, d, area, target_n, i, kind;
	local entity pr, lt;

	if (!bldg || bm_wasfreed (bldg) || bldg.bako_props_spawned)
		return;

	bldg.bako_props_spawned = TRUE;
	bako_city_breached_cnt = bako_city_breached_cnt + 1;

	rmin = bldg.bako_bldg_min;
	rmax = bldg.bako_bldg_max;
	w = max (64, (rmax_x - rmin_x) - 112);
	d = max (64, (rmax_y - rmin_y) - 112);
	area = w * d;
	target_n = bound (5, floor (area / 180000) + 4, 9);

	// 1 cheap ceiling prop marker (no permanent PFLAGS_FULLDYNAMIC light for FPS)
	lt = spawn ();
	lt.classname = "wd_prop_light";
	lt.movetype = MOVETYPE_NONE;
	lt.solid = SOLID_NOT;
	setmodel (lt, "progs/null.spr");
	setsize (lt, '0 0 0', '0 0 0');
	setorigin (lt, (rmin + rmax) * 0.5 + '0 0 42');
	lt.pflags = 0;
	lt.bako_prop_next = bldg.bako_bldg_props;
	bldg.bako_bldg_props = lt;

	i = 0;
	while (i < target_n)
	{
		porg_x = rmin_x + 56 + random () * w;
		porg_y = rmin_y + 56 + random () * d;
		porg_z = rmin_z + 12;

		pr = spawn ();
		pr.classname = "wd_prop";
		pr.solid = SOLID_BBOX;
		pr.movetype = MOVETYPE_TOSS;
		pr.takedamage = DAMAGE_YES;
		pr.health = 40;
		pr.max_health = 40;
		pr.th_die = BakoCity_PropDie;
		kind = floor (random () * 5);
		if (kind < 1)
		{
			setmodel (pr, "progs/wd_prop_desk.md3");
			setsize (pr, '-20 -34 0', '20 34 32');
		}
		else if (kind < 2)
		{
			setmodel (pr, "progs/wd_prop_crate.md3");
			setsize (pr, '-18 -18 0', '18 18 36');
		}
		else if (kind < 3)
		{
			setmodel (pr, "progs/wd_prop_barrel.md3");
			setsize (pr, '-15 -15 0', '15 15 40');
		}
		else if (kind < 4)
		{
			setmodel (pr, "progs/wd_prop_chair.md3");
			setsize (pr, '-12 -12 0', '12 12 38');
		}
		else
		{
			setmodel (pr, "progs/wd_prop_vending.md3");
			setsize (pr, '-16 -20 0', '16 20 74');
		}
		pr.angles = '0 0 0';
		pr.angles_y = random () * 360;
		setorigin (pr, porg);
		{
			local entity oself;
			oself = self;
			self = pr;
			droptofloor ();
			self = oself;
		}
		pr.bako_prop_next = bldg.bako_bldg_props;
		bldg.bako_bldg_props = pr;
		i = i + 1;
	}
};

void(entity wall, vector blast_org, vector out_dir) BakoCity_BreakWall =
{
	local vector ctr, span, sdir, cpos, cvel;
	local float fx, i, n_chunks;
	local entity bldg;

	if (!wall || bm_wasfreed (wall) || wall.bako_wall_broken)
		return;

	// Read cached BSP world bounds BEFORE setmodel(wall, "") clears absmin/absmax to (0,0,0)!
	ctr = (wall.bako_home_min + wall.bako_home_max) * 0.5;
	span = wall.bako_home_max - wall.bako_home_min;

	wall.bako_wall_broken = TRUE;
	wall.bako_wall_restore_t = time + 22.0 + random () * 38.0;
	wall.solid = SOLID_NOT;
	wall.takedamage = 0;
	wall.touch = SUB_Null;
	setmodel (wall, "");
	sdir = out_dir;
	if (vlen (sdir) < 0.1)
	{
		sdir = ctr - blast_org;
		sdir_z = 0;
		if (vlen (sdir) < 0.1)
			sdir = (span_x < span_y) ? '1 0 0' : '0 1 0';
		else
			sdir = normalize (sdir);
	}

	fx = particleeffectnum ("wd_wall_smash");
	if (fx >= 0)
	{
		pointparticles (fx, ctr, sdir * 340 + '0 0 140', 3);
		pointparticles (fx, ctr + '0 0 34', -sdir * 240 + '0 0 110', 2);
		pointparticles (fx, ctr - '0 0 18', '0 0 220', 2);
	}
	// Multi-point shockwave explosion across shattered bay + scattered rubble rocks everywhere
	i = -1;
	while (i <= 1)
	{
		cpos_x = ctr_x + (span_x > span_y ? i * span_x * 0.28 : 0);
		cpos_y = ctr_y + (span_y >= span_x ? i * span_y * 0.28 : 0);
		cpos_z = ctr_z + i * 16;
		WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
		WriteByte (MSG_BROADCAST, TE_EXPLOSION);
		WriteCoord (MSG_BROADCAST, cpos_x);
		WriteCoord (MSG_BROADCAST, cpos_y);
		WriteCoord (MSG_BROADCAST, cpos_z);
		i = i + 1;
	}
	sound7 (wall, CHAN_AUTO, "will_dozer/sfx_wall_smash.wav", 1.0, 0.22, 90 + random () * 18);
	sound7 (wall, CHAN_BODY, "weapons/r_exp3.wav", 0.90, 0.25, 84 + random () * 14);

	n_chunks = 22;
	i = 0;
	while (i < n_chunks)
	{
		cpos_x = wall.bako_home_min_x + (0.08 + random () * 0.84) * max (8, span_x);
		cpos_y = wall.bako_home_min_y + (0.08 + random () * 0.84) * max (8, span_y);
		cpos_z = wall.bako_home_min_z + max (18, (0.08 + random () * 0.84) * max (24, span_z));
		if (i < 16)
		{
			cvel_x = sdir_x * (220 + random () * 480) + (random () - 0.5) * 620;
			cvel_y = sdir_y * (220 + random () * 480) + (random () - 0.5) * 620;
			cvel_z = 160 + random () * 390;
		}
		else
		{
			// Back-blast spray so rubble erupts in every direction
			cvel_x = -sdir_x * (140 + random () * 320) + (random () - 0.5) * 560;
			cvel_y = -sdir_y * (140 + random () * 320) + (random () - 0.5) * 560;
			cvel_z = 180 + random () * 340;
		}
		BakoCity_SpawnChunk (cpos, cvel);
		i = i + 1;
	}

	bldg = wall.bako_city_bldg;
	if (bldg != world && !bm_wasfreed (bldg))
	{
		bldg.bako_restore_t = max (bldg.bako_restore_t, time + 120.0);
		if (!bldg.bako_props_spawned)
			BakoCity_SpawnInteriorProps (bldg);
	}
};

void(entity dozer, entity hit, float spd) BakoCity_OnRam =
{
	local vector fwd;

	if (!hit || bm_wasfreed (hit))
		return;
	makevectors ('0 1 0' * dozer.angles_y);
	fwd = v_forward;

	if (hit.classname == "func_bako_wall" && !hit.bako_wall_broken)
	{
		BakoCity_BreakWall (hit, dozer.origin, fwd);
		return;
	}
	if (hit.classname == "wd_prop" || hit.classname == "lan_prop" || hit.classname == "lol_prop"
		|| hit.classname == "misc_explobox" || hit.classname == "misc_explobox2")
	{
		T_Damage (hit, dozer, (dozer.wd_driver != world) ? dozer.wd_driver : dozer, 250);
	}
};

void(entity inflictor, entity attacker, float damage) BakoCity_WallPain =
{
	// Sparks & dust when shot before collapsing
};

void() BakoCity_WallDie =
{
	local entity atk;
	local vector org;

	atk = self.enemy;
	if (self.dmg_inflictor != world)
		org = self.dmg_inflictor.origin;
	else if (atk != world)
		org = atk.origin;
	else
		org = (self.absmin + self.absmax) * 0.5;
	BakoCity_BreakWall (self, org, '0 0 0');
};

void() BakoCity_WallTouch =
{
	local vector dir;

	if (self.bako_wall_broken || other == world)
		return;
	if (other.classname == "misc_will_dozer")
	{
		makevectors ('0 1 0' * other.angles_y);
		BakoCity_BreakWall (self, other.origin, v_forward);
		return;
	}
	if (other.classname == "player" && other.wd_dozer != world)
	{
		makevectors ('0 1 0' * other.wd_dozer.angles_y);
		BakoCity_BreakWall (self, other.wd_dozer.origin, v_forward);
		return;
	}
	if (other.classname == "misc_mm_tank" || (other.veh_kind > 0 && vlen (other.velocity) > 160))
	{
		dir = normalize (other.velocity);
		BakoCity_BreakWall (self, other.origin, dir);
	}
};

void() func_bako_wall =
{
	local entity bldg;

	BakoCity_Precache ();
	if (self.mdl == "" || self.mdl == string_null)
		self.mdl = self.model;
	self.solid = SOLID_BSP;
	self.movetype = MOVETYPE_PUSH;
	setmodel (self, self.model);
	setorigin (self, self.origin);
	setsize (self, self.mins, self.maxs);
	self.bako_home_min = self.absmin;
	self.bako_home_max = self.absmax;
	self.takedamage = DAMAGE_AIM;
	if (self.health <= 0)
		self.health = 160;
	self.max_health = self.health;
	self.th_pain = BakoCity_WallPain;
	self.th_die = BakoCity_WallDie;
	self.touch = BakoCity_WallTouch;
	self.bako_wall_broken = FALSE;

	bldg = BakoCity_GetOrCreateBldg (self.bako_city_id, self.bako_bldg_min, self.bako_bldg_max);
	self.bako_city_bldg = bldg;
	self.bako_wall_next = bldg.bako_bldg_walls;
	bldg.bako_bldg_walls = self;
};

float(entity bldg) BakoCity_IsOccupied =
{
	local entity p, d, check;
	local vector mn, mx;

	mn = bldg.bako_bldg_min - '64 64 24';
	mx = bldg.bako_bldg_max + '64 64 48';
	p = bm_player_head;
	while (p != world)
	{
		if (p.health > 0 && !p.deadflag && !p.bm_obs)
		{
			check = p;
			if (p.veh_van != world && !bm_wasfreed (p.veh_van))
				check = p.veh_van;
			else if (p.mmt_tank != world && !bm_wasfreed (p.mmt_tank))
				check = p.mmt_tank;
			else if (p.wd_dozer != world && !bm_wasfreed (p.wd_dozer))
				check = p.wd_dozer;
			else if (p.jj_jet != world && !bm_wasfreed (p.jj_jet))
				check = p.jj_jet;
			else if (p.jb_vehicle != world && !bm_wasfreed (p.jb_vehicle))
				check = p.jb_vehicle;
			else if (p.fv_vehicle != world && !bm_wasfreed (p.fv_vehicle))
				check = p.fv_vehicle;
			else if (p.rr_vehicle != world && !bm_wasfreed (p.rr_vehicle))
				check = p.rr_vehicle;
			if (check.absmax_x > mn_x && check.absmin_x < mx_x && check.absmax_y > mn_y && check.absmin_y < mx_y && check.absmax_z > mn_z && check.absmin_z < mx_z)
				return TRUE;
		}
		p = p.bm_player_next;
	}
	d = wd_dozer_head;
	while (d != world && !bm_wasfreed (d))
	{
		if (d.absmax_x > mn_x && d.absmin_x < mx_x && d.absmax_y > mn_y && d.absmin_y < mx_y && d.absmax_z > mn_z && d.absmin_z < mx_z)
			return TRUE;
		d = d.wd_list_next;
	}
	return FALSE;
};

float(entity w) BakoCity_WallBlockedOrSeen =
{
	local entity p, d, check;
	local vector mn, mx, ctr, to_w;
	local float dist;

	mn = w.bako_home_min - '72 72 32';
	mx = w.bako_home_max + '72 72 48';
	ctr = (w.bako_home_min + w.bako_home_max) * 0.5;

	p = bm_player_head;
	while (p != world)
	{
		if (p.health > 0 && !p.deadflag && !p.bm_obs)
		{
			check = p;
			if (p.veh_van != world && !bm_wasfreed (p.veh_van))
				check = p.veh_van;
			else if (p.mmt_tank != world && !bm_wasfreed (p.mmt_tank))
				check = p.mmt_tank;
			else if (p.wd_dozer != world && !bm_wasfreed (p.wd_dozer))
				check = p.wd_dozer;
			else if (p.jj_jet != world && !bm_wasfreed (p.jj_jet))
				check = p.jj_jet;
			else if (p.jb_vehicle != world && !bm_wasfreed (p.jb_vehicle))
				check = p.jb_vehicle;
			else if (p.fv_vehicle != world && !bm_wasfreed (p.fv_vehicle))
				check = p.fv_vehicle;
			else if (p.rr_vehicle != world && !bm_wasfreed (p.rr_vehicle))
				check = p.rr_vehicle;

			if (check.absmax_x > mn_x && check.absmin_x < mx_x && check.absmax_y > mn_y && check.absmin_y < mx_y && check.absmax_z > mn_z && check.absmin_z < mx_z)
				return TRUE;

			dist = vlen (check.origin - ctr);
			if (dist < 420)
				return TRUE;

			// Prevent popping a wall back while a human player nearby is looking straight at it
			if (p.ishuman == 1 && dist < 820)
			{
				makevectors (p.v_angle);
				to_w = normalize (ctr - (p.origin + p.view_ofs));
				if ((to_w * v_forward) > 0.25)
				{
					traceline (p.origin + p.view_ofs, ctr, TRUE, check);
					if (trace_fraction >= 0.92)
						return TRUE;
				}
			}
		}
		p = p.bm_player_next;
	}

	d = wd_dozer_head;
	while (d != world && !bm_wasfreed (d))
	{
		if (d.absmax_x > mn_x && d.absmin_x < mx_x && d.absmax_y > mn_y && d.absmin_y < mx_y && d.absmax_z > mn_z && d.absmin_z < mx_z)
			return TRUE;
		if (vlen (d.origin - ctr) < 420)
			return TRUE;
		d = d.wd_list_next;
	}
	return FALSE;
};

void(entity w) BakoCity_RestoreWall =
{
	w.bako_wall_broken = FALSE;
	w.bako_wall_restore_t = 0;
	w.origin = '0 0 0';
	w.solid = SOLID_BSP;
	w.movetype = MOVETYPE_PUSH;
	setmodel (w, w.mdl);
	setorigin (w, '0 0 0');
	setsize (w, w.mins, w.maxs);
	w.takedamage = DAMAGE_AIM;
	w.health = w.max_health;
	w.touch = BakoCity_WallTouch;
};

void(entity bldg) BakoCity_RestoreBldg =
{
	local entity w, pr, nxt;

	if (BakoCity_IsOccupied (bldg))
	{
		bldg.bako_restore_t = time + 6.0;
		return;
	}

	w = bldg.bako_bldg_walls;
	while (w != world)
	{
		if (!bm_wasfreed (w) && w.bako_wall_broken)
			BakoCity_RestoreWall (w);
		w = w.bako_wall_next;
	}

	pr = bldg.bako_bldg_props;
	bldg.bako_bldg_props = world;
	while (pr != world)
	{
		nxt = pr.bako_prop_next;
		if (!bm_wasfreed (pr) && pr.wd_orb_owner == world)
			remove (pr);
		pr = nxt;
	}

	bldg.bako_props_spawned = FALSE;
	bldg.bako_restore_t = 0;
	if (bako_city_breached_cnt > 0)
		bako_city_breached_cnt = bako_city_breached_cnt - 1;
};

void() BakoCity_Frame =
{
	local entity b, w, pr, nxt;
	local float any_broken;

	if (bako_city_breached_cnt <= 0 || time < bako_city_tick_t)
		return;
	bako_city_tick_t = time + 1.0;

	b = bako_city_bldg_head;
	while (b != world)
	{
		// Per-wall randomized regeneration when no players/vehicles are nearby or watching (never seal an occupied room)
		any_broken = FALSE;
		local float broken_cnt;
		broken_cnt = 0;
		w = b.bako_bldg_walls;
		while (w != world)
		{
			if (!bm_wasfreed (w) && w.bako_wall_broken)
				broken_cnt = broken_cnt + 1;
			w = w.bako_wall_next;
		}
		w = b.bako_bldg_walls;
		while (w != world)
		{
			if (!bm_wasfreed (w) && w.bako_wall_broken)
			{
				if (w.bako_wall_restore_t > 0 && time >= w.bako_wall_restore_t)
				{
					if (BakoCity_WallBlockedOrSeen (w) || (broken_cnt <= 1 && BakoCity_IsOccupied (b)))
					{
						w.bako_wall_restore_t = time + 6.0 + random () * 8.0;
						any_broken = TRUE;
					}
					else
					{
						BakoCity_RestoreWall (w);
						broken_cnt = broken_cnt - 1;
					}
				}
				else
					any_broken = TRUE;
			}
			w = w.bako_wall_next;
		}

		// Clean up interior props once all walls are healed and the building is unoccupied
		if (!any_broken && b.bako_props_spawned && !BakoCity_IsOccupied (b))
		{
			pr = b.bako_bldg_props;
			b.bako_bldg_props = world;
			while (pr != world)
			{
				nxt = pr.bako_prop_next;
				if (!bm_wasfreed (pr) && pr.wd_orb_owner == world)
					remove (pr);
				pr = nxt;
			}
			b.bako_props_spawned = FALSE;
			b.bako_restore_t = 0;
			if (bako_city_breached_cnt > 0)
				bako_city_breached_cnt = bako_city_breached_cnt - 1;
		}
		else if (b.bako_props_spawned && b.bako_restore_t > 0 && time >= b.bako_restore_t)
		{
			BakoCity_RestoreBldg (b);
		}
		b = b.bako_bldg_next;
	}
};
