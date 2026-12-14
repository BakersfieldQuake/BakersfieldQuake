//Decompiled code. Please respect the original copyright.

void() defineflags_ctf =
{
	blueflag = find(world, netname, "blue flag");
	redflag = find(world, netname, "red flag");
};

entity() findflag =
{
	if ((self.team == RED))
	{
		return (blueflag);
	}
	else
	{
		return (redflag);
	}
};

void() ai_flagrun =
{
	local entity want;

	want = world;
	if (!self.has_flag)
	{
		if (RED_CARRIED)
		{
			want = redflag;
		}
		else
		{
			if (BLUE_CARRIED)
			{
				want = blueflag;
			}
		}
		if ((self.side == RED))
		{
			if (!redflag.athome)
			{
				want = redflag;
			}
			else
			{
				want = blueflag;
			}
		}
		if ((self.side == BLUE))
		{
			if (!blueflag.athome)
			{
				want = blueflag;
			}
			else
			{
				want = redflag;
			}
		}
	}
	else
	{
		if ((self.team == RED))
		{
			want = redflag;
		}
		else
		{
			if ((self.team == BLUE))
			{
				want = blueflag;
			}
		}
	}
	if (((want != world) && !target_onstack(want)))
	{
		target_add(want);
		bot_get_path(want, FALSE);
	}
};

void() ai_seekflag =
{
	if (RED_CARRIED)
	{
		self.target1 = redflag;
	}
	else
	{
		if (BLUE_CARRIED)
		{
			self.target1 = blueflag;
		}
	}
	if ((self.side == RED))
	{
		self.target1 = redflag;
	}
	if ((self.side == BLUE))
	{
		self.target1 = blueflag;
	}
};

float(entity scot) target_onstack =
{
	if ((scot == world))
	{
		return (0);
	}
	else
	{
		if ((self.target1 == scot))
		{
			return (1);
		}
		else
		{
			if ((self.target2 == scot))
			{
				return (2);
			}
			else
			{
				if ((self.target3 == scot))
				{
					return (3);
				}
				else
				{
					if ((self.target4 == scot))
					{
						return (4);
					}
					else
					{
						return (0);
					}
				}
			}
		}
	}
};

void(entity ent) target_add =
{
	if ((ent == world))
	{
		return;
	}
	if (target_onstack(ent))
	{
		return;
	}
	self.target4 = self.target3;
	self.target3 = self.target2;
	self.target2 = self.target1;
	self.target1 = ent;
	self.search_time = (time + 5);
};

void(entity ent) target_drop =
{
	local float tg;

	tg = target_onstack(ent);
	if ((tg == 1))
	{
		self.target1 = self.target2;
		self.target2 = self.target3;
		self.target3 = self.target4;
		self.target4 = world;
	}
	else
	{
		if ((tg == 2))
		{
			self.target1 = self.target3;
			self.target2 = self.target4;
			self.target4 = world;
			self.target3 = world;
		}
		else
		{
			if ((tg == 3))
			{
				self.target1 = self.target4;
				self.target4 = world;
				self.target3 = world;
				self.target2 = world;
			}
			else
			{
				if ((tg == 4))
				{
					self.target4 = world;
					self.target3 = world;
					self.target2 = world;
					self.target1 = world;
				}
			}
		}
	}
	self.search_time = (time + 5);
};

void(entity targ, float success) bot_lost =
{

	if (!targ)
	{
		return;
	}
	target_drop(targ);
	if ((targ.classname == "waypoint"))
	{
		targ.b_sound = (targ.b_sound - (targ.b_sound & ClientBitFlag(self.b_clientno)));
	}
	if (!success)
	{
		self.target4 = world;
		self.target3 = world;
		self.target2 = world;
		self.target1 = world;
		self.last_way = FindWayPoint(self.current_way);
		ClearMyRoute();
		self.b_aiflags = 0;
	}
	else
	{
		if ((targ.classname == "item_artifact_invisibility"))
		{
			if ((self.items & 524288))
			{
				bot_start_topic(3);
			}
		}
		if ((targ.flags & FL_ITEM))
		{
			if ((targ.model == string_null))
			{
				targ._last = world;
			}
			else
			{
				targ._last = self;
			}
		}
	}
	if ((targ.classname != "player"))
	{
		targ.search_time = (time + 5);
	}
};

void(entity targ) bot_check_lost =
{
	local vector dist;

	if ((targ == world))
	{
		return;
	}
	if (bm_wasfreed(targ))
	{
		bot_lost(targ, FALSE);
		return;
	}
	dist = realorigin(targ) - self.origin;
	if (((targ.flags & FL_ITEM) || (targ.classname == "item_jetpack")))
		{
			if ((vlen((targ.origin - self.origin)) < 36))
			{
				bot_lost(targ, TRUE);
			}
			else
			{
				if ((targ.model == string_null))
				{
					bot_lost(targ, TRUE);
				}
			}
		}
		else if ((targ.classname == "misc_mm_tank"))
		{
			if (((self.mmt_tank == targ) || (targ.mmt_driver != world) || (targ.mmt_state != MMT_STATE_IDLE)))
			{
				bot_lost(targ, (self.mmt_tank == targ));
			}
		}
		else if (Veh_IsKart(targ.veh_kind))
		{
			if (((self.veh_van == targ) || (targ.veh_driver != world) || (targ.veh_state != VEH_STATE_IDLE)))
			{
				bot_lost(targ, (self.veh_van == targ));
			}
		}
		else
		{
			if ((targ.classname == "waypoint"))
			{
				if (!(self.b_aiflags & 24576))
				{
					if ((self.b_aiflags & AI_RIDE_TRAIN))
					{
						if ((vlen((targ.origin - self.origin)) < 48))
						{
							bot_lost(targ, TRUE);
						}
					}
					else
					{
						if ((self.b_aiflags & AI_PRECISION))
						{
							if ((vlen((targ.origin - self.origin)) < 24))
							{
								bot_lost(targ, TRUE);
							}
						}
						else
						{
							if ((vlen((targ.origin - self.origin)) < 32))
							{
								bot_lost(targ, TRUE);
							}
						}
					}
				}
			}
			else
			{
				if ((targ.classname == "temp_waypoint"))
				{
					if ((vlen((targ.origin - self.origin)) < 32))
					{
						bot_lost(targ, TRUE);
					}
				}
				else
				{
					if ((targ.classname == "player"))
					{
						if ((targ.health <= 0))
						{
							bot_lost(targ, TRUE);
						}
						else
						{
							if ((coop || (teamplay && (targ.team == self.team))))
							{
								if ((targ.target1.classname == "player"))
								{
									if (!targ.target1.ishuman)
									{
										bot_lost(targ, TRUE);
									}
								}
								else
								{
									if ((targ.teleport_time > time))
									{
										self.keys = (self.keys & 960);
									}
									else
									{
										if ((vlen((targ.origin - self.origin)) < 128))
										{
											if ((vlen((targ.origin - self.origin)) < 48))
											{
												frik_walkmove((self.origin - targ.origin));
											}
											else
											{
												self.keys = (self.keys & 960);
												bot_start_topic(4);
											}
											self.search_time = (time + 5);
										}
										else
										{
											if (!fisible(targ))
											{
												bot_lost(targ, FALSE);
											}
										}
									}
								}
							}
							else
							{
								if ((waypoint_mode > WM_LOADED))
								{
									if ((vlen((targ.origin - self.origin)) < 128))
									{
										bot_lost(targ, TRUE);
									}
								}
							}
						}
					}
					else
					{
						if ((targ.classname == "func_button"))
						{
							if (targ.frame)
							{
								bot_lost(targ, TRUE);
								if ((self.enemy == targ))
								{
									self.enemy = world;
								}
							}
						}
						else
						{
							if (((targ.movetype == MOVETYPE_NONE) && (targ.solid == SOLID_TRIGGER)))
							{
								if ((targ.nextthink >= time))
								{
									bot_lost(targ, TRUE);
								}
							}
						}
					}
				}
			}
		}
	if (((targ.origin_z - self.origin_z) > 64))
	{
		dist = targ.origin - self.origin;
		dist_z = 0;
		if ((vlen(dist) < 32))
		{
			if ((self.flags & FL_ONGROUND))
			{
				if (!frik_recognize_plat(FALSE))
				{
					bot_lost(targ, FALSE);
				}
			}
		}
	}
	else
	{
		if ((targ.classname == "train"))
		{
			if (frik_recognize_plat(FALSE))
			{
				bot_lost(targ, TRUE);
			}
		}
	}
	if ((time > self.search_time))
	{
		bot_lost(targ, FALSE);
	}
};

void() bot_handle_ai =
{
	local entity newt;
	local vector v;

	if ((self.b_aiflags & AI_WAIT))
	{
		self.keys = (self.keys & 960);
	}
	if ((self.b_aiflags & AI_DOORFLAG))
	{
		b_temp3 = self;
		self = self.last_way;
		if (!frik_recognize_plat(FALSE))
		{
			newt = FindThing("door");
			self = b_temp3;
			if ((self.b_aiflags & AI_DOOR_NO_OPEN))
			{
				if (newt.nextthink)
				{
					self.keys = (self.keys & 960);
				}
				else
				{
					bot_lost(self.last_way, FALSE);
				}
			}
			else
			{
				if (newt.targetname)
				{
					newt = find(world, target, newt.targetname);
					if ((newt.health > 0))
					{
						self.enemy = newt;
						bot_weapon_switch(1);
					}
					else
					{
						target_add(newt);
					}
				}
				self.b_aiflags = (self.b_aiflags - AI_DOORFLAG);
			}
		}
		else
		{
			self = b_temp3;
		}
	}
	if ((self.b_aiflags & AI_JUMP))
	{
		if ((self.flags & FL_ONGROUND))
		{
			bot_jump();
			self.b_aiflags = (self.b_aiflags - AI_JUMP);
		}
	}
	else
	{
		if ((self.b_aiflags & AI_SUPER_JUMP))
		{
			if ((self.weapon != 32))
			{
				self.impulse = 7;
			}
			else
			{
				if ((self.flags & FL_ONGROUND))
				{
					self.b_aiflags = (self.b_aiflags - AI_SUPER_JUMP);
					if (bot_can_rj(self))
					{
						bot_jump();
						self.b_angle_x = 80;
						self.v_angle_x = 80;
						self.button0 = TRUE;
					}
					else
					{
						bot_lost(self.target1, FALSE);
					}
				}
			}
		}
	}
	if ((self.b_aiflags & AI_SURFACE))
	{
		if ((self.waterlevel > 2))
		{
			self.keys = KEY_MOVEUP;
			self.button2 = TRUE;
		}
		else
		{
			self.b_aiflags = (self.b_aiflags - AI_SURFACE);
		}
	}
	if ((self.b_aiflags & AI_RIDE_TRAIN))
	{
		b_temp3 = self;
		self = self.last_way;
		if (!frik_recognize_plat(FALSE))
		{
			self = b_temp3;
			self.keys = (self.keys & 960);
		}
		else
		{
			self = b_temp3;
			if (frik_recognize_plat(FALSE))
			{
				v = (realorigin(trace_ent) + trace_ent.origin) - self.origin;
				if ((vlen(v) < 24))
				{
					self.keys = (self.keys & 960);
				}
				else
				{
					self.b_aiflags = (self.b_aiflags | AI_PRECISION);
					self.keys = frik_KeysForDir(v);
				}
			}
		}
	}
	if ((self.b_aiflags & AI_PLAT_BOTTOM))
	{
		newt = FindThing("plat");
		if ((newt.state != 1))
		{
			v = self.origin - realorigin(newt);
			if ((vlen(v) > 96))
			{
				self.keys = (self.keys & 960);
			}
			else
			{
				frik_walkmove(v);
			}
		}
		else
		{
			self.b_aiflags = (self.b_aiflags - AI_PLAT_BOTTOM);
		}
	}
	if ((self.b_aiflags & AI_DIRECTIONAL))
	{
		if (((normalize((self.last_way.origin - self.origin)) * self.b_dir) > 0.4))
		{
			self.b_aiflags = (self.b_aiflags - AI_DIRECTIONAL);
			bot_lost(self.target1, TRUE);
		}
	}
	if ((self.b_aiflags & AI_SNIPER))
	{
		self.b_aiflags = (((self.b_aiflags | AI_WAIT) | AI_PRECISION) - AI_SNIPER);
	}
	if ((self.b_aiflags & AI_AMBUSH))
	{
		self.b_aiflags = ((self.b_aiflags | AI_WAIT) - AI_AMBUSH);
	}
};

void() bot_path =
{
	local entity jj;
	local entity tele;

	bot_check_lost(self.target1);
	if (!self.target1)
	{
		self.keys = 0;
		return;
	}
	if (target_onstack(self.last_way))
	{
		return;
	}
	jj = FindRoute(self.last_way);
	if (!jj)
	{
		if ((self.target1.current_way != self.last_way))
		{
			if ((self.target1.classname != "temp_waypoint"))
			{
				if ((self.target1.classname != "player"))
				{
					bot_lost(self.target1, FALSE);
				}
			}
		}
		return;
	}
	self.b_aiflags = ((jj.b_aiflags & AI_READAHEAD_TYPES) | (self.last_way.b_aiflags & AI_POINT_TYPES));
	target_add(jj);
	if (self.last_way)
	{
		if ((CheckLinked(self.last_way, jj) == 2))
		{
			tele = FindThing("trigger_teleport");
			target_add(tele);
		}
		traceline(self.last_way.origin, jj.origin, FALSE, self);
		if ((trace_fraction != 1))
		{
			if (((trace_ent.classname == "door") && !(self.b_aiflags & AI_DOOR_NO_OPEN)))
			{
				if (trace_ent.owner)
				{
					trace_ent = trace_ent.owner;
				}
				if (((trace_ent.health > 0) && (self.enemy == world)))
				{
					self.enemy = trace_ent;
					bot_weapon_switch(1);
					self.b_aiflags = (self.b_aiflags | AI_BLIND);
				}
				else
				{
					if (trace_ent.targetname)
					{
						tele = find(world, target, trace_ent.targetname);
						if ((tele.health > 0))
						{
							self.enemy = tele;
							bot_weapon_switch(1);
						}
						else
						{
							target_add(tele);
							self.b_aiflags = (self.b_aiflags | AI_BLIND);
							return;
						}
					}
				}
			}
			else
			{
				if ((trace_ent.classname == "func_wall"))
				{
					bot_lost(self.target1, FALSE);
					return;
				}
			}
		}
	}
	self.b_dir = normalize((jj.origin - self.last_way.origin));
	self.last_way = jj;
};

float(entity thing) priority_for_thing =
{
	local float thisp;

	thisp = 0;
	if ((thing.search_time < time))
	{
		thisp = BM_BotItemPriority(thing);
	}
	if ((thisp > 0))
	{
		// handled by BM_BotItemPriority (custom powerups, jetpacks, go-karts, Mega Man Tank)
	}
	else if ((((thing.flags & FL_ITEM) && (thing.model != string_null)) && (thing.search_time < time)))
	{
		if ((thing._last != self))
		{
			thisp = 20;
		}
		if ((thing.classname == "item_artifact_super_damage"))
		{
			thisp = 65;
		}
		else
		{
			if ((thing.classname == "item_artifact_invulnerability"))
			{
				thisp = 65;
			}
			else
			{
				if ((thing.classname == "item_health"))
				{
					if ((thing.spawnflags & 2))
					{
						thisp = 55;
					}
					if ((self.health < 40))
					{
						thisp = thisp + 50;
					}
				}
				else
				{
					if ((thing.model == "progs/armor.mdl"))
					{
						if ((self.armorvalue < 200))
						{
							if ((thing.skin == 2))
							{
								thisp = 60;
							}
							else
							{
								if ((self.armorvalue < 100))
								{
									thisp = thisp + 25;
								}
							}
						}
					}
					else
					{
						if ((thing.classname == "weapon_supershotgun"))
						{
							if (!(self.items & 2))
							{
								thisp = 25;
							}
						}
						else
						{
							if ((thing.classname == "weapon_nailgun"))
							{
								if (!(self.items & 4))
								{
									thisp = 30;
								}
							}
							else
							{
								if ((thing.classname == "weapon_supernailgun"))
								{
									if (!(self.items & 8))
									{
										thisp = 35;
									}
								}
								else
								{
									if ((thing.classname == "weapon_grenadelauncher"))
									{
										if (!(self.items & 16))
										{
											thisp = 45;
										}
									}
									else
									{
										if ((thing.classname == "weapon_rocketlauncher"))
										{
											if (!(self.items & 32))
											{
												thisp = 60;
											}
										}
										else
										{
											if ((thing.classname == "weapon_lightning"))
											{
												if (!(self.items & 64))
												{
													thisp = 50;
												}
											}
										}
									}
								}
							}
						}
					}
				}
			}
		}
	}
	else if (((thing.flags & FL_MONSTER) && (thing.health > 0)))
		{
			thisp = 45;
		}
		else
		{
			if ((thing.classname == "player"))
			{
				if (((thing.health > 0) && !(thing.flags & FL_NOTARGET)))
				{
					if ((thing == self))
					{
						return (0);
					}
					else
					{
						if ((thing.items & IT_INVISIBILITY))
						{
							thisp = 2;
						}
						else
						{
							if (coop)
							{
								thisp = 200;
								if ((thing.target1.classname == "player"))
								{
									if (!thing.target1.ishuman)
									{
										return (0);
									}
								}
							}
							else
							{
								if (((teamplay && (thing.team == self.team)) && !CTF_ENABLED))
								{
									thisp = 100;
									if ((thing.target1.classname == "player"))
									{
										return (0);
									}
								}
								else if (thing.ishuman == 1)
								{
									thisp = 55;
								}
								else
								{
									thisp = 42;
								}
							}
						}
					}
				}
			}
			else
			{
				if ((thing.classname == "waypoint"))
				{
					if ((thing.b_aiflags & AI_SNIPER))
					{
						thisp = 30;
					}
					else
					{
						if ((thing.b_aiflags & AI_AMBUSH))
						{
							thisp = 30;
						}
					}
				}
				else
				{
					if (self.has_flag)
					{
						if (((thing.netname == "blue flag") && (self.side == BLUE)))
						{
							thisp = 90;
						}
						if (((thing.netname == "red flag") && (self.side == RED)))
						{
							thisp = 90;
						}
					}
					else
					{
						if (((thing.netname == "red flag") && (self.side == BLUE)))
						{
							thisp = 90;
							FindRoute(thing);
						}
						else
						{
							if (((thing.netname == "blue flag") && (self.side == RED)))
							{
								thisp = 90;
								FindRoute(thing);
							}
						}
					}
				}
			}
		}
	if ((pointcontents(thing.origin) < -3))
	{
		return (0);
	}
	if (thisp)
	{
		if (thing.current_way)
		{
			if ((thing.current_way.items == -1))
			{
				return (0);
			}
			else
			{
				thisp = thisp + ((32000 - thing.current_way.items) * 0.02);
			}
		}
	}
	return (thisp);
};

void(float scope) bot_look_for_crap =
{
	local entity foe;
	local entity best;
	local float thatp;
	local float bestp;
	local float dist;

	if ((time < self.crap_time))
		return;
	self.crap_time = (time + (scope ? (0.45 + (random() * 0.25)) : (0.20 + (random() * 0.12))));
	if ((scope == 1))
	{
		foe = findradius(self.origin, 6000);
	}
	else
	{
		foe = findradius(self.origin, 1400);
	}
	bestp = 1;
	while (foe)
	{
		thatp = priority_for_thing(foe);
		if (thatp)
		{
			if (!scope)
			{
				if (!sisible(foe))
				{
					thatp = 0;
				}
			}
		}
		if ((thatp > bestp))
		{
			bestp = thatp;
			best = foe;
			dist = vlen((self.origin - foe.origin));
		}
		foe = foe.chain;
	}
	if ((best == world))
	{
		return;
	}
	if (!target_onstack(best))
	{
		target_add(best);
		if (scope)
		{
			bot_get_path(best, FALSE);
			self.b_aiflags = (self.b_aiflags | AI_WAIT);
		}
	}
};

float() BM_BotMissileSpeed;
vector(entity e) BM_FoeVelocity;
float(entity e) BM_FoeFlies;
void() BM_BotFlyBird;

void() bot_angle_set =
{
	local float h;
	local vector view, eye, fvel;
	local float levels;

	if (self.enemy)
	{
		if ((self.enemy.items & 524288))
		{
			if ((random() > 0.01))
			{
				return;
			}
		}
		// lead with the speed of the gun in hand: aim() only refreshes missile_speed for a few guns, so it used to
		// keep the last rocket's speed after a switch to a hitscan gun (and the reverse)
		self.missile_speed = BM_BotMissileSpeed();
		// aim from the eyes, where shots leave, not from the waist
		eye = self.origin + self.view_ofs;
		if ((self.enemy.solid == SOLID_BSP))
		{
			view = ((self.enemy.absmin + self.enemy.absmax) * 0.5) - eye;
		}
		else
		{
			levels = 3;
			fvel = BM_FoeVelocity(self.enemy);
			view = self.enemy.origin;
			while (levels)
			{
				h = vlen((view - eye)) / self.missile_speed;
				if ((self.enemy.flags & FL_ONGROUND))
				{
					view = fvel * h;
					if (self.missile_speed < 2000)
						view = view + '0 0 -20';	// splash guns: at the feet
				}
				else if (BM_FoeFlies(self.enemy))
				{
					view = fvel * h;		// jetpack, parachute, John Bird: they do not fall
				}
				else
				{
					view = (fvel - ((sv_gravity * 0.5 * h) * '0 0 1')) * h;	// v*t - g*t*t/2
				}
				view = self.enemy.origin + view;
				traceline(self.enemy.origin, view, FALSE, self);
				view = trace_endpos;
				levels = levels - 1;
			}
			view = normalize((view - eye));
		}
		view = vectoangles(view);
		// vectoangles gives pitch 0..360: a foe below the bot (or level with it, aimed at the feet) came out as about
		// -350 here, and the easy-mode clamp in BM_BotAimAdjust turned that into 70 degrees up: bots shot at the sky
		view_x = JB_NormAngle(view_x * -1);
		self.b_angle = view;
		BM_BotAimAdjust();
	}
	else
	{
		if ((self.target1 && bm_wasfreed(self.target1)))
		{
			self.target1 = world;
		}
		if (self.target1)
		{
			view = realorigin(self.target1);
			if ((self.target1.flags & FL_ITEM))
			{
				view = view + '0 0 48';
			}
			view = view - (self.origin + self.view_ofs);
			view = vectoangles(view);
			view_x = view_x * -1;
			self.b_angle = view;
		}
		else
		{
			self.b_angle_x = 0;
		}
	}
	if ((self.b_skill == 3))
	{
		self.keys = (self.keys & 63);
		self.v_angle = self.b_angle;
		while ((self.v_angle_x < -180))
		{
			self.v_angle_x = (self.v_angle_x + 360);
		}
		while ((self.v_angle_x > 180))
		{
			self.v_angle_x = (self.v_angle_x - 360);
		}
	}
	else
	{
		if ((((self.enemy == world) || (self.enemy.movetype == MOVETYPE_PUSH)) && (self.target1.classname != "player")))
		{
			self.keys = (self.keys & 63);
			self.v_angle = self.b_angle;
			while ((self.v_angle_x < -180))
			{
				self.v_angle_x = (self.v_angle_x + 360);
			}
			while ((self.v_angle_x > 180))
			{
				self.v_angle_x = (self.v_angle_x - 360);
			}
		}
		else
		{
			if ((self.b_skill < 2))
			{
				if ((self.b_angle_x > 180))
				{
					self.b_angle_x = (self.b_angle_x - 360);
				}
				self.keys = (self.keys & 63);
				if ((angcomp(self.b_angle_y, self.v_angle_y) > 10))
				{
					self.keys = (self.keys | KEY_LOOKLEFT);
				}
				else
				{
					if ((angcomp(self.b_angle_y, self.v_angle_y) < -10))
					{
						self.keys = (self.keys | KEY_LOOKRIGHT);
					}
				}
				if ((angcomp(self.b_angle_x, self.v_angle_x) < -10))
				{
					self.keys = (self.keys | KEY_LOOKUP);
				}
				else
				{
					if ((angcomp(self.b_angle_x, self.v_angle_x) > 10))
					{
						self.keys = (self.keys | KEY_LOOKDOWN);
					}
				}
			}
		}
	}
};

void() BotAI =
{
	if ((self.health < 1))
	{
		if (CTF_ENABLED)
		{
			if (!self.bm_ctf_dead_t)
			{
				self.bm_ctf_dead_t = (time + 2);
			}
			if ((time < self.bm_ctf_dead_t))
			{
				self.button0 = 0;
				self.button2 = 0;
				self.keys = 0;
				return;
			}
			self.bm_ctf_dead_t = 0;
		}
		self.button0 = floor((random() * 2));
		self.button2 = 0;
		self.keys = 0;
		self.b_aiflags = 0;
		ClearMyRoute();
		self.enemy = world;
		self.target4 = world;
		self.target3 = world;
		self.target2 = world;
		self.target1 = world;
		self.last_way = world;
		return;
	}
	self.bm_ctf_dead_t = 0;
	if (BM_DummyBot())
	{
		return;	// the Test Box map: bots only walk in circles (bm_match.qc)
	}
	if ((self.b_skill < 2))
	{
		if ((self.ai_time > time))
		{
			return;
		}
		self.ai_time = (time + 0.05);
		if ((bot_count > 0))
		{
			if (((time - stagger_think) < (0.1 / bot_count)))
			{
				self.ai_time = (self.ai_time + (0.1 / (2 * bot_count)));
			}
		}
		else
		{
			return;
		}
	}
	if ((self.view_ofs == VEC_ORIGIN))
	{
		bot_start_topic(7);
	}
	stagger_think = time;
	self.button2 = 0;
	self.button0 = 0;
	self.button4 = 0;
	if ((route_table == self))
	{
		if ((busy_waypoints <= 0))
		{
			if ((waypoint_mode < WM_EDITOR))
			{
				bot_look_for_crap(TRUE);
			}
		}
		self.b_aiflags = 0;
		self.keys = 0;
	}
	else
	{
		if ((self.target1 && bm_wasfreed(self.target1)))
		{
			self.target1 = world;
		}
		if (self.wd_orb_owner != world || self.wd_yeeted_by != world)
		{
			self.keys = 0;
			return;
		}
		if (self.para_on)
		{
			Para_BotSteer();
			return;
		}
		if (self.jb_vehicle != world)
		{
			BM_BotFlyBird();	// flying Winged John (bm_bots.qc)
			return;
		}
		if ((self.veh_van != world) || (self.mmt_tank != world))
		{
			if (BM_BotDriveVehicle())
				return;
		}
		if (self.target1)
		{
			frik_movetogoal();
			bot_path();
			if (CTF_ENABLED)
			{
				if ((RED_CARRIED || BLUE_CARRIED))
				{
					ai_flagrun();
				}
			}
		}
		else
		{
			if ((waypoint_mode < WM_EDITOR))
			{
				if (self.route_failed)
				{
					if ((waypoint_mode == WM_DYNAMIC))
					{
						frik_bot_roam();
					}
					else
					{
						self.keys = 0;
					}
					self.route_failed = 0;
				}
				else
				{
					if (!begin_route())
					{
						bot_look_for_crap(FALSE);
						self.keys = 0;
					}
				}
			}
			else
			{
				self.b_aiflags = AI_WAIT;
				self.keys = 0;
			}
		}
	}
	if ((self.enemy && bm_wasfreed(self.enemy)))
	{
		self.enemy = world;
	}
	bot_angle_set();
	bot_dodge_stuff();
	if (self.enemy)
	{
		bot_fight_style();
	}
	else
	{
		if ((random() < 0.2))
		{
			if ((random() < 0.2))
			{
				bot_weapon_switch(-1);
			}
		}
	}
	BM_BotPostAI();
	if ((self.waterlevel > 2))
	{
		if ((time > (self.air_finished - 2)))
		{
			traceline(self.origin, (self.origin + '0 0 6800'), TRUE, self);
			if (trace_inopen)
			{
				self.keys = KEY_MOVEUP;
				self.button2 = TRUE;
				return;
			}
		}
	}
	if (self.b_aiflags)
	{
		bot_handle_ai();
	}
	else
	{
		bot_chat();
	}
};
