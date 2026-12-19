#ifndef COMBATPLUS
#define COMBATPLUS
#endif
// THE JOHN BOMB: see johnbomb_defs.qc

float	jbm_precached;
float	jbm_map_spawned;
float	jbm_fx_wick, jbm_fx_boom, jbm_fx_magnet, jbm_fx_levitate;
float	jbm_boing_next, jbm_pop_next;	// 48 cans: their bounce and burst sounds are rationed
float	jbm_fx_quake, jbm_fx_sparks;
float	jbm_fx_tornado_deep, jbm_fx_money, jbm_fx_spray, jbm_fx_can_burst, jbm_fx_splash;

void() JBM_Precache =
{
	if (jbm_precached)
		return;
	jbm_precached = TRUE;
	precache_model ("progs/v_johnbomb_c.md3");
	precache_model ("progs/jbm_bomb.spr32");
	precache_model ("progs/jbm_head.spr32");
	precache_model ("progs/jbm_can.md3");
	precache_model ("progs/jbm_tornado.md3");
	precache_model ("progs/paycheck_rider_hd.spr32");
	precache_model ("progs/kyle_cash.spr32");
	precache_model ("progs/johnhead3d.md3");
	precache_model ("progs/grenade.mdl");
	BabesFolder_Precache ();
	precache_sound ("johnbomb/click.wav");
	precache_sound ("johnbomb/match.wav");
	precache_sound ("johnbomb/activate.wav");
	precache_sound ("johnbomb/swell.wav");
	precache_sound ("johnbomb/explode.wav");
	precache_sound ("johnbomb/wave.wav");
	precache_sound ("johnbomb/fuse.wav");
	precache_sound ("johnbomb/throw1.wav");
	precache_sound ("johnbomb/throw2.wav");
	precache_sound ("johnbomb/throw3.wav");
	precache_sound ("johnbomb/clunk.wav");
	precache_sound ("johnbomb/quake.wav");
	precache_sound ("johnbomb/hello_wind.wav");
	precache_sound ("johnbomb/hello_ghost.wav");
	precache_sound ("johnbomb/floating.wav");
	precache_sound ("johnbomb/army1.wav");
	precache_sound ("johnbomb/army2.wav");
	precache_sound ("johnbomb/crazy0.wav");
	precache_sound ("johnbomb/crazy1.wav");
	precache_sound ("johnbomb/crazy2.wav");
	precache_sound ("johnbomb/crazy3.wav");
	precache_sound ("johnbomb/crazy4.wav");
	precache_sound ("johnbomb/crazy5.wav");
	precache_sound ("johnbomb/crazy6.wav");
	precache_sound ("johnbomb/crazy7.wav");
	precache_sound ("johnbomb/crazy8.wav");
	precache_sound ("johnbomb/crazy9.wav");
	precache_sound ("johnbomb/crazy10.wav");
	precache_sound ("johnbomb/crazy11.wav");
	precache_sound ("johnbomb/crazy12.wav");
	precache_sound ("johnbomb/crazy13.wav");
	precache_sound ("johnbomb/boom.wav");
	precache_sound ("johnbomb/can_launch.wav");
	precache_sound ("johnbomb/can_clank.wav");
	precache_sound ("johnbomb/tornado.wav");
	precache_sound ("johnbomb/money.wav");
	precache_sound ("johnbomb/fire.wav");
	precache_sound ("johnbomb/cough.wav");
	precache_sound ("johnbomb/smack.wav");
	precache_sound ("weapons/bounce.wav");
	precache_model ("progs/jbm_lit.spr32");
	precache_sound ("floathead/boing.wav");
	precache_sound ("bikes/bell_ring.wav");
	precache_sound ("john_bird/jv_fly01.wav");
	precache_sound ("john_bird/jv_fly02.wav");
	precache_sound ("john_bird/jv_fly03.wav");
	precache_sound ("john_bird/jv_fly05.wav");
	precache_sound ("john_bird/jv_fly09.wav");
	precache_sound ("john_bird/jb_ask_hairspray.wav");
	precache_sound ("funny/waveofhair.wav");
	precache_sound ("kyle/cash_register.wav");
	precache_sound ("kyle/cash_flutter.wav");
	jbm_fx_quake = particleeffectnum ("jbm_quake");
	jbm_fx_sparks = particleeffectnum ("jbm_fuse_sparks");
	jbm_fx_wick = particleeffectnum ("jbm_wick");
	jbm_fx_boom = particleeffectnum ("jbm_boom");
	jbm_fx_magnet = particleeffectnum ("jbm_magnet");
	jbm_fx_levitate = particleeffectnum ("jbm_levitate");
	jbm_fx_tornado_deep = particleeffectnum ("jbm_tornado_deep");
	jbm_fx_money = particleeffectnum ("jbm_money");
	jbm_fx_spray = particleeffectnum ("jbm_spray");
	jbm_fx_can_burst = particleeffectnum ("jbm_can_burst");
	jbm_fx_splash = particleeffectnum ("jbm_splash");
};

float(entity p) JBM_HasBomb =
{
	return (p.fg_ammo9 >= 1 || p.jbm_state > 0);
};

string(entity p) JBM_VModel =
{
	if (!JBM_HasBomb (p) && !(p.jbm_threw_t > 0 && time < p.jbm_threw_t + JBM_FOLLOW + 0.05))
		return "";
	JBVM_Load (JBM_SET);
	return jbv_model;
};

void(entity e, string samp, float vol, float attn, float pitch) JBM_Snd =
{
	sound7 (e, CHAN_AUTO, samp, vol, attn, SNDSPD * pitch);
};

string() JBM_VoiceLine =
{
	local float r;

	r = floor (random () * 7);
	if (r == 0)	return "john_bird/jv_fly01.wav";		// "Do you have any hairspray?"
	if (r == 1)	return "john_bird/jv_fly02.wav";		// "My name is John"
	if (r == 2)	return "john_bird/jv_fly03.wav";		// "This is John"
	if (r == 3)	return "john_bird/jv_fly05.wav";		// "John Wave '99"
	if (r == 4)	return "john_bird/jv_fly09.wav";		// "John!"
	if (r == 5)	return "funny/waveofhair.wav";			// "a large wave of hair"
	return "john_bird/jb_ask_hairspray.wav";
};

float() JBM_ShowAll =
{
	return TRUE;
};

entity(entity e) JBM_Attacker =
{
	if (e.owner != world && !bm_wasfreed (e.owner) && e.owner.classname == "player")
		return e.owner;
	return e;
};

// ---------------------------------------------------------------- the pickup

void() JBM_ItemThink;

void() JBM_ItemRespawn =
{
	self.model = self.mdl;
	setmodel (self, self.mdl);
	self.solid = SOLID_TRIGGER;
	setsize (self, '-16 -16 -24', '16 16 30');
	self.think = JBM_ItemThink;
	self.nextthink = time + 0.05;
	sound (self, CHAN_VOICE, "items/itembk2.wav", 1, ATTN_NORM);
	setorigin (self, self.jbm_spawn_org);
};

// a lazy spin (the sprite's 32 turntable views, picked per viewer) and a bob
float() JBM_ItemCustomize =
{
	local float rel, v;

	rel = vectoyaw (other.origin - self.origin) - time * 120;
	rel = rel - 360 * floor (rel / 360);
	v = floor (rel / 11.25 + 0.5);
	if (v >= 32)
		v = 0;
	self.frame = v;
	// its glow is a moving light: every surface it touches is drawn again, seen from any distance. Downtown has 25 of
	// them, up to half the frame time on some streets. Only a player close by gets it.
	self.effects = self.effects - (self.effects & EF_DIMLIGHT);
	if (vlen (((other.clientcamera != world) ? other.clientcamera.origin : other.origin) - self.origin) < 480)
		self.effects = self.effects | EF_DIMLIGHT;
	return TRUE;
};

void() JBM_ItemThink =
{
	if (self.solid == SOLID_TRIGGER)
	{
		setorigin (self, self.jbm_spawn_org + '0 0 1' * (4 * sin (time * 3.1)));
		if (time >= self.jbm_next)
		{
			self.jbm_next = time + 0.12;
			if (jbm_fx_wick > 0 && Veh_HumanNear (self, 600))		// every spark is also a light
				pointparticles (jbm_fx_wick, self.origin + '0 0 24', '0 0 20', 1);
		}
	}
	self.nextthink = time + 0.05;
};

void(entity p) JBM_GiveBomb =
{
	local entity oldself;

	p.fg_ammo9 = 1;
	p.jbm_state = 0;
	p.jbm_lit_t = 0;
	p.jbm_want_throw = FALSE;
	p.jbm_launched = FALSE;
	p.jbm_threw_t = 0;
	p.jbm_act_t = 0;
	p.jbm_clicked = FALSE;
	p.jbm_trick = 0;
	oldself = self;
	self = p;
	if (self.weapon == IT_FUNGUN && self.fg_sel == FG_JOHNBOMB)
		self.jbm_raise_t = time;		// already holding the slot: show the new one coming up
	FunGun_Select (FG_JOHNBOMB);
	if (self.weapon == IT_FUNGUN && self.fg_sel == FG_JOHNBOMB)
		self.currentammo = self.fg_ammo9;
	self = oldself;
	centerprint (p, "THE JOHN BOMB\nhold fire to light the wick, let go to throw\n");
};

void() JBM_ItemTouch =
{
	if (other.classname != "player" || other.health <= 0 || other.deadflag || other.bm_obs)
		return;
	if (Veh_Driving (other) || other.veh_ride != world || MMTank_Driving (other) || JohnBird_Flying (other) || RocketRider_Flying (other) || EricCannon_Active (other) || FD_Flying (other) || FlyVeh_Flying (other) || WD_Active (other) || JJ_Active (other))
		return;
	if (JBM_HasBomb (other))
		return;		// one at a time
	self.solid = SOLID_NOT;
	self.model = "";
	if (deathmatch)
	{
		self.think = JBM_ItemRespawn;
		self.nextthink = time + autocvar_jbm_respawn;
	}
	else
	{
		self.think = SUB_Remove;
		self.nextthink = time + 0.1;
	}
	JBM_GiveBomb (other);
};

void() JBM_ItemDrop =
{
	self.flags = FL_ITEM;
	self.solid = SOLID_TRIGGER;
	self.movetype = MOVETYPE_TOSS;
	self.velocity = '0 0 0';
	self.origin_z = self.origin_z + 6;
	droptofloor ();
	self.movetype = MOVETYPE_NONE;
	setorigin (self, self.origin + '0 0 26');
	self.jbm_spawn_org = self.origin;
	self.think = JBM_ItemThink;
	self.nextthink = time + 0.05;
};

void() item_powerup_johnbomb =
{
	JBM_Precache ();
	self.classname = "item_powerup_johnbomb";
	self.touch = JBM_ItemTouch;
	setmodel (self, "progs/jbm_bomb.spr32");
	self.mdl = self.model;
	self.scale = 0.21;
	self.customizeentityforclient = JBM_ItemCustomize;		// also its light
	self.netname = "John Bomb";
	setsize (self, '-16 -16 -24', '16 16 30');
	self.think = JBM_ItemDrop;
	self.nextthink = time + 0.2;
};

void(vector org) JBM_SpawnAt =
{
	local entity e, oldself;

	e = spawn ();
	e.origin = org;
	oldself = self;
	self = e;
	item_powerup_johnbomb ();
	self = oldself;
};

// next to a spawn spot, a step out into the open
void(entity spot) JBM_SpawnNear =
{
	local float k, yaw, best_f;
	local vector best, dir, org;

	org = spot.origin + '0 0 8';
	best = org;
	best_f = -1;
	k = 0;
	while (k < 8)
	{
		yaw = spot.angles_y + k * 45;
		dir = '1 0 0' * cos (yaw * 0.0174533) + '0 1 0' * sin (yaw * 0.0174533);
		traceline (org, org + dir * 160, TRUE, world);
		if (trace_fraction > best_f)
		{
			best_f = trace_fraction;
			best = org + dir * (160 * trace_fraction - 40);
		}
		if (trace_fraction >= 1)
			k = 8;
		k = k + 1;
	}
	JBM_SpawnAt (best);
};

void() JBM_MapSpawn =
{
	local entity spot, pick1, pick2;
	local float cnt, n;

	if (jbm_map_spawned)
		return;
	jbm_map_spawned = TRUE;
	if (!autocvar_jbm_spawn || BM_IsMenuBg ())
		return;
	if (find (world, classname, "item_powerup_johnbomb") != world)
		return;
	if (!deathmatch)
	{
		spot = find (world, classname, "info_player_start");
		if (spot != world)
			JBM_SpawnNear (spot);
		return;
	}
	if (mapname == "bakersfielddowntown" || world.model == "maps/bakersfielddowntown.bsp")
	{
		// Inside rooms across Downtown Bakersfield
		JBM_SpawnAt ('-3760 220 32');		// Sandrini's Public House bar
		JBM_SpawnAt ('-3380 430 -106');		// Sandrini's Basement
		JBM_SpawnAt ('-5700 2640 32');		// Dagny's Coffee ground floor
		JBM_SpawnAt ('-5880 2580 190');		// Dagny's 2F LAN Loft
		JBM_SpawnAt ('-6180 2640 190');		// Dagny's Room 13
		JBM_SpawnAt ('-10060 3560 72');		// Historic Fox Theater auditorium
		JBM_SpawnAt ('-9840 2960 290');		// Historic Fox Theater mezzanine
		JBM_SpawnAt ('-10900 -3180 32');	// Nile Theater auditorium
		JBM_SpawnAt ('-9580 -5160 32');		// Padre Hotel Lobby
		JBM_SpawnAt ('-9600 -5360 540');	// Padre Hotel Floor 4 Suite
		JBM_SpawnAt ('-7120 -5580 156');	// Padre Garage Level 2
		JBM_SpawnAt ('-7140 -5600 546');	// Padre Garage Level 5
		JBM_SpawnAt ('-876 -6024 32');		// Jerry's Pizza interior
		JBM_SpawnAt ('-1040 -4080 32');		// Guthrie's Alley Cat ground floor
		JBM_SpawnAt ('-1620 -4180 -118');	// Guthrie's Alley Cat basement

		// Along the perimeter map edges
		JBM_SpawnAt ('-13860 1720 12');		// W-NW edge
		JBM_SpawnAt ('-13200 6260 12');		// NW corner
		JBM_SpawnAt ('-8060 6490 12');		// N edge (Fox / 21st)
		JBM_SpawnAt ('480 6440 12');		// NE corner (Chester & 21st)
		JBM_SpawnAt ('1120 2280 12');		// E edge N (E of Chester & 20th)
		JBM_SpawnAt ('1120 -2120 12');		// E edge S (E of Chester & 19th)
		JBM_SpawnAt ('420 -7100 12');		// SE corner (Chester & 18th)
		JBM_SpawnAt ('-4080 -7140 12');		// S edge mid (18th St)
		JBM_SpawnAt ('-9200 -7020 12');		// SW-S edge
		JBM_SpawnAt ('-13760 -5960 12');	// SW corner (Post Office / G & 18th)
		return;
	}
	cnt = 0;
	spot = find (world, classname, "info_player_deathmatch");
	while (spot)
	{
		cnt = cnt + 1;
		spot = find (spot, classname, "info_player_deathmatch");
	}
	if (cnt < 1)
		return;
	// two pickups at two different spawn spots, picked at random
	n = floor (random () * cnt);
	pick1 = world;
	pick2 = world;
	spot = find (world, classname, "info_player_deathmatch");
	cnt = 0;
	while (spot)
	{
		if (cnt == n)
			pick1 = spot;
		cnt = cnt + 1;
		spot = find (spot, classname, "info_player_deathmatch");
	}
	n = floor (n + cnt / 2);
	n = n - cnt * floor (n / cnt);
	spot = find (world, classname, "info_player_deathmatch");
	cnt = 0;
	while (spot)
	{
		if (cnt == n)
			pick2 = spot;
		cnt = cnt + 1;
		spot = find (spot, classname, "info_player_deathmatch");
	}
	if (pick1 != world)
		JBM_SpawnNear (pick1);
	if (pick2 != world && pick2 != pick1)
		JBM_SpawnNear (pick2);
};

void() JBM_Impulse =
{
	local vector fwd;

	if (self.impulse != JBM_IMPULSE_GIVE && self.impulse != JBM_IMPULSE_SPAWN)
		return;
	if (!autocvar_sv_cheats && deathmatch)
		return;
	JBM_Precache ();
	if (self.impulse == JBM_IMPULSE_GIVE)
	{
		self.impulse = 0;
		if (self.jbm_state == 0)
			JBM_GiveBomb (self);
		return;
	}
	self.impulse = 0;
	makevectors ('0 1 0' * self.v_angle_y);
	fwd = v_forward;
	traceline (self.origin + '0 0 16', self.origin + '0 0 16' + fwd * 140, TRUE, self);
	JBM_SpawnAt (trace_endpos - fwd * 24);
	sprint (self, "Spawned a John Bomb\n");
};

// ---------------------------------------------------------------- the thrown head

void() JBM_Detonate;
void() JBM_BombThink;

void(entity b) JBM_ThrowSound;

// the turntable view facing this viewer, turned on by how far the head has rolled / spun
float() JBM_BombCustomize =
{
	local float rel, v;

	rel = vectoyaw (other.origin - self.origin) + self.jbm_spin;
	rel = rel - 360 * floor (rel / 360);
	v = floor (rel / 11.25 + 0.5);
	if (v >= 32)
		v = 0;
	self.frame = v + self.jbm_burn * 32;		// jbm_lit.spr32: 32 views per burn stage
	return TRUE;
};

// what you see of the head: a double that shadows the (hidden) physics entity and never stops buzzing
void() JBM_ShakeThink =
{
	local entity b;
	local float u, amp;

	b = self.owner;
	if (b == world || bm_wasfreed (b) || b.jbm_vis != self)
	{
		remove (self);
		return;
	}
	self.nextthink = time;
	if (b.classname == "jbm_head")
		amp = 2.2;		// the sooty head on the ground
	else if (b.classname == "jbm_float")
	{
		amp = 2.8;		// up in the air, head-only without cans, shuddering into the finale
		self.frame = 1;
	}
	else
	{
		u = 1 - (b.attack_finished - time) / JBM_FUSE;		// harder as the fuse burns down
		if (u < 0)
			u = 0;
		amp = 1.1 + 2.4 * u * u;
		self.jbm_spin = b.jbm_spin;
		self.jbm_burn = b.jbm_burn;
	}
	self.scale = b.scale * (0.96 + 0.08 * random ());
	setorigin (self, b.origin + '1 0 0' * (crandom () * amp) + '0 1 0' * (crandom () * amp) + '0 0 1' * (crandom () * amp * 0.6));
};

void(entity b) JBM_MakeShaker =
{
	local entity v;

	v = spawn ();
	v.classname = "jbm_vis";
	v.owner = b;
	v.movetype = MOVETYPE_NONE;
	v.solid = SOLID_NOT;
	setmodel (v, "progs/jbm_lit.spr32");
	v.scale = b.scale;
	v.jbm_spin = b.jbm_spin;
	v.customizeentityforclient = JBM_BombCustomize;
	v.effects = EF_DIMLIGHT;
	setorigin (v, b.origin);
	v.think = JBM_ShakeThink;
	v.nextthink = time;
	b.jbm_vis = v;
	b.model = "";		// hidden; it keeps its box and its physics
};

// the mini earthquake: everyone near the head has the ground bucking under them. It moves the view only, so aim holds.
void(vector org, float strength) JBM_Quake =
{
	local entity p;
	local float d, f;

	if (autocvar_effects_explosion_shake == 0)
		return;
	p = find (world, classname, "player");
	while (p)
	{
		d = vlen (p.origin - org);
		if (d < JBM_QUAKE_R && p.health > 0)
		{
			f = strength * (1 - 0.65 * d / JBM_QUAKE_R);
			if (!(p.flags & FL_ONGROUND))
				f = f * 0.45;		// off the ground you only see it
			p.punchangle_x = bound (-5, p.punchangle_x + crandom () * 1.5 * f, 5);
			p.punchangle_z = bound (-6, p.punchangle_z + crandom () * 2.2 * f, 6);
			p.punchvector_x = crandom () * 1.8 * f;
			p.punchvector_y = crandom () * 1.8 * f;
			p.punchvector_z = crandom () * 4.5 * f;
		}
		p = find (p, classname, "player");
	}
};

// dirt jumping off the floor at random spots round the head
void(entity e, vector org, float radius) JBM_QuakeDust =
{
	local vector spot;

	if (time < e.jbm_quake_t || jbm_fx_quake <= 0)
		return;
	e.jbm_quake_t = time + 0.09;
	spot = org + '1 0 0' * (crandom () * radius) + '0 1 0' * (crandom () * radius);
	traceline (org + '0 0 32', spot + '0 0 32', TRUE, world);
	spot = trace_endpos;
	traceline (spot, spot - '0 0 200', TRUE, world);
	if (trace_fraction < 1)
		pointparticles (jbm_fx_quake, trace_endpos + '0 0 2', '0 0 0', 1);
};

// bounced off something: thrown back and up, view kicked
void(entity p, vector from, float power) JBM_Knock =
{
	local vector d;

	d = p.origin - from;
	d_z = 0;
	if (vlen (d) < 1)
		d = '1 0 0';
	p.velocity = normalize (d) * power + '0 0 270';
	if (p.flags & FL_ONGROUND)
		p.flags = p.flags - FL_ONGROUND;
	p.punchangle_x = -7;
	p.punchangle_z = crandom () * 9;
	p.jbm_knock_t = time + 0.45;		// nothing else steers them for a moment (suction, tornado, slow)
};

// hairspray in the face: eyes fogged, the world swimming, sticky feet, a coughing fit
void(entity p) JBM_Spray =
{
	if (p.classname != "player" || p.health <= 0 || !p.takedamage)
		return;
	if (time >= p.jbm_spray_t)
	{
		sound7 (p, CHAN_AUTO, "johnbomb/cough.wav", 1, ATTN_NORM, SNDSPD * (0.9 + random () * 0.2));
		p.jbm_tint_t = 0;
	}
	p.jbm_spray_t = time + JBM_SPRAY_TIME;
	JB_ApplyStickySlow (p, JBM_CAN_SLOW);
};

void() JBM_BombTouch =
{
	local float impact;

	if (other == self.owner && time < self.jbm_t0 + 0.25)
		return;
	if (other.takedamage && other.health > 0 && other != self.owner)
	{
		// a head in the face: a little bonk, keep rolling
		fg_inflicting = FG_JOHNBOMB;
		T_Damage (other, self, JBM_Attacker (self), 6);
		fg_inflicting = 0;
	}
	// a big CLUNK each time it really hits something (not while it just rolls along)
	impact = 0 - (self.velocity * trace_plane_normal);
	if (impact > 20)
		self.jbm_n = self.jbm_n + 1;
	if (impact > 25 && time >= self.jbm_bike_t)
	{
		self.jbm_bike_t = time + 0.1;		// (the bomb never gets hit by bikes: the field is free for this)
		sound7 (self, CHAN_AUTO, "weapons/bounce.wav", 1, ATTN_NORM * 0.6, SNDSPD);
	}
	if (impact > 55 && time >= self.jbm_next)
	{
		self.jbm_next = time + 0.1;
		JBM_Snd (self, "johnbomb/clunk.wav", bound (0.6, 0.45 + impact / 450, 1), ATTN_NORM * 0.5, 0.94 + random () * 0.12);
		if (impact > 140)
		{
			JBM_Quake (self.origin, 1.4);
			if (jbm_fx_quake > 0)
				pointparticles (jbm_fx_quake, self.origin - '0 0 6', '0 0 0', 2);
		}
	}
};

// throw (or, with no velocity, drop at the feet): fuse_left is what is left of JBM_FUSE
void(entity p, vector org, vector vel, float fuse_left) JBM_SpawnBomb =
{
	local entity b;

	b = spawn ();
	b.classname = "jbm_bomb";
	b.owner = p;
	b.movetype = MOVETYPE_BOUNCE;
	b.solid = SOLID_BBOX;
	b.bouncefactor = 0.58;
	b.bouncestop = 0.06;
	setmodel (b, "progs/jbm_lit.spr32");
	b.scale = 0.32;		// the lit sprite is 192 px (the plain one 256 px at 0.24)
	b.customizeentityforclient = JBM_BombCustomize;
	setsize (b, '-7 -7 -7', '7 7 9');
	setorigin (b, org);
	b.velocity = vel;
	b.jbm_t0 = time;
	b.jbm_rise_t = time + fuse_left - JBM_PRE;		// when it starts to rise and spin
	if (b.jbm_rise_t < time)
		b.jbm_rise_t = time;
	b.attack_finished = b.jbm_rise_t + JBM_PRE;		// the blast
	b.jbm_spin = random () * 360;
	b.touch = JBM_BombTouch;
	b.think = JBM_BombThink;
	b.nextthink = time + 0.05;
	b.netname = "John Bomb";
	b.jbm_swell_t = b.attack_finished - JBM_SWELL;		// the reversed Superwave: its swell lands on the blast
	b.jbm_act_t = p.jbm_act_t;
	p.jbm_act_t = 0;
	JBM_MakeShaker (b);
	PC_Register (b, PC_KIND_LIGHT, 20);
	sound7 (b, CHAN_BODY, "johnbomb/fire.wav", 1, ATTN_NORM * 0.6, SNDSPD);		// it flies and rolls roaring
	JBM_ThrowSound (b);
};

void() JBM_BombThink =
{
	local float u, sp;
	local vector top;

	self.nextthink = time + 0.05;
	if (self.jbm_act_t && time >= self.jbm_act_t)
	{
		self.jbm_act_t = 0;
		JBM_Snd (self, "johnbomb/activate.wav", 1, ATTN_NORM * 0.6, 1);
	}
	if (time >= self.attack_finished)
	{
		JBM_Detonate ();
		return;
	}
	if (self.jbm_swell_t && time >= self.jbm_swell_t)
	{
		self.jbm_swell_t = 0;
		sound7 (self, CHAN_VOICE, "johnbomb/swell.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	}
	// the fire eats its way down the wick: the sprite's burn stage and the sparks move with it
	u = floor ((1 - (self.attack_finished - time) / JBM_FUSE) * 6);
	self.jbm_burn = bound (0, u, 5);
	top = self.origin + '0 0 1' * (35 - 1.9 * self.jbm_burn);
	if (jbm_fx_sparks > 0)
		pointparticles (jbm_fx_sparks, top, '0 0 0', 1);
	if (time >= self.jbm_rise_t)
	{
		// the head rises, spins faster and faster and sings
		if (self.movetype != MOVETYPE_NOCLIP)
		{
			self.movetype = MOVETYPE_NOCLIP;
			self.solid = SOLID_NOT;
			self.velocity = '0 0 0';
			self.jbm_center = self.origin;
			traceline (self.jbm_center + '0 0 8', self.jbm_center + '0 0 46', TRUE, self);
			self.jbm_rise = bound (4, trace_fraction * 38 - 10, 30);
			self.touch = SUB_Null;
			dprint ("jbm: rising at ", vtos (self.origin), "\n");
		}
		u = (time - self.jbm_rise_t) / JBM_PRE;
		if (u > 1)
			u = 1;
		setorigin (self, self.jbm_center + '0 0 1' * (self.jbm_rise * (1 - (1 - u) * (1 - u)) + 2 * sin (time * 20)));
		self.jbm_spin = self.jbm_spin + (360 + 1800 * u) * 0.05;
		JBM_Quake (self.jbm_center, 0.15 + 0.7 * u);
		JBM_QuakeDust (self, self.jbm_center, 120);
		if (jbm_fx_levitate > 0)
			pointparticles (jbm_fx_levitate, self.jbm_center - '0 0 6', '0 0 30', 1);
		if (jbm_fx_wick > 0)
			pointparticles (jbm_fx_wick, top, '0 0 40', 2);
		return;
	}
	// rolling: gentle friction only once it has actually bounced/settled onto the floor (never brake mid-arc)
	if ((self.flags & FL_ONGROUND) || (self.jbm_n > 0 && fabs (self.velocity_z) < 22 && time > self.jbm_t0 + 0.45))
	{
		traceline (self.origin, self.origin - '0 0 14', TRUE, self);
		if (trace_fraction < 1)
		{
			self.velocity_x = self.velocity_x * 0.88;
			self.velocity_y = self.velocity_y * 0.88;
		}
	}
	sp = vlen (self.velocity);
	self.jbm_spin = self.jbm_spin + sp * 0.05 * 6.4;
	if (jbm_fx_wick > 0 && time >= self.jbm_next)
	{
		self.jbm_next = time + 0.1;
		pointparticles (jbm_fx_wick, top, '0 0 30', 1);
	}
};

// ---------------------------------------------------------------- phase 1: the hairspray cans (CCC ricochet rules)

void() JBM_CanDie =
{
	if (jbm_fx_can_burst > 0)
		pointparticles (jbm_fx_can_burst, self.origin, '0 0 0', 1);
	if (time >= jbm_pop_next)
	{
		jbm_pop_next = time + 0.09;
		sound (self, CHAN_WEAPON, "weapons/goostick.wav", 1, ATTN_STATIC);
	}
	remove (self);
};

// HIP_LaserTouch (weapons.qc), with the CCC's 3-contact / 15% early death replaced by JBM_CAN_BOUNCES sure bounces
void() JBM_CanTouch =
{
	local vector org, spot1, spot2, oldvel;

	self.owner = world;
	self.cnt = self.cnt + 1;
	if (pointcontents (self.origin) == CONTENT_SKY || pointcontents (self.origin) == CONTENT_SOLID)
	{
		remove (self);
		return;
	}
	oldvel = normalize (self.old_velocity);
	spot1 = self.origin - (16 * oldvel);
	spot2 = self.origin + (16 * oldvel);
	traceline (spot1, spot2, FALSE, self);
	self.origin = trace_endpos;
	org = self.origin;
	if (other.classname == "misc_vehicle_johnbird" && other.health > 0)
	{
		fg_inflicting = FG_JOHNBOMB;
		T_Damage (other, self, self.lastvictim, self.dmg * 2.5);
		fg_inflicting = 0;
		if (other.jb_pilot != world)
		{
			JBM_Spray (other.jb_pilot);
			JB_ApplyStickySlow (other.jb_pilot, JBM_CAN_SLOW * 1.5);
		}
		JBM_Snd (self, "johnbomb/can_clank.wav", 1, ATTN_NORM, 0.9 + random () * 0.2);
		JBM_CanDie ();
		return;
	}
	if (other.health)
	{
		if (self.lastvictim == other && self.cnt > 1)
		{
			// like the CCC: a ricochet never hurts the one who threw it... but they still get a face full
			JBM_Spray (other);
			JBM_CanDie ();
			return;
		}
		if (self.lastvictim == other)
			self.dmg = self.dmg / 2;
		spawn_touchblood (self.dmg);
		fg_inflicting = FG_JOHNBOMB;
		T_Damage (other, self, self.lastvictim, self.dmg);
		fg_inflicting = 0;
		JBM_Spray (other);
		JBM_Snd (self, "johnbomb/can_clank.wav", 1, ATTN_NORM, 0.9 + random () * 0.2);
		JBM_CanDie ();
		return;
	}
	if (self.cnt > JBM_CAN_BOUNCES)
	{
		JBM_CanDie ();
		return;
	}
	if (self.dmg < JBM_CAN_BANK)
		self.dmg = JBM_CAN_BANK;
	self.velocity = oldvel + (2 * trace_plane_normal);
	self.velocity = normalize (self.velocity);
	self.velocity = self.speed * self.velocity;
	self.old_velocity = self.velocity;
	if (self.flags & FL_ONGROUND)
		self.flags = self.flags - FL_ONGROUND;
	if (time >= jbm_boing_next)
	{
		jbm_boing_next = time + 0.07;
		sound7 (self, CHAN_WEAPON, "floathead/boing.wav", 1, ATTN_STATIC, SNDSPD * (0.9 + 0.08 * self.cnt));
	}
	if (jbm_fx_spray > 0)
		pointparticles (jbm_fx_spray, org, trace_plane_normal * 120, 1);
};

// HIP_LaserThink: keep flying straight, aim along the flight, keep the roll (the can spinning)
void() JBM_CanThink =
{
	local vector a;

	if (time > self.attack_finished)
	{
		JBM_CanDie ();
		return;
	}
	if (self.flags & FL_ONGROUND)
		self.flags = self.flags - FL_ONGROUND;
	self.velocity = self.old_velocity;
	a = vectoangles (self.velocity);
	self.angles_x = a_x;
	self.angles_y = a_y;
	self.nextthink = time + 0.1;
};

void(entity seq, vector org, float yaw, float pitch, float k) JBM_LaunchCan =
{
	local entity c;
	local vector dir;

	makevectors ('1 0 0' * (0 - pitch) + '0 1 0' * yaw);
	dir = v_forward;
	c = spawn ();
	c.classname = "jbm_can";
	c.owner = seq.owner;			// flies out of the thrower first, like a CCC bolt out of the gun
	c.lastvictim = JBM_Attacker (seq);	// who gets the credit
	c.movetype = MOVETYPE_FLYMISSILE;
	c.solid = SOLID_BBOX;
	setmodel (c, "progs/jbm_can.md3");
	c.skin = floor (random () * 2);
	c.scale = 1.25;
	setsize (c, '0 0 0', '0 0 0');
	setorigin (c, org);
	c.speed = JBM_CAN_SPEED * (0.85 + random () * 0.3);
	c.velocity = dir * c.speed;
	c.old_velocity = c.velocity;
	c.angles = vectoangles (c.velocity);
	c.avelocity = '0 0 1' * (700 + random () * 500);
	c.dmg = JBM_CAN_DMG;
	c.cnt = 0;
	c.attack_finished = time + JBM_CAN_LIFE;
	c.touch = JBM_CanTouch;
	c.think = JBM_CanThink;
	c.nextthink = time + 0.1;
	c.effects = EF_FULLBRIGHT;
	if (jbm_fx_spray > 0)
		c.traileffectnum = jbm_fx_spray;
	if (k - 6 * floor (k / 6) == 0)
		FB_Register (c, FB_ZING);		// the near-miss whizz, from a few of them
};

// ---------------------------------------------------------------- phase 1: the spiralling cans

// they corkscrew out round the head, widest half way, and wind back in to it
void() JBM_SpiralThink =
{
	local float u, r, a, h;
	local vector goal, hub, v;

	u = (time - self.jbm_t0) / JBM_SPIRAL_LIFE;
	if (u >= 1)
	{
		JBM_CanDie ();
		return;
	}
	self.nextthink = time + 0.05;
	hub = self.jbm_center + '0 0 26';
	r = 18 + self.jbm_rad * sin (u * 3.14159);
	h = self.jbm_rise * sin (u * 3.14159) + 9 * sin (time * 9 + self.jbm_ang0);
	a = (self.jbm_ang0 + (time - self.jbm_t0) * self.jbm_dps) * 0.0174533;
	goal = hub + '1 0 0' * (cos (a) * r) + '0 1 0' * (sin (a) * r) + '0 0 1' * h;
	traceline (hub, goal, TRUE, self);
	if (trace_fraction < 1)
		goal = trace_endpos + normalize (hub - trace_endpos) * 8;		// hug the wall, don't pass it
	self.velocity = (goal - self.origin) * 20;
	v = vectoangles (self.velocity);
	self.angles_x = v_x;
	self.angles_y = v_y;
};

void() JBM_SpiralTouch =
{
	if (!other.takedamage || other.health <= 0)
		return;
	if (other != self.lastvictim)		// the thrower only gets sprayed
	{
		spawn_touchblood (self.dmg);
		fg_inflicting = FG_JOHNBOMB;
		T_Damage (other, self, self.lastvictim, self.dmg);
		fg_inflicting = 0;
	}
	JBM_Spray (other);
	JBM_Snd (self, "johnbomb/can_clank.wav", 1, ATTN_NORM, 0.9 + random () * 0.2);
	JBM_CanDie ();
};

void(entity seq, float k) JBM_LaunchSpiral =
{
	local entity c;

	c = spawn ();
	c.classname = "jbm_spiral";
	c.lastvictim = JBM_Attacker (seq);
	c.movetype = MOVETYPE_NOCLIP;
	c.solid = SOLID_TRIGGER;
	setmodel (c, "progs/jbm_can.md3");
	c.skin = floor (random () * 2);
	c.scale = 1.25;
	setsize (c, '-12 -12 -12', '12 12 12');
	setorigin (c, seq.jbm_center + '0 0 26');
	c.jbm_center = seq.jbm_center;
	c.jbm_t0 = time;
	c.jbm_ang0 = k * 137.5;
	c.jbm_dps = 320 + random () * 220;
	if (random () < 0.5)
		c.jbm_dps = 0 - c.jbm_dps;
	c.jbm_rad = 80 + random () * 210;
	c.jbm_rise = 12 + random () * 130;
	c.avelocity = '0 0 1' * (800 + random () * 600);
	c.dmg = JBM_CAN_DMG;
	c.effects = EF_FULLBRIGHT;
	if (jbm_fx_spray > 0)
		c.traileffectnum = jbm_fx_spray;
	c.touch = JBM_SpiralTouch;
	c.think = JBM_SpiralThink;
	c.nextthink = time + 0.01;
};

// ---------------------------------------------------------------- phase 1: the riders

// paycheck_rider_hd.spr32: 8 directions of ride (0, 20 frames), wave (160, 12), hit (256, 6), crash (304, 10)
float() JBM_RiderCustomize =
{
	local float rel, d, k, u;

	rel = vectoyaw (other.origin - self.origin) - self.angles_y;
	rel = rel - 360 * floor (rel / 360);
	d = floor (rel / 45 + 0.5);
	if (d >= 8 || d < 0)
		d = 0;
	if (self.jbm_die_t)
	{
		k = floor ((time - self.jbm_die_t) * 18);
		if (k > 9)
			k = 9;
		self.frame = 304 + d * 10 + k;
		return TRUE;
	}
	if (time < self.jbm_hit_t)
	{
		k = floor ((time - (self.jbm_hit_t - 0.4)) * 15);
		if (k < 0)
			k = 0;
		if (k > 5)
			k = 5;
		self.frame = 256 + d * 6 + k;
		return TRUE;
	}
	u = time + self.jbm_ang0 * 0.02;
	u = u - 2.6 * floor (u / 2.6);
	if (u < 0.5)
	{
		self.frame = 160 + d * 12 + floor (u * 24);		// waves the paycheck now and then
		return TRUE;
	}
	k = floor (time * 40 + self.jbm_ang0);
	self.frame = d * 20 + (k - 20 * floor (k / 20));
	return TRUE;
};

void() JBM_CycleThink;

float(entity b) JBM_RiderFlying =
{
	return (b.jbm_fly_t > 0 && !b.jbm_chase_t);
};

// a bike in the ribs: hurt, bounced back; while the head still sits on the ground it then drags you in
void(entity b, entity p) JBM_RiderHit =
{
	local entity att, seq;

	if (p.classname != "player" || p.health <= 0 || !p.takedamage || p.bm_obs || time < p.jbm_bike_t)
		return;
	p.jbm_bike_t = time + JBM_BIKE_COOL;
	att = b.jbm_thrower;
	if (att == world || bm_wasfreed (att) || att.classname != "player")
		att = b;
	fg_inflicting = FG_JOHNBOMB;
	if (p.jbm_tor_ent != world)
		T_Damage (p, b, att, JBM_FLY_DMG);
	else
	{
		b.jbm_hit_t = time + 0.4;
		T_Damage (p, b, att, JBM_RIDER_DMG);
	}
	fg_inflicting = 0;
	JBM_Knock (p, b.origin, JBM_BIKE_KNOCK);
	JBM_Snd (b, "johnbomb/smack.wav", 1, ATTN_NORM, 0.9 + random () * 0.2);
	JBM_Snd (b, "bikes/bell_ring.wav", 1, ATTN_NORM, 0.95 + random () * 0.1);
	seq = b.owner;
	if (!b.jbm_chase_t && seq != world && !bm_wasfreed (seq) && seq.jbm_phase == 1 && p.jbm_tor_ent == world)
	{
		p.jbm_suck_t = time + 0.45 + JBM_SUCK_TIME;
		p.jbm_suck_ent = seq;
	}
};

void(entity b) JBM_RiderHitCheck =
{
	local entity p;

	p = find (world, classname, "player");
	while (p)
	{
		if (vlen (p.origin - (b.origin + '0 0 30')) < 54)
			JBM_RiderHit (b, p);
		p = find (p, classname, "player");
	}
};

void() JBM_CycleTouch =
{
	JBM_RiderHit (self, other);
};

// someone to ride at: a random player in range, preferring those caught in the given tornado
entity(entity b, float range, entity tor) JBM_PickVictim =
{
	local entity p, got;
	local float n;

	got = world;
	n = 0;
	p = find (world, classname, "player");
	while (p)
	{
		if (p.health > 0 && !p.bm_obs && vlen (p.origin - b.origin) < range && (tor == world || p.jbm_tor_ent == tor))
		{
			n = n + 1;
			if (random () * n < 1)
				got = p;
		}
		p = find (p, classname, "player");
	}
	return got;
};

// the wave takes them: Wizard of Oz, pedalling round the tornado in mid-air, swooping at whoever is caught in it
void(entity seq) JBM_CycleFly =
{
	local vector goal, hub, c, d;
	local float u, dt, h, r, a, fr, cr, grow, step;
	local entity v;

	self.nextthink = time;
	c = seq.jbm_center;
	if (!self.jbm_fly_t)
	{
		self.jbm_fly_t = time;
		self.jbm_last = time;
		self.jbm_from = self.origin;
		self.jbm_fly_h = 45 + 215 * random ();		// each gets their own height and pace
		self.jbm_fly_dps = 150 + 170 * random ();
		if (self.jbm_dps < 0)
			self.jbm_fly_dps = 0 - self.jbm_fly_dps * 0.7;		// the outer three go the wrong way round
		self.scale = JBM_RIDER_SCALE * 1.3;
		self.jbm_dive_next = time + 1.2 + random () * 2.5;
		JBM_Snd (self, "bikes/bell_ring.wav", 1, ATTN_NORM * 0.5, 0.8 + random () * 0.6);
	}
	dt = time - self.jbm_last;
	self.jbm_last = time;
	cr = 0;		// 0..1 through the crescendo: flat out
	if (seq.jbm_cres_t && time > seq.jbm_cres_t)
		cr = bound (0, (time - seq.jbm_cres_t) / JBM_CRESC, 1);
	grow = 1 + 0.8 * cr;

	// a swoop at someone in the wave
	if (time >= self.jbm_dive_next && !self.jbm_dive_t)
	{
		self.jbm_victim = JBM_PickVictim (self, 900, seq.jbm_tor);
		if (self.jbm_victim != world)
			self.jbm_dive_t = time + 0.75;
		self.jbm_dive_next = time + (1.6 + random () * 2.2) * (1 - 0.6 * cr);
	}
	if (self.jbm_dive_t)
	{
		v = self.jbm_victim;
		if (time >= self.jbm_dive_t || v == world || bm_wasfreed (v) || v.health <= 0 || time < v.jbm_knock_t)
		{
			self.jbm_dive_t = 0;
			self.jbm_fly_t = time;		// glide back onto the circle from here
			self.jbm_from = self.origin;
		}
		else
		{
			d = v.origin - '0 0 26' - self.origin;
			step = (850 + 400 * cr) * dt;
			if (vlen (d) > step)
				d = normalize (d) * step;
			setorigin (self, self.origin + d);
			self.angles_y = vectoyaw (v.origin - self.origin);
			JBM_RiderHitCheck (self);
			return;
		}
	}

	u = (time - self.jbm_fly_t) / JBM_FLY_RISE;
	if (u > 1)
		u = 1;
	u = 1 - (1 - u) * (1 - u);
	self.jbm_ang0 = self.jbm_ang0 + self.jbm_fly_dps * (0.5 + 0.5 * u) * (1 + 2.2 * cr) * dt;
	a = self.jbm_ang0 * 0.0174533;
	h = self.jbm_fly_h * grow + 24 * sin (time * 3.3 + self.jbm_fly_h);
	traceline (c + '0 0 20', c + '0 0 20' + '0 0 1' * (h + 50), TRUE, self);		// under the ceiling
	if (trace_fraction < 1)
		h = trace_endpos_z - c_z - 54;
	if (h < 20)
		h = 20;
	fr = self.jbm_fly_h / 380;
	r = (84 + 150 * fr * sqrt (fr)) * grow + 62;		// just outside the funnel (jbm_tornado.md3's shape)
	hub = c + '0 0 1' * h;
	goal = hub + '1 0 0' * (cos (a) * r) + '0 1 0' * (sin (a) * r);
	traceline (hub, goal, TRUE, self);
	if (trace_fraction < 1)
		goal = trace_endpos + normalize (hub - trace_endpos) * 18;
	setorigin (self, self.jbm_from + (goal - self.jbm_from) * u);
	if (self.jbm_fly_dps > 0)
		self.angles_y = self.jbm_ang0 + 90;
	else
		self.angles_y = self.jbm_ang0 - 90;
	JBM_RiderHitCheck (self);
};

// after the finale: back on the floor, riding people down
void() JBM_CycleChase =
{
	local float dt, want, diff, floor_z, z;
	local vector fwd, nxt, o;

	self.nextthink = time;
	dt = time - self.jbm_last;
	self.jbm_last = time;
	if (time >= self.jbm_chase_t)
	{
		self.jbm_die_t = time;		// the last wipe-out, paychecks flying
		self.solid = SOLID_NOT;
		self.takedamage = DAMAGE_NO;
		self.touch = SUB_Null;
		self.think = JBM_CycleThink;
		if (jbm_fx_splash > 0)
			pointparticles (jbm_fx_splash, self.origin + '0 0 20', '0 0 0', 1);
		return;
	}
	if (self.jbm_victim != world && (bm_wasfreed (self.jbm_victim) || self.jbm_victim.classname != "player" || self.jbm_victim.health <= 0 || self.jbm_victim.deadflag || self.jbm_victim.bm_obs))
	{
		self.jbm_victim = world;
		self.jbm_think_t = 0;
	}
	if (time >= self.jbm_think_t)
	{
		self.jbm_think_t = time + 0.6 + random () * 0.6;
		self.jbm_victim = JBM_PickVictim (self, 1400, world);
		if (random () < 0.12)
			JBM_Snd (self, "bikes/bell_ring.wav", 1, ATTN_NORM, 0.8 + random () * 0.5);
	}
	want = self.angles_y;
	if (self.jbm_victim != world && !bm_wasfreed (self.jbm_victim) && self.jbm_victim.health > 0 && !self.jbm_victim.deadflag && !self.jbm_victim.bm_obs && time >= self.jbm_victim.jbm_knock_t)
		want = vectoyaw (self.jbm_victim.origin - self.origin);
	diff = want - self.angles_y;
	diff = diff - 360 * floor ((diff + 180) / 360);
	self.angles_y = anglemod (self.angles_y + bound (-260 * dt, diff, 260 * dt));
	fwd = '1 0 0' * cos (self.angles_y * 0.0174533) + '0 1 0' * sin (self.angles_y * 0.0174533);
	o = self.origin;
	nxt = o + fwd * (JBM_CHASE_SPEED * dt);
	traceline (o + '0 0 26', nxt + '0 0 26' + fwd * 22, TRUE, self);
	if (trace_fraction < 1)
	{
		self.angles_y = anglemod (self.angles_y + 100 + random () * 160);		// a wall: turn away
		nxt = o;
	}
	// stay on the floor (or fall to it)
	traceline (nxt + '0 0 28', nxt - '0 0 600', TRUE, self);
	floor_z = trace_endpos_z;
	z = o_z - 480 * dt;
	if (z < floor_z)
		z = floor_z;
	nxt_z = z;
	setorigin (self, nxt);
	JBM_RiderHitCheck (self);
};

void(vector org, float count) JBM_MoneyBurst;

void(entity attacker, float damage) JBM_CyclePain =
{
	self.jbm_hit_t = time + 0.4;
	if (attacker != world && attacker.ishuman == 1)
		HitSound_Emit (attacker, 2);
	JBM_Snd (self, "johnbomb/smack.wav", 0.8, ATTN_NORM, 1.05 + random () * 0.15);
};

void() JBM_CycleDie =
{
	local entity att;

	if (self.jbm_die_t)
		return;
	self.jbm_die_t = time;
	self.solid = SOLID_NOT;
	self.takedamage = DAMAGE_NO;
	self.touch = SUB_Null;
	self.think = JBM_CycleThink;
	self.nextthink = time + 0.05;
	att = self.enemy;
	if (att != world && att.classname == "player")
	{
		if (att != self.jbm_thrower && !(((teamplay == 2) || CTF_ENABLED) && self.jbm_thrower != world && self.jbm_thrower.team > 0 && att.team == self.jbm_thrower.team))
			att.frags = att.frags + 1;
		if (att.ishuman == 1)
			HitSound_Emit (att, 3);
	}
	if (jbm_fx_splash > 0)
		pointparticles (jbm_fx_splash, self.origin + '0 0 24', '0 0 40', 1);
	JBM_MoneyBurst (self.origin + '0 0 28', 8);
	JBM_Snd (self, "johnbomb/smack.wav", 1, ATTN_NORM, 0.75 + random () * 0.15);
	JBM_Snd (self, "bikes/bell_ring.wav", 0.9, ATTN_NORM, 0.65);
};

void(entity seq) JBM_StartChase =
{
	self.jbm_chase_t = time + JBM_AFTER - 0.5 + random ();
	self.jbm_fly_t = 0;
	self.jbm_dive_t = 0;
	self.jbm_last = time;
	self.jbm_think_t = 0;
	self.owner = world;
	self.scale = JBM_RIDER_SCALE * 1.15;
	self.solid = SOLID_BBOX;
	setsize (self, '-28 -28 0', '28 28 68');
	self.takedamage = DAMAGE_AIM;
	self.health = JBM_RIDER_HP;
	self.max_health = JBM_RIDER_HP;
	self.th_pain = JBM_CyclePain;
	self.th_die = JBM_CycleDie;
	self.think = JBM_CycleChase;
	self.nextthink = time;
};

void() JBM_CycleThink =
{
	local entity seq;
	local vector p;
	local float a, z;

	self.nextthink = time + 0.05;
	if (self.jbm_die_t)
	{
		if (time >= self.jbm_die_t + 0.9)
			remove (self);
		return;
	}
	seq = self.owner;
	if (seq == world || bm_wasfreed (seq))
	{
		remove (self);
		return;
	}
	if (seq.jbm_phase >= 3)
	{
		JBM_StartChase (seq);
		return;
	}
	if (seq.jbm_phase == 2)
	{
		JBM_CycleFly (seq);
		return;
	}
	self.jbm_ang0 = self.jbm_ang0 + self.jbm_dps * 0.05;
	a = self.jbm_ang0 * 0.0174533;
	// they ride out from the head in the first half second
	z = (time - seq.jbm_t0) / 0.5;
	if (z > 1)
		z = 1;
	p = seq.jbm_center + ('1 0 0' * cos (a) + '0 1 0' * sin (a)) * (self.jbm_rad * z);
	traceline (seq.jbm_center + '0 0 40', p + '0 0 40', TRUE, self);
	if (trace_fraction < 1)		// a narrow place: ride along the wall, not through it
		p = trace_endpos - '0 0 40' + normalize (seq.jbm_center - p) * 18;
	traceline (p + '0 0 40', p - '0 0 120', TRUE, self);
	setorigin (self, trace_endpos);
	if (self.jbm_dps > 0)
		self.angles_y = self.jbm_ang0 + 90;
	else
		self.angles_y = self.jbm_ang0 - 90;
	JBM_RiderHitCheck (self);
};

void(entity seq, float ang, float radius, float dps) JBM_SpawnCycle =
{
	local entity b;

	b = spawn ();
	b.classname = "jbm_cycle";
	b.owner = seq;
	b.jbm_thrower = seq.owner;
	b.movetype = MOVETYPE_NOCLIP;
	b.solid = SOLID_TRIGGER;
	setmodel (b, "progs/paycheck_rider_hd.spr32");
	b.scale = JBM_RIDER_SCALE;
	setsize (b, '-26 -26 0', '26 26 64');
	b.jbm_ang0 = ang;
	b.jbm_rad = radius;
	b.jbm_dps = dps;
	b.customizeentityforclient = JBM_RiderCustomize;
	b.touch = JBM_CycleTouch;
	b.think = JBM_CycleThink;
	b.nextthink = time + 0.01;
	setorigin (b, seq.jbm_center);
};

// ---------------------------------------------------------------- phase 2: the water tornado

void() JBM_TornadoThink =
{
	local entity seq, e;
	local float u, age, cr;

	seq = self.owner;
	if (seq == world || bm_wasfreed (seq))
	{
		remove (self);
		return;
	}
	self.nextthink = time + 0.05;
	cr = 0;
	if (seq.jbm_cres_t && time > seq.jbm_cres_t)
		cr = bound (0, (time - seq.jbm_cres_t) / JBM_CRESC, 1);
	self.jbm_burn = cr;		// how far through the crescendo (the players inside read it)
	age = time - self.jbm_t0;
	u = age / 0.8;
	if (u > 1)
		u = 1;
	self.scale = (0.15 + 0.85 * (1 - (1 - u) * (1 - u))) * (1 + 0.9 * cr * cr * (3 - 2 * cr));		// ... then it swells
	self.frame = floor (time * 20) - 16 * floor (floor (time * 20) / 16);
	self.angles_y = anglemod (self.angles_y + 26);
	if (time >= self.jbm_next)
	{
		self.jbm_next = time + 0.1;
		u = jbm_fx_tornado_deep;
		if (u > 0)
			pointparticles (u, self.origin + '0 0 8', '0 0 60', 2);
		// grab everyone near enough who can see it (including flying John Birds: yank pilot out of flight!)
		e = findradius (self.origin + '0 0 40', JBM_TOR_R * (1 + 0.45 * cr));
		while (e)
		{
			if (e.classname == "player" && e.health > 0 && !e.deadflag && e.jbm_tor_ent != self && !e.bm_obs
				&& !Veh_Driving (e) && e.veh_ride == world && !MMTank_Driving (e) && !RocketRider_Flying (e) && !FD_Flying (e) && !EricCannon_Active (e))
			{
				local vector check_org;
				check_org = JohnBird_Flying (e) ? (e.jb_vehicle.origin + '0 0 24') : e.origin;
				traceline (self.origin + '0 0 48', check_org, TRUE, self);
				if (trace_fraction >= 1)
				{
					if (JohnBird_Flying (e))
					{
						local entity bird;
						bird = e.jb_vehicle;
						if (bird != world && !bm_wasfreed (bird))
						{
							fg_inflicting = FG_JOHNBOMB;
							T_Damage (bird, self, JBM_Attacker (self.owner), 45);
							fg_inflicting = 0;
							if (e.jb_vehicle == bird && !bm_wasfreed (bird))
								JB_Leave (bird, bird.origin + '0 0 20', '0 0 80', FALSE);
						}
						JBM_Spray (e);
					}
					e.jbm_tor_ent = self;
					e.jbm_tor_ang = vectoyaw (e.origin - self.origin);
					e.jbm_tor_r = vlen ((e.origin - self.origin) - '0 0 1' * (e.origin_z - self.origin_z));
					e.jbm_tor_z = e.origin_z - self.origin_z;
					e.jbm_tor_t0 = time;
					e.jbm_tor_hurt = time + 0.5;
					e.jbm_suck_t = 0;
					if (!e.jbm_dcp)
					{
						e.jbm_dcp = TRUE;
						e.disableclientprediction = 1;		// the server flies them: no prediction fighting it online
					}
				}
			}
			e = e.chain;
		}
	}
};

entity(entity seq) JBM_SpawnTornado =
{
	local entity t;

	t = spawn ();
	t.classname = "jbm_tornado";
	t.owner = seq;
	t.movetype = MOVETYPE_NONE;
	t.solid = SOLID_NOT;
	setmodel (t, "progs/jbm_tornado.md3");
	t.skin = 2;		// deep blue
	t.scale = 0.15;
	t.alpha = 0.5;		// you fight inside it: see through the water
	t.effects = EF_FULLBRIGHT;
	setorigin (t, seq.jbm_center - '0 0 4');
	t.jbm_t0 = time;
	t.think = JBM_TornadoThink;
	t.nextthink = time + 0.01;
	return t;
};

void(entity p, float fling) JBM_TornadoRelease =
{
	local vector d;

	if (p.jbm_tor_ent == world)
		return;
	if (fling && !bm_wasfreed (p.jbm_tor_ent))
	{
		d = p.origin - p.jbm_tor_ent.origin;
		d_z = 0;
		p.velocity = normalize (d) * 300 + '0 0 300';		// flung, but not across the map into the lava
	}
	p.jbm_tor_ent = world;
	if (p.jbm_dcp)
	{
		p.jbm_dcp = FALSE;
		p.disableclientprediction = 0;
	}
};

// ---------------------------------------------------------------- floating Win98 BABES FOLDERs & John head grenades

void(entity f, entity p) JBM_FolderHit =
{
	if (p.classname != "player" || p.health <= 0 || !p.takedamage || p.bm_obs)
		return;
	if (time < f.jbm_next)
		return;
	f.jbm_next = time + 0.8;
	f.frame = 1;
	sound7 (f, CHAN_AUTO, "weapons/tink1.wav", 0.9, ATTN_NORM, SNDSPD * (0.95 + random () * 0.2));
	fg_inflicting = FG_JOHNBOMB;
	T_Damage (p, f, JBM_Attacker (f.owner), JBM_FOLDER_DMG);
	fg_inflicting = 0;
};

void() JBM_FolderTouch =
{
	JBM_FolderHit (self, other);
};

void() JBM_FolderThink =
{
	local entity seq, p;
	local float u, cr, r, h, a, grow;
	local vector hub, goal;

	seq = self.owner;
	if (seq == world || bm_wasfreed (seq) || seq.jbm_phase >= 3)
	{
		if (jbm_fx_splash > 0)
			pointparticles (jbm_fx_splash, self.origin, '0 0 20', 1);
		remove (self);
		return;
	}
	self.nextthink = time + 0.05;
	cr = 0;
	if (seq.jbm_cres_t && time > seq.jbm_cres_t)
		cr = bound (0, (time - seq.jbm_cres_t) / JBM_CRESC, 1);
	grow = 1 + 0.7 * cr;

	u = (time - self.jbm_t0) / 0.65;
	if (u > 1)
		u = 1;
	u = 1 - (1 - u) * (1 - u);

	self.jbm_ang0 = self.jbm_ang0 + self.jbm_dps * (1 + 0.8 * (seq.jbm_phase == 2) + 1.4 * cr) * 0.05;
	a = self.jbm_ang0 * 0.0174533;
	if (seq.jbm_phase == 2)
	{
		r = (self.jbm_rad + 30) * grow;
		h = (self.jbm_rise + 55) * grow + 22 * sin (time * 3.8 + self.jbm_ang0);
	}
	else
	{
		r = self.jbm_rad * u;
		h = 26 + (self.jbm_rise - 26) * u + 16 * sin (time * 3.1 + self.jbm_ang0);
	}
	traceline (seq.jbm_center + '0 0 20', seq.jbm_center + '0 0 20' + '0 0 1' * (h + 24), TRUE, self);
	if (trace_fraction < 1)
		h = trace_endpos_z - seq.jbm_center_z - 28;
	if (h < 18)
		h = 18;
	hub = seq.jbm_center + '0 0 1' * h;
	goal = hub + ('1 0 0' * cos (a) + '0 1 0' * sin (a)) * r;
	traceline (hub, goal, TRUE, self);
	if (trace_fraction < 1)
		goal = trace_endpos + normalize (hub - trace_endpos) * 18;
	setorigin (self, goal);
	self.angles_y = anglemod (self.jbm_ang0 + 90);
	self.angles_x = 14 * sin (time * 3.2 + self.jbm_rad);
	self.angles_z = 12 * cos (time * 2.7 + self.jbm_rise);

	p = find (world, classname, "player");
	while (p)
	{
		if (vlen (p.origin - self.origin) < 34)
			JBM_FolderHit (self, p);
		p = find (p, classname, "player");
	}

	if (time >= self.jbm_think_t)
	{
		self.jbm_think_t = time + (0.55 + random () * 0.65) * (1 - 0.35 * (seq.jbm_phase == 2));
		self.frame = 1 - self.frame;
		if (random () < 0.35)
			sound7 (self, CHAN_AUTO, "weapons/tink1.wav", 0.55, ATTN_NORM, SNDSPD * (0.9 + random () * 0.25));
	}
};

void(entity seq) JBM_SpawnFolders =
{
	local float i, v;
	local entity f;

	i = 0;
	while (i < JBM_FOLDERS)
	{
		f = spawn ();
		f.classname = "jbm_folder";
		f.owner = seq;
		f.movetype = MOVETYPE_NOCLIP;
		f.solid = SOLID_TRIGGER;
		v = i - 3 * floor (i / 3) + 1;
		setmodel (f, BabesFolder_ModelFor (v));
		setsize (f, '-14 -14 -12', '14 14 12');
		f.scale = 1.15;
		f.frame = floor (random () * 2);
		f.jbm_t0 = time;
		f.jbm_ang0 = i * (360 / JBM_FOLDERS) + random () * 20;
		f.jbm_rad = 95 + random () * 155;
		f.jbm_rise = 40 + random () * 115;
		f.jbm_dps = (85 + random () * 90);
		if (random () < 0.5)
			f.jbm_dps = 0 - f.jbm_dps;
		f.jbm_think_t = time + 0.3 + random () * 0.6;
		setorigin (f, seq.jbm_center + '0 0 28');
		f.touch = JBM_FolderTouch;
		f.think = JBM_FolderThink;
		f.nextthink = time + 0.05;
		i = i + 1;
	}
};

void() JBM_HeadGrenPop =
{
	local entity att;

	if (self.jbm_die_t)
		return;
	self.jbm_die_t = time;
	self.movetype = MOVETYPE_NONE;
	self.takedamage = DAMAGE_NO;
	self.solid = SOLID_NOT;
	self.touch = SUB_Null;
	att = self.jbm_thrower;
	if (att == world || bm_wasfreed (att) || att.classname != "player")
		att = self;
	fg_inflicting = FG_JOHNBOMB;
	T_RadiusDamage (self, att, JBM_HEADGREN_DMG, world);
	fg_inflicting = 0;
	JG_Splash ();
};

void() JBM_HeadGrenTouch =
{
	if (other.classname != "player" || other.health <= 0 || !other.takedamage || other.bm_obs)
		return;
	JBM_HeadGrenPop ();
};

void(entity attacker, float damage) JBM_HeadGrenPain =
{
	self.jbm_dps = self.jbm_dps * 1.15;
};

void() JBM_HeadGrenDie =
{
	if (self.enemy != world && self.enemy.ishuman == 1)
		HitSound_Emit (self.enemy, 2);
	JBM_HeadGrenPop ();
};

void() JBM_HeadGrenThink =
{
	local entity seq, p;
	local float cr, grow, a, r, h, fr;
	local vector hub, goal;

	if (self.jbm_die_t)
		return;
	seq = self.owner;
	if (seq == world || bm_wasfreed (seq) || seq.jbm_phase >= 3)
	{
		JBM_HeadGrenPop ();
		return;
	}
	self.nextthink = time + 0.05;
	cr = 0;
	if (seq.jbm_cres_t && time > seq.jbm_cres_t)
		cr = bound (0, (time - seq.jbm_cres_t) / JBM_CRESC, 1);
	grow = 1 + 0.8 * cr;

	self.jbm_ang0 = self.jbm_ang0 + self.jbm_dps * (1 + 1.6 * cr) * 0.05;
	a = self.jbm_ang0 * 0.0174533;
	h = self.jbm_rise * grow + 20 * sin (time * 3.4 + self.jbm_ang0);
	traceline (seq.jbm_center + '0 0 20', seq.jbm_center + '0 0 20' + '0 0 1' * (h + 24), TRUE, self);
	if (trace_fraction < 1)
		h = trace_endpos_z - seq.jbm_center_z - 28;
	if (h < 28)
		h = 28;
	fr = self.jbm_rise / 380;
	r = (84 + 150 * fr * sqrt (fr)) * grow + 24 + self.jbm_rad;
	hub = seq.jbm_center + '0 0 1' * h;
	goal = hub + ('1 0 0' * cos (a) + '0 1 0' * sin (a)) * r;
	traceline (hub, goal, TRUE, self);
	if (trace_fraction < 1)
		goal = trace_endpos + normalize (hub - trace_endpos) * 18;
	setorigin (self, goal);
	self.angles_y = anglemod (self.angles_y + self.jbm_fly_dps * 0.05);
	self.angles_x = 18 * sin (time * 4.0 + self.jbm_rad);

	p = find (world, classname, "player");
	while (p)
	{
		if (p.health > 0 && p.takedamage && !p.bm_obs && vlen (p.origin - self.origin) < 34)
		{
			JBM_HeadGrenPop ();
			return;
		}
		p = find (p, classname, "player");
	}
};

void(entity seq) JBM_SpawnHeadGrenades =
{
	local float i;
	local entity g;

	i = 0;
	while (i < JBM_HEADGRENS)
	{
		g = spawn ();
		g.classname = "jbm_headgren";
		g.owner = seq;
		g.jbm_thrower = seq.owner;
		g.movetype = MOVETYPE_NOCLIP;
		g.solid = SOLID_BBOX;
		if (i - 2 * floor (i / 2) == 0)
		{
			setmodel (g, "progs/johnhead3d.md3");
			g.scale = 1.15;
		}
		else
		{
			setmodel (g, "progs/grenade.mdl");
			g.scale = 1.45;
		}
		setsize (g, '-14 -14 -14', '14 14 14');
		g.takedamage = DAMAGE_YES;
		g.health = 20;
		g.max_health = 20;
		g.th_pain = JBM_HeadGrenPain;
		g.th_die = JBM_HeadGrenDie;
		g.touch = JBM_HeadGrenTouch;
		g.jbm_ang0 = i * (360 / JBM_HEADGRENS) + 18;
		g.jbm_rise = 60 + i * 44;
		g.jbm_rad = crandom () * 28;
		g.jbm_dps = 135 + random () * 90;
		if (i - 2 * floor (i / 2) == 1)
			g.jbm_dps = 0 - g.jbm_dps;
		g.jbm_fly_dps = 240 + random () * 180;
		setorigin (g, seq.jbm_center + '0 0 60');
		g.think = JBM_HeadGrenThink;
		g.nextthink = time + 0.05;
		i = i + 1;
	}
};

// ---------------------------------------------------------------- the whole show

// mid-show the head lifts off and spins; it rides in the wave; in the crescendo it swells enormous
// (jbm_t0 here: when it left the ground; jbm_cres_t / jbm_end_t: set once the wave is up)
void() JBM_FloatThink =
{
	local float u, dt, cr, h;

	self.nextthink = time;
	dt = time - self.jbm_last;
	self.jbm_last = time;
	u = (time - self.jbm_t0) / (JBM_P1 - JBM_FLOAT_AT);
	if (u > 1)
		u = 1;
	cr = 0;
	if (self.jbm_cres_t && time > self.jbm_cres_t)
		cr = bound (0, (time - self.jbm_cres_t) / JBM_CRESC, 1);
	self.jbm_spin = self.jbm_spin + (240 + 1100 * u * u + 1100 * cr) * dt;
	h = 13 + self.jbm_rise * (1 - (1 - u) * (1 - u) * (1 - u)) + 3 * sin (time * 7) + 110 * cr;
	if (h > self.jbm_top)
		h = self.jbm_top;
	setorigin (self, self.jbm_center + '0 0 1' * h);
	self.scale = 0.24 + 0.20 * u + 0.62 * cr * cr;
	if (jbm_fx_levitate > 0)
		pointparticles (jbm_fx_levitate, self.origin - '0 0 14', '0 0 20', 1);
};

void(entity seq, entity head) JBM_StartFloat =
{
	if (head == world || bm_wasfreed (head) || head.jbm_vis == world)
		return;
	traceline (seq.jbm_center + '0 0 16', seq.jbm_center + '0 0 600', TRUE, head);
	head.jbm_top = trace_endpos_z - seq.jbm_center_z - 40;		// not through the ceiling
	if (head.jbm_top < 24)
		head.jbm_top = 24;
	head.jbm_rise = bound (16, head.jbm_top - 10, JBM_FLOAT_H);
	head.classname = "jbm_float";
	head.jbm_center = seq.jbm_center;
	head.jbm_t0 = time;
	head.jbm_last = time;
	head.jbm_cres_t = 0;
	head.scale = 0.24;
	head.think = JBM_FloatThink;
	head.nextthink = time;
	// keep the head-only sprite (no hairspray cans strapped back on after phase 1 blasted them off)
	setmodel (head.jbm_vis, "progs/jbm_head.spr32");
	head.jbm_vis.frame = 1;
	head.jbm_vis.customizeentityforclient = JBM_ShowAll;
	head.jbm_vis.effects = EF_DIMLIGHT;
	sound7 (head, CHAN_AUTO, "johnbomb/floating.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	dprint ("jbm: floating\n");
};

// ---------------------------------------------------------------- the money

// bills and coins drifting down: bills flutter, everything settles slowly
void() JBM_BillThink =
{
	local float age, f, base;
	local vector v;

	age = time - self.jbm_t0;
	if (age >= self.jbm_end_t)
	{
		remove (self);
		return;
	}
	self.nextthink = time + 0.1;
	if (age > self.jbm_end_t - 1.2)
		self.alpha = bound (0.05, (self.jbm_end_t - age) / 1.2, 1);
	if (self.jbm_n)		// lying on the floor
		return;
	v = self.velocity;
	v_x = v_x * 0.86 + sin (time * 5.2 + self.jbm_ang0) * 16;
	v_y = v_y * 0.86 + cos (time * 4.4 + self.jbm_ang0) * 16;
	if (v_z > -48)
		v_z = v_z - 55;
	if (v_z < -48)
		v_z = v_z * 0.75 - 12;
	traceline (self.origin, self.origin + v * 0.11, TRUE, self);
	if (trace_fraction < 1)
	{
		if (trace_plane_normal_z > 0.7)
		{
			self.jbm_n = 1;
			self.velocity = '0 0 0';
			setorigin (self, trace_endpos + '0 0 2');
			return;
		}
		v_x = 0 - v_x * 0.3;
		v_y = 0 - v_y * 0.3;
		v_z = bound (-48, v_z, 0);
	}
	self.velocity = v;
	base = self.jbm_rad;
	f = floor (age * 10 + self.jbm_ang0);
	self.frame = base + (f - 8 * floor (f / 8));
};

void(vector org, float count) JBM_MoneyBurst =
{
	local float i, r;
	local entity c;

	i = 0;
	while (i < count)
	{
		c = spawn ();
		c.classname = "jbm_bill";
		c.movetype = MOVETYPE_NOCLIP;
		c.solid = SOLID_NOT;
		setmodel (c, "progs/kyle_cash.spr32");
		r = random ();
		if (r < 0.75)
			c.jbm_rad = 0;		// $100 bills
		else if (r < 0.87)
			c.jbm_rad = 8;
		else
			c.jbm_rad = 16;
		c.scale = 0.24 + random () * 0.12;
		if (c.jbm_rad)
			c.scale = c.scale * 0.55;
		else
			c.colormod = '0.62 0.82 0.55';		// banknote green (fullbright alone washed them white)
		c.frame = c.jbm_rad + floor (random () * 8);
		c.effects = EF_FULLBRIGHT;
		setorigin (c, org + '1 0 0' * (crandom () * 20) + '0 1 0' * (crandom () * 20) + '0 0 1' * (random () * 20));
		c.velocity = '1 0 0' * (crandom () * 620) + '0 1 0' * (crandom () * 620) + '0 0 1' * (60 + random () * 560);
		c.jbm_ang0 = random () * 40;
		c.jbm_t0 = time;
		c.jbm_end_t = JBM_AFTER - 1 + random () * 2.5;
		c.think = JBM_BillThink;
		c.nextthink = time + 0.1;
		i = i + 1;
	}
};

string(float n) JBM_CrazySound =
{
	if (n == 0)
		return "johnbomb/crazy0.wav";
	else if (n == 1)
		return "johnbomb/crazy1.wav";
	else if (n == 2)
		return "johnbomb/crazy2.wav";
	else if (n == 3)
		return "johnbomb/crazy3.wav";
	else if (n == 4)
		return "johnbomb/crazy4.wav";
	else if (n == 5)
		return "johnbomb/crazy5.wav";
	else if (n == 6)
		return "johnbomb/crazy6.wav";
	else if (n == 7)
		return "johnbomb/crazy7.wav";
	else if (n == 8)
		return "johnbomb/crazy8.wav";
	else if (n == 9)
		return "johnbomb/crazy9.wav";
	else if (n == 10)
		return "johnbomb/crazy10.wav";
	else if (n == 11)
		return "johnbomb/crazy11.wav";
	else if (n == 12)
		return "johnbomb/crazy12.wav";
	return "johnbomb/crazy13.wav";
};

// one wild clip from one of the flying riders (so it whirls round your ears), never the same one twice running
void(entity seq, float pitch) JBM_Crazy =
{
	local entity e, from;
	local float n, k, i;

	from = seq;
	k = floor (random () * 6);
	i = 0;
	e = find (world, classname, "jbm_cycle");
	while (e)
	{
		if (e.owner == seq)
		{
			if (i <= k)
				from = e;
			i = i + 1;
		}
		e = find (e, classname, "jbm_cycle");
	}
	n = floor (random () * JBM_CRAZY_N);
	if (n == seq.jbm_crazy_last)
		n = n + 1;
	if (n >= JBM_CRAZY_N)
		n = 0;
	seq.jbm_crazy_last = n;
	sound7 (from, CHAN_AUTO, JBM_CrazySound (n), 0.75, ATTN_NORM * 0.75, SNDSPD * pitch);
};

// the end: the swollen head goes off with a Rocket Launcher explosion and it rains money
void(entity seq, entity head) JBM_Finale =
{
	local entity e, att, expl, oldself;
	local vector org;
	local float pc;

	att = JBM_Attacker (seq);
	org = seq.jbm_center + '0 0 90';
	if (head != world && !bm_wasfreed (head))
		org = head.origin;
	e = find (world, classname, "player");
	while (e)
	{
		if (e.jbm_tor_ent == seq.jbm_tor && seq.jbm_tor != world)
			JBM_TornadoRelease (e, TRUE);
		e = find (e, classname, "player");
	}
	if (seq.jbm_tor)
		remove (seq.jbm_tor);
	seq.jbm_tor = world;

	pc = pointcontents (org);
	if (pc == CONTENT_SLIME)
		sendParticle ("slimesplash", org, VEC_ORIGIN, 1, 0);
	else if (autocvar_effects_classic_explosion == 1)
		sendParticle ("rocket_explo_classic", org, VEC_ORIGIN, 1, 0);
	else
		sendParticle ("rocket_explosion", org, VEC_ORIGIN, 1, 0);

	if (jbm_fx_money > 0)
		pointparticles (jbm_fx_money, org, '0 0 0', 3);
	JBM_MoneyBurst (org, JBM_MONEY_N);
	sound7 (seq, CHAN_AUTO, "johnbomb/money.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	if (pc == CONTENT_WATER || pc == CONTENT_SLIME || pc == CONTENT_LAVA)
	{
		sound7 (seq, CHAN_WEAPON, "weapons/xpld_wat.wav", 1, ATTN_NORM, SNDSPD - 10);
		sound7 (seq, CHAN_AUTO, "weapons/explodedist.wav", 0.5, 0.4, SNDSPD - 10);
	}
	else
	{
		sound7 (seq, CHAN_WEAPON, "weapons/r_exp3.wav", 1, ATTN_NORM, SNDSPD);
		sound7 (seq, CHAN_AUTO, "weapons/explodedist.wav", 0.3, 0.4, SNDSPD);
	}
	sound7 (seq, CHAN_BODY, "johnbomb/hello_ghost.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	JBM_Snd (seq, "kyle/cash_register.wav", 1, ATTN_NORM * 0.80, 1);

	expl = spawn ();
	expl.classname = "jbm_rocket_exp";
	setorigin (expl, org);
	oldself = self;
	self = expl;
	sparklers (0);
	BecomeExplosion ();
	self = oldself;

	fg_inflicting = FG_JOHNBOMB;
	T_RadiusDamage (seq, att, JBM_FINALE_DMG, world);
	fg_inflicting = 0;
	JBM_Quake (seq.jbm_center, 3.5);
	if (head != world && !bm_wasfreed (head))
		remove (head);		// its double sees its owner gone and goes too
	seq.jbm_head = world;
	dprint ("jbm: money\n");
};

void() JBM_SeqThink =
{
	local float t, k, yaw, cr;
	local entity e, head;
	local vector org;

	self.nextthink = time + 0.05;
	if (self.wd_jbm_paused)
		return;
	t = time - self.jbm_t0;
	head = self.jbm_head;
	org = self.jbm_center;
	cr = 0;
	if (self.jbm_cres_t && time > self.jbm_cres_t)
		cr = bound (0, (time - self.jbm_cres_t) / JBM_CRESC, 1);

	if (self.jbm_phase == 1 || self.jbm_phase == 2)
	{
		if (self.jbm_phase == 1)
			JBM_Quake (org, 1.7 - 0.7 * (t / JBM_P1));
		else
			JBM_Quake (org, 0.75 + 1.4 * cr);
		JBM_QuakeDust (self, org, 260);
	}

	// phase 1: the cans fly off in waves over the first 1.5 s; every third one corkscrews round the head
	if (self.jbm_phase == 1)
	{
		while (self.jbm_n < self.cnt && self.jbm_n < (t / 1.5 + 0.2) * self.cnt)
		{
			k = self.jbm_n;
			if (k - 3 * floor (k / 3) == 2)
				JBM_LaunchSpiral (self, k);
			else
			{
				yaw = k * 137.5 + random () * 20;		// golden-angle spread, never two the same way
				JBM_LaunchCan (self, org + '0 0 22', yaw, -8 + random () * 40, k);
			}
			if (k - 6 * floor (k / 6) == 0)
				JBM_Snd (self, "johnbomb/can_launch.wav", 0.9, ATTN_NORM, 0.9 + random () * 0.25);
			self.jbm_n = self.jbm_n + 1;
		}
		// the hairspray cloud: anyone standing close gets it in the eyes
		if (time >= self.jbm_think_t)
		{
			self.jbm_think_t = time + 0.4;
			if (jbm_fx_spray > 0)
				pointparticles (jbm_fx_spray, org + '0 0 40', '0 0 40', 10);
			e = find (world, classname, "player");
			while (e)
			{
				if (vlen (e.origin - org) < JBM_CLOUD_R)
				{
					traceline (org + '0 0 40', e.origin, TRUE, self);
					if (trace_fraction >= 1)
						JBM_Spray (e);
				}
				e = find (e, classname, "player");
			}
		}
		if (!self.jbm_floated && t >= JBM_FLOAT_AT)
		{
			self.jbm_floated = TRUE;
			JBM_StartFloat (self, head);
		}
		if (time >= self.jbm_next && t < JBM_FLOAT_AT - 0.6)		// nothing talks over FLOATING
		{
			self.jbm_next = time + 1.15 + random () * 0.5;
			sound7 (self, CHAN_VOICE, JBM_VoiceLine (), 0.75, ATTN_NORM * 0.85, SNDSPD * (0.95 + random () * 0.1));
		}
		if (t >= JBM_P1)
		{
			self.jbm_phase = 2;
			dprint ("jbm: tornado\n");
			self.jbm_tor = JBM_SpawnTornado (self);
			JBM_SpawnHeadGrenades (self);
			self.jbm_cres_t = time + JBM_P2 - JBM_CRESC;
			self.jbm_end_t = time + JBM_P2;
			if (head != world && !bm_wasfreed (head))
				head.jbm_cres_t = self.jbm_cres_t;
			self.jbm_swell_t = self.jbm_end_t - JBM_SWELL;
			sound7 (self, CHAN_BODY, "johnbomb/tornado.wav", 0.55, ATTN_NORM * 0.80, SNDSPD);
			if (self.jbm_boom_snd == 3)		// the blast already had the slow talk
				sound7 (self, CHAN_AUTO, "johnbomb/explode.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
			else
				sound7 (self, CHAN_AUTO, "johnbomb/wave.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
			// in the water: John's clone army, one now, one halfway
			sound7 (self, CHAN_ITEM, "johnbomb/army1.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
			self.jbm_army_t = time + JBM_P2 * 0.4;
			if (jbm_fx_splash > 0)
				pointparticles (jbm_fx_splash, org + '0 0 8', '0 0 0', 3);
		}
		return;
	}
	// phase 2: the tornado, ending in the crescendo
	if (self.jbm_phase == 2)
	{
		if (self.jbm_army_t && time >= self.jbm_army_t)
		{
			self.jbm_army_t = 0;
			sound7 (self, CHAN_ITEM, "johnbomb/army2.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
		}
		if (self.jbm_cres_t && !self.jbm_floated)
			self.jbm_floated = TRUE;
		if (cr > 0 && self.jbm_floated < 2)
		{
			// everything starts to slow down
			self.jbm_floated = 2;
			sound7 (self, CHAN_AUTO, "johnbomb/wave.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD * 0.68);
			sound7 (self, CHAN_ITEM, "johnbomb/army1.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD * 0.55);
			dprint ("jbm: crescendo\n");
		}
		if (self.jbm_swell_t && time >= self.jbm_swell_t)
		{
			self.jbm_swell_t = 0;
			sound7 (self, CHAN_VOICE, "johnbomb/swell.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
		}
		if (time >= self.jbm_crazy_t && time < self.jbm_end_t - 0.5)
		{
			self.jbm_crazy_t = time + 0.3 + random () * 0.25 + 0.15 * cr;
			JBM_Crazy (self, (0.88 + random () * 0.3) * (1 - 0.55 * cr));		// slower and slower
		}
		if (time >= self.jbm_end_t)
		{
			self.jbm_phase = 3;		// the riders see this and drop into the chase
			JBM_Finale (self, head);
			self.nextthink = time + 1.5;
		}
		return;
	}
	remove (self);
};

void() JBM_Detonate =
{
	local entity seq, att;
	local vector org;
	local float fx;

	org = self.origin;
	traceline (org + '0 0 8', org - '0 0 200', TRUE, self);
	org = trace_endpos;
	att = JBM_Attacker (self);
	dprint ("jbm: BOOM at ", vtos (org), "\n");

	seq = spawn ();
	seq.classname = "jbm_seq";
	seq.owner = self.owner;
	seq.jbm_center = org;
	setorigin (seq, org + '0 0 24');
	seq.jbm_t0 = time;
	seq.jbm_phase = 1;
	seq.cnt = JBM_CANS;
	seq.jbm_next = time + 0.35;
	seq.think = JBM_SeqThink;
	seq.nextthink = time + 0.05;

	// the blast
	fx = jbm_fx_boom;
	if (fx > 0)
		pointparticles (fx, org + '0 0 20', '0 0 0', 1);
	sendParticle ("grenade_explosion_nodebris", org + '0 0 16', VEC_ORIGIN, 1, 0);
	sound7 (seq, CHAN_WEAPON, "johnbomb/boom.wav", 0.7, ATTN_NORM * 0.85, SNDSPD);
	// one of four blast sounds, drawn per bomb
	seq.jbm_boom_snd = floor (random () * 4);
	if (seq.jbm_boom_snd == 1)
		sound7 (seq, CHAN_AUTO, "johnbomb/hello_wind.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	else if (seq.jbm_boom_snd == 2)
		sound7 (seq, CHAN_AUTO, "johnbomb/hello_ghost.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	else if (seq.jbm_boom_snd == 3)
		sound7 (seq, CHAN_AUTO, "johnbomb/wave.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	else
		sound7 (seq, CHAN_AUTO, "johnbomb/explode.wav", 1, ATTN_NORM * JBM_BIG_ATTN, SNDSPD);
	dprint ("jbm: blast sound ", ftos (seq.jbm_boom_snd), "\n");
	sound7 (self, CHAN_ITEM, "johnbomb/quake.wav", 0.6, ATTN_NORM * 0.80, SNDSPD);
	fg_inflicting = FG_JOHNBOMB;
	T_RadiusDamage (self, att, JBM_BLAST_DMG, world);
	fg_inflicting = 0;

	// the head stays, sooty, on the ground for the rest of the show
	self.classname = "jbm_head";
	self.movetype = MOVETYPE_NONE;
	self.solid = SOLID_NOT;
	self.touch = SUB_Null;
	// (the physics entity stays hidden; its vibrating double changes into the sooty head)
	setmodel (self.jbm_vis, "progs/jbm_head.spr32");
	self.jbm_vis.customizeentityforclient = JBM_ShowAll;		// not SUB_Null: a void customize returns 0 = hidden (bryan.qc)
	self.jbm_vis.frame = 1;
	self.jbm_vis.effects = 0;
	self.scale = 0.22;
	self.velocity = '0 0 0';
	self.think = SUB_Null;
	self.nextthink = 0;
	setorigin (self, org + '0 0 13');
	sound (self, CHAN_BODY, "misc/null.wav", 1, ATTN_NORM);		// the fuse hiss
	seq.jbm_head = self;

	JBM_SpawnCycle (seq, 0, JBM_ORBIT_R, JBM_ORBIT_DPS);
	JBM_SpawnCycle (seq, 120, JBM_ORBIT_R, JBM_ORBIT_DPS);
	JBM_SpawnCycle (seq, 240, JBM_ORBIT_R, JBM_ORBIT_DPS);
	JBM_SpawnCycle (seq, 60, JBM_ORBIT_R2, 0 - JBM_ORBIT_DPS * 0.8);
	JBM_SpawnCycle (seq, 180, JBM_ORBIT_R2, 0 - JBM_ORBIT_DPS * 0.8);
	JBM_SpawnCycle (seq, 300, JBM_ORBIT_R2, 0 - JBM_ORBIT_DPS * 0.8);
	JBM_SpawnFolders (seq);
};

// ---------------------------------------------------------------- the player: light, hold, throw

// the "throw" sound: one of the user's three John Bird wind-downs, tracking the thrown projectile
void(entity b) JBM_ThrowSound =
{
	local float r;

	r = floor (random () * 3);
	if (r == 0)
		JBM_Snd (b, "johnbomb/throw1.wav", 1, ATTN_NORM * 0.5, 1);
	else if (r == 1)
		JBM_Snd (b, "johnbomb/throw2.wav", 1, ATTN_NORM * 0.5, 1);
	else
		JBM_Snd (b, "johnbomb/throw3.wav", 1, ATTN_NORM * 0.5, 1);
};

void() JBM_Press =
{
	JBM_Precache ();
	if (self.jbm_state != 0 || self.fg_ammo9 < 1)
		return;
	self.jbm_state = 1;
	self.jbm_ign_t = time;
	self.jbm_lit_t = 0;
	self.jbm_want_throw = FALSE;
	self.jbm_launched = FALSE;
	self.jbm_clicked = FALSE;
	self.jbm_trick = 0;
	self.bm_lastshot = time + 2;
	self.attack_finished = time + 0.1;
};

void(entity p) JBM_Launch =
{
	local vector org, vel;
	local float left;

	makevectors (p.v_angle);
	// Crisp grenade-style throw arc from shoulder/eye height so it flies and bounces cleanly
	org = p.origin + p.view_ofs - '0 0 8' + v_forward * 16 + v_right * 6;
	vel = v_forward * JBM_SPEED + v_up * JBM_UP;
	traceline (p.origin + p.view_ofs, org, TRUE, p);
	org = trace_endpos - v_forward * 4;
	vel = vel + p.velocity * 0.35;
	left = p.jbm_lit_t + JBM_FUSE - time;
	if (left < 2.2)
		left = 2.2;
	JBM_SpawnBomb (p, org, vel, left);
	dprint ("jbm: thrown from ", vtos (org), " vel ", vtos (vel), ", ", ftos (left), " s of fuse left\n");
	p.fg_ammo9 = 0;
	if (p.weapon == IT_FUNGUN && p.fg_sel == FG_JOHNBOMB)
		p.currentammo = 0;
	p.jbm_launched = TRUE;
	sound (p, CHAN_WEAPON, "misc/null.wav", 1, ATTN_NORM);		// the fuse hiss leaves with it
};

// out of time (or out of hands): the lit head drops at your feet
void(entity p) JBM_DropLit =
{
	local float left;

	left = p.jbm_lit_t + JBM_FUSE - time;
	if (left < 0.1)
		left = 0.1;
	makevectors ('0 1 0' * p.v_angle_y);
	JBM_SpawnBomb (p, p.origin + '0 0 8' + v_forward * 12, v_forward * 60 + '0 0 120', left);
	p.fg_ammo9 = 0;
	p.jbm_state = 0;
	p.jbm_launched = TRUE;
	p.jbm_threw_t = 0;
	sound (p, CHAN_WEAPON, "misc/null.wav", 1, ATTN_NORM);
};

void() JBM_SwitchAway =
{
	if (self.weapon != IT_FUNGUN || self.fg_sel != FG_JOHNBOMB)
		return;
	self.idletimer = 1;
	self.switchtimer = -5;
	self.weapon = W_BestWeapon ();
	W_SetCurrentAmmo ();
};

void() JBM_Frame =
{
	local float busy, len, lit_off, rel, held;

	if (self.jbm_act_t && time >= self.jbm_act_t)		// after the match has struck (even if it is already thrown)
	{
		self.jbm_act_t = 0;
		if (self.health > 0)
			JBM_Snd (self, "johnbomb/activate.wav", 1, ATTN_NORM * 0.6, 1);
	}
	if (!self.jbm_state)
	{
		// put the empty hand away once fire is let go (holding on must not start firing the next gun)
		if (self.jbm_threw_t > 0 && time >= self.jbm_threw_t + JBM_FOLLOW && self.fg_ammo9 < 1 && !self.button0)
		{
			self.jbm_threw_t = 0;
			JBM_SwitchAway ();
		}
		return;
	}
	busy = (self.health <= 0 || self.deadflag || intermission_running
		|| self.weapon != IT_FUNGUN || self.fg_sel != FG_JOHNBOMB
		|| self.meleeing == 1 || self.throwing == 1 || self.cy_trapped_by != world
		|| FD_Flying (self) || Veh_Driving (self) || JohnBird_Flying (self) || RocketRider_Flying (self)
		|| EricCannon_Active (self) || MMTank_Driving (self) || FlyVeh_Flying (self) || WD_Active (self) || JJ_Active (self) || Binoc_On (self));
	JBVM_Load (JBM_SET);
	lit_off = jbv_ign_lit / jbv_ign_fps;
	len = jbv_ign_count / jbv_ign_fps;
	if (busy)
	{
		if (self.jbm_lit_t && !self.jbm_launched && self.health > 0)
			JBM_DropLit (self);		// put it away lit: it falls out of your hand
		self.jbm_state = 0;
		self.jbm_want_throw = FALSE;
		self.jbm_clicked = FALSE;
		return;
	}
	self.bm_lastshot = time + 1;
	self.attack_finished = time + 0.12;

	// the lighter clicks, then the match strikes and the wick catches
	if (self.jbm_state == 1 && !self.jbm_clicked && time >= self.jbm_ign_t + lit_off - 0.3)
	{
		self.jbm_clicked = TRUE;
		JBM_Snd (self, "johnbomb/click.wav", 1, ATTN_NORM, 1);
	}
	if (self.jbm_state == 1 && !self.jbm_lit_t && time >= self.jbm_ign_t + lit_off)
	{
		self.jbm_lit_t = time;
		JBM_Snd (self, "johnbomb/match.wav", 1, ATTN_NORM, 1);
		self.jbm_act_t = max (time + 0.35, self.jbm_ign_t + 2.25);		// after the wind-down has had its say
		sound7 (self, CHAN_WEAPON, "johnbomb/fuse.wav", 0.6, ATTN_NORM, SNDSPD);
	}
	if (self.jbm_state == 1 && time >= self.jbm_ign_t + len)
	{
		self.jbm_state = 2;
		self.jbm_hold_t = time;
	}
	held = self.button0;
	if (clienttype (self) != FD_CLIENTTYPE_REAL && self.jbm_lit_t && time >= self.jbm_lit_t + JBM_BOT_HOLD)
		held = FALSE;
	if (!held && self.jbm_state < 3)
		self.jbm_want_throw = TRUE;

	// cooked too long: it drops out of the hand at your feet
	if (self.jbm_lit_t && self.jbm_state < 3 && time >= self.jbm_lit_t + JBM_FUSE - JBM_PRE - 0.15)
	{
		centerprint (self, "OOPS\n");
		JBM_DropLit (self);
		self.jbm_threw_t = time - JBM_FOLLOW;		// the hand goes at once
		return;
	}
	if (self.jbm_state == 2 && self.jbm_want_throw)
	{
		self.jbm_state = 3;
		self.jbm_throw_t = time;
		self.jbm_launched = FALSE;
		player_throw1 ();
		self.punchangle_x = -2.0;
	}
	if (self.jbm_state == 3)
	{
		rel = jbv_throw_rel / jbv_throw_fps;
		if (!self.jbm_launched && time >= self.jbm_throw_t + rel)
			JBM_Launch (self);
		if (time >= self.jbm_throw_t + jbv_throw_count / jbv_throw_fps)
		{
			self.jbm_state = 0;
			self.jbm_threw_t = time;
		}
	}
};

// every frame for every player (FunGun_ViewFrame): rider suction and the tornado ride
// hairspray in the eyes wears off: the fog thins, the world stops swimming
void() JBM_SprayFrame =
{
	local float left, a;
	local vector eye;

	left = self.jbm_spray_t - time;
	if (left <= 0 || self.health <= 0)
	{
		if (self.jbm_tinted)
		{
			self.jbm_tinted = FALSE;
			if (self.ishuman == 1)
				stuffcmd (self, "v_cshift 0 0 0 0\n");
		}
		return;
	}
	if (self.ishuman == 1 && time >= self.jbm_tint_t)
	{
		self.jbm_tint_t = time + 0.25;
		self.jbm_tinted = TRUE;
		a = floor (bound (0, left / 1.6, 1) * 105);		// foggy, not blind
		stuffcmd (self, strcat ("v_cshift 232 238 255 ", ftos (a), "\n"));
	}
	if (time >= self.jbm_fx_t && jbm_fx_spray > 0)
	{
		self.jbm_fx_t = time + 0.1;
		makevectors (self.v_angle);
		eye = self.origin + self.view_ofs + v_forward * 34;
		pointparticles (jbm_fx_spray, eye, self.velocity, 1);
	}
	a = bound (0, left / 1.5, 1);
	self.punchangle_z = bound (-5, self.punchangle_z + sin (time * 4.6) * 0.5 * a, 5);
	self.punchangle_x = bound (-4, self.punchangle_x + cos (time * 3.3) * 0.25 * a, 4);
};

void() JBM_PlayerFrame =
{
	local entity seq, tor;
	local vector d, goal;
	local float dist, u, r, h, cr;

	JBM_Frame ();
	JBM_SprayFrame ();
	if (self.health <= 0 || self.deadflag)
	{
		self.jbm_suck_t = 0;
		JBM_TornadoRelease (self, FALSE);
		return;
	}
	// sucked toward the head by a rider
	if (self.jbm_suck_t)
	{
		seq = self.jbm_suck_ent;
		if (time >= self.jbm_suck_t || seq == world || bm_wasfreed (seq) || self.jbm_tor_ent != world)
			self.jbm_suck_t = 0;
		else if (time >= self.jbm_knock_t)		// the bounce first, then the pull
		{
			d = seq.jbm_center + '0 0 24' - self.origin;
			dist = vlen (d);
			if (dist > 36)
			{
				self.velocity = self.velocity * 0.35 + normalize (d) * (JBM_SUCK_SPEED * 0.65) + '0 0 70';
				if (self.flags & FL_ONGROUND)
					self.flags = self.flags - FL_ONGROUND;
			}
			if (jbm_fx_magnet > 0 && time >= self.jbm_fx_t)
			{
				self.jbm_fx_t = time + 0.08;
				pointparticles (jbm_fx_magnet, self.origin + '0 0 20', normalize (d) * 200, 1);
			}
		}
	}
	// spun round inside the water tornado
	tor = self.jbm_tor_ent;
	if (tor != world)
	{
		if (bm_wasfreed (tor) || tor.classname != "jbm_tornado")
		{
			JBM_TornadoRelease (self, FALSE);
			return;
		}
		u = (time - self.jbm_tor_t0) / 1.2;
		if (u > 1)
			u = 1;
		cr = tor.jbm_burn;		// the crescendo: wider, higher, faster
		self.jbm_tor_ang = self.jbm_tor_ang + JBM_TOR_DPS * (0.4 + 0.6 * u) * (1 + 0.4 * cr) * frametime;
		r = self.jbm_tor_r + (JBM_TOR_CORE + 130 * cr - self.jbm_tor_r) * u;
		h = self.jbm_tor_z + (70 + 90 * u + 60 * cr + 26 * sin (time * 3 + self.jbm_tor_r) - self.jbm_tor_z) * u;
		goal = tor.origin + ('1 0 0' * cos (self.jbm_tor_ang * 0.0174533) + '0 1 0' * sin (self.jbm_tor_ang * 0.0174533)) * r + '0 0 1' * h;
		d = (goal - self.origin) * 9;
		if (vlen (d) > 950)
			d = normalize (d) * 950;
		if (time >= self.jbm_knock_t)		// just smacked by a bike: fly with it
			self.velocity = d;
		if (self.flags & FL_ONGROUND)
			self.flags = self.flags - FL_ONGROUND;
		// the view is yours: aim and shoot at each other while you ride it
		if (time >= self.jbm_tor_hurt)
		{
			self.jbm_tor_hurt = time + 0.5;
			fg_inflicting = FG_JOHNBOMB;
			T_Damage (self, tor, JBM_Attacker (tor.owner), 1);
			fg_inflicting = 0;
		}
	}
};

void(entity p) JBM_ResetPlayer =
{
	p.fg_ammo9 = 0;
	p.jbm_state = 0;
	p.jbm_lit_t = 0;
	p.jbm_want_throw = FALSE;
	p.jbm_launched = FALSE;
	p.jbm_threw_t = 0;
	p.jbm_act_t = 0;
	p.jbm_suck_t = 0;
	p.jbm_suck_ent = world;
	p.jbm_knock_t = 0;
	p.jbm_bike_t = 0;
	p.jbm_spray_t = 0;
	if (p.jbm_tinted)
	{
		p.jbm_tinted = FALSE;
		if (p.ishuman == 1)
			stuffcmd (p, "v_cshift 0 0 0 0\n");
	}
	JBM_TornadoRelease (p, FALSE);
};

void(entity p) JBM_PlayerDie =
{
	if (p.jbm_state > 0 && p.jbm_lit_t && !p.jbm_launched)
		JBM_DropLit (p);		// died holding a lit one: it rolls out of the corpse's hand
	JBM_ResetPlayer (p);
};

// ClientDisconnect / observer: drop carried state and detach active hazards from the slot
void(entity p) JBM_ClientGone =
{
	local entity e;

	sound (p, CHAN_WEAPON, "misc/null.wav", 1, ATTN_NORM);
	JBM_ResetPlayer (p);
	e = nextent (world);
	while (e)
	{
		if (e.owner == p && (e.classname == "jbm_bomb" || e.classname == "jbm_seq" || e.classname == "jbm_can" || e.classname == "jbm_spiral"))
			e.owner = world;
		if (e.lastvictim == p && (e.classname == "jbm_can" || e.classname == "jbm_spiral"))
			e.lastvictim = world;
		if (e.jbm_thrower == p && (e.classname == "jbm_cycle" || e.classname == "jbm_headgren"))
			e.jbm_thrower = world;
		e = nextent (e);
	}
};

// ---------------------------------------------------------------- the held model (v_johnbomb_<set>.md3)

void(float k) JBM_Trick =
{
	if (k == 1)
	{
		jbc_skin = jbv_t1_skin; jbc_count = jbv_t1_count; jbc_fps = jbv_t1_fps; jbc_pp = jbv_t1_pp; jbc_back = jbv_t1_back;
	}
	else if (k == 2)
	{
		jbc_skin = jbv_t2_skin; jbc_count = jbv_t2_count; jbc_fps = jbv_t2_fps; jbc_pp = jbv_t2_pp; jbc_back = jbv_t2_back;
	}
	else
	{
		jbc_skin = jbv_t0_skin; jbc_count = jbv_t0_count; jbc_fps = jbv_t0_fps; jbc_pp = jbv_t0_pp; jbc_back = jbv_t0_back;
	}
};

// Pickle_ViewFrame, every frame, for the viewmodel and its quad overlay (is_quad: only reads the player's state).
// In order: the throw, the empty hand dropping away, lighting the wick, the lit hold, the pick-up raise, a trick or
// the rest hold. Same logic as the vote page's preview.
void(entity vm, float is_quad) JBM_ViewFrame =
{
	local entity p;
	local float nt, len, idx, u, k, t, fwd, tl, sw1, sw2, sw3, spd, per;
	local vector vxy;

	p = vm.owner;
	if (p.weapon != IT_FUNGUN || p.fg_sel != FG_JOHNBOMB)
	{
		if (vm.jbmvm_on)
		{
			if (is_quad)
				vm.skin = 1;
			else
				vm.skin = 0;
			vm.origin = '0 0 0';
			vm.angles = '0 0 0';
			vm.jbmvm_on = FALSE;
		}
		return;
	}
	if (is_quad && vm.alpha < 0)
		vm.alpha = 0.5;
	vm.frame = 0;
	vm.origin = '0 0 0';
	vm.angles = '0 0 0';
	JBVM_Load (JBM_SET);
	if (!vm.jbmvm_on)
	{
		vm.jbmvm_on = TRUE;
		if (!is_quad && p.jbm_state == 0 && p.fg_ammo9 >= 1)
			p.jbm_raise_t = time;
	}

	// 1. the throw
	if (p.jbm_state == 3)
	{
		nt = time - p.jbm_throw_t;
		idx = floor (nt * jbv_throw_fps);
		if (idx > jbv_throw_count - 1)
			idx = jbv_throw_count - 1;
		if (idx < 0)
			idx = 0;
		vm.skin = jbv_throw_skin + idx;
		vm.origin_x = 1.0 * sin ((nt * jbv_throw_fps / jbv_throw_count) * 3.14159);
		return;
	}
	// 2. the empty hand drops away
	if (p.jbm_threw_t > 0 && p.fg_ammo9 < 1)
	{
		u = (time - p.jbm_threw_t) / JBM_FOLLOW;
		if (u > 1)
		{
			vm.alpha = -1;
			return;
		}
		vm.skin = jbv_throw_skin + jbv_throw_count - 1;
		vm.origin_z = -18 * u * u;
		vm.angles_x = 8 * u * u;
		return;
	}
	if (p.fg_ammo9 < 1 && p.jbm_state == 0)
	{
		vm.alpha = -1;
		return;
	}
	// 3. lighting the wick
	if (p.jbm_state == 1)
	{
		idx = floor ((time - p.jbm_ign_t) * jbv_ign_fps);
		if (idx > jbv_ign_count - 1)
			idx = jbv_ign_count - 1;
		if (idx < 0)
			idx = 0;
		vm.skin = jbv_ign_skin + idx;
		if (p.jbm_lit_t)
		{
			vm.origin_y = 0.22 * crandom ();
			vm.origin_z = 0.16 * crandom ();
		}
		return;
	}
	// 4. lit, held: the hold loop there and back, shaking more as the fuse burns down
	if (p.jbm_state == 2)
	{
		per = 2 * jbv_hold_count - 2;
		if (per < 1)
			per = 1;
		k = floor ((time - p.jbm_hold_t) * jbv_hold_fps);
		k = k - per * floor (k / per);
		if (k >= jbv_hold_count)
			k = per - k;
		vm.skin = jbv_hold_skin + k;
		u = (time - p.jbm_lit_t) / JBM_FUSE;		// buzzing, harder and harder
		vm.origin_y = (0.22 + 0.6 * u) * crandom ();
		vm.origin_z = (0.16 + 0.45 * u) * crandom ();
		return;
	}
	// 5. picked up: the hand comes up
	len = jbv_raise_count / jbv_raise_fps;
	if (p.jbm_raise_t > 0 && time < p.jbm_raise_t + len)
	{
		idx = floor ((time - p.jbm_raise_t) * jbv_raise_fps);
		if (idx > jbv_raise_count - 1)
			idx = jbv_raise_count - 1;
		vm.skin = jbv_raise_skin + idx;
		if (!is_quad)
		{
			p.jbm_trick = 0;
			p.jbm_rest_t = p.jbm_raise_t + len;
			p.jbm_wait = 2.5 + random () * 2;
		}
		return;
	}

	// sway and walk bob (rest and tricks)
	vxy = p.velocity;
	vxy_z = 0;
	spd = vlen (vxy) / 320;
	if (spd > 1)
		spd = 1;
	sw1 = sin (time * 2.4);
	sw2 = sin (time * 4.8);
	sw3 = sin (time * 8.2);
	vm.origin_y = 0.18 * sw1 + 0.45 * spd * sw3;
	vm.origin_z = 0.14 * sw2 - 0.35 * spd * fabs (sw3);
	vm.angles_z = 0.35 * sw1 + 0.8 * spd * sw3;

	// 6. a trick
	if (p.jbm_trick > 0)
	{
		JBM_Trick (p.jbm_trick - 1);
		t = time - p.jbm_trick_t;
		if (jbc_pp)
		{
			fwd = (jbc_count - 1) / jbc_fps;
			tl = fwd + (jbc_count - 1) / (jbc_fps * jbc_back);
			if (t < fwd)
				idx = floor (t * jbc_fps);
			else
				idx = jbc_count - 1 - floor ((t - fwd) * jbc_fps * jbc_back);
		}
		else
		{
			tl = jbc_count / jbc_fps;
			idx = floor (t * jbc_fps);
		}
		if (t < tl)
		{
			if (idx < 0)
				idx = 0;
			if (idx > jbc_count - 1)
				idx = jbc_count - 1;
			vm.skin = jbc_skin + idx;
			return;
		}
		if (!is_quad)
		{
			p.jbm_trick = 0;
			p.jbm_rest_t = time;
			p.jbm_wait = 3 + random () * 3;
		}
	}
	// 7. rest, there and back; now and then a trick
	if (!is_quad && jbv_tricks > 0 && time >= p.jbm_rest_t + p.jbm_wait)
	{
		k = floor (random () * jbv_tricks);
		if (k >= jbv_tricks)
			k = jbv_tricks - 1;
		p.jbm_trick = k + 1;
		p.jbm_trick_t = time;
		JBM_Trick (k);
		vm.skin = jbc_skin;
		return;
	}
	per = 2 * jbv_rest_count - 2;
	if (per < 1)
		per = 1;
	k = floor ((time - p.jbm_rest_t) * jbv_rest_fps);
	k = k - per * floor (k / per);
	if (k >= jbv_rest_count)
		k = per - k;
	vm.skin = jbv_rest_skin + k;
};
