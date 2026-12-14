#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
CYRAX NET LAUNCHER (Fun Gun Slot 10, FG_CYRAX = 10, BM_FG10 = 19, impulse 70, key L)
See cyrax_defs.qc for constants, fields, and state machine overview.
================
*/

void() Cyrax_Precache =
{
	precache_model ("progs/v_cyrax.md3");
	precache_model ("progs/cyrax_net.md3");
	precache_model ("progs/cyrax_wrap.md3");

	precache_sound ("cyrax/charge.wav");
	precache_sound ("cyrax/fire.wav");
	precache_sound ("cyrax/vent.wav");
	precache_sound ("cyrax/capture.wav");
	precache_sound ("cyrax/pull.wav");
	precache_sound ("cyrax/hold_beep.wav");
	precache_sound ("cyrax/bonk_launch.wav");

	cy_fx_charge_glow = particleeffectnum ("cyrax_charge_glow");
	cy_fx_muzzle_flash = particleeffectnum ("cyrax_muzzle_flash");
	cy_fx_muzzle_dust = particleeffectnum ("cyrax_muzzle_dust");
	cy_fx_net_trail = particleeffectnum ("cyrax_net_trail");
	cy_fx_net_capture = particleeffectnum ("cyrax_net_capture");
	cy_fx_bonk_launch = particleeffectnum ("cyrax_bonk_launch");
};

void(float fx, vector org, vector dir, float cnt) Cyrax_Fx =
{
	if (fx >= 0)
		pointparticles (fx, org, dir, cnt);
};

vector(entity p) Cyrax_MuzzlePos =
{
	local vector eye;

	makevectors (p.v_angle);
	eye = p.origin + p.view_ofs;
	traceline (eye, eye + v_forward * 26 + v_right * 6 - v_up * 5, TRUE, p);
	return trace_endpos - v_forward * 2;
};

float(entity e) Cyrax_IsVehicle =
{
	if (e == world)
		return FALSE;
	return (e.classname == "misc_vehicle_johnbird" || FV_IsVehicleClass (e)
		|| e.classname == "misc_vehicle_rocketrider" || JJ_IsVehicle (e)
		|| e.classname == "misc_will_dozer" || e.classname == "misc_mm_tank" || e.veh_kind > 0);
};

entity(entity v) Cyrax_VehDriver =
{
	if (v == world) return world;
	if (v.classname == "misc_vehicle_johnbird") return v.jb_pilot;
	if (FV_IsVehicleClass (v)) return v.fv_pilot;
	if (v.classname == "misc_vehicle_rocketrider") return v.rr_pilot;
	if (JJ_IsVehicle (v)) return v.jj_pilot;
	if (v.classname == "misc_will_dozer") return v.wd_driver;
	if (v.classname == "misc_mm_tank") return v.mmt_driver;
	if (v.veh_kind > 0) return v.veh_driver;
	return world;
};

float(entity e) Cyrax_IsProjectile =
{
	local string c;

	if (e == world)
		return FALSE;
	c = e.classname;
	if (c == "cyrax_net_proj" || c == "cyrax_wrap" || c == "cyrax_crumb" || c == "robdob")
		return FALSE;
	return (e.pc_kind > PC_KIND_NONE
		|| c == "missile" || c == "grenade" || c == "spike" || c == "superspike"
		|| c == "wizspike" || c == "knightspike" || c == "milky" || c == "megaman"
		|| c == "dookie_shot" || c == "wc_shot" || c == "greenjar_proj" || c == "greenguy_mini"
		|| c == "pickle" || c == "netsend_disk" || c == "kyle_proj"
		|| c == "jb_hairspray" || c == "jb_bomb" || c == "fv_proj" || c == "jj_milky_rocket"
		|| c == "mm_tank_bar" || c == "ec_tube" || c == "foreloco_proj"
		|| c == "bigbanana" || c == "minibanana" || c == "ShalrathMissile" || c == "slimeball" || c == "fireball");
};

entity(entity e) Cyrax_ResolveTarget =
{
	if (e == world || bm_wasfreed (e))
		return world;
	if (e.classname == "veh_van_clip" && e.owner != world && !bm_wasfreed (e.owner))
		e = e.owner;
	if (e.classname == "player")
	{
		if (e.jb_vehicle != world) return e.jb_vehicle;
		if (e.fv_vehicle != world) return e.fv_vehicle;
		if (e.rr_vehicle != world) return e.rr_vehicle;
		if (e.jj_jet != world) return e.jj_jet;
		if (e.wd_dozer != world) return e.wd_dozer;
		if (e.mmt_tank != world) return e.mmt_tank;
		if (e.veh_van != world) return e.veh_van;
		if (e.fd_head != world) return e.fd_head;
	}
	return e;
};

vector(entity targ) Cyrax_TargetCenter =
{
	if (targ.classname == "misc_vehicle_johnbird" || FV_IsVehicleClass (targ) || targ.classname == "misc_vehicle_rocketrider")
		return targ.origin + '0 0 26';
	if (JJ_IsVehicle (targ))
		return targ.origin + '0 0 36';
	if (targ.classname == "misc_will_dozer" || targ.classname == "misc_mm_tank" || targ.veh_kind > 0)
		return targ.origin + '0 0 38';
	if (targ.classname == "milky")
		return targ.origin - '0 0 18';
	if (Cyrax_IsProjectile (targ))
		return targ.origin + (targ.mins + targ.maxs) * 0.5;
	return targ.origin + '0 0 10';
};

float(entity p) Cyrax_TestOn =
{
	return (autocvar_cyrax_test != 0 || cvar ("cyrax_test") != 0);
};

float() Cyrax_HoldTime =
{
	if (autocvar_cyrax_hold_time > 0)
		return autocvar_cyrax_hold_time;
	return CY_HOLD_MAX;
};

// ---------------------------------------------------------------- shooter breadcrumbs (pull route)

void(entity p) Cyrax_ClearCrumbs =
{
	local entity c, nx;

	c = p.cy_crumbs;
	while (c != world)
	{
		nx = c.cy_next;
		if (!bm_wasfreed (c) && c.classname == "cyrax_crumb")
			remove (c);
		c = nx;
	}
	p.cy_crumbs = world;
	p.cy_crumb_n = 0;
	p.cy_route_i = 0;
};

// Every crumb is a spot the shooter's player hull stood in, so it is known to be clear.
void(entity p) Cyrax_DropCrumb =
{
	local entity c, last, old;
	local vector ref;

	last = world;
	c = p.cy_crumbs;
	while (c != world)
	{
		last = c;
		c = c.cy_next;
	}
	if (last != world)
		ref = last.origin;
	else
		ref = p.cy_fire_org;
	if (vlen (p.origin - ref) < CY_CRUMB_STEP)
		return;

	c = spawn ();
	c.classname = "cyrax_crumb";
	c.owner = p;
	c.movetype = MOVETYPE_NONE;
	c.solid = SOLID_NOT;
	setorigin (c, p.origin);
	if (last != world)
		last.cy_next = c;
	else
		p.cy_crumbs = c;
	p.cy_crumb_n = p.cy_crumb_n + 1;

	if (p.cy_crumb_n > CY_CRUMB_MAX)
	{
		// Drop the oldest; it becomes the route's first point so the route stays connected.
		old = p.cy_crumbs;
		p.cy_fire_org = old.origin;
		p.cy_crumbs = old.cy_next;
		remove (old);
		p.cy_crumb_n = p.cy_crumb_n - 1;
		if (p.cy_route_i > 0)
			p.cy_route_i = p.cy_route_i - 1;
	}
};

// Route point i: 0 = where the net was fired from, 1..n = crumbs (oldest first).
vector(entity p, float i) Cyrax_RoutePoint =
{
	local entity c;
	local float k;

	if (i <= 0)
		return p.cy_fire_org;
	c = p.cy_crumbs;
	k = 1;
	while (c != world && k < i)
	{
		c = c.cy_next;
		k = k + 1;
	}
	if (c == world)
		return p.cy_fire_org;
	return c.origin;
};

// ---------------------------------------------------------------- target validation & cleanup

float(entity shooter, entity e) Cyrax_IsValidTarget =
{
	local entity drv, p_own;

	e = Cyrax_ResolveTarget (e);
	if (e == world || bm_wasfreed (e))
		return FALSE;

	if (e.cy_trapped_by != world && e.cy_trapped_by != shooter)
		return FALSE;

	if (e.classname == "player")
	{
		if (e.health <= 0 || e.deadflag || e.bm_obs || e.solid == SOLID_NOT || !e.takedamage)
			return FALSE;
		if (e.veh_ride != world || EricCannon_Active (e))
			return FALSE;
		if (e == shooter)
			return Cyrax_TestOn (shooter);
		if ((teamplay == 1 || CTF_ENABLED) && shooter != world && e.team > 0 && e.team == shooter.team)
			return FALSE;
		return TRUE;
	}

	if (Cyrax_IsVehicle (e))
	{
		if (e.health <= 0 || e.jb_dying || e.fv_dying || e.fv_crashing || e.rr_dying)
			return FALSE;
		if (e.classname == "misc_will_dozer" && e.wd_state == WD_STATE_WRECK)
			return FALSE;
		if (e.classname == "misc_mm_tank" && e.mmt_state == MMT_STATE_WRECK)
			return FALSE;
		if (JJ_IsVehicle (e) && e.jj_state != JJ_STATE_IDLE)
			return FALSE;
		if (e.veh_kind > 0 && e.veh_state == VEH_STATE_WRECK)
			return FALSE;
		drv = Cyrax_VehDriver (e);
		if (drv != world)
		{
			if (drv == shooter)
				return Cyrax_TestOn (shooter);
			if ((teamplay == 1 || CTF_ENABLED) && shooter != world && drv.team > 0 && drv.team == shooter.team)
				return FALSE;
		}
		return TRUE;
	}

	if (e.classname == "milky")
	{
		if (e.milky_hp <= 0 || !e.takedamage)
			return FALSE;
		if (!e.milky_emerged && e.milky_owner == shooter)
			return FALSE;
		if ((teamplay == 1 || CTF_ENABLED) && shooter != world && e.milky_owner != world && e.milky_owner != shooter && e.milky_owner.team > 0 && e.milky_owner.team == shooter.team)
			return FALSE;
		return TRUE;
	}

	if (e.classname == "robdob")
	{
		if (e.fd_boom || e.fd_blowing || e.health <= 0)
			return FALSE;
		if (e.owner == shooter)
			return Cyrax_TestOn (shooter);
		if ((teamplay == 1 || CTF_ENABLED) && shooter != world && e.owner != world && e.owner.team > 0 && e.owner.team == shooter.team)
			return FALSE;
		return TRUE;
	}

	if (Cyrax_IsProjectile (e))
	{
		if (e.classname == "dookie_shot" && e.dk_done)
			return FALSE;
		if (e.solid == SOLID_NOT && e.cy_trapped_by != shooter)
			return FALSE;
		p_own = e.owner;
		if (p_own == shooter && time < e.fg_born + 0.15 && !Cyrax_TestOn (shooter))
			return FALSE;
		if ((teamplay == 1 || CTF_ENABLED) && shooter != world && p_own != world && p_own != shooter && p_own.team > 0 && p_own.team == shooter.team)
			return FALSE;
		return TRUE;
	}

	if (e.flags & FL_MONSTER)
		return (e.health > 0 && e.takedamage && e.solid != SOLID_NOT);

	return FALSE;
};

void(entity targ) Cyrax_RestoreVictimState =
{
	local entity oself, drv;

	if (targ == world || bm_wasfreed (targ))
		return;

	targ.cy_trapped_by = world;
	targ.cy_trapped_end = 0;

	if (targ.classname == "player")
	{
		targ.cy_st_mode = 0;
		targ.cy_st_prog = 0;
		targ.cy_st_dist = 0;
		if (targ.health > 0 && !targ.deadflag && !targ.bm_obs)
		{
			if (targ.cy_old_movetype && targ.cy_old_movetype != MOVETYPE_NONE)
				targ.movetype = targ.cy_old_movetype;
			else
				targ.movetype = MOVETYPE_WALK;
			if (targ.cy_old_weapon && (targ.items & targ.cy_old_weapon))
			{
				targ.weapon = targ.cy_old_weapon;
				oself = self;
				self = targ;
				W_SetCurrentAmmo ();
				self = oself;
			}
		}
		else if (!targ.bm_obs && targ.movetype == MOVETYPE_NONE)
			targ.movetype = MOVETYPE_TOSS;
		targ.cy_old_movetype = 0;
		targ.cy_old_weapon = 0;
		return;
	}

	if (Cyrax_IsVehicle (targ))
	{
		drv = Cyrax_VehDriver (targ);
		if (drv != world && !bm_wasfreed (drv))
		{
			drv.cy_trapped_by = world;
			drv.cy_trapped_end = 0;
			drv.cy_st_mode = 0;
			drv.cy_st_prog = 0;
			drv.cy_st_dist = 0;
		}
		if (targ.health > 0 && !targ.jb_dying && !targ.fv_dying && !targ.rr_dying)
		{
			if (drv == world && !targ.jb_ai && !targ.fv_ai)
			{
				targ.movetype = MOVETYPE_TOSS;
				if (targ.classname == "misc_will_dozer") targ.wd_air = TRUE;
				if (targ.classname == "misc_mm_tank") targ.mmt_air = TRUE;
			}
			else if (targ.cy_old_movetype)
				targ.movetype = targ.cy_old_movetype;
			else
				targ.movetype = MOVETYPE_NONE;
		}
		targ.cy_old_movetype = 0;
		return;
	}

	if (targ.classname == "milky")
	{
		if (targ.milky_hp > 0 && targ.takedamage)
		{
			if (targ.cy_old_movetype && targ.cy_old_movetype != MOVETYPE_NONE)
				targ.movetype = targ.cy_old_movetype;
			else
				targ.movetype = MOVETYPE_FLY;
		}
		targ.cy_old_movetype = 0;
		return;
	}

	if (Cyrax_IsProjectile (targ))
	{
		if (targ.cy_old_solid)
			targ.solid = targ.cy_old_solid;
		else
			targ.solid = SOLID_BBOX;
		if (targ.cy_old_touch)
			targ.touch = targ.cy_old_touch;
		if (targ.cy_old_think)
		{
			targ.think = targ.cy_old_think;
			targ.nextthink = time + 0.05;
		}
		if (targ.cy_old_movetype && targ.cy_old_movetype != MOVETYPE_NONE)
			targ.movetype = targ.cy_old_movetype;
		else
			targ.movetype = MOVETYPE_FLYMISSILE;
		targ.cy_old_movetype = 0;
		targ.cy_old_solid = 0;
		return;
	}

	if (targ.cy_old_movetype && targ.cy_old_movetype != MOVETYPE_NONE)
		targ.movetype = targ.cy_old_movetype;
	targ.cy_old_movetype = 0;
};

void(entity p) Cyrax_ReleaseHold =
{
	local entity targ, wrap;

	if (p == world || bm_wasfreed (p))
		return;

	targ = p.cy_hold_targ;
	wrap = p.cy_hold_wrap;

	p.cy_hold_targ = world;
	p.cy_hold_wrap = world;
	p.cy_hold_kind = 0;
	p.cy_hold_end = 0;
	p.cy_hold_phase = 0;
	p.cy_pull_snd_t = 0;
	Cyrax_ClearCrumbs (p);

	if (wrap != world && !bm_wasfreed (wrap) && wrap.classname == "cyrax_wrap")
		remove (wrap);

	if (targ != world && !bm_wasfreed (targ))
	{
		if (targ.cy_trapped_by == p)
			Cyrax_RestoreVictimState (targ);
	}

	if (p.classname == "player" && p.cy_charging <= 0 && p.cy_trapped_by == world)
	{
		p.cy_st_mode = 0;
		p.cy_st_prog = 0;
		p.cy_st_dist = 0;
	}
};

void(entity targ) Cyrax_ReleaseTargetEntity =
{
	local entity holder;

	if (targ == world || bm_wasfreed (targ))
		return;
	holder = targ.cy_trapped_by;
	if (holder != world && !bm_wasfreed (holder) && holder.cy_hold_targ == targ)
		Cyrax_ReleaseHold (holder);
	else
		Cyrax_RestoreVictimState (targ);
};

void(entity p) Cyrax_StopCharge =
{
	if (p.cy_charging > 0)
	{
		p.cy_charging = 0;
		sound (p, CHAN_WEAPON, "misc/null.wav", 1, ATTN_NORM);
	}
	if (p.cy_hold_targ == world && p.cy_trapped_by == world)
	{
		p.cy_st_mode = 0;
		p.cy_st_prog = 0;
		p.cy_st_dist = 0;
	}
};

void(entity p) Cyrax_ResetPlayer =
{
	local entity e, nx;

	if (p == world || bm_wasfreed (p))
		return;
	Cyrax_StopCharge (p);
	Cyrax_ReleaseHold (p);
	if (p.cy_trapped_by != world)
		Cyrax_ReleaseTargetEntity (p);
	p.cy_fire_t = 0;
	p.cy_vent_t = 0;
	p.cy_draw_t = 0;
	p.cy_catch_t = 0;
	p.cy_tether_t = 0;
	p.cy_empty = FALSE;
	p.cy_bonk_phase = 0;
	p.cy_bonk_t0 = 0;
	p.cy_bonk_hit_at = 0;
	p.cy_bonk_end = 0;
	p.cy_bonk_snd = FALSE;
	p.cy_click_ready = FALSE;
	p.cy_need_release = FALSE;
	p.cy_net = world;
	// nets still flying from this life: they used to vanish beside people while you were dead, or catch for your next life
	e = find (world, classname, "cyrax_net_proj");
	while (e)
	{
		nx = find (e, classname, "cyrax_net_proj");
		if (e.owner == p && e != self)
			remove (e);
		e = nx;
	}
	Cyrax_ClearCrumbs (p);
	p.cy_launch_until = 0;
	p.cy_st_mode = 0;
	p.cy_st_prog = 0;
	p.cy_st_dist = 0;
	if (p.cy_vm != world && !bm_wasfreed (p.cy_vm))
		p.cy_vm.alpha = -1;
};

void(entity p) Cyrax_ClientGone =
{
	local entity e, nx;

	Cyrax_ResetPlayer (p);
	if (p.cy_vm != world)
	{
		if (!bm_wasfreed (p.cy_vm) && p.cy_vm.owner == p)
			remove (p.cy_vm);
		p.cy_vm = world;
	}
	e = find (world, classname, "cyrax_net_proj");
	while (e)
	{
		nx = find (e, classname, "cyrax_net_proj");
		if (e.owner == p)
			remove (e);
		e = nx;
	}
	e = find (world, classname, "cyrax_wrap");
	while (e)
	{
		nx = find (e, classname, "cyrax_wrap");
		if (e.owner == p)
			remove (e);
		e = nx;
	}
	e = find (world, classname, "cyrax_crumb");
	while (e)
	{
		nx = find (e, classname, "cyrax_crumb");
		if (e.owner == p)
			remove (e);
		e = nx;
	}
};

// ---------------------------------------------------------------- viewmodel (progs/v_cyrax.md3, skins 0..67)

void(entity vm, entity p) Cyrax_UpdateVMVisual =
{
	local float hide, u, idx, ease, sw1, sw2, spd, dt_f;
	local vector vxy;

	hide = (p.classname != "player" || p.weapon != IT_FUNGUN || p.fg_sel != FG_CYRAX
		|| p.health <= 0 || p.deadflag || intermission_running || p.clientcamera != p
		|| p.meleeing == 1 || p.throwing == 1 || p.cy_trapped_by != world || p.cy_bonk_phase > 0
		|| (p.bm_rl_slot != 0 && !p.bm_rl_quiet)
		|| FD_Flying (p) || Veh_Driving (p) || JohnBird_Flying (p) || RocketRider_Flying (p)
		|| EricCannon_Active (p) || MMTank_Driving (p) || FlyVeh_Flying (p) || WD_Active (p) || JJ_Active (p) || Binoc_On (p));

	if (hide)
	{
		if (p.cy_vm_was_on)
			p.cy_vm_was_on = FALSE;
		vm.alpha = -1;
		return;
	}

	p.weaponmodel = "";
	vm.frame = 0;
	vm.origin = '0 0 0';
	vm.angles = '0 0 0';

	if (!p.cy_vm_was_on)
	{
		p.cy_vm_was_on = TRUE;
		if (p.cy_charging <= 0 && (!p.cy_fire_t || time >= p.cy_fire_t + CY_FIRE_ANIM_TIME))
			p.cy_draw_t = time;
	}

	vm.alpha = 1;

	if (p.super_damage_finished > time)
		vm.colormod = '0.5 0.7 1.5';
	else
		vm.colormod = '1 1 1';

	// 1. Charge buildup (skins 8..31)
	if (p.cy_charging > 0)
	{
		u = (time - p.cy_charging) / CY_CHARGE_TIME;
		if (u < 0) u = 0;
		if (u > 0.999) u = 0.999;
		idx = floor (u * CY_VM_CHARGE_COUNT);
		vm.skin = CY_VM_CHARGE_SKIN + idx;
		// The frames carry the shake; this only adds a slow, small lean (fast wobble here strobed
		// at the network rate and read as stutter).
		sw1 = sin (time * 9.0);
		vm.origin_x = -0.6 * u;
		vm.origin_z = -0.4 * u + sw1 * 0.08 * u;
		vm.angles_z = sw1 * 0.5 * u;
		return;
	}

	// 2. Dopamine capture celebration (skins 56..67)
	if (p.cy_catch_t > 0 && time < p.cy_catch_t + CY_CATCH_ANIM_TIME)
	{
		u = (time - p.cy_catch_t) / CY_CATCH_ANIM_TIME;
		if (u < 0) u = 0;
		if (u > 0.999) u = 0.999;
		idx = floor (u * CY_VM_CATCH_COUNT);
		if (idx >= CY_VM_CATCH_COUNT)
			idx = CY_VM_CATCH_COUNT - 1;
		vm.skin = CY_VM_CATCH_SKIN + idx;
		sw1 = sin (u * 3.14159);
		sw2 = sin (u * 6.28318 * 2.0);
		vm.origin_x = 1.6 * sw1;
		vm.origin_y = 0.7 * sw1;
		vm.origin_z = 1.8 * sw1 + 0.35 * sw2 * (1 - u);
		vm.angles_x = -3.8 * sw1;
		vm.angles_z = 2.6 * sw2 * (1 - u);
		return;
	}

	// 3. Fire blast & recoil (skins 32..43: 32..36 muzzle flash, 37..43 recoil return)
	if (p.cy_fire_t > 0 && time < p.cy_fire_t + CY_FIRE_ANIM_TIME)
	{
		dt_f = time - p.cy_fire_t;
		if (dt_f < 0.14)
		{
			u = dt_f / 0.14;
			if (u > 0.999) u = 0.999;
			idx = floor (u * 5);
			vm.skin = CY_VM_FIRE_SKIN + idx;
			vm.origin_x = -3.4 * (1 - 0.3 * u);
			vm.origin_z = 0.8 * (1 - u);
			vm.angles_x = -4.2 * (1 - u);
		}
		else
		{
			u = (dt_f - 0.14) / (CY_FIRE_ANIM_TIME - 0.14);
			if (u > 0.999) u = 0.999;
			idx = 5 + floor (u * 7);
			if (idx >= CY_VM_FIRE_COUNT)
				idx = CY_VM_FIRE_COUNT - 1;
			vm.skin = CY_VM_FIRE_SKIN + idx;
			ease = 1 - (1 - u) * (1 - u);
			vm.origin_x = -2.4 * (1 - ease);
			vm.angles_x = -2.6 * (1 - ease);
		}
		return;
	}

	// 4. Early-abort vent / cooldown (skins 50..55)
	if (p.cy_vent_t > 0 && time < p.cy_vent_t + CY_VENT_ANIM_TIME)
	{
		u = (time - p.cy_vent_t) / CY_VENT_ANIM_TIME;
		if (u < 0) u = 0;
		if (u > 0.999) u = 0.999;
		idx = floor (u * CY_VM_VENT_COUNT);
		vm.skin = CY_VM_VENT_SKIN + idx;
		vm.origin_x = -0.9 * (1 - u);
		vm.origin_z = -0.8 * sin (u * 3.14159);
		vm.angles_x = 2.0 * sin (u * 3.14159);
		return;
	}

	// 5. Draw / raise pop-up (skins 44..49)
	if (p.cy_draw_t > 0 && time >= p.cy_draw_t && time < p.cy_draw_t + CY_DRAW_ANIM_TIME)
	{
		u = (time - p.cy_draw_t) / CY_DRAW_ANIM_TIME;
		if (u < 0) u = 0;
		if (u > 0.999) u = 0.999;
		idx = floor (u * CY_VM_DRAW_COUNT);
		vm.skin = CY_VM_DRAW_SKIN + idx;
		ease = 1 - (1 - u) * (1 - u);
		vm.origin_z = -16.0 * (1 - ease);
		return;
	}

	// 6. Idle (skins 0..7)
	idx = floor (time * 10);
	idx = idx - CY_VM_IDLE_COUNT * floor (idx / CY_VM_IDLE_COUNT);
	vm.skin = CY_VM_IDLE_SKIN + idx;

	vxy = p.velocity;
	vxy_z = 0;
	spd = vlen (vxy) / 320;
	if (spd > 1) spd = 1;
	sw1 = sin (time * 2.4);
	sw2 = cos (time * 4.8);
	vm.origin_y = 0.14 * sw1 + 0.35 * spd * sin (time * 8.0);
	vm.origin_z = 0.12 * sw2 - 0.28 * spd * fabs (sin (time * 8.0));
};

void() Cyrax_VMThink =
{
	local entity p;

	p = self.owner;
	if (p == world || bm_wasfreed (p) || p.classname != "player" || intermission_running)
	{
		if (p != world && !bm_wasfreed (p) && p.cy_vm == self)
			p.cy_vm = world;
		remove (self);
		return;
	}
	Cyrax_UpdateVMVisual (self, p);
	self.nextthink = time;
};

void(entity p) Cyrax_EnsureVM =
{
	local entity vm;

	if (p.ishuman != 1)
		return;
	vm = p.cy_vm;
	if (vm == world || bm_wasfreed (vm) || vm.owner != p)
	{
		if (p.weapon != IT_FUNGUN || p.fg_sel != FG_CYRAX)
			return;
		vm = spawn ();
		vm.classname = "cyrax_vm";
		vm.owner = p;
		vm.viewmodelforclient = p;
		vm.movetype = MOVETYPE_NONE;
		vm.solid = SOLID_NOT;
		vm.alpha = -1;
		setmodel (vm, "progs/v_cyrax.md3");
		setsize (vm, VEC_ORIGIN, VEC_ORIGIN);
		vm.think = Cyrax_VMThink;
		vm.nextthink = time;
		p.cy_vm = vm;
	}
	Cyrax_UpdateVMVisual (vm, p);
};

// ---------------------------------------------------------------- wrapped green net & capture

void(entity wrap, entity targ) Cyrax_PositionWrap =
{
	local vector ofs;
	local float f;

	if (Cyrax_IsVehicle (targ))
	{
		wrap.scale = JJ_IsVehicle (targ) ? 2.15 : 1.75;
		ofs = JJ_IsVehicle (targ) ? '0 0 32' : '0 0 18';
	}
	else if (targ.classname == "milky")
	{
		wrap.scale = 2.10;
		ofs = '0 0 -18';
	}
	else if (Cyrax_IsProjectile (targ))
	{
		wrap.scale = 0.72;
		ofs = '0 0 0';
	}
	else
	{
		wrap.scale = 1.35;
		ofs = '0 0 0';
	}
	setorigin (wrap, targ.origin + ofs);
	f = floor (time * 14);
	wrap.frame = f - 8 * floor (f / 8);
	wrap.angles_y = time * 180 - 360 * floor (time * 0.5);	// from the clock: two callers per tick spun it double and unevenly
};

void() Cyrax_WrapThink =
{
	local entity p, targ;

	p = self.owner;
	targ = self.cy_targ;
	if (p == world || bm_wasfreed (p) || p.classname != "player" || p.health <= 0
		|| targ == world || bm_wasfreed (targ) || targ.cy_trapped_by != p
		|| p.cy_hold_targ != targ || time >= p.cy_hold_end)
	{
		remove (self);
		return;
	}
	Cyrax_PositionWrap (self, targ);
	self.nextthink = time + 0.03;
};

void(entity victim) Cyrax_ForceVictimAxe =
{
	local entity oself;

	if (victim.classname != "player")
		return;
	DK_ResetPlayer (victim);
	GJ_ResetPlayer (victim);
	KY_ResetPlayer (victim);
	RH_ResetPlayer (victim);
	victim.wc_charging = 0;
	victim.milky_wind = 0;
	victim.pk_throw_at = 0;
	victim.ns_throw_at = 0;
	victim.hm_state = 0;
	victim.cy_charging = 0;
	if (victim.bn_on)
	{
		victim.bn_on = FALSE;
		victim.viewzoom = 0;
		centerprint (victim, "");
	}
	if (victim.jp_on)
	{
		oself = self;
		self = victim;
		Jetpack_Off ();
		self = oself;
	}
	if (victim.weapon != IT_AXE)
	{
		victim.weapon = IT_AXE;
		oself = self;
		self = victim;
		W_SetCurrentAmmo ();
		self = oself;
	}
	HeldVwep_Clear (victim);
};

void(entity shooter, entity targ, vector hit_org) Cyrax_Capture =
{
	local entity wrap, drv;
	local float kind;
	local vector cpos;

	if (shooter == world || bm_wasfreed (shooter) || shooter.classname != "player" || shooter.health <= 0)
		return;
	targ = Cyrax_ResolveTarget (targ);
	if (!Cyrax_IsValidTarget (shooter, targ))
		return;

	if (shooter.cy_hold_targ != world)
		return;		// a net still in flight never swaps out the catch you already hold (2026-11-26b)
	// a charge started before this catch would fire a second net and break the pull route: stop it, and make the
	// trigger come up before the Bonk click counts
	if (shooter.cy_charging > 0)
		Cyrax_StopCharge (shooter);
	shooter.cy_need_release = shooter.button0;

	if (Cyrax_IsVehicle (targ))
		kind = 1;
	else if (targ.classname == "milky")
		kind = 2;
	else if (Cyrax_IsProjectile (targ))
		kind = 3;
	else
		kind = 0;

	cpos = Cyrax_TargetCenter (targ);
	Cyrax_Fx (cy_fx_net_capture, cpos, '0 0 0', 1);
	sound7 (targ, CHAN_AUTO, "cyrax/capture.wav", 1.0, ATTN_NORM, SNDSPD);
	if (shooter != targ)
		sound7 (shooter, CHAN_AUTO, "cyrax/capture.wav", 0.75, ATTN_NORM, SNDSPD);

	targ.cy_trapped_by = shooter;
	// The holder ends the hold (Cyrax_BreakNet); the victim's own timer is only a safety net.
	targ.cy_trapped_end = time + Cyrax_HoldTime () + 0.5;
	targ.cy_old_movetype = targ.movetype;
	targ.cy_prog_t = time;
	targ.cy_last_prog_org = targ.origin;
	targ.cy_hops = 0;
	targ.movetype = MOVETYPE_NONE;
	targ.velocity = '0 0 0';
	targ.flags = targ.flags - (targ.flags & FL_ONGROUND);

	if (kind == 0)
	{
		// Do not let a netted victim hold someone else or keep charging weapons
		if (targ != shooter && targ.cy_hold_targ != world)
			Cyrax_ReleaseHold (targ);
		if (targ != shooter && targ.classname == "player")
		{
			targ.cy_old_weapon = targ.weapon;
			Cyrax_ForceVictimAxe (targ);
		}
		if (targ.classname == "player")
			targ.disableclientprediction = 1;
	}
	else if (kind == 1)
	{
		drv = Cyrax_VehDriver (targ);
		if (drv != world && !bm_wasfreed (drv))
		{
			drv.cy_trapped_by = shooter;
			drv.cy_trapped_end = targ.cy_trapped_end;
		}
	}
	else if (kind == 3)
	{
		targ.cy_old_solid = targ.solid;
		targ.cy_old_touch = targ.touch;
		targ.cy_old_think = targ.think;
		targ.solid = SOLID_NOT;
		targ.touch = SUB_Null;
		targ.think = SUB_Null;
	}

	wrap = spawn ();
	wrap.classname = "cyrax_wrap";
	wrap.owner = shooter;
	wrap.cy_targ = targ;
	wrap.movetype = MOVETYPE_NONE;
	wrap.solid = SOLID_NOT;
	wrap.effects = EF_FULLBRIGHT;
	setmodel (wrap, "progs/cyrax_wrap.md3");
	setsize (wrap, VEC_ORIGIN, VEC_ORIGIN);
	Cyrax_PositionWrap (wrap, targ);
	wrap.think = Cyrax_WrapThink;
	wrap.nextthink = time + 0.03;

	shooter.cy_hold_targ = targ;
	shooter.cy_hold_wrap = wrap;
	shooter.cy_hold_kind = kind;
	shooter.cy_hold_end = time + Cyrax_HoldTime ();
	shooter.cy_hold_phase = 1;
	shooter.cy_route_i = 0;
	shooter.cy_route_t = 0;
	shooter.cy_net = world;
	shooter.cy_pull_snd_t = time + 0.05;
	shooter.cy_catch_t = time;
	shooter.cy_tether_t = 0;
	shooter.cy_click_ready = TRUE;		// allow holding +attack through capture to swing the hammer immediately
	shooter.cy_st_flash = shooter.cy_st_flash + 1;
	shooter.cy_st_kind = kind;
	shooter.cy_st_dist = floor (vlen (targ.origin - shooter.origin));
};

// ---------------------------------------------------------------- flying net projectile

// A missed net sticks to whatever it hit for a moment and fades, so you always see where it went.
void() Cyrax_SplatThink =
{
	local float u;

	u = (time - self.cy_splat_t) / CY_SPLAT_TIME;
	if (u >= 1)
	{
		remove (self);
		return;
	}
	self.alpha = 1 - u * 0.9;
	self.nextthink = time + 0.03;
};

void() Cyrax_NetSplat =
{
	local vector dir, n, spot, up_ref;

	dir = (vlen (self.cy_vel) > 1) ? normalize (self.cy_vel) : '0 0 -1';
	tracebox (self.origin - dir * 18, '-2 -2 -2', '2 2 2', self.origin + dir * 24, TRUE, self);
	if (trace_fraction >= 1 || trace_plane_normal == VEC_ORIGIN)
		traceline (self.origin - dir * 18, self.origin + dir * 24, TRUE, self);
	if (trace_fraction < 1 && trace_plane_normal != VEC_ORIGIN)
	{
		n = normalize (trace_plane_normal);
		spot = trace_endpos;
		traceline (spot + n * 6, spot - n * 18, TRUE, self);
		if (trace_fraction < 1 && trace_plane_normal != VEC_ORIGIN)
			spot = trace_endpos;
	}
	else
	{
		n = '0 0 0' - dir;
		spot = self.origin;
	}

	// cyrax_net.md3 apex is at local X=+18, outer rim at X=-12: orient +X out along normal n
	// and offset by +11.5 * scale so the outer rim presses flush onto floors, walls, and ceilings.
	up_ref = (fabs (n_z) < 0.9) ? '0 0 1' : '1 0 0';
	up_ref = normalize (up_ref - n * (up_ref * n));
	self.angles = vectoangles2 (n, up_ref);
	self.scale = (self.cy_scale_full > 0) ? self.cy_scale_full : CY_NET_SCALE;
	setorigin (self, spot + n * (11.5 * self.scale));

	Cyrax_Fx (cy_fx_muzzle_dust, spot + n * 4, n * 24, 1);
	sound7 (self, CHAN_AUTO, "cyrax/vent.wav", 0.55, ATTN_NORM, SNDSPD);
	if (self.owner != world && !bm_wasfreed (self.owner) && self.owner.cy_net == self)
		self.owner.cy_net = world;
	self.classname = "cyrax_net_splat";
	self.movetype = MOVETYPE_NONE;
	self.solid = SOLID_NOT;
	self.velocity = '0 0 0';
	self.touch = SUB_Null;
	self.traileffectnum = 0;
	self.cy_splat_t = time;
	self.alpha = 1;
	self.think = Cyrax_SplatThink;
	self.nextthink = time + 0.03;
};

void() Cyrax_NetTouch =
{
	local entity shooter, targ;
	local vector fwd_step;

	if (other == self.owner)
		return;
	if (other.solid == SOLID_TRIGGER)
		return;
	if (pointcontents (self.origin) == CONTENT_SKY)
	{
		remove (self);
		return;
	}

	shooter = self.owner;
	targ = Cyrax_ResolveTarget (other);

	if (Cyrax_IsValidTarget (shooter, targ))
	{
		Cyrax_Capture (shooter, targ, self.origin);
		remove (self);
		return;
	}

	Cyrax_NetSplat ();
};

// Catch anything valid within the net's radius that it can see.
float(entity net) Cyrax_NetProximity =
{
	local entity head, targ;
	local vector cpos, bmin, bmax;
	local float r, rad_pad;

	r = net.cy_radius;
	head = findradius (net.origin, r + 96);
	while (head != world)
	{
		targ = Cyrax_ResolveTarget (head);
		if (targ != world && !(targ == net.owner && time < net.fg_born + 0.15) && Cyrax_IsValidTarget (net.owner, targ))
		{
			cpos = Cyrax_TargetCenter (targ);
			bmin = targ.mins;
			bmax = targ.maxs;
			rad_pad = min (72, vlen (bmax - bmin) * 0.35);
			if (vlen (targ.origin - net.origin) <= r + rad_pad || vlen (cpos - net.origin) <= r + rad_pad)
			{
				traceline (net.origin, cpos, TRUE, net);
				if (trace_fraction == 1)
				{
					Cyrax_Capture (net.owner, targ, net.origin);
					return TRUE;
				}
			}
		}
		head = head.chain;
	}
	return FALSE;
};

void() Cyrax_NetThink =
{
	local float f;

	if (time >= self.fg_born + CY_NET_LIFE || pointcontents (self.origin) == CONTENT_SKY)
	{
		if (self.owner != world && !bm_wasfreed (self.owner) && self.owner.cy_net == self)
			self.owner.cy_net = world;
		remove (self);
		return;
	}

	if (Cyrax_NetProximity (self))
	{
		remove (self);
		return;
	}

	// Unfurl from small to full size over the first 0.18s
	f = (time - self.fg_born) / 0.18;
	if (f > 1)
		f = 1;
	self.scale = self.cy_scale_full * (0.3 + 0.7 * f);

	f = floor ((time - self.fg_born) * 18);
	self.frame = f - 8 * floor (f / 8);
	self.angles = vectoangles (self.cy_vel);
	self.angles_z = 0;
	self.nextthink = time + 0.02;
};

void(entity p, float weak) Cyrax_FireNet =
{
	local entity net, pb;
	local vector muz, eye, aim_pt, dir;

	FunGun_SetAmmo (p, FG_CYRAX, 1);
	FunGun_Lock (FG_CYRAX);

	p.cy_charging = 0;
	p.cy_fire_t = time;
	p.fg_fire_t = time;
	{
		local entity oself;
		oself = self;
		self = p;
		TW_TriggerSequence ();
		self = oself;
	}
	p.bm_lastshot = time + 0.35;
	p.cy_click_ready = FALSE;

	// Fresh route: the victim is pulled back along the net's flight line, then the shooter's breadcrumbs.
	Cyrax_ClearCrumbs (p);
	p.cy_fire_org = p.origin;

	makevectors (p.v_angle);
	eye = p.origin + p.view_ofs;

	// Spawn point traced with the net's own hull, so it never starts inside a wall.
	tracebox (eye, '-6 -6 -6', '6 6 6', eye + v_forward * 26 + v_right * 6 - v_up * 5, TRUE, p);
	muz = trace_endpos;

	traceline (eye, eye + v_forward * 2048, FALSE, p);
	if (trace_fraction * 2048 < 96)
		dir = v_forward;
	else
	{
		aim_pt = trace_endpos;
		dir = normalize (aim_pt - muz);
		if (dir == VEC_ORIGIN)
			dir = v_forward;
	}

	// Slight player pushback recoil & muzzle FX (respects autocvar_pushback so online play avoids velocity snaps)
	if (autocvar_pushback != 0)
		p.velocity = p.velocity - v_forward * (weak ? CY_RECOIL_PUSH * 0.5 : CY_RECOIL_PUSH);
	p.effects = p.effects | EF_MUZZLEFLASH;
	p.punchangle_x = weak ? -2.5 : -4.0;
	player_mm1 ();

	Cyrax_Fx (cy_fx_muzzle_flash, muz, dir * 200, 1);
	Cyrax_Fx (cy_fx_muzzle_dust, muz, dir * 120, 1);
	sound7 (p, CHAN_WEAPON, "cyrax/fire.wav", weak ? 0.8 : 1.0, ATTN_NORM, weak ? SNDSPD * 1.15 : SNDSPD);

	p.attack_finished = time + 0.25;

	// Point-blank: someone right in front of the muzzle is caught at once.
	Antilag_Rewind (p);
	tracebox (eye, '-24 -24 -24', '24 24 24', eye + v_forward * 80, FALSE, p);
	Antilag_Restore ();
	pb = trace_ent;
	if (pb != world && pb.classname == "player" && pb.jb_vehicle != world)
		pb = pb.jb_vehicle;
	if (pb != world && pb != p && Cyrax_IsValidTarget (p, pb))
	{
		Cyrax_Capture (p, pb, trace_endpos);
		if (p.cy_hold_targ == pb)
			return;
	}

	net = spawn ();
	net.classname = "cyrax_net_proj";
	net.owner = p;
	net.fg_born = time;
	net.movetype = MOVETYPE_FLYMISSILE;
	net.solid = SOLID_BBOX;
	net.effects = EF_FULLBRIGHT;
	setmodel (net, "progs/cyrax_net.md3");
	// Rocket-style point hull so hallway corners/walls don't snag it; targets are caught by proximity.
	setsize (net, '0 0 0', '0 0 0');
	setorigin (net, muz);
	if (weak)
	{
		net.cy_scale_full = CY_NET_SCALE * 0.7;
		net.cy_radius = CY_WEAK_RADIUS;
		net.cy_vel = dir * CY_WEAK_SPEED;
	}
	else
	{
		net.cy_scale_full = CY_NET_SCALE;
		net.cy_radius = CY_CATCH_RADIUS;
		net.cy_vel = dir * CY_NET_SPEED;
	}
	net.scale = net.cy_scale_full * 0.3;
	net.velocity = net.cy_vel;
	net.angles = vectoangles (dir);
	net.angles_z = 0;
	if (cy_fx_net_trail >= 0)
		net.traileffectnum = cy_fx_net_trail;
	net.touch = Cyrax_NetTouch;
	net.think = Cyrax_NetThink;
	net.nextthink = time + 0.02;
	p.cy_net = net;
	FB_Register (net, FB_NET);

	// Catch anyone already inside the radius at the muzzle.
	if (Cyrax_NetProximity (net))
	{
		p.cy_net = world;
		remove (net);
	}
};

// ---------------------------------------------------------------- pull, hold & geometry-safe movement

vector(entity p, entity targ) Cyrax_CalcHoldPoint =
{
	local vector eye, want, bmin, bmax, ofs;

	makevectors (p.v_angle);
	eye = p.origin + p.view_ofs;
	if (Cyrax_IsVehicle (targ))
		ofs = '0 0 -18';
	else if (targ.classname == "milky")
		ofs = '0 0 10';
	else if (Cyrax_IsProjectile (targ))
		ofs = '0 0 2';
	else
		ofs = '0 0 -10';

	traceline (eye, eye + v_forward * CY_HOLD_DIST, TRUE, p);
	want = trace_endpos;
	if (trace_fraction < 1)
		want = want + trace_plane_normal * 20;
	want = want + ofs;

	bmin = targ.mins;
	bmax = targ.maxs;
	if (bmin == VEC_ORIGIN && bmax == VEC_ORIGIN)
	{
		bmin = '-16 -16 -24';
		bmax = '16 16 32';
	}
	tracebox (eye + ofs, bmin, bmax, want, TRUE, targ);
	if (!trace_startsolid)
		return trace_endpos;

	traceline (targ.origin, want, TRUE, targ);
	if (trace_fraction < 1)
		return trace_endpos + trace_plane_normal * 18;
	return want;
};

vector(entity targ) Cyrax_HullMins =
{
	if (targ.mins == VEC_ORIGIN && targ.maxs == VEC_ORIGIN)
		return '-16 -16 -24';
	return targ.mins;
};

vector(entity targ) Cyrax_HullMaxs =
{
	if (targ.mins == VEC_ORIGIN && targ.maxs == VEC_ORIGIN)
		return '16 16 32';
	return targ.maxs;
};

// TRUE when the target's hull fits at pos.
float(entity targ, vector pos) Cyrax_HullFits =
{
	tracebox (pos, Cyrax_HullMins (targ), Cyrax_HullMaxs (targ), pos, TRUE, targ);
	return (!trace_startsolid && !trace_allsolid);
};

// TRUE when the target's hull can travel straight from a to b.
float(entity targ, vector a, vector b) Cyrax_HullClear =
{
	tracebox (a, Cyrax_HullMins (targ), Cyrax_HullMaxs (targ), b, TRUE, targ);
	return (!trace_startsolid && !trace_allsolid && trace_fraction >= 1);
};

// Quake-style slide move: on hitting a wall, try an 18u step up, else slide the rest along it (3 tries).
void(entity targ, vector move) Cyrax_SlideMove =
{
	local vector bmin, bmax, rest, n;
	local float i;

	bmin = Cyrax_HullMins (targ);
	bmax = Cyrax_HullMaxs (targ);
	i = 0;
	while (i < 3 && vlen (move) > 0.1)
	{
		tracebox (targ.origin, bmin, bmax, targ.origin + move, TRUE, targ);
		if (trace_startsolid || trace_allsolid)
		{
			// Wedged: lift gently to free the hull
			tracebox (targ.origin + '0 0 6', bmin, bmax, targ.origin + '0 0 6' + move, TRUE, targ);
			if (!trace_startsolid && !trace_allsolid)
				setorigin (targ, trace_endpos);
			return;
		}
		setorigin (targ, trace_endpos);
		if (trace_fraction >= 1)
			return;
		rest = move * (1 - trace_fraction);
		n = trace_plane_normal;
		if (i == 0 && n_z > -0.7 && n_z < 0.7)
		{
			tracebox (targ.origin + '0 0 18', bmin, bmax, targ.origin + '0 0 18' + rest, TRUE, targ);
			if (!trace_startsolid && !trace_allsolid && trace_fraction > 0.5)
			{
				setorigin (targ, trace_endpos);
				return;
			}
		}
		move = rest - n * (rest * n);
		i = i + 1;
	}
};

float(entity targ, vector pos, vector goal) Cyrax_HopSees =
{
	traceline (pos, goal, TRUE, targ);
	return (trace_fraction == 1 && !trace_startsolid);
};

// No progress: hop forward toward goal to the first spot (up to 96u ahead) where the hull fits.
// If nothing fits, snap onto the goal when it fits there. Returns TRUE when it moved.
float(entity targ, vector goal) Cyrax_Hop =
{
	local vector dir, pos, org;
	local float s, d;

	org = targ.origin;
	d = vlen (goal - org);
	if (d < 1)
		return FALSE;
	dir = normalize (goal - org);
	s = 8;
	while (s <= 96)
	{
		if (s > d)
			pos = goal;
		else
			pos = org + dir * s;
		// a spot must also see the goal (a crumb or the hold point, both reachable): no hopping through walls or doors
		if (s > 12 && Cyrax_HullFits (targ, pos) && Cyrax_HopSees (targ, pos, goal))
		{
			setorigin (targ, pos);
			Cyrax_Fx (cy_fx_net_capture, pos, '0 0 0', 1);
			return TRUE;
		}
		if (s > 12 && Cyrax_HullFits (targ, pos + '0 0 18') && Cyrax_HopSees (targ, pos + '0 0 18', goal))
		{
			setorigin (targ, pos + '0 0 18');
			Cyrax_Fx (cy_fx_net_capture, pos, '0 0 0', 1);
			return TRUE;
		}
		if (s > d)
			break;
		s = s + 8;
	}
	if (Cyrax_HullFits (targ, goal))
	{
		setorigin (targ, goal);
		Cyrax_Fx (cy_fx_net_capture, goal, '0 0 0', 1);
		return TRUE;
	}
	return FALSE;
};

// Where the victim should head now: a route point, or the hold point once the way is clear.
// Route points 0..n (fire origin, then crumbs); index n+1 means "the hold point".
vector(entity p, entity targ, vector hold_pt) Cyrax_RouteGoal =
{
	local float n, i, best;
	local entity c;
	local vector wp;

	n = p.cy_crumb_n;
	if (p.cy_route_i > n + 1)
		p.cy_route_i = n + 1;

	// Shortcuts, 10 times a second: head for the furthest point along the route the hull can reach straight.
	if (time >= p.cy_route_t)
	{
		p.cy_route_t = time + 0.1;
		if (Cyrax_HullClear (targ, targ.origin, hold_pt))
			p.cy_route_i = n + 1;
		else if (p.cy_route_i <= n)
		{
			best = -1;
			if (p.cy_route_i <= 0 && Cyrax_HullClear (targ, targ.origin, p.cy_fire_org))
				best = 0;
			i = 1;
			c = p.cy_crumbs;
			while (c != world)
			{
				if (i >= p.cy_route_i && Cyrax_HullClear (targ, targ.origin, c.origin))
					best = i;
				c = c.cy_next;
				i = i + 1;
			}
			if (best >= 0)
				p.cy_route_i = best;
		}
	}

	// Skip route points the victim has reached, or that sit on top of the shooter.
	while (p.cy_route_i <= n)
	{
		wp = Cyrax_RoutePoint (p, p.cy_route_i);
		if (vlen (wp - targ.origin) > 24 && vlen (wp - p.origin) > 64)
			return wp;
		p.cy_route_i = p.cy_route_i + 1;
	}
	return hold_pt;
};

// Move the victim one tick toward goal, never stuck: slide along walls, hop when no progress.
void(entity p, entity targ, vector goal, float max_step) Cyrax_PullStep =
{
	local vector delta;
	local float d;

	delta = goal - targ.origin;
	d = vlen (delta);
	if (d > 0.5)
	{
		if (d > max_step)
			delta = normalize (delta) * max_step;
		Cyrax_SlideMove (targ, delta);
	}

	if (time >= targ.cy_prog_t + CY_STUCK_TIME)
	{
		// Progress means getting closer to the goal: sliding sideways along a wall doesn't count.
		if (vlen (goal - targ.origin) > 24 && vlen (goal - targ.cy_last_prog_org) - vlen (goal - targ.origin) < CY_STUCK_DIST)
		{
			if (Cyrax_Hop (targ, goal))
				targ.cy_hops = targ.cy_hops + 1;
			else if (p.cy_route_i <= p.cy_crumb_n)
				p.cy_route_i = p.cy_route_i + 1;	// unreachable point: go for the next one
		}
		targ.cy_prog_t = time;
		targ.cy_last_prog_org = targ.origin;
	}
};

// ---------------------------------------------------------------- Bonk-Launch strike (auto-equips IT_AXE)

void(entity p) Cyrax_ExecuteBonkLaunch =
{
	local entity targ, old_own;
	local float kind;
	local vector aim_dir, launch_vel, cpos;

	targ = p.cy_hold_targ;
	kind = p.cy_hold_kind;
	if (targ == world || bm_wasfreed (targ))
	{
		Cyrax_ReleaseHold (p);
		return;
	}

	makevectors (p.v_angle);
	aim_dir = normalize (v_forward);
	launch_vel = aim_dir * CY_BONK_SPEED + '0 0 1' * CY_BONK_UP;
	cpos = Cyrax_TargetCenter (targ);

	// Release net trap/wrap before applying launch physics and damage
	Cyrax_ReleaseHold (p);

	Cyrax_Fx (cy_fx_bonk_launch, cpos, aim_dir * 260, 1);
	sound7 (p, CHAN_AUTO, "cyrax/bonk_launch.wav", 1.0, ATTN_NORM, SNDSPD);
	sound7 (p, CHAN_WEAPON, "hammer/frying_pan.wav", 1.0, ATTN_NORM, SNDSPD);
	p.effects = p.effects | EF_MUZZLEFLASH;
	p.punchangle_x = -6.0;
	Hammer_Body1 ();

	if (kind == 0)
	{
		if (targ.health > 0 && !targ.deadflag)
		{
			targ.movetype = (targ.classname == "player") ? MOVETYPE_WALK : MOVETYPE_STEP;
			targ.flags = targ.flags - (targ.flags & FL_ONGROUND);
			tracebox (targ.origin, Cyrax_HullMins (targ), Cyrax_HullMaxs (targ), targ.origin + '0 0 4', TRUE, targ);
			if (!trace_startsolid)
				setorigin (targ, trace_endpos);
			targ.velocity = launch_vel;
			targ.cy_launch_until = time + 0.55;
			if (targ.classname == "player")
				targ.disableclientprediction = 1;
			fg_inflicting = FG_CYRAX;
			T_Damage (targ, p, p, CY_BONK_DMG);
			fg_inflicting = 0;
		}
	}
	else if (kind == 1)
	{
		if (targ.health > 0 && !targ.jb_dying && !targ.fv_dying && !targ.rr_dying)
		{
			if (Cyrax_VehDriver (targ) == world && !targ.jb_ai && !targ.fv_ai)
			{
				targ.movetype = MOVETYPE_TOSS;
				if (targ.classname == "misc_will_dozer") targ.wd_air = TRUE;
				if (targ.classname == "misc_mm_tank") targ.mmt_air = TRUE;
			}
			targ.flags = targ.flags - (targ.flags & FL_ONGROUND);
			targ.velocity = launch_vel;
			targ.cy_launch_until = time + 0.75;
			if (targ.classname == "misc_will_dozer") { targ.wd_ext_vel = launch_vel; targ.wd_ext_vel_z = 0; targ.wd_vz = launch_vel_z; }
			fg_inflicting = FG_CYRAX;
			T_Damage (targ, p, p, CY_BONK_DMG);
			fg_inflicting = 0;
		}
	}
	else if (kind == 2)
	{
		if (targ.milky_hp > 0 && targ.takedamage)
		{
			old_own = targ.milky_owner;
			if (old_own != world && !bm_wasfreed (old_own) && old_own.milky_active == targ)
				old_own.milky_active = world;
			targ.milky_owner = p;
			p.milky_active = targ;
			targ.owner = world;
			targ.milky_target = world;
			if (!targ.milky_emerged)
			{
				targ.scale = MILKY_SCALE;
				setsize (targ, MILKY_MIN, MILKY_MAX);
				targ.traileffectnum = particleeffectnum ("milky_trail");
			}
			targ.milky_emerged = TRUE;
			targ.milky_born = time;
			targ.milky_seen = time;
			targ.milky_scan = time + 0.1;
			targ.milky_dir = aim_dir;
			targ.movetype = MOVETYPE_FLY;
			targ.velocity = launch_vel;
			targ.cy_launch_until = time + 0.45;
		}
	}
	else if (kind == 3)
	{
		if (!bm_wasfreed (targ))
		{
			targ.owner = p;
			targ.fg_born = time;
			targ.flags = targ.flags - (targ.flags & FL_ONGROUND);
			targ.velocity = aim_dir * CY_BONK_SPEED;
			targ.angles = vectoangles (aim_dir);
			targ.cy_launch_until = time + 0.45;
		}
	}
};

void(entity p) Cyrax_StartBonkWindup =
{
	local entity oself;

	if (p.cy_hold_targ == world || p.cy_bonk_phase > 0)
		return;
	if (p.cy_hold_targ != p && vlen (p.cy_hold_targ.origin - p.origin) > CY_BONK_RANGE)
		return;
	Cyrax_StopCharge (p);
	p.bm_rl_slot = 0;
	p.bm_rl_quiet = FALSE;

	if (p.weapon != IT_AXE)
	{
		p.weapon = IT_AXE;
		oself = self;
		self = p;
		W_SetCurrentAmmo ();
		self = oself;
	}
	p.hm_state = 0;
	p.hm_tier = 3;
	p.hm_ready = time + CY_BONK_WIND_TIME + CY_BONK_FOLLOW_TIME;
	p.attack_finished = time + CY_BONK_WIND_TIME + CY_BONK_FOLLOW_TIME;
	p.cy_bonk_phase = 1;
	p.cy_bonk_t0 = time;
	p.cy_bonk_hit_at = time + CY_BONK_WIND_TIME;
	p.cy_bonk_end = p.cy_bonk_hit_at + CY_BONK_FOLLOW_TIME;
	p.cy_bonk_snd = FALSE;
	sound7 (p, CHAN_AUTO, "hammer/charge_med.wav", 0.55, ATTN_NORM, SNDSPD);
};

// Called from W_WeaponFrame right after Hammer_PlayerFrame
void() Cyrax_BonkFrame =
{
	local float el, k;

	if (self.cy_bonk_phase <= 0)
		return;
	if (self.weapon != IT_AXE || self.health <= 0 || self.deadflag || intermission_running)
	{
		self.cy_bonk_phase = 0;
		return;
	}

	self.hm_state = 0;
	self.hm_ready = time + 0.35;
	self.attack_finished = time + 0.35;

	if (self.cy_bonk_phase == 1)
	{
		if (!self.cy_bonk_snd && time >= self.cy_bonk_t0 + 0.14)
		{
			self.cy_bonk_snd = TRUE;
			sound7 (self, CHAN_AUTO, "hammer/charge_full.wav", 0.85, ATTN_NORM, SNDSPD);
		}
		el = (time - self.cy_bonk_t0) / CY_BONK_WIND_TIME;
		if (el < 0) el = 0;
		if (el > 1) el = 1;
		self.weaponframe = 1 + floor (el * 28);
		if (time >= self.cy_bonk_hit_at)
		{
			self.cy_bonk_phase = 2;
			self.cy_bonk_t0 = time;
			self.cy_bonk_end = time + CY_BONK_FOLLOW_TIME;
			self.weaponframe = 40;
			Cyrax_ExecuteBonkLaunch (self);
		}
		return;
	}

	// Phase 2: Tier-3 hit & follow-through frames (40 -> 41..48 -> 151..158)
	el = time - self.cy_bonk_t0;
	if (el < 0.04)
		self.weaponframe = 40;
	else
	{
		k = floor ((el - 0.04) / 0.03);
		if (k <= 7)
			self.weaponframe = 41 + k;
		else if (k <= 15)
			self.weaponframe = 151 + (k - 8);
		else
		{
			self.weaponframe = 0;
			self.cy_bonk_phase = 0;
			self.hm_ready = time + 0.12;
			self.attack_finished = time + 0.12;
			// Auto-switch straight back to the Triple-Barreled Chaingun (slot 4) after the hammer hit
			if (self.items & IT_NAILGUN)
			{
				self.weapon = IT_NAILGUN;
				W_SetCurrentAmmo ();
			}
		}
	}
};

// ---------------------------------------------------------------- per-frame player & victim ticks

void(entity holder, entity dest) Cyrax_FollowTeleporter =
{
	local entity targ;
	local vector spot, bmin, bmax, try_pt;

	targ = holder.cy_hold_targ;
	if (targ == world || bm_wasfreed (targ) || dest == world || targ == holder)
		return;

	bmin = Cyrax_HullMins (targ);
	bmax = Cyrax_HullMaxs (targ);
	makevectors (dest.mangle);

	// Prefer ahead of the caster at the exit pad so the victim stays visible and ready to bonk
	spot = dest.origin;
	try_pt = dest.origin + v_forward * 52;
	tracebox (dest.origin, bmin, bmax, try_pt, TRUE, targ);
	if (!trace_startsolid && !trace_allsolid)
		spot = trace_endpos;
	else
	{
		tracebox (dest.origin, bmin, bmax, dest.origin - v_forward * 44, TRUE, targ);
		if (!trace_startsolid && !trace_allsolid)
			spot = trace_endpos;
	}

	setorigin (targ, spot);
	spawn_tfog (spot);
	if (targ.classname == "player")
	{
		targ.angles = dest.mangle;
		targ.fixangle = 1;
		targ.teleport_time = time + 0.7;
	}
	targ.flags = targ.flags - (targ.flags & FL_ONGROUND);
	targ.velocity = '0 0 0';
	targ.cy_last_prog_org = spot;
	targ.cy_prog_t = time;

	Cyrax_ClearCrumbs (holder);
	holder.cy_fire_org = holder.origin;
	holder.cy_route_i = 0;
	holder.cy_route_t = 0;
	if (holder.cy_hold_end < time + 1.5)
	{
		holder.cy_hold_end = time + 1.5;
		targ.cy_trapped_end = holder.cy_hold_end + 0.5;
	}
	if (holder.cy_hold_wrap != world && !bm_wasfreed (holder.cy_hold_wrap))
		Cyrax_PositionWrap (holder.cy_hold_wrap, targ);
};

// The hold ran out: the net breaks and the victim drops free in front of the shooter.
void(entity p) Cyrax_BreakNet =
{
	local entity targ;
	local vector cpos;
	local float kind;

	targ = p.cy_hold_targ;
	kind = p.cy_hold_kind;
	if (targ != world && !bm_wasfreed (targ))
	{
		cpos = Cyrax_TargetCenter (targ);
		Cyrax_Fx (cy_fx_net_capture, cpos, '0 0 0', 1);
		sound7 (targ, CHAN_AUTO, "cyrax/capture.wav", 0.9, ATTN_NORM, SNDSPD * 0.75);
		if (p != targ)
			sound7 (p, CHAN_AUTO, "cyrax/vent.wav", 0.7, ATTN_NORM, SNDSPD);
	}
	Cyrax_ReleaseHold (p);
	if (targ != world && !bm_wasfreed (targ) && kind == 0 && targ.health > 0 && !targ.deadflag)
	{
		targ.flags = targ.flags - (targ.flags & FL_ONGROUND);
		targ.velocity = '0 0 200';
	}
};

void(entity p) Cyrax_HoldTick =
{
	local entity targ, drv;
	local vector hold_pt, goal, hsep;
	local float d, rem_tenths, dt, spd, u;

	targ = p.cy_hold_targ;
	if (targ == world)
		return;

	if (time >= p.cy_hold_end && !bm_wasfreed (targ) && p.health > 0 && !p.deadflag)
	{
		Cyrax_BreakNet (p);
		return;
	}

	if (bm_wasfreed (targ) || p.health <= 0 || p.deadflag || intermission_running
		|| time >= p.cy_hold_end || p.jb_vehicle != world || p.veh_van != world || p.mmt_tank != world || p.rr_vehicle != world || FD_Flying (p) || EricCannon_Active (p) || FlyVeh_Flying (p) || WD_Active (p) || JJ_Active (p))
	{
		Cyrax_ReleaseHold (p);
		return;
	}

	if (p.cy_hold_kind == 0)
	{
		if (targ.health <= 0 || targ.deadflag || (targ.classname == "player" && targ.bm_obs))
		{
			Cyrax_ReleaseHold (p);
			return;
		}
		if (targ != p && targ.classname == "player" && targ.weapon != IT_AXE)
			Cyrax_ForceVictimAxe (targ);
	}
	else if (p.cy_hold_kind == 1)
	{
		if (!Cyrax_IsVehicle (targ) || targ.health <= 0 || targ.jb_dying || targ.fv_dying || targ.rr_dying)
		{
			Cyrax_ReleaseHold (p);
			return;
		}
		if (JJ_IsVehicle (targ) && targ.jj_state != JJ_STATE_IDLE)
		{
			Cyrax_ReleaseHold (p);
			return;
		}
	}
	else if (p.cy_hold_kind == 2)
	{
		if (targ.classname != "milky" || targ.milky_hp <= 0 || !targ.takedamage)
		{
			Cyrax_ReleaseHold (p);
			return;
		}
	}
	else
	{
		if (!Cyrax_IsProjectile (targ) || (targ.classname == "dookie_shot" && targ.dk_done))
		{
			Cyrax_ReleaseHold (p);
			return;
		}
	}

	dt = frametime;
	if (dt < 0.001) dt = 0.001;
	if (dt > 0.05) dt = 0.05;

	// The shooter keeps leaving breadcrumbs, so walking the victim around corners works too.
	Cyrax_DropCrumb (p);

	hold_pt = Cyrax_CalcHoldPoint (p, targ);
	if (p.cy_hold_kind == 0 && targ != p)
	{
		hsep = hold_pt - p.origin;
		hsep_z = 0;
		if (vlen (hsep) < 38 && fabs (hold_pt_z - p.origin_z) < 56)
		{
			tracebox (targ.origin, VEC_HULL_MIN, VEC_HULL_MAX, p.origin + '0 0 58', TRUE, targ);
			if (!trace_startsolid && !trace_allsolid && trace_fraction > 0.5)
				hold_pt = trace_endpos;
			else
				hold_pt = targ.origin;
		}
	}

	goal = Cyrax_RouteGoal (p, targ, hold_pt);
	d = vlen (hold_pt - targ.origin);

	if (p.cy_hold_phase == 1)
	{
		// Quick from far away, easing to a gentle drift as they arrive
		u = vlen (targ.origin - p.origin) / 400;
		if (u > 1) u = 1;
		spd = CY_PULL_SPEED_NEAR + (CY_PULL_SPEED_FAR - CY_PULL_SPEED_NEAR) * u;
		Cyrax_PullStep (p, targ, goal, spd * dt);
		d = vlen (hold_pt - targ.origin);
		if (d <= CY_HOLD_ENTER_DIST)
		{
			p.cy_hold_phase = 2;
			sound7 (p, CHAN_AUTO, "cyrax/hold_beep.wav", 0.90, ATTN_NORM, SNDSPD);
		}
		else if (time >= p.cy_pull_snd_t)
		{
			p.cy_pull_snd_t = time + 0.78;
			sound7 (p, CHAN_AUTO, "cyrax/pull.wav", 0.72, ATTN_NORM, SNDSPD);
		}
	}
	else
	{
		// Held: follow the aim point closely, around corners via the same route
		d = vlen (goal - targ.origin);
		Cyrax_PullStep (p, targ, goal, min (d, max (360 * dt, d * 12 * dt)));
	}

	if (autocvar_cyrax_debug && time >= p.cy_dbg_t)
	{
		p.cy_dbg_t = time + 0.25;
		dprint (strcat ("cyrax: phase ", ftos (p.cy_hold_phase), " dist ", ftos (floor (vlen (targ.origin - p.origin))),
			" route ", ftos (p.cy_route_i), "/", ftos (p.cy_crumb_n)));
		dprint (strcat (" hops ", ftos (targ.cy_hops), " left ", ftos (floor ((p.cy_hold_end - time) * 10) / 10), "\n"));
	}

	if (p.cy_hold_wrap != world && !bm_wasfreed (p.cy_hold_wrap))
		Cyrax_PositionWrap (p.cy_hold_wrap, targ);

	if (!p.button0)
		p.cy_click_ready = TRUE;

	rem_tenths = bound (0, ceil ((p.cy_hold_end - time) * 10), ceil (Cyrax_HoldTime () * 10));
	p.cy_st_mode = (p.cy_hold_phase == 1) ? 2 : 3;
	p.cy_st_prog = rem_tenths;
	p.cy_st_kind = p.cy_hold_kind;
	p.cy_st_dist = floor (vlen (targ.origin - p.origin));

	if (p.cy_hold_kind == 0 && targ != p)
	{
		targ.cy_st_mode = 4;
		targ.cy_st_prog = rem_tenths;
		targ.cy_st_kind = 0;
		targ.cy_st_dist = p.cy_st_dist;
	}
	else if (p.cy_hold_kind == 1)
	{
		drv = Cyrax_VehDriver (targ);
		if (drv != world && !bm_wasfreed (drv))
		{
			setorigin (drv, targ.origin + '0 0 42');
			drv.cy_st_mode = 4;
			drv.cy_st_prog = rem_tenths;
			drv.cy_st_kind = 1;
			drv.cy_st_dist = p.cy_st_dist;
		}
	}
};

// Called from FunGun_Attack when self.weapon == IT_FUNGUN && self.fg_sel == FG_CYRAX
void() Cyrax_Press =
{
	if (self.cy_hold_targ != world || self.cy_bonk_phase > 0)
		return;
	if (self.cy_charging > 0)
		return;
	if (self.cy_need_release)
		return;		// a full-charge shot just fired: let go before the next charge
	if (self.cy_fire_t > 0 && time < self.cy_fire_t + 0.25)
		return;

	self.cy_charging = time;
	self.cy_vent_t = 0;
	self.cy_charge_fx_t = time + 0.04;
	self.bm_lastshot = time + 1.5;
	self.attack_finished = time + 0.12;
	if (time >= self.cy_charge_snd_t)
	{
		self.cy_charge_snd_t = time + 0.25;
		sound7 (self, CHAN_WEAPON, "cyrax/charge.wav", 0.90, ATTN_NORM, SNDSPD);
	}
};

// Called every frame from FunGun_ViewFrame (before Hammer_PlayerFrame & W_Attack)
void() Cyrax_Frame =
{
	local float busy, held, prog;
	local vector muz;

	if (!self.button0)
		self.cy_need_release = FALSE;

	// Breadcrumbs while the net flies (the hold tick drops them during a hold)
	if (self.cy_hold_targ == world)
	{
		if (self.cy_net != world && !bm_wasfreed (self.cy_net) && self.cy_net.classname == "cyrax_net_proj" && self.cy_net.owner == self)
			Cyrax_DropCrumb (self);
		else
		{
			self.cy_net = world;
			if (self.cy_crumbs != world)
				Cyrax_ClearCrumbs (self);
		}
	}

	if (self.cy_hold_targ != world)
	{
		Cyrax_HoldTick (self);
		if (self.cy_hold_targ != world && self.cy_bonk_phase == 0 && self.cy_click_ready && self.button0
			&& (self.cy_hold_targ == self || (self.cy_hold_phase == 2 && vlen (self.cy_hold_targ.origin - self.origin) <= CY_BONK_RANGE)))
		{
			if (self.health > 0 && !self.deadflag && !intermission_running
				&& !self.meleeing && !self.throwing && self.cy_trapped_by == world
				&& !FD_Flying (self) && !Veh_Driving (self) && !JohnBird_Flying (self)
				&& !RocketRider_Flying (self) && !EricCannon_Active (self) && !MMTank_Driving (self) && !FlyVeh_Flying (self) && !WD_Active (self) && !JJ_Active (self) && !Binoc_On (self))
			{
				Cyrax_StartBonkWindup (self);
			}
		}
	}

	if (self.cy_charging > 0)
	{
		busy = (self.health <= 0 || self.deadflag || intermission_running
			|| self.weapon != IT_FUNGUN || self.fg_sel != FG_CYRAX
			|| self.bm_rl_slot != 0 || self.meleeing == 1 || self.throwing == 1
			|| self.cy_trapped_by != world || self.cy_hold_targ != world
			|| FD_Flying (self) || Veh_Driving (self) || JohnBird_Flying (self) || RocketRider_Flying (self)
			|| EricCannon_Active (self) || MMTank_Driving (self) || FlyVeh_Flying (self) || WD_Active (self) || JJ_Active (self) || Binoc_On (self));

		if (busy)
		{
			Cyrax_StopCharge (self);
		}
		else
		{
			held = time - self.cy_charging;
			prog = held / CY_CHARGE_TIME;
			if (prog < 0) prog = 0;
			if (prog > 1) prog = 1;
			self.bm_lastshot = time + 1.0;

			if (!self.button0)
			{
				if (held >= CY_MIN_CHARGE)
				{
					// Early release: still fire, a smaller and slower net
					Cyrax_FireNet (self, TRUE);
				}
				else
				{
					// A quick tap: nothing fires, just a soft vent
					self.cy_charging = 0;
					self.cy_vent_t = time;
					sound7 (self, CHAN_WEAPON, "cyrax/vent.wav", 0.5, ATTN_NORM, SNDSPD);
					makevectors (self.v_angle);
					muz = Cyrax_MuzzlePos (self);
					Cyrax_Fx (cy_fx_muzzle_dust, muz, v_forward * 95, 1);
					self.attack_finished = time + 0.1;
				}
			}
			else if (held >= CY_CHARGE_TIME)
			{
				Cyrax_FireNet (self, FALSE);
				self.cy_need_release = TRUE;
			}
			else
			{
				// Still charging: muzzle glow particles + HUD % (no random view shake: it read as stutter)
				self.attack_finished = time + 0.12;
				if (time >= self.cy_charge_fx_t)
				{
					self.cy_charge_fx_t = time + 0.08;
					makevectors (self.v_angle);
					muz = Cyrax_MuzzlePos (self);
					Cyrax_Fx (cy_fx_charge_glow, muz, v_forward * 40, 1);
				}
				if (self.cy_hold_targ == world && self.cy_trapped_by == world)
				{
					self.cy_st_mode = 1;
					self.cy_st_prog = bound (0, floor (prog * 100), 100);
					self.cy_st_dist = 0;
				}
			}
		}
	}

	if (self.cy_charging <= 0 && self.cy_hold_targ == world && self.cy_trapped_by == world)
	{
		self.cy_st_mode = 0;
		self.cy_st_prog = 0;
		self.cy_st_dist = 0;
	}

	Cyrax_EnsureVM (self);
};

// ---------------------------------------------------------------- trapped victim enforcement

entity(entity p) Cyrax_VictimVehicle =
{
	if (p.jb_vehicle != world && !bm_wasfreed (p.jb_vehicle)) return p.jb_vehicle;
	if (p.mmt_tank != world && !bm_wasfreed (p.mmt_tank)) return p.mmt_tank;
	if (p.veh_van != world && !bm_wasfreed (p.veh_van)) return p.veh_van;
	if (p.wd_dozer != world && !bm_wasfreed (p.wd_dozer)) return p.wd_dozer;
	if (p.fv_vehicle != world && !bm_wasfreed (p.fv_vehicle)) return p.fv_vehicle;
	if (p.rr_vehicle != world && !bm_wasfreed (p.rr_vehicle)) return p.rr_vehicle;
	if (p.jj_jet != world && !bm_wasfreed (p.jj_jet)) return p.jj_jet;
	return world;
};

void() Cyrax_VictimPreThink =
{
	local entity holder, veh;

	holder = self.cy_trapped_by;
	if (holder == world)
		return;
	veh = Cyrax_VictimVehicle (self);
	if (bm_wasfreed (holder) || holder.classname != "player" || holder.health <= 0
		|| (holder.cy_hold_targ != self && (veh == world || holder.cy_hold_targ != veh))
		|| time >= self.cy_trapped_end || self.health <= 0 || self.deadflag)
	{
		Cyrax_ReleaseTargetEntity ((veh != world) ? veh : self);
		return;
	}
	if (holder == self)
		return;
	self.velocity = '0 0 0';
	self.movement = '0 0 0';
	if (!(veh == world && self.weapon == IT_AXE))
		self.button0 = 0;
	self.button2 = 0;
	self.button3 = 0;		// no binoculars while netted
	self.impulse = 0;
	self.flags = self.flags - (self.flags & FL_ONGROUND);
};

float() Cyrax_VictimWeaponFrame =
{
	local entity holder, veh;

	holder = self.cy_trapped_by;
	if (holder == world)
		return FALSE;
	veh = Cyrax_VictimVehicle (self);
	if (bm_wasfreed (holder) || holder.classname != "player" || holder.health <= 0
		|| (holder.cy_hold_targ != self && (veh == world || holder.cy_hold_targ != veh))
		|| time >= self.cy_trapped_end || self.health <= 0 || self.deadflag)
	{
		Cyrax_ReleaseTargetEntity ((veh != world) ? veh : self);
		return FALSE;
	}
	if (holder == self)
		return FALSE;
	if (veh == world)
	{
		// On-foot netted player: allow Bonk Hammer (Hammer_PlayerFrame already ran in W_WeaponFrame)
		if (self.weapon != IT_AXE)
			Cyrax_ForceVictimAxe (self);
		self.meleeing = 0;
		self.throwing = 0;
		self.button2 = 0;
		self.impulse = 0;
		self.velocity = '0 0 0';
		return TRUE;
	}
	self.hm_state = 0;
	self.weaponframe = 0;
	self.meleeing = 0;
	self.throwing = 0;
	self.button0 = 0;
	self.button2 = 0;
	self.impulse = 0;
	self.velocity = '0 0 0';
	return TRUE;
};
