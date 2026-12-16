// BakersfieldQuake CSQC - first-sight warm-up at map load
//
// The engine builds and uploads a surface's baked light the first time the surface is drawn. Driving or respawning into
// a new part of the city did that for thousands of surfaces in one frame, and every door or breakable panel seen for the
// first time uploaded a whole 512x512 light texture again: 20-90 ms frames on a slow PC (Intel N100, measured 2026-12-16).
// So it is all done in the first frames of a map, behind the loading screen:
//  - r_q1bsp_lightmap_updates_hidden_surfaces 1 makes the world pass build every surface, seen or not. It stays on for a
//    few frames only: left on, it scans every surface of the map for every brush model drawn.
//  - every brush model ("*1", "*2", ...) is drawn once in a tiny corner view.
//  - that view has a dynamic light and a player in team colours, so the shaders for "lit by an explosion" and "player"
//    compile now instead of at the first explosion or the first enemy (16-40 ms each on the same PC).

float	WU_FRAMES	= 6;	// length of the warm-up, in drawn frames
float	WU_DRAW		= 3;	// the frame that also draws the brush models, and the next one does it again at street level
float	wu_frame;

void(float on) WU_HiddenSurfaces =
{
	cvar_set ("r_q1bsp_lightmap_updates_hidden_surfaces", on ? "1" : "0");
};

// call at the start of CSQC_UpdateView
void() WU_BeginFrame =
{
	if (wu_frame > WU_FRAMES)
		return;
	wu_frame = wu_frame + 1;
	if (wu_frame == 1)
		WU_HiddenSurfaces (TRUE);
	else if (wu_frame > WU_FRAMES)
		WU_HiddenSurfaces (FALSE);
};

// call after the frame's own renderscene: a second pass, like the character studio (as the only pass it crashed)
void() WU_DrawBrushModels =
{
	local entity e;
	local float i;
	local string n;
	local vector s, o, a;
	local float f;

	if (wu_frame != WU_DRAW && wu_frame != WU_DRAW + 1)
		return;
	// in the open: a light inside solid ground would light nothing. A match starts with a camera flight from above the
	// city's fog layer, which uses other shaders than the streets below it, hence the second time on the ground
	o = getpropertyvec (VF_ORIGIN);
	if (wu_frame == WU_DRAW + 1)
	{
		traceline (o, o - '0 0 8192', TRUE, world);
		o = trace_endpos + '0 0 48';
	}
	// look where there is the most room: the light does not reach models that stand behind a wall
	a = '0 0 0';
	f = 0;
	i = 0;
	while (i < 360)
	{
		makevectors ('0 1 0' * i);
		traceline (o, o + v_forward * 4096, TRUE, world);
		if (trace_fraction > f)
		{
			f = trace_fraction;
			a = '0 1 0' * i;
		}
		i = i + 45;
	}
	makevectors (a);
	clearscene ();
	setproperty (BM_VF_MIN, '0 0 0');
	setproperty (BM_VF_SIZE, '8 8 0');
	setproperty (BM_VF_FOV, '90 90 0');
	setproperty (BM_VF_ORIGIN, o);
	setproperty (BM_VF_ANGLES, a);
	setproperty (BM_VF_DRAWWORLD, FALSE);
	setproperty (BM_VF_DRAWENGINESBAR, FALSE);
	setproperty (BM_VF_DRAWCROSSHAIR, FALSE);
	// the server precaches the map first, then its brush models in a row
	i = 2;
	n = modelnameforindex (i);
	while (substring (n, 0, 1) == "*")
	{
		e = spawn ();
		setmodel (e, n);
		s = e.maxs - e.mins;
		setorigin (e, o + v_forward * (vlen (s) + 32) - (e.mins + e.maxs) * 0.5);		// centred, all of it in front of the view
		e.effects = BM_EF_NOSHADOW;
		e.renderflags = BM_RF_WORLDOBJECT;
		addentity (e);
		remove (e);
		i = i + 1;
		n = modelnameforindex (i);
	}
	e = spawn ();
	precache_model ("progs/player_id1.mdl");
	setmodel (e, "progs/player_id1.mdl");
	setorigin (e, o + v_forward * 24 - '0 0 16');
	e.colormap = 1024 + 4 * 16 + 13;
	e.effects = BM_EF_NOSHADOW;
	e.renderflags = BM_RF_WORLDOBJECT;
	addentity (e);
	remove (e);
	adddynamiclight (o, 2000, '1 1 1');
	renderscene ();
};
