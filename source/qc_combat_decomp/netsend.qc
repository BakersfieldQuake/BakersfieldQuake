#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
THE NETSEND GUN (see netsend_defs.qc for the rules and numbers)

FunGun_ViewFrame calls NS_Throw NS_THROW_DELAY after the fire (the release frame of the held model, netsend_diskvm.qc).
NS_DiskViewFrame drives the held model (THE DISK, a skin-animated card like the Milky Gun's).
The disk is a flying entity (NS_DiskThink, NS_DiskTouch). Where it lands on a floor it turns into the PC in place
(NS_Stick): the PC's think (NS_Think) plays the frames of progs/netsend_pc.md3 and sends the NET SEND messages (NS_Send).
A PC pops quietly after NS_LIFE seconds and can be shot to bits before that (NS_Die, NS_HEALTH); at most NS_MAX_PCS live PCs per player
(NS_Count). Its damage is dealt in its owner's name with fg_inflicting set, so frags and the
obituary just work.
================
*/

void() NS_Precache =
{
	precache_model ("progs/v_netsend.md3");
	precache_model ("progs/netsend_sentry_base.md3");
	precache_model ("progs/netsend_sentry_turret.md3");
	precache_model ("progs/netsend_sentry_floppy.md3");
	precache_model ("progs/netsend_sentry_gib0.md3");
	precache_model ("progs/netsend_sentry_gib1.md3");
	precache_model ("progs/netsend_sentry_gib2.md3");
	precache_model ("progs/netsend_arc.md3");
	precache_sound ("netsend/ns_beep.wav");
	precache_sound ("netsend/wheres_disk.wav");
	precache_sound ("netsend/disk_throw.wav");
	precache_sound ("netsend/sentry_deploy.wav");
	precache_sound ("netsend/sentry_spot.wav");
	precache_sound ("netsend/sentry_fire.wav");
	precache_sound ("netsend/sentry_explode.wav");
	precache_sound ("netsend/floppy_bounce.wav");
	precache_sound ("weapons/goopop.wav");
};

// the disk is lost in the sky, or never stuck: the magazine gets it back
void(entity who) NS_Refund =
{
	local float a;

	a = FunGun_Ammo (who, FG_NETSEND);
	if (a < FG_NETSEND_MAX)
		FunGun_SetAmmo (who, FG_NETSEND, a + 1);
};

// the CRT skin for a frame of netsend_pc.md3 (skins 0-6 are progs/netsend_pc.md3_0..6.skin): the boot text goes by with the frames
float(float f) NS_Skin =
{
	if (f < 10)
		return 1;		// black, powering up
	if (f < 12)
		return 2;		// white-noise warm-up
	if (f < 15)
		return 3;		// INITIALIZING BATCH FILE...
	if (f < 17)
		return 4;		// C:\> LOL.BAT
	if (f < 20)
		return 5;		// NET SEND * LOL
	if (f < 40)
		return 0;		// the hacking loop: hex, NET SEND, MESSAGE SENT [OK]
	if (f < 49)
		return 6;		// the collapse to a white dot
	return 1;			// off
};

// the line in the popup (the middle of the victim's screen)
string() NS_Line =
{
	local float r;

	r = random ();
	if (r < 0.34)
		return "WHERE'S THE DISK?\n";
	if (r < 0.67)
		return "NET SEND * LOL\n";
	return "MESSAGE SENT [OK]\n";
};

// how many PCs this player has standing (NS_MAX_PCS is the limit)
float(entity who) NS_Count =
{
	local entity e;
	local float n;

	n = 0;
	e = find (world, classname, "netsend_pc");
	while (e)
	{
		if (e.owner == who)
			n = n + 1;
		e = find (e, classname, "netsend_pc");
	}
	return n;
};

// a PC goes, with its screen and its lightning
void(entity pc) NS_RemovePC =
{
	if (pc.ns_scr)
		remove (pc.ns_scr);
	if (pc.ns_arc)
		remove (pc.ns_arc);
	remove (pc);
};

// FIFO replacement: when throwing beyond NS_MAX_PCS, pop the player's oldest active PC cleanly
void(entity who) NS_MakeRoom =
{
	local entity e, oldest;
	local float n;

	n = 0;
	oldest = world;
	e = find (world, classname, "netsend_pc");
	while (e)
	{
		if (e.owner == who)
		{
			n = n + 1;
			if (!oldest || e.fg_born < oldest.fg_born)
				oldest = e;
		}
		e = find (e, classname, "netsend_pc");
	}
	if (n >= NS_MAX_PCS && oldest != world)
	{
		pointparticles (particleeffectnum ("netsend_pop"), oldest.origin + '0 0 30', VEC_ORIGIN, 1);
		FG_Snd (oldest, CHAN_AUTO, "weapons/goopop.wav", 0.7, 1);
		NS_RemovePC (oldest);
	}
};

// ClientDisconnect: the leaver's PCs and disks in the air go too, else they keep shooting in an empty slot's name and the
// next player (or bot) in that slot inherits them
void(entity p) NS_ClientGone =
{
	local entity e, nx;

	e = find (world, classname, "netsend_pc");
	while (e)
	{
		nx = find (e, classname, "netsend_pc");
		if (e.owner == p)
			NS_RemovePC (e);
		e = nx;
	}
	e = find (world, classname, "netsend_disk");
	while (e)
	{
		nx = find (e, classname, "netsend_disk");
		if (e.owner == p)
			remove (e);
		e = nx;
	}
	// bolts in flight credit their thrower (enemy): they would hit in an empty or reused slot's name
	e = find (world, classname, "netsend_laser");
	while (e)
	{
		nx = find (e, classname, "netsend_laser");
		if (e.enemy == p)
			remove (e);
		e = nx;
	}
};

// Bouncing 3.5" floppy debris touch: plays crisp plastic clatter without flooding audio channels
void() NS_FloppyDebrisTouch =
{
	if (other != world)
		return;
	if (time >= self.pain_finished && vlen (self.velocity) > 35)
	{
		FG_Snd (self, CHAN_AUTO, "netsend/floppy_bounce.wav", 0.35, 1.8);
		self.pain_finished = time + 0.18;
	}
};

// Massive explosion scatter: launches 20 spinning, bouncing 3D floppy disks in every direction
void(vector spot) NS_ExplodeFloppies =
{
	local float i;
	local entity f;

	i = 0;
	while (i < 20)
	{
		f = spawn ();
		f.classname = "netsend_floppy_debris";
		f.movetype = MOVETYPE_BOUNCE;
		f.solid = SOLID_TRIGGER;
		f.bouncefactor = 0.72;
		f.bouncestop = 0.05;
		setmodel (f, "progs/netsend_sentry_floppy.md3");
		setsize (f, '-3 -3 -1', '3 3 1');
		setorigin (f, spot + '0 0 28' + (random () - 0.5) * '12 12 12');
		f.angles_x = random () * 360;
		f.angles_y = random () * 360;
		f.angles_z = random () * 360;
		f.velocity_x = (random () - 0.5) * 520;
		f.velocity_y = (random () - 0.5) * 520;
		f.velocity_z = 220 + random () * 340;
		f.avelocity_x = (random () - 0.5) * 720;
		f.avelocity_y = (random () - 0.5) * 900;
		f.avelocity_z = (random () - 0.5) * 720;
		f.pain_finished = time + 0.08 + random () * 0.15;
		f.touch = NS_FloppyDebrisTouch;
		f.think = SUB_Remove;
		f.nextthink = time + 4.0 + random () * 2.0;
		i = i + 1;
	}
};

// shot to bits (th_die, self = the PC): huge explosion + retro PC gibs + 20 bouncing floppies
void() NS_Burst =
{
	local vector org, n;

	n = (self.ns_norm != VEC_ORIGIN) ? self.ns_norm : '0 0 1';
	org = self.origin + n * 28;
	FG_Snd (self, CHAN_AUTO, "netsend/sentry_explode.wav", 1, 0.7);
	fg_inflicting = FG_NETSEND;
	T_RadiusDamage (self, self.owner, 75, self);
	fg_inflicting = 0;

	WriteByte (MSG_BROADCAST, SVC_TEMPENTITY);
	WriteByte (MSG_BROADCAST, TE_EXPLOSION);
	WriteCoord (MSG_BROADCAST, org_x);
	WriteCoord (MSG_BROADCAST, org_y);
	WriteCoord (MSG_BROADCAST, org_z);
	pointparticles (particleeffectnum ("netsend_pop"), org, VEC_ORIGIN, 1);

	ThrowGib ("progs/netsend_sentry_gib0.md3", -90);
	ThrowGib ("progs/netsend_sentry_gib1.md3", -90);
	ThrowGib ("progs/netsend_sentry_gib2.md3", -90);
	NS_ExplodeFloppies (self.origin + n * 16);
	NS_RemovePC (self);
};

void() NS_Die =
{
	self.takedamage = DAMAGE_NO;
	self.solid = SOLID_NOT;
	self.think = NS_Burst;
	self.nextthink = time + 0.05;
};

// the lightning crackling round the PC (netsend_arc.md3: additive, 8 frames, cycled in NS_Think)
void() NS_ArcOn =
{
	local entity a;

	a = spawn ();
	a.classname = "netsend_arc";
	a.movetype = MOVETYPE_NONE;
	a.solid = SOLID_NOT;
	a.effects = EF_FULLBRIGHT;
	setmodel (a, "progs/netsend_arc.md3");
	setorigin (a, self.origin);
	a.angles = self.angles;
	self.ns_arc = a;
};

// NS_Target (self = the PC): the nearest player it can see, other than its owner (world if there is none)
entity() NS_Target =
{
	local entity e, best;
	local float d, bd;

	best = world;
	bd = NS_RANGE + 1;
	e = bm_player_head;		// the players, rebuilt once a frame (BM_StartFrame): no scan over every edict
	while (e)
	{
		if (e != self.owner && e.classname == "player" && e.takedamage && e.health > 0 && !(e.flags & FL_NOTARGET) && !(e.items & IT_INVISIBILITY) && !((teamplay || CTF_ENABLED) && self.owner && e.team > 0 && e.team == self.owner.team))
		{
			d = vlen (e.origin - self.origin);
			if (d < bd && visible (e))
			{
				best = e;
				bd = d;
			}
		}
		e = e.bm_player_next;
	}
	return best;
};

// NS_Send (self = the PC): the nearest player it can see, other than its owner, gets a NET SEND
void() NS_Send =
{
	local entity best;
	local vector top;

	best = NS_Target ();
	if (!best)
	{
		self.ns_next = time + 0.25;		// nobody in sight: look again soon
		return;
	}
	self.ns_next = time + NS_SHOT_GAP;

	top = self.origin + ((self.ns_norm != VEC_ORIGIN) ? self.ns_norm : '0 0 1') * 56;		// top antenna along mount normal
	trailparticles (self, particleeffectnum ("netsend_shot"), top, best.origin + '0 0 28');
	pointparticles (particleeffectnum ("netsend_zap"), top, VEC_ORIGIN, 1);
	FG_Snd (self, CHAN_WEAPON, "netsend/ns_beep.wav", 1, 1);
	dprint (strcat (strcat ("netsend: ", self.owner.netname), strcat (" -> ", best.netname)));
	dprint ("\n");
	centerprint (best, strcat (strcat ("Messages from ", self.owner.netname), strcat (":\n", NS_Line ())));

	fg_inflicting = FG_NETSEND;
	T_Damage (best, self, self.owner, NS_DAMAGE);
	fg_inflicting = 0;
};

// a spinning floppy projectile hit something: deals NS_LASER_DMG to targets, or bounces off walls/floors with plastic clatter
void() NS_LaserTouch =
{
	if (other == self.owner || other == self.enemy || (self.owner && other == self.owner.ns_scr))
		return;		// its own sentry, turret head, or owner
	if (pointcontents (self.origin) == CONTENT_SKY)
	{
		remove (self);
		return;
	}
	if (other.takedamage)
	{
		fg_inflicting = FG_NETSEND;
		T_Damage (other, self, self.enemy, NS_LASER_DMG);
		fg_inflicting = 0;
		pointparticles (particleeffectnum ("netsend_laserhit"), self.origin - normalize (self.velocity) * 4, VEC_ORIGIN, 1);
		remove (self);
		return;
	}
	pointparticles (particleeffectnum ("netsend_laserhit"), self.origin - normalize (self.velocity) * 4, VEC_ORIGIN, 1);
	FG_Snd (self, CHAN_AUTO, "netsend/floppy_bounce.wav", 0.30, 1.8);
	self.effects = 0;
	self.movetype = MOVETYPE_BOUNCE;
	self.solid = SOLID_TRIGGER;
	self.bouncefactor = 0.65;
	self.bouncestop = 0.05;
	self.velocity = self.velocity * 0.45 + '0 0 120';
	self.avelocity = '240 960 180';
	self.pain_finished = time + 0.18;
	self.touch = NS_FloppyDebrisTouch;
	self.think = SUB_Remove;
	self.nextthink = time + 0.85;
};

// launches a spinning 3D 3.5" floppy disk projectile from the active speaker-cannon muzzle along 'dir'
void(vector org, vector dir) NS_FloppyShot =
{
	local entity l;

	l = spawn ();
	l.classname = "netsend_laser";
	l.owner = self;			// it never hits its own sentry
	l.enemy = self.owner;	// frags go to whoever threw the disk
	l.movetype = MOVETYPE_FLYMISSILE;
	l.solid = SOLID_BBOX;
	l.effects = EF_FULLBRIGHT;
	setmodel (l, "progs/netsend_sentry_floppy.md3");
	setsize (l, VEC_ORIGIN, VEC_ORIGIN);
	setorigin (l, org);
	l.velocity = dir * NS_LASER_SPEED;
	l.angles = vectoangles (l.velocity);
	l.avelocity_y = 1440;
	l.frame = 0;
	l.touch = NS_LaserTouch;
	l.think = SUB_Remove;
	l.nextthink = time + 0.85;		// 900u of reach at 1200 u/s; 3 s kept ~30 networked disks alive per sentry
	pointparticles (particleeffectnum ("netsend_muzzle"), org, VEC_ORIGIN, 1);
};

// the sentry's head: 'cur' turned toward 'want' (degrees), at most 'step' of it, the short way round
float(float cur, float want, float step) NS_Turn =
{
	local float d;

	d = want - cur;
	d = d - 360 * floor ((d + 180) / 360);
	if (d > step)
		d = step;
	if (d < 0 - step)
		d = 0 - step;
	return cur + d;
};

// Cross product a x b
vector(vector a, vector b) NS_Cross =
{
	local vector v;

	v_x = a_y * b_z - a_z * b_y;
	v_y = a_z * b_x - a_x * b_z;
	v_z = a_x * b_y - a_y * b_x;
	return v;
};

// Rotate vector v around unit axis k by angle deg (Rodrigues' formula)
vector(vector v, vector k, float deg) NS_RotAxis =
{
	local float rad, c, s;

	rad = deg * 0.01745329;
	c = cos (rad);
	s = sin (rad);
	return v * c + NS_Cross (k, v) * s + k * ((k * v) * (1 - c));
};

// NS_Sentry (self = the sticky tripod base, self.ns_scr = the rotating Classic Retro workstation turret)
void() NS_Sentry =
{
	local entity e, tur;
	local float want, off, sw, sy, want_p, dp, c_p, s_p;
	local vector n, fwd0, flat_fwd, aim_fwd, aim_up, aim_right, dir, proj, muzzle_org, turret_org;

	tur = self.ns_scr;
	if (!tur)
		return;

	n = (self.ns_norm != VEC_ORIGIN) ? self.ns_norm : '0 0 1';
	fwd0 = (self.ns_fwd0 != VEC_ORIGIN) ? self.ns_fwd0 : '1 0 0';
	turret_org = self.origin + n * 32;

	// looking for a target (a trace per player in range) 5 times a second is plenty; in between keep the last one while it lives
	e = self.ns_target;
	if (time >= self.ns_scan_t || (e && (e.health <= 0 || !e.takedamage || e.classname != "player")))
	{
		e = NS_Target ();
		if (e && e != self.ns_target && time >= self.ns_spott)
		{
			FG_Snd (self, CHAN_VOICE, "netsend/sentry_spot.wav", 1, ATTN_NORM);
			self.ns_spott = time + 1.5;
		}
		self.ns_target = e;
		self.ns_scan_t = time + 0.2;
	}
	if (e)
	{
		dir = normalize (e.origin + '0 0 16' - turret_org);
		proj = dir - n * (dir * n);
		if (vlen (proj) > 0.01)
		{
			proj = normalize (proj);
			// Measure signed angle from fwd0 around surface normal n
			local vector side0;
			side0 = NS_Cross (n, fwd0);
			want = vectoyaw ((proj * fwd0) * '1 0 0' + (proj * side0) * '0 1 0');
			self.ns_yaw = NS_Turn (self.ns_yaw, want, NS_TURN * 0.05);
			off = want - self.ns_yaw;
			off = off - 360 * floor ((off + 180) / 360);
		}
		else
		{
			off = 0;
		}
		// Elevation pitch relative to the surface tangent plane (-80..+80 deg)
		dp = dir * n;
		if (dp > 0.98) dp = 0.98;
		if (dp < -0.98) dp = -0.98;
		want_p = vectoyaw ('1 0 0' * sqrt (max (0.0001, 1 - dp * dp)) + '0 1 0' * dp);
		if (want_p > 180) want_p = want_p - 360;
		self.ns_pitch = self.ns_pitch + bound (-NS_TURN * 0.05, want_p - self.ns_pitch, NS_TURN * 0.05);

		flat_fwd = normalize (NS_RotAxis (fwd0, n, self.ns_yaw));
		c_p = cos (self.ns_pitch * 0.01745329);
		s_p = sin (self.ns_pitch * 0.01745329);
		aim_fwd = normalize (flat_fwd * c_p + n * s_p);
		aim_up = normalize (n * c_p - flat_fwd * s_p);
		aim_right = normalize (NS_Cross (aim_fwd, aim_up));
		tur.angles = vectoangles2 (aim_fwd, aim_up);

		if (off < NS_AIM && off > 0 - NS_AIM && time >= self.ns_laser_t)
		{
			sy = 12.6;
			if (self.ns_muzzle)
				sy = -12.6;
			self.ns_muzzle = 1 - self.ns_muzzle;
			muzzle_org = self.origin + n * 31 + aim_fwd * 21 + aim_right * sy;
			dir = normalize (e.origin + '0 0 16' - muzzle_org);
			dir = normalize (dir + (random () - 0.5) * '0.055 0 0' + (random () - 0.5) * '0 0.055 0' + (random () - 0.5) * '0 0 0.025');
			NS_FloppyShot (muzzle_org, dir);
			if (!self.ns_muzzle)		// every other shot (both barrels fire in turn): ~5 sounds a second instead of 10
				FG_Snd (self, CHAN_WEAPON, "netsend/sentry_fire.wav", 0.85, ATTN_NORM);
			self.ns_shot_t = time;
			self.ns_laser_t = time + NS_LASER_GAP;
		}
		return;
	}
	sw = sin (time * NS_SCAN_RATE);
	self.ns_yaw = NS_Turn (self.ns_yaw, sw * NS_SCAN_ARC, NS_TURN * 0.025);
	self.ns_pitch = self.ns_pitch + bound (-NS_TURN * 0.025, 0 - self.ns_pitch, NS_TURN * 0.025);
	flat_fwd = normalize (NS_RotAxis (fwd0, n, self.ns_yaw));
	c_p = cos (self.ns_pitch * 0.01745329);
	s_p = sin (self.ns_pitch * 0.01745329);
	aim_fwd = normalize (flat_fwd * c_p + n * s_p);
	aim_up = normalize (n * c_p - flat_fwd * s_p);
	tur.angles = vectoangles2 (aim_fwd, aim_up);
};

// Keep the rotating turret anchored at the base origin (base stays planted while turret swivels)
void() NS_ScreenSync =
{
	local entity s;

	s = self.ns_scr;
	if (!s)
		return;
	if (s.origin != self.origin)
		setorigin (s, self.origin);
};

// Base & Turret think:
// - Base (`progs/netsend_sentry_base.md3`): frames 0-15 unfold tripod, then 15 steady
// - Turret (`progs/netsend_sentry_turret.md3`): frames 0-7 deploy, 8-15 idle sweep, 16-23 alternating cannon recoil
// - Turret skins: 0=active, 1=off, 2=static, 3=fire, 4=fatal
void() NS_Think =
{
	local float age, f, tf, tskin, dt, stp;
	local entity tur;

	if (self.owner.classname != "player")
	{
		NS_RemovePC (self);		// its owner left (NS_ClientGone normally got it first): nobody to credit, and the slot gets reused
		return;
	}
	if (self.fg_born > 0 && time - self.fg_born > NS_LIFE)
	{
		// the battery ran out: a quiet pop, not the shot-down blast (that hurt its owner standing on it, 2026-11-26b)
		local vector n_die;
		n_die = (self.ns_norm != VEC_ORIGIN) ? self.ns_norm : '0 0 1';
		pointparticles (particleeffectnum ("netsend_pop"), self.origin + n_die * 30, VEC_ORIGIN, 1);
		FG_Snd (self, CHAN_AUTO, "weapons/goopop.wav", 0.7, 1);
		NS_RemovePC (self);
		return;
	}
	self.nextthink = time + 0.05;
	age = time - self.ns_t;
	f = 15;
	tf = 8;
	tskin = 0;

	if (self.ns_state == 2)
	{
		f = min (15, floor (age * 16));
		tf = min (7, floor (age * 8));
		if (age < 0.35)
			tskin = 1;		// CRT off during fold-out
		else
			tskin = 2;		// static warm-up
		if (age >= 1.0)
		{
			local vector n_zap;
			n_zap = (self.ns_norm != VEC_ORIGIN) ? self.ns_norm : '0 0 1';
			self.ns_state = 4;
			self.ns_t = time;
			self.ns_next = time + 0.5;
			self.ns_zap_t = time + 0.15;
			if (!self.ns_arc)
				NS_ArcOn ();
			pointparticles (particleeffectnum ("netsend_zap"), self.origin + n_zap * 38, VEC_ORIGIN, 1);
		}
	}
	else if (self.ns_state == 4)
	{
		f = 15;
		NS_Sentry ();
		if (time >= self.ns_next)
			NS_Send ();

		if (self.ns_shot_t > 0 && time - self.ns_shot_t < 0.14)
		{
			dt = time - self.ns_shot_t;
			stp = floor (dt * 40);
			if (stp > 3)
				stp = 3;
			if (self.ns_muzzle == 1)
				tf = 16 + stp;		// left barrel just fired: frames 16..19
			else
				tf = 20 + stp;		// right barrel just fired: frames 20..23
			tskin = 3;				// CRT overdrive fire flash
		}
		else
		{
			tf = floor (age * 8);
			tf = 8 + tf - 8 * floor (tf / 8);		// 8..15 subtle idle breathing
			if (self.health <= 15)
				tskin = 4;	// fatal warning CRT
			else
				tskin = 0;	// active green/amber BIOS sweep
		}
		if (time >= self.ns_zap_t)
		{
			local vector n_zap2;
			n_zap2 = (self.ns_norm != VEC_ORIGIN) ? self.ns_norm : '0 0 1';
			pointparticles (particleeffectnum ("netsend_zap"), self.origin + n_zap2 * 36, VEC_ORIGIN, 1);
			if (self.ns_shot_t > 0 && time - self.ns_shot_t < 0.25)
				self.ns_zap_t = time + 0.18;
			else
				self.ns_zap_t = time + 0.45;
		}
	}

	self.frame = f;
	tur = self.ns_scr;
	if (tur)
	{
		NS_ScreenSync ();
		tur.frame = tf;
		tur.skin = tskin;
	}
	if (self.ns_arc)
	{
		if (tur)
			self.ns_arc.angles = tur.angles;
		else
			self.ns_arc.angles = self.angles;
		f = floor (time * 20);
		self.ns_arc.frame = f - 8 * floor (f / 8);		// the 8 arcs, cycled crisply
	}
};

// the disk sticks to ANY world surface at 'spot' with normal 'n' (floor, wall, slope, or ceiling):
// unfolds into the 360-degree Sticky Classic Retro Style disc sentry gun
void(vector spot, vector n) NS_Stick =
{
	local vector base_fwd, fwd, bmin, bmax;

	if (self.owner.classname != "player")
	{
		remove (self);
		return;
	}
	if (NS_Count (self.owner) >= NS_MAX_PCS)
		NS_MakeRoom (self.owner);
	n = normalize (n);
	if (n == VEC_ORIGIN)
		n = '0 0 1';

	makevectors (self.owner.v_angle);
	base_fwd = '0 0 0' - v_forward;		// prefer facing back toward the thrower / out into the room
	fwd = base_fwd - n * (base_fwd * n);
	if (vlen (fwd) < 0.05)
	{
		base_fwd = (fabs (n_z) < 0.9) ? '0 0 1' : '1 0 0';
		fwd = base_fwd - n * (base_fwd * n);
	}
	fwd = normalize (fwd);

	self.fg_born = time;
	self.classname = "netsend_pc";
	self.pc_kind = PC_KIND_NONE;		// no longer a projectile: one enemy bullet used to "pop" it and steal it (audit 2026-11-26)
	self.movetype = MOVETYPE_NONE;
	self.velocity = '0 0 0';
	self.avelocity = '0 0 0';
	self.touch = SUB_Null;
	self.think = NS_Think;
	self.nextthink = time + 0.05;
	self.ns_state = 2;
	self.ns_t = time;
	self.ns_norm = n;
	self.ns_fwd0 = fwd;
	self.ns_yaw = 0;
	self.ns_pitch = 0;

	setmodel (self, "progs/netsend_sentry_base.md3");
	// Orient axis-aligned collision hull out along the surface normal so wall/ceiling sentries are properly solid & shootable
	bmin = '-14 -14 -14';
	bmax = '14 14 14';
	if (n_z > 0.7)		{ bmin_z = 0; bmax_z = 38; }
	else if (n_z < -0.7) { bmin_z = -38; bmax_z = 0; }
	else
	{
		if (n_x > 0.25) bmin_x = 0; if (n_x > 0.25) bmax_x = 38;
		if (n_x < -0.25) bmin_x = -38; if (n_x < -0.25) bmax_x = 0;
		if (n_y > 0.25) bmin_y = 0; if (n_y > 0.25) bmax_y = 38;
		if (n_y < -0.25) bmin_y = -38; if (n_y < -0.25) bmax_y = 0;
	}
	setsize (self, bmin, bmax);
	setorigin (self, spot + n * 1);
	self.angles = vectoangles2 (fwd, n);
	self.ns_yaw0 = self.angles_y;
	self.solid = SOLID_BBOX;
	self.takedamage = DAMAGE_AIM;
	self.health = NS_HEALTH;
	self.team = self.owner.team;		// teammates' stray shots no longer destroy it (T_Damage's team check)
	self.th_die = NS_Die;
	self.view_ofs = n * 38;				// where it looks from along the surface normal, for visible ()
	self.frame = 0;
	self.skin = 0;

	self.ns_scr = spawn ();
	self.ns_scr.classname = "netsend_screen";
	self.ns_scr.movetype = MOVETYPE_NONE;
	self.ns_scr.solid = SOLID_NOT;
	self.ns_scr.angles = self.angles;
	self.ns_scr.frame = 0;
	self.ns_scr.skin = 1;
	setmodel (self.ns_scr, "progs/netsend_sentry_turret.md3");
	NS_ScreenSync ();

	pointparticles (particleeffectnum ("netsend_pop"), spot + n * 8, VEC_ORIGIN, 1);
	self.ns_spott = time + 2.6;		// let the AOL dial-up deploy handshake finish before target klaxon
	FG_Snd (self, CHAN_AUTO, "netsend/sentry_deploy.wav", 1, ATTN_NORM);
};

// the disk in the air: tracks last pre-impact origin & velocity every 0.02s so touch always finds the true wall/floor normal
void() NS_DiskThink =
{
	self.nextthink = time + 0.02;
	if (self.owner.classname != "player")
	{
		remove (self);
		return;
	}
	if (time - self.fg_born > NS_LIFE_DISK)
	{
		NS_Refund (self.owner);
		remove (self);
		return;
	}
	self.ns_prev_org = self.origin;
	if (vlen (self.velocity) > 1)
		self.ns_last_vel = self.velocity;
};

// the disk hit something: stick cleanly to any world or SOLID_BSP surface normal (floor, wall, ceiling, ramp)
void() NS_DiskTouch =
{
	local vector v, n, spot, probe, best_n, best_spot;
	local float best_f, i;

	if (other == self.owner)
		return;
	if (other != world && other.pc_kind > PC_KIND_NONE)
	{
		PC_HandlePair (self, other);
		return;
	}
	if (other != world && other.solid != SOLID_BSP)
		return;
	if (pointcontents (self.origin) == CONTENT_SKY)
	{
		NS_Refund (self.owner);
		remove (self);
		return;
	}

	v = self.origin - self.ns_prev_org;
	if (vlen (v) > 0.5)
		v = normalize (v);
	else if (vlen (self.ns_last_vel) > 1)
		v = normalize (self.ns_last_vel);
	else if (vlen (self.velocity) > 1)
		v = normalize (self.velocity);
	else
		v = '0 0 -1';

	// Swept tracebox from last safe origin through impact using pre-touch trajectory
	tracebox (self.ns_prev_org, self.mins, self.maxs, self.origin + v * 36, TRUE, self);
	n = trace_plane_normal;
	spot = trace_endpos;
	if (trace_fraction < 1 && n != VEC_ORIGIN)
	{
		n = normalize (n);
		// Refine exact flush BSP surface intersection along the surface normal
		traceline (spot + n * 8, spot - n * 24, TRUE, self);
		if (trace_fraction < 1 && trace_plane_normal != VEC_ORIGIN)
		{
			n = normalize (trace_plane_normal);
			spot = trace_endpos;
		}
	}
	else
	{
		// Fallback multi-direction probe when grazing corners or spawning near geometry
		best_f = 2;
		best_n = VEC_ORIGIN;
		best_spot = self.origin;
		for (i = 0; i < 7; i = i + 1)
		{
			if (i == 0) probe = v;
			else if (i == 1) probe = '0 0 -1';
			else if (i == 2) probe = '0 0 1';
			else if (i == 3) probe = '1 0 0';
			else if (i == 4) probe = '-1 0 0';
			else if (i == 5) probe = '0 1 0';
			else probe = '0 -1 0';
			traceline (self.origin, self.origin + probe * 24, TRUE, self);
			if (trace_fraction < best_f && trace_plane_normal != VEC_ORIGIN)
			{
				best_f = trace_fraction;
				best_n = normalize (trace_plane_normal);
				best_spot = trace_endpos;
			}
		}
		if (best_f < 2)
		{
			n = best_n;
			spot = best_spot;
		}
		else
		{
			n = '0 0 0' - v;
			spot = self.origin;
		}
	}
	NS_Stick (spot, n);
};

// sv_cheats test: impulse 80 stands a PC on the floor 70 units ahead of you, facing you (no throw needed); called from Jetpack_Frame
void() NS_Test =
{
	local entity d, me;

	if (self.impulse != 80 || !autocvar_sv_cheats)
		return;
	self.impulse = 0;
	makevectors ('0 1 0' * self.v_angle_y);
	traceline (self.origin + v_forward * 70, self.origin + v_forward * 70 - '0 0 120', TRUE, self);
	d = spawn ();
	d.owner = self;
	d.classname = "netsend_disk";
	me = self;
	self = d;
	NS_Stick (trace_endpos, (trace_plane_normal != VEC_ORIGIN) ? trace_plane_normal : '0 0 1');
	self = me;
};

// the hand lets go (FunGun_ViewFrame): the disk flies out of the muzzle, spinning like a frisbee
void() NS_Throw =
{
	local entity d;
	local vector eye, m;

	makevectors (self.v_angle);
	TW_TriggerSequence ();
	d = spawn ();
	d.owner = self;
	d.classname = "netsend_disk";
	d.movetype = MOVETYPE_TOSS;
	d.solid = SOLID_BBOX;
	d.fg_born = time;
	d.velocity = v_forward * NS_THROW + v_up * 60;
	d.avelocity_y = 900;
	d.ns_last_vel = d.velocity;
	d.touch = NS_DiskTouch;
	d.think = NS_DiskThink;
	d.nextthink = time + 0.02;
	setmodel (d, "progs/netsend_sentry_floppy.md3");		// frame 0: the custom 3D 3.5" floppy, flying flat
	setsize (d, '-5 -5 -1', '5 5 1');
	// Trace straight from eye past muzzle so point-blank throws against walls/ceilings never spawn inside solid
	eye = self.origin + self.view_ofs;
	m = FG_Muzzle (24);
	tracebox (eye, '-5 -5 -1', '5 5 1', m + v_right * 6, TRUE, self);
	d.ns_prev_org = eye;
	setorigin (d, trace_endpos);
	PC_Register (d, PC_KIND_LIGHT, 20);
	FG_Snd (self, CHAN_WEAPON, "netsend/disk_throw.wav", 1, ATTN_NORM);
	self.punchangle_x = -4;
};

// ---------------------------------------------------------------- the held disk (v_netsend.md3, THE DISK)

float	ndvm_c_skin, ndvm_c_count, ndvm_c_fps, ndvm_c_pp, ndvm_c_back;

// trick k's frames (netsend_diskvm.qc) into the ndvm_c_ globals
void(float k) NS_DiskTrick =
{
	if (k == 1)
	{
		ndvm_c_skin = NDVM_T1_SKIN; ndvm_c_count = NDVM_T1_COUNT; ndvm_c_fps = NDVM_T1_FPS; ndvm_c_pp = NDVM_T1_PINGPONG; ndvm_c_back = NDVM_T1_BACK;
	}
	else if (k == 2)
	{
		ndvm_c_skin = NDVM_T2_SKIN; ndvm_c_count = NDVM_T2_COUNT; ndvm_c_fps = NDVM_T2_FPS; ndvm_c_pp = NDVM_T2_PINGPONG; ndvm_c_back = NDVM_T2_BACK;
	}
	else if (k == 3)
	{
		ndvm_c_skin = NDVM_T3_SKIN; ndvm_c_count = NDVM_T3_COUNT; ndvm_c_fps = NDVM_T3_FPS; ndvm_c_pp = NDVM_T3_PINGPONG; ndvm_c_back = NDVM_T3_BACK;
	}
	else
	{
		ndvm_c_skin = NDVM_T0_SKIN; ndvm_c_count = NDVM_T0_COUNT; ndvm_c_fps = NDVM_T0_FPS; ndvm_c_pp = NDVM_T0_PINGPONG; ndvm_c_back = NDVM_T0_BACK;
	}
};

// Pickle_ViewFrame, every frame, for the viewmodel entity and its quad overlay (is_quad: only reads the player's state).
// The NetSend gun's held model: one card, its skin picks the frame. In order: the throw (the hand lets go at the
// release frame, when FunGun_ViewFrame calls NS_Throw), the empty hand dropping away, nothing in the hand until the
// magazine gives a disk back, a disk coming up from below, a trick, or the rest hold (there and back; a trick starts
// on its neutral frame after a few seconds). Same logic as the vote page's preview (docs/netsend_disk_vote).
void(entity vm, float is_quad) NS_DiskViewFrame =
{
	local entity p;
	local float ammo, len, nt, u, k, idx, per, step, t, fwd, tl, ease, sw1, sw2, sw3, spd;
	local vector vxy;

	p = vm.owner;
	if (p.weapon != IT_FUNGUN || p.fg_sel != FG_NETSEND)
	{
		if (vm.ndvm_on)
		{
			if (is_quad)
				vm.skin = 1;
			else
				vm.skin = 0;
			vm.origin = '0 0 0';
			vm.angles = '0 0 0';
			vm.ndvm_on = FALSE;
		}
		return;
	}
	if (is_quad && vm.alpha < 0)
		vm.alpha = 0.5;
	vm.frame = 0;
	vm.origin = '0 0 0';
	vm.angles = '0 0 0';
	ammo = FunGun_Ammo (p, FG_NETSEND);
	len = NDVM_THROW_COUNT / NDVM_THROW_FPS;
	nt = time - p.ns_fire_t;
	if (!vm.ndvm_on)		// just taken out: a disk comes up, unless a throw is still playing
	{
		vm.ndvm_on = TRUE;
		if (!is_quad && !(p.ns_fire_t > 0 && nt < len + NDVM_DROP))
			p.ns_rl_t = time;
	}

	// 1. the throw
	if (p.ns_fire_t > 0 && nt >= 0 && nt < len)
	{
		idx = floor (nt * NDVM_THROW_FPS);
		if (idx > NDVM_THROW_COUNT - 1)
			idx = NDVM_THROW_COUNT - 1;
		vm.skin = NDVM_THROW_SKIN + idx;
		vm.origin_x = 1.2 * sin ((nt / len) * 3.14159);		// a little shove forward into the release
		return;
	}
	// 2. the empty hand drops away
	if (p.ns_fire_t > 0 && nt >= len && nt < len + NDVM_DROP)
	{
		u = (nt - len) / NDVM_DROP;
		vm.skin = NDVM_THROW_SKIN + NDVM_THROW_COUNT - 1;
		vm.origin_z = -16 * u * u;
		vm.origin_y = -2.5 * u;
		vm.angles_x = 9 * u * u;
		if (!is_quad)
			p.ns_rl_t = p.ns_fire_t + len + NDVM_DROP + NDVM_GAP;
		return;
	}
	// 3. no disk in the hand until the magazine gives one back
	if (ammo < 1)
	{
		if (!is_quad)
			p.ns_empty = TRUE;
		vm.alpha = -1;
		return;
	}
	if (p.ns_empty && !is_quad)
	{
		p.ns_empty = FALSE;
		p.ns_rl_t = time;
	}
	if (time < p.ns_rl_t)
	{
		vm.alpha = -1;
		return;
	}
	// 4. a new disk comes up from below (with a little overshoot)
	if (time < p.ns_rl_t + NDVM_RAISE)
	{
		u = (time - p.ns_rl_t) / NDVM_RAISE;
		k = u - 1;
		ease = 1 + 2.5 * k * k * k + 1.5 * k * k;
		vm.skin = NDVM_REST_SKIN;
		vm.origin_z = -18 * (1 - ease);
		vm.angles_z = -5 * (1 - u);
		if (!is_quad)
		{
			p.ndvm_trick = 0;
			p.ndvm_rest_t = p.ns_rl_t + NDVM_RAISE;
			p.ndvm_wait = 2 + random () * 2;
		}
		return;
	}

	// the hand sways a little and bobs with the walk (rest and tricks)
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

	// 5. a trick
	if (p.ndvm_trick > 0)
	{
		NS_DiskTrick (p.ndvm_trick - 1);
		t = time - p.ndvm_trick_t;
		if (ndvm_c_pp)
		{
			fwd = (ndvm_c_count - 1) / ndvm_c_fps;
			tl = fwd + (ndvm_c_count - 1) / (ndvm_c_fps * ndvm_c_back);
			if (t < fwd)
				idx = floor (t * ndvm_c_fps);
			else
				idx = ndvm_c_count - 1 - floor ((t - fwd) * ndvm_c_fps * ndvm_c_back);
		}
		else
		{
			tl = ndvm_c_count / ndvm_c_fps;
			idx = floor (t * ndvm_c_fps);
		}
		if (t < tl)
		{
			if (idx < 0)
				idx = 0;
			if (idx > ndvm_c_count - 1)
				idx = ndvm_c_count - 1;
			vm.skin = ndvm_c_skin + idx;
			return;
		}
		if (!is_quad)
		{
			p.ndvm_trick = 0;
			p.ndvm_rest_t = time;
			p.ndvm_wait = 3 + random () * 3;
		}
	}

	// 6. the rest hold, there and back; on its neutral frame, after a while, the next trick
	per = 2 * (NDVM_REST_COUNT - 1);
	step = floor ((time - p.ndvm_rest_t) * NDVM_REST_FPS);
	if (step < 0)
		step = 0;
	k = step - per * floor (step / per);
	if (k < NDVM_REST_COUNT)
		idx = k;
	else
		idx = per - k;
	vm.skin = NDVM_REST_SKIN + idx;
	if (!is_quad && k == 0 && time - p.ndvm_rest_t > p.ndvm_wait && autocvar_ns_vm_tricks && NDVM_TRICKS > 0)
	{
		p.ndvm_trick = 1 + (p.ndvm_count - NDVM_TRICKS * floor (p.ndvm_count / NDVM_TRICKS));
		p.ndvm_count = p.ndvm_count + 1;
		p.ndvm_trick_t = time;
	}
};
