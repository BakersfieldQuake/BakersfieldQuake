#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
WINDOWS 98 "BABES FOLDER" 3D PROPS - implementation (Combat+)
================
*/

void() BabesFolder_Precache =
{
	if (babes_folder_precached)
		return;
	babes_folder_precached = TRUE;

	precache_model ("progs/babes_folder.md3");
	precache_model ("progs/babes_folder_voxel.md3");
	precache_model ("progs/babes_folder_plus.md3");
	precache_sound ("weapons/tink1.wav");
};

string(float ver) BabesFolder_ModelFor =
{
	if (ver == 2)
		return "progs/babes_folder_voxel.md3";
	if (ver == 3)
		return "progs/babes_folder_plus.md3";
	return "progs/babes_folder.md3";
};

void() BabesFolder_Toggle =
{
	if (time < self.bf_cooldown)
		return;
	self.bf_cooldown = time + 0.25;
	self.frame = (self.frame == 0) ? 1 : 0;
	sound (self, CHAN_AUTO, "weapons/tink1.wav", 0.7, ATTN_NORM);
};

void(entity attacker, float damage) BabesFolder_Pain =
{
	self.health = 99999;
	BabesFolder_Toggle ();
	if (self.flags & FL_ONGROUND)
	{
		self.flags = self.flags - FL_ONGROUND;
		self.velocity_z = 85;
	}
};

void() BabesFolder_Die =
{
	self.health = 99999;
	BabesFolder_Toggle ();
};

void() BabesFolder_Use =
{
	BabesFolder_Toggle ();
};

void(entity e, float ver) BabesFolder_Init =
{
	BabesFolder_Precache ();

	if (ver < 1 || ver > 3)
		ver = 1;
	e.cnt = ver;
	e.mdl = BabesFolder_ModelFor (ver);
	setmodel (e, e.mdl);
	setsize (e, '-3 -12 0', '3 12 19');

	e.solid = SOLID_BBOX;
	e.movetype = MOVETYPE_TOSS;
	e.takedamage = DAMAGE_YES;
	e.health = 99999;
	e.th_pain = BabesFolder_Pain;
	e.th_die = BabesFolder_Die;
	e.use = BabesFolder_Use;
	e.frame = (e.frame == 1) ? 1 : 0;
	if (!e.bf_temp)
		e.classname = "misc_babes_folder";
};

void() misc_babes_folder =
{
	local float ver;

	ver = floor (self.cnt);
	if (ver < 1 || ver > 3)
		ver = 1;
	BabesFolder_Init (self, ver);
};

void() BabesFolder_Impulse =
{
	local vector fwd, rgt, base, pos;
	local float face_yaw, flr_z, i;
	local entity e, nxt;

	if (self.impulse != 163)
		return;
	if (!cvar ("sv_cheats"))
		return;

	self.impulse = 0;

	// Clear any prior showcase folders spawned by impulse 163
	e = nextent (world);
	while (e != world)
	{
		nxt = nextent (e);
		if (e.bf_temp)
			remove (e);
		e = nxt;
	}

	makevectors ('0 1 0' * self.v_angle_y);
	fwd = v_forward;
	rgt = v_right;
	face_yaw = self.v_angle_y + 180;

	base = self.origin + fwd * 88;
	traceline (base + '0 0 32', base - '0 0 128', TRUE, self);
	if (trace_fraction < 1)
		flr_z = trace_endpos_z + 1;
	else
		flr_z = self.origin_z - 22;
	base_z = flr_z;

	i = 1;
	while (i <= 3)
	{
		pos = base + rgt * ((i - 2) * 32);
		e = spawn ();
		e.classname = "babes_folder_showcase";
		e.bf_temp = TRUE;
		e.angles = '0 0 0';
		e.angles_y = face_yaw;
		setorigin (e, pos);
		BabesFolder_Init (e, i);
		i = i + 1;
	}

	sprint (self, "Spawned 3x Win98 BABES FOLDER models (shoot to open/close)!\n");
};
