//Decompiled code. Please respect the original copyright.

void() getItems =
{
	items = getstati(STAT_ITEMS, 0, 23);
	items2 = getstati(STAT_ITEMS, 23, 9);
	cl_items = getstati(STAT_ITEMS);
};

vector(vector v) sbar_align =
{
	v_x = v_x + (vid_conwidth / 2);
	v_y = vid_conheight - v_y;
	return (v);
};

void(vector pos, string pic, float alph, float scale) Sbar_DrawPic =
{
	local vector siz;

	siz = drawgetimagesize(pic);
	siz = siz * scale;
	siz_z = 0;		// DarkPlaces warns "VM_drawpic: z value from size discarded" every frame if this is not 0
	pos = sbar_align(pos);
	drawpic(pos, pic, siz, VEC_1, alph, DRAWFLAG_NORMAL);
};

void(vector pos, float char, float alph) Sbar_DrawCharacter =
{
	local float old_font;

	pos = sbar_align(pos);
	old_font = drawfont;
	drawfont = 0;
	drawcharacter(pos, char, '8 8 0', VEC_1, alph, DRAWFLAG_NORMAL);
	drawfont = old_font;
};

float bm_ui_font_cvar_val;
float bm_ui_font_cvar_t;

float() BM_GetUIFont =
{
	if (time >= bm_ui_font_cvar_t || bm_ui_font_cvar_t <= 0)
	{
		bm_ui_font_cvar_t = time + 0.25;
		bm_ui_font_cvar_val = cvar("bm_ui_font");
	}
	if (bm_ui_font_cvar_val == 0)
		return 0;
	if (!bm_ui_font_checked)
	{
		bm_ui_font_checked = TRUE;
		bm_ui_font_idx = loadfont("user1", "engine/fonts/Roboto-Medium.ttf", "8 12 16 24 32");
		if (bm_ui_font_idx <= 0)
			bm_ui_font_idx = findfont("Roboto");
		if (bm_ui_font_idx < 0)
			bm_ui_font_idx = 0;
	}
	return bm_ui_font_idx;
};

float(float sz) BM_UIScale =
{
	if (bm_ui_skip_scale || BM_GetUIFont() <= 0)
		return sz;
	if (sz <= 5.5)
		return sz * 0.92;
	if (sz <= 8.5)
		return sz * 0.90;
	if (sz <= 12)
		return sz * 0.88;
	return sz * 0.85;
};

vector(vector sc) BM_UIScaleVec =
{
	local vector out;

	out_x = BM_UIScale(sc_x);
	out_y = BM_UIScale(sc_y);
	out_z = 0;
	return out;
};

float(string s, float useColors, vector sc) BM_UIStringWidth =
{
	return stringwidth(s, useColors, BM_UIScaleVec(sc));
};

void(vector pos, string str, float alph, vector med, vector color) Sbar_DrawString =
{
	local vector sc;

	sc = BM_UIScaleVec(med);
	pos = sbar_align(pos);
	pos_y = pos_y - (sc_y - med_y) * 0.45;
	if (BM_GetUIFont() > 0)
		drawstring(pos + '0.7 0.7 0', str, sc, '0 0 0', alph * 0.80, DRAWFLAG_NORMAL);
	drawstring(pos, str, sc, color, alph, DRAWFLAG_NORMAL);
};

void(vector pos, float num, float digits, float color, float alpha) Sbar_DrawNum =
{
	local string pic;
	local string s;
	local string digit;
	local float i;
	local float len;
	local float cnt;
	local vector v;

	s = ftos(num);
	len = strlen(s);
	cnt = digits;
	if ((len < digits))
	{
		cnt = len;
	}
	i = 1;
	while ((i <= cnt))
	{
		digit = substring(s, (len - i), 1);
		if ((digit == "-"))
		{
			digit = "minus";
		}
		if (color)
		{
			pic = strcat("gfx/anum_", digit);
		}
		else
		{
			pic = strcat("gfx/num_", digit);
		}
		v = pos + ('24 0 0' * (digits - i));
		Sbar_DrawPic(v, pic, alpha, 1);
		i = i + 1;
	}
};

void(vector pos, string pic, float itemnum, float item2num, float transparency, float scale) DrawInventory =
{
	local vector v;

	v = pos;
	if ((((items & itemnum) || (cl_items & itemnum)) || (items2 & item2num)))
	{
		Sbar_DrawPic(v, pic, transparency, scale);
	}
};

void(vector valor, string pic1, string pic2, float itemnum, float blink) DrawInventoryWeapon =
{
	local vector v;
	local string pic;
	local float wb;

	v = valor;
	if ((blink > 0))
	{
		wb = time - blink;
		if (((wb >= 0.5) && (wb < 1)))
		{
			wb = wb - 0.5;
		}
		if ((wb < 0.1))
			pic = strcat("gfx/inva1_", substring(pic1, 8, (strlen(pic1) - 8)));
		else if ((wb < 0.2))
			pic = strcat("gfx/inva2_", substring(pic1, 8, (strlen(pic1) - 8)));
		else if ((wb < 0.3))
			pic = strcat("gfx/inva3_", substring(pic1, 8, (strlen(pic1) - 8)));
		else if ((wb < 0.4))
			pic = strcat("gfx/inva4_", substring(pic1, 8, (strlen(pic1) - 8)));
		else if ((wb < 0.5))
			pic = strcat("gfx/inva5_", substring(pic1, 8, (strlen(pic1) - 8)));
		else
			return;
		Sbar_DrawPic(v, pic, sbar_alpha, 1);
	}
	else
	{
		if (((items & itemnum) || (cl_items & itemnum)))
		{
			if ((currentweap == itemnum))
			{
				pic = pic2;
			}
			else
			{
				pic = pic1;
			}
			Sbar_DrawPic(v, pic, sbar_alpha, 1);
		}
	}
};

void() displayIntro =
{
	local vector optioncol;
	local vector mapcol;

	if ((!isLocal() || hasRunes()))
	{
		return;
	}
	if ((introtimer < 2))
	{
		introtimer = introtimer + 0.01;
	}
	else
	{
		introtimer = 0;
	}
	optioncol_x = 0;
	mapcol_x = 0;
};

void() setHUDparms =
{
	grenade_ammo = getstati(40);
	shell_ammo = getstati(STAT_SHELLS);
	nail_ammo = getstati(STAT_NAILS);
	rocket_ammo = getstati(STAT_ROCKETS);
	cell_ammo = getstati(STAT_CELLS);
	player_health = getstati(STAT_HEALTH);
	time_limit = getstatf(STAT_TIMELIMIT);	// the engine sends both limits as float stats
	if (ctf)
	{
		frag_limit = cvar("ctf_capture_limit");
	}
	else
	{
		// the server's frag limit (stat 235), not this client's own fraglimit cvar: a player who joined a server
		// saw 0, or the limit of the last game they hosted
		frag_limit = getstatf(235);
	}
	life_count = getstati(45);
	BLUE_CAPS = getstati(49);
	RED_CAPS = getstati(50);
	ctf = getstati(51);
	invis_count = getstati(41);
	quad_count = getstati(42);
	bio_count = getstati(43);
	pent_count = getstati(44);
	slow_count = getstati(46);
	SNDSPD = getstati(47);
	currentweap = getstati(STAT_ACTIVEWEAPON);
};

void() fixIntermission =
{
	local float bm_i, sens, sway;

	bm_i = getstati(69);
	if ((bm_i > 0))
		return;
	sens = cvar("sensitivity");
	if (!intermission)
	{
		if (finale)
			finale = 0;
		if ((sens > 0) && !menu_was_open)
			mouse = sens;
		return;
	}
	finale = 2;
	viewpos = getentityvec(player_localentnum, E_ORIGINANDVECTORS);
	viewang = vectoangles2(v_forward, v_up);
	viewang_x = 0 - viewang_x;
	sway = sin((time * 0.5));
	viewang_x = viewang_x + (sway * 0.75);
	viewang_x = viewang_x + 1;
	setproperty(VF_ORIGIN, viewpos);
	setproperty(VF_ANGLES, viewang);
};

void() wepFlash =
{
	if (((items & IT_AXE) && (axe == 0)))
	{
		axe = time;
	}
	if (((items & IT_SHOTGUN) && (sg == 0)))
	{
		sg = time;
	}
	if (((items & IT_SUPER_SHOTGUN) && (ssg == 0)))
	{
		ssg = time;
	}
	if (((items & IT_NAILGUN) && (ng == 0)))
	{
		ng = time;
	}
	if (((items & IT_SUPER_NAILGUN) && (sng == 0)))
	{
		sng = time;
	}
	if (((items & IT_GRENADE_LAUNCHER) && (gl == 0)))
	{
		gl = time;
	}
	if (((items & IT_ROCKET_LAUNCHER) && (rl == 0)))
	{
		rl = time;
	}
	if (((items & IT_LIGHTNING) && (lg == 0)))
	{
		lg = time;
	}
	if (((axe > 0) && ((time - axe) >= 1)))
	{
		axe = -1;
	}
	if (((sg > 0) && ((time - sg) >= 1)))
	{
		sg = -1;
	}
	if (((ssg > 0) && ((time - ssg) >= 1)))
	{
		ssg = -1;
	}
	if (((ng > 0) && ((time - ng) >= 1)))
	{
		ng = -1;
	}
	if (((sng > 0) && ((time - sng) >= 1)))
	{
		sng = -1;
	}
	if (((gl > 0) && ((time - gl) >= 1)))
	{
		gl = -1;
	}
	if (((rl > 0) && ((time - rl) >= 1)))
	{
		rl = -1;
	}
	if (((lg > 0) && ((time - lg) >= 1)))
	{
		lg = -1;
	}
};

void() fade_camera =
{
	if ((((((world.message == "the Slipgate Complex") || (world.message == "Introduction")) || (world.message == "Termination Central")) || (world.message == "the Sewage System")) || (world.message == "the Installation")))
	{
		if ((cltime < 2))
		{
			drawfill('-70 -70 0', '2000 2000 0', VEC_0, 2, 0);
		}
		else
		{
			if ((cltime < 2.1))
			{
				drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.98, 0);
			}
			else
			{
				if ((time < 2.15))
				{
					drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.95, 0);
				}
				else
				{
					if ((time < 2.2))
					{
						drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.9, 0);
					}
					else
					{
						if ((time < 2.25))
						{
							drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.85, 0);
						}
						else
						{
							if ((time < 2.3))
							{
								drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.8, 0);
							}
							else
							{
								if ((time < 2.35))
								{
									drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.75, 0);
								}
								else
								{
									if ((time < 2.4))
									{
										drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.7, 0);
									}
									else
									{
										if ((time < 2.45))
										{
											drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.65, 0);
										}
										else
										{
											if ((time < 2.5))
											{
												drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.6, 0);
											}
											else
											{
												if ((time < 2.55))
												{
													drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.55, 0);
												}
												else
												{
													if ((time < 2.6))
													{
														drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.5, 0);
													}
													else
													{
														if ((time < 2.65))
														{
															drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.45, 0);
														}
														else
														{
															if ((time < 2.7))
															{
																drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.4, 0);
															}
															else
															{
																if ((time < 2.75))
																{
																	drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.35, 0);
																}
																else
																{
																	if ((time < 2.8))
																	{
																		drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.3, 0);
																	}
																	else
																	{
																		if ((time < 2.85))
																		{
																			drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.25, 0);
																		}
																		else
																		{
																			if ((time < 2.9))
																			{
																				drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.2, 0);
																			}
																			else
																			{
																				if ((time < 2.95))
																				{
																					drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.18, 0);
																				}
																				else
																				{
																					if ((time < 3))
																					{
																						drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.17, 0);
																					}
																					else
																					{
																						if ((time < 3.05))
																						{
																							drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.15, 0);
																						}
																						else
																						{
																							if ((time < 3.1))
																							{
																								drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.13, 0);
																							}
																							else
																							{
																								if ((time < 3.15))
																								{
																									drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.1, 0);
																								}
																								else
																								{
																									if ((time < 3.2))
																									{
																										drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.09, 0);
																									}
																									else
																									{
																										if ((time < 3.25))
																										{
																											drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.07, 0);
																										}
																										else
																										{
																											if ((time < 3.3))
																											{
																												drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.05, 0);
																											}
																											else
																											{
																												if ((time < 3.35))
																												{
																													drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.03, 0);
																												}
																												else
																												{
																													if ((time < 3.4))
																													{
																														drawfill('-70 -70 0', '2000 2000 0', VEC_0, 0.01, 0);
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
					}
				}
			}
		}
	}
};

void(vector color) DrawLevelName =
{
	local float w, h, l, st, warm, sz, wd, maxw, a, y;
	local vector sv, pos;

	st = cvar("hud_showtitle");
	if ((time < 0.4) || (time >= 3.6) || !st)
		return;
	l = strlen(world.message);
	if (l <= 0)
		return;

	w = cvar("vid_conwidth");
	h = cvar("vid_conheight");
	sz = floor((h * 0.0155) + 0.5);
	if (sz < 5)
		sz = 5;
	if (sz > 8)
		sz = 8;

	sz = BM_UIScale(sz);
	sv = sz * '1 1 0';
	wd = stringwidth(world.message, FALSE, sv);
	maxw = w * 0.84;
	if ((wd > maxw) && (wd > 0))
	{
		sz = sz * (maxw / wd);
		if (sz < 4)
			sz = 4;
		sv = sz * '1 1 0';
		wd = stringwidth(world.message, FALSE, sv);
	}

	if (time < 0.8)
		a = ((time - 0.4) / 0.4) * 0.75;
	else if (time > 2.9)
		a = ((3.6 - time) / 0.7) * 0.75;
	else
		a = 0.75;

	local float prot, hst;
	warm = getstati(59);
	prot = getstati(55);
	hst = cvar("bm_hud_style");
	y = 12;
	if (hst > 0 || prot > 0)
		y = 28;
	else if (warm)
		y = 22;
	pos = ((w - wd) * 0.5) * '1 0 0' + y * '0 1 0';
	drawstring(pos + '0.7 0.7 0', world.message, sv, '0 0 0', a * 0.85, DRAWFLAG_NORMAL);
	drawstring(pos, world.message, sv, '0.94 0.82 0.52', a, DRAWFLAG_NORMAL);
};

float	ENT_BM_SCORES = 12;
float	bm_sc_ready;
float	bm_sc_active[32];
float	bm_sc_frags[32];
float	bm_sc_kills[32];
float	bm_sc_deaths[32];
float	bm_sc_boost[32];
float	bm_sc_flags[32];
float	bm_sc_order[32];

void(float isnew) BM_Scores_EntUpdate =
{
	local float n, i, slot, fr, kl, dth, bst, flg;

	self.drawmask = 0;
	for (i = 0; i < 32; i = i + 1)
		bm_sc_active[i] = 0;

	n = ReadByte();
	for (i = 0; i < n; i = i + 1)
	{
		slot = ReadByte();
		fr = ReadShort();
		kl = ReadShort();
		dth = ReadShort();
		bst = ReadByte();
		flg = ReadByte();
		if (slot >= 0 && slot < 32)
		{
			bm_sc_active[slot] = 1;
			bm_sc_frags[slot] = fr;
			bm_sc_kills[slot] = kl;
			bm_sc_deaths[slot] = dth;
			bm_sc_boost[slot] = bst;
			bm_sc_flags[slot] = flg;
		}
	}
	bm_sc_ready = TRUE;
};

void(float x, float y, string s, float sz, vector rgb, float a) BM_SBText =
{
	local vector sc, pos;

	sc_x = sz;
	sc_y = sz;
	sc_z = 0;
	pos_x = x;
	pos_y = y;
	pos_z = 0;
	drawstring(pos + '0.6 0.6 0', strdecolorize(s), sc, '0 0 0', a * 0.85, DRAWFLAG_NORMAL);
	drawstring(pos, s, sc, rgb, a, DRAWFLAG_NORMAL);
};

void(float rx, float y, string s, float sz, vector rgb, float a) BM_SBTextRight =
{
	local vector sc;
	local float w;

	sc_x = sz;
	sc_y = sz;
	sc_z = 0;
	w = stringwidth(s, FALSE, sc);
	BM_SBText(rx - w, y, s, sz, rgb, a);
};

void() DrawScoreboard =
{
	local float show_sb, cw, ch, bw, bh, x0, y0, cnt, i, j, slot, tmp, y, row_h, fsz, row_max;
	local float fr_a, fr_b, kl_a, kl_b, dth_a, dth_b, fr, kl, dth, bst, flg, my_slot, is_me;
	local string pname, s_ping, s_frags, s_kills, s_deaths, s_stat, hdr, sub;
	local vector row_col, st_col;

	show_sb = (showscores || (deathmatch && (player_health < 1 || intermission)) || (ctf && (player_health < 1 || intermission)));
	if (!show_sb)
		return;

	cw = vid_conwidth;
	ch = vid_conheight;
	if (cw <= 0) cw = cvar("vid_conwidth");
	if (ch <= 0) ch = cvar("vid_conheight");
	if (cw <= 0) cw = 640;
	if (ch <= 0) ch = 360;

	// Build active slot list from server ENT_BM_SCORES (or playerkeyvalue fallback before first packet)
	cnt = 0;
	for (i = 0; i < 32; i = i + 1)
	{
		pname = getplayerkeyvalue(i, "name");
		if (pname == "" && (!bm_sc_ready || !bm_sc_active[i]))
			continue;
		if (!bm_sc_ready)
		{
			bm_sc_frags[i] = stof(getplayerkeyvalue(i, "frags"));
			bm_sc_kills[i] = bm_sc_frags[i] > 0 ? bm_sc_frags[i] : 0;
			bm_sc_deaths[i] = 0;
			bm_sc_boost[i] = 0;
			bm_sc_flags[i] = 0;
		}
		bm_sc_order[cnt] = i;
		cnt = cnt + 1;
	}

	// Sort descending by frags -> kills -> ascending deaths
	for (i = 0; i < cnt; i = i + 1)
	{
		for (j = i + 1; j < cnt; j = j + 1)
		{
			fr_a = bm_sc_frags[bm_sc_order[i]];
			fr_b = bm_sc_frags[bm_sc_order[j]];
			kl_a = bm_sc_kills[bm_sc_order[i]];
			kl_b = bm_sc_kills[bm_sc_order[j]];
			dth_a = bm_sc_deaths[bm_sc_order[i]];
			dth_b = bm_sc_deaths[bm_sc_order[j]];
			if (fr_b > fr_a || (fr_b == fr_a && (kl_b > kl_a || (kl_b == kl_a && dth_b < dth_a))))
			{
				tmp = bm_sc_order[i];
				bm_sc_order[i] = bm_sc_order[j];
				bm_sc_order[j] = tmp;
			}
		}
	}

	row_h = 12;
	fsz = (BM_GetUIFont() > 0) ? 5.6 : 5.2;
	row_max = min(cnt, 16);
	bw = min(500, cw - 24);
	bh = 56 + max(1, row_max) * row_h + 24;
	if (bh > ch - 20)
		bh = ch - 20;
	x0 = (cw - bw) * 0.5;
	y0 = (ch - bh) * 0.5;
	if (y0 < 12)
		y0 = 12;

	// Panel backdrop & gold border
	drawfill(x0 * '1 0 0' + y0 * '0 1 0', bw * '1 0 0' + bh * '0 1 0', '0.05 0.04 0.04', 0.86, DRAWFLAG_NORMAL);
	drawfill(x0 * '1 0 0' + y0 * '0 1 0', bw * '1 0 0' + '0 1 0', '0.85 0.62 0.18', 0.92, DRAWFLAG_NORMAL);
	drawfill(x0 * '1 0 0' + (y0 + bh - 1) * '0 1 0', bw * '1 0 0' + '0 1 0', '0.85 0.62 0.18', 0.92, DRAWFLAG_NORMAL);
	drawfill(x0 * '1 0 0' + y0 * '0 1 0', '1 0 0' + bh * '0 1 0', '0.85 0.62 0.18', 0.92, DRAWFLAG_NORMAL);
	drawfill((x0 + bw - 1) * '1 0 0' + y0 * '0 1 0', '1 0 0' + bh * '0 1 0', '0.85 0.62 0.18', 0.92, DRAWFLAG_NORMAL);
	drawfill((x0 + 1) * '1 0 0' + (y0 + 1) * '0 1 0', (bw - 2) * '1 0 0' + '0 22 0', '0.18 0.06 0.04', 0.90, DRAWFLAG_NORMAL);

	hdr = "BAKERSFIELD QUAKE";
	if (world.message != "")
		hdr = strcat("BAKERSFIELD QUAKE  -  ", strdecolorize(world.message));
	BM_SBText(x0 + 10, y0 + 5, hdr, fsz + 0.8, '0.98 0.80 0.30', 0.98);

	if (ctf)
		sub = strcat("Capture Limit ", ftos(frag_limit), "  |  Red ", ftos(RED_CAPS), " - Blue ", ftos(BLUE_CAPS));
	else if (frag_limit > 0)
		sub = strcat("Frag Limit ", ftos(frag_limit), "  |  Players: ", ftos(cnt));
	else
		sub = strcat("Free Play  |  Players: ", ftos(cnt));
	BM_SBTextRight(x0 + bw - 10, y0 + 6, sub, fsz - 0.3, '0.88 0.86 0.80', 0.94);

	// Column headers
	y = y0 + 27;
	drawfill((x0 + 6) * '1 0 0' + (y - 1) * '0 1 0', (bw - 12) * '1 0 0' + '0 10 0', '0.12 0.10 0.09', 0.85, DRAWFLAG_NORMAL);
	BM_SBText(x0 + 10, y + 1, "#", fsz - 0.5, '0.85 0.72 0.42', 0.92);
	BM_SBText(x0 + 28, y + 1, "PLAYER", fsz - 0.5, '0.85 0.72 0.42', 0.92);
	BM_SBTextRight(x0 + bw - 210, y + 1, "KILLS", fsz - 0.5, '0.85 0.72 0.42', 0.92);
	BM_SBTextRight(x0 + bw - 166, y + 1, "DEATHS", fsz - 0.5, '0.85 0.72 0.42', 0.92);
	BM_SBTextRight(x0 + bw - 126, y + 1, "FRAGS", fsz - 0.5, '0.85 0.72 0.42', 0.92);
	BM_SBTextRight(x0 + bw - 92, y + 1, "PING", fsz - 0.5, '0.85 0.72 0.42', 0.92);
	BM_SBText(x0 + bw - 82, y + 1, "STATUS", fsz - 0.5, '0.85 0.72 0.42', 0.92);

	y = y + 12;
	my_slot = player_localnum;
	if (cnt == 0)
	{
		BM_SBText(x0 + 16, y + 2, "Waiting for players...", fsz, '0.75 0.75 0.75', 0.85);
	}
	else
	{
		for (i = 0; i < row_max; i = i + 1)
		{
			slot = bm_sc_order[i];
			is_me = (slot == my_slot);
			pname = getplayerkeyvalue(slot, "name");
			if (pname == "")
				pname = strcat("Player ", ftos(slot + 1));
			pname = strdecolorize(pname);
			if (strlen(pname) > 22)
				pname = strcat(substring(pname, 0, 21), ".");

			fr = bm_sc_frags[slot];
			kl = bm_sc_kills[slot];
			dth = bm_sc_deaths[slot];
			bst = bm_sc_boost[slot];
			flg = bm_sc_flags[slot];
			s_ping = getplayerkeyvalue(slot, "ping");
			if ((flg & 2) || s_ping == "" || s_ping == "0")
				s_ping = (flg & 2) ? "BOT" : "0ms";
			else
				s_ping = strcat(s_ping, "ms");

			if (is_me)
				drawfill((x0 + 6) * '1 0 0' + (y - 1) * '0 1 0', (bw - 12) * '1 0 0' + (row_h - 1) * '0 1 0', '0.52 0.22 0.08', 0.45, DRAWFLAG_NORMAL);
			else if ((i & 1) == 1)
				drawfill((x0 + 6) * '1 0 0' + (y - 1) * '0 1 0', (bw - 12) * '1 0 0' + (row_h - 1) * '0 1 0', '0.14 0.12 0.12', 0.40, DRAWFLAG_NORMAL);

			row_col = is_me ? '1 0.95 0.72' : ((flg & 2) ? '0.78 0.92 1.0' : '0.94 0.94 0.94');
			s_kills = ftos(kl);
			s_deaths = ftos(dth);
			s_frags = ftos(fr);

			BM_SBText(x0 + 10, y + 1, ftos(i + 1), fsz, '0.78 0.74 0.65', 0.90);
			BM_SBText(x0 + 28, y + 1, pname, fsz, row_col, 0.96);
			BM_SBTextRight(x0 + bw - 210, y + 1, s_kills, fsz, '0.55 0.95 0.62', 0.95);
			BM_SBTextRight(x0 + bw - 166, y + 1, s_deaths, fsz, '0.98 0.52 0.48', 0.95);
			BM_SBTextRight(x0 + bw - 126, y + 1, s_frags, fsz, '1 0.85 0.35', 0.98);
			BM_SBTextRight(x0 + bw - 92, y + 1, s_ping, fsz - 0.5, '0.75 0.78 0.82', 0.86);

			s_stat = "-";
			st_col = '0.50 0.52 0.56';
			if (flg & 1)
			{
				s_stat = "1ST BALLOON";
				st_col = '1 0.82 0.18';
			}
			else if (bst > 0)
			{
				if (flg & 8)
					s_stat = strcat("LAST ST +", ftos(bst), "%");
				else
					s_stat = strcat("UNDERDOG +", ftos(bst), "%");
				st_col = '0.32 0.95 0.52';
			}
			else if (flg & 4)
			{
				s_stat = "HOT";
				st_col = '0.98 0.45 0.28';
			}
			BM_SBText(x0 + bw - 82, y + 1, s_stat, fsz - 0.5, st_col, 0.96);

			y = y + row_h;
		}
	}

	// Footer explaining Underdog Boost and First-Place Balloon rules cleanly
	y = y0 + bh - 21;
	drawfill((x0 + 6) * '1 0 0' + (y - 3) * '0 1 0', (bw - 12) * '1 0 0' + '0 1 0', '0.45 0.34 0.16', 0.65, DRAWFLAG_NORMAL);
	BM_SBText(x0 + 10, y, "UNDERDOG BOOST: Trailing players spawn with bonus HP/Armor + faster reloads (up to +100%).", fsz - 0.9, '0.68 0.92 0.75', 0.90);
	BM_SBText(x0 + 10, y + 9, "1ST PLACE BALLOON: Floats 650u above a dominant leader (>=8 frags & 1.75x 2nd, or +8 gap) so all can spot them.", fsz - 0.9, '0.98 0.84 0.45', 0.90);
};

string(float hp, float it_flags) Sbar_SimpleFacePic =
{
	if (it_flags & IT_INVULNERABILITY)
		return "gfx/face_invul1";
	if (it_flags & IT_INVISIBILITY)
		return "gfx/face_invis";
	if (it_flags & IT_QUAD)
		return "gfx/face_quad";
	if (hp >= 80)
		return "gfx/face1";
	if (hp >= 60)
		return "gfx/face2";
	if (hp >= 40)
		return "gfx/face3";
	if (hp >= 20)
		return "gfx/face4";
	return "gfx/face5";
};

void() DrawHUD =
{
	local float armor_val, armor_a, hud_a;
	local string armor_pic, face_pic;

	// setHUDparms() already ran this frame: CSQC_UpdateView calls it before every HUD style
	if ((player_health < 1))
	{
		return;
	}
	if (showscores)
	{
		return;
	}
	if (coop)
	{
		if ((life_count > 0))
		{
			Sbar_DrawPic('-34 350 0', "textures/HUD/HUD_lives.png", sbar_alpha, 0.95);
			if ((life_count >= 100))
			{
				Sbar_DrawNum('-13 350 0', life_count, 3, 1, sbar_alpha);
			}
			else
			{
				if ((life_count > 10))
				{
					Sbar_DrawNum('-27 350 0', life_count, 3, 1, sbar_alpha);
				}
				else
				{
					Sbar_DrawNum('-33 350 0', life_count, 3, 1, sbar_alpha);
				}
			}
		}
	}
	if (ctf)
	{
		ctfbar_offset_x = 0;
		Sbar_DrawPic(('0 353 0' + ctfbar_offset), "textures/HUD/HUD_ctf_blue.png", sbar_alpha, 0.5);
		Sbar_DrawNum(('22 351 0' + ctfbar_offset), BLUE_CAPS, 2, 1, sbar_alpha);
		Sbar_DrawPic(('-32 353 0' + ctfbar_offset), "textures/HUD/HUD_ctf_red.png", sbar_alpha, 0.5);
		Sbar_DrawNum(('-91 351 0' + ctfbar_offset), RED_CAPS, 2, 1, sbar_alpha);
	}
	wepFlash();
	getItems();
	hud_a = (sbar_alpha > 0.05) ? sbar_alpha : 1;
	if ((showHUD > 0))
	{
		// Simplified default HUD: only Armor and Health at bottom center (no weapon icons or ammo counters)
		armor_val = getstati(STAT_ARMOR);
		if (items & IT_ARMOR3)
			armor_pic = "gfx/sb_armor3";
		else if (items & IT_ARMOR2)
			armor_pic = "gfx/sb_armor2";
		else
			armor_pic = "gfx/sb_armor1";
		armor_a = (armor_val > 0) ? hud_a : (hud_a * 0.35);
		Sbar_DrawPic('-112 28 0', armor_pic, armor_a, 1);
		Sbar_DrawNum('-84 28 0', armor_val, 3, (armor_val > 0 && armor_val <= 25), armor_a);

		face_pic = Sbar_SimpleFacePic(player_health, items);
		Sbar_DrawPic('12 28 0', face_pic, hud_a, 1);
		Sbar_DrawNum('40 28 0', player_health, 3, (player_health <= 25), hud_a);
	}
	if ((showHUD == 1))
	{
		if (ctf)
		{
			DrawInventory(('270 68 0' + wepbar_offset), "gfx/bluflag", IT_KEY1, 0, sbar_alpha, 1.3);
			DrawInventory(('270 68 0' + wepbar_offset), "gfx/redflag", IT_KEY2, 0, sbar_alpha, 1.3);
		}
		else
		{
			DrawInventory(('270 68 0' + wepbar_offset), "gfx/sb_key1", IT_KEY1, 0, sbar_alpha, 1.2);
			DrawInventory(('290 68 0' + wepbar_offset), "gfx/sb_key2", IT_KEY2, 0, sbar_alpha, 1.2);
		}
		DrawInventory(('270 98 0' + wepbar_offset), "gfx/sb_invis", IT_INVISIBILITY, 0, sbar_alpha, 1.2);
		if ((items & IT_INVISIBILITY))
		{
			if ((invis_count > 8))
			{
				Sbar_DrawString(('263 89 0' + wepbar_offset), ftos(invis_count), 1, '8 8 0', '1 0.8 0.1');
			}
			else
			{
				if ((invis_count > 0))
				{
					Sbar_DrawString(('263 89 0' + wepbar_offset), ftos(invis_count), 1, '8 8 0', '1 0.1 0');
				}
			}
		}
		DrawInventory(('270 128 0' + wepbar_offset), "gfx/sb_invuln", IT_INVULNERABILITY, 0, sbar_alpha, 1.2);
		if ((items & IT_INVULNERABILITY))
		{
			if ((pent_count > 8))
			{
				Sbar_DrawString(('263 119 0' + wepbar_offset), ftos(pent_count), 1, '8 8 0', '1 0.8 0.1');
			}
			else
			{
				if ((pent_count > 0))
				{
					Sbar_DrawString(('263 119 0' + wepbar_offset), ftos(pent_count), 1, '8 8 0', '1 0.1 0');
				}
			}
		}
		DrawInventory(('270 158 0' + wepbar_offset), "gfx/sb_suit", IT_SUIT, 0, sbar_alpha, 1.2);
		if ((items & IT_SUIT))
		{
			if ((bio_count > 8))
			{
				Sbar_DrawString(('263 149 0' + wepbar_offset), ftos(bio_count), 1, '8 8 0', '1 0.8 0.1');
			}
			else
			{
				if ((bio_count > 0))
				{
					Sbar_DrawString(('263 149 0' + wepbar_offset), ftos(bio_count), 1, '8 8 0', '1 0.1 0');
				}
			}
		}
		DrawInventory(('270 188 0' + wepbar_offset), "gfx/sb_quad", IT_QUAD, 0, sbar_alpha, 1.2);
		if ((items & IT_QUAD))
		{
			if ((quad_count > 8))
			{
				Sbar_DrawString(('263 179 0' + wepbar_offset), ftos(quad_count), 1, '8 8 0', '1 0.8 0.1');
			}
			else
			{
				if ((quad_count > 0))
				{
					Sbar_DrawString(('263 179 0' + wepbar_offset), ftos(quad_count), 1, '8 8 0', '1 0.1 0');
				}
			}
		}
		if ((slow_count > 0))
		{
			Sbar_DrawPic(('-283 179 0' - wepbar_offset), "gfx/tmrune", 1, 1);
			Sbar_DrawString(('-281 170 0' - wepbar_offset), ftos(slow_count), 1, '8 8 0', '1 0.8 0.1');
		}
		DrawInventory(('270 40 0' + wepbar_offset), "gfx/sb_sigil1", 0, RUNE_EP1, sbar_alpha, 1.3);
		DrawInventory(('280 40 0' + wepbar_offset), "gfx/sb_sigil2", 0, RUNE_EP2, sbar_alpha, 1.3);
		DrawInventory(('290 40 0' + wepbar_offset), "gfx/sb_sigil3", 0, RUNE_EP3, sbar_alpha, 1.3);
		DrawInventory(('300 40 0' + wepbar_offset), "gfx/sb_sigil4", 0, RUNE_EP4, sbar_alpha, 1.3);
	}
};

void() initConvars =
{
	local float vs;

	vid_conwidth = cvar("vid_conwidth");
	vid_conheight = cvar("vid_conheight");
	sbar_alpha = cvar("sbar_alpha_fg");
	csqc_slowmo = cvar("slowmo");
	vs = cvar("viewsize");
	if ((vs >= 120))
	{
		showHUD = 0;
	}
	else if ((vs >= 110))
	{
		showHUD = 1;
	}
	else
	{
		showHUD = 2;
	}
};
