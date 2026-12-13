/*
================
JESS JET CSQC HUD (jess_jet_hud.qc)

Reads clientstats 165..173 sent from progs.dat (bm_match.qc BM_Stats):
  165 JJST_MODE     0=off, 1=Jess on foot, 2=Transforming!, 3=Flying Jess Jet
  166 JJST_VARIANT  1=PINK QUAD-DRONE PVC, 2=MERRY-GO-ROUND COPTER, 3=STRETCHED BEDFRAME JET
  167 JJST_HP       Jess / Jess Jet HP
  168 JJST_SPEED    flight airspeed u/s
  169 JJST_LOCK     0=no lock, 1=locked
  170 JJST_TX       locked target world X
  171 JJST_TY       locked target world Y
  172 JJST_TZ       locked target world Z
  173 JJST_RELOAD   0..100 (100 = Milky Rocket READY)

Obeys HUD rules: clean corner drop-shadowed text stacked via bm_topright_y,
zero dark opaque panels over the viewport.
================
*/

float	JJST_MODE		= 165;
float	JJST_VARIANT	= 166;
float	JJST_HP			= 167;
float	JJST_SPEED		= 168;
float	JJST_LOCK		= 169;
float	JJST_TX			= 170;
float	JJST_TY			= 171;
float	JJST_TZ			= 172;
float	JJST_RELOAD		= 173;

string(float v) JJ_VariantName =
{
	if (v == 1)
		return "PINK QUAD-DRONE PVC";
	if (v == 2)
		return "MERRY-GO-ROUND COPTER";
	if (v == 3)
		return "STRETCHED BEDFRAME JET";
	return "JESS JET";
};

void(float raw_w, float raw_h) JJ_DrawHUD =
{
	local float w, h, mode, var_id, hp, spd, has_lock, reload, rx, ry, row_step, pulse, sn;
	local float sx, sy, r, arm, th;
	local vector wp, sp, col;
	local string vname, rkt_s, lbl;

	mode = getstati (JJST_MODE);
	if (mode <= 0)
		return;

	w = vid_conwidth;
	h = vid_conheight;
	if (w <= 0)
		w = raw_w;
	if (h <= 0)
		h = raw_h;
	if (w <= 0 || h <= 0)
		return;

	var_id = getstati (JJST_VARIANT);
	hp = max (0, floor (getstati (JJST_HP) + 0.5));
	spd = max (0, floor (getstati (JJST_SPEED) + 0.5));
	has_lock = getstati (JJST_LOCK);
	reload = bound (0, floor (getstati (JJST_RELOAD) + 0.5), 100);
	vname = JJ_VariantName (var_id);

	rx = w - 8;
	ry = (bm_topright_y > 8) ? bm_topright_y : 8;
	row_step = (BM_GetUIFont () > 0) ? 10.5 : 9;

	if (mode == 1)
	{
		lbl = strcat ("^6JESS MODE ^7HP ", ftos (hp), " ^6| ^7RIDE FAST - ^3M1 / H: TRANSFORM TO JESS JET!");
		BM_ShadowColorRight (rx, ry, lbl, 5.0, 0.95);
		bm_topright_y = ry + row_step;
		return;
	}

	if (mode == 2)
	{
		sn = sin (time * 14);
		pulse = 0.72 + 0.28 * (0.5 + 0.5 * sn);
		lbl = strcat ("^6*** TRANSFORMING: ", vname, " ***");
		BM_ShadowColorRight (rx, ry, lbl, 5.2, pulse);
		bm_topright_y = ry + row_step;
		return;
	}

	if (mode == 3)
	{
		if (reload >= 100)
			rkt_s = "^2READY";
		else
			rkt_s = strcat ("^3", ftos (reload), "%");

		lbl = strcat ("^6JESS JET (", vname, ") ^7HP ", ftos (hp), " ^6| ^7SPD ", ftos (spd), " u/s ^6| ^7MILKY ROCKETS: ", rkt_s);
		BM_ShadowColorRight (rx, ry, lbl, 5.0, 0.95);
		ry = ry + row_step;
		BM_ShadowColorRight (rx, ry, "^7M1: MILKY ROCKETS  ^6|  ^7WASD: HOVER  ^6|  ^7SPACE: UP  ^6|  ^7C/M2: DOWN  ^6|  ^7K: CAM  ^6|  ^7H: BAIL", 4.2, 0.86);
		bm_topright_y = ry + row_step;

		if (has_lock > 0)
		{
			wp_x = getstati (JJST_TX);
			wp_y = getstati (JJST_TY);
			wp_z = getstati (JJST_TZ);
			sp = cs_project (wp);
			if (sp_z > 0 && sp_x > 8 && sp_x < w - 8 && sp_y > 8 && sp_y < h - 8)
			{
				sn = sin (time * 16);
				pulse = 0.5 + 0.5 * sn;
				sx = sp_x;
				sy = sp_y;
				col = '1.0 0.32 0.78';
				r = 12 + 2.0 * pulse;
				arm = 6;
				th = 1.6;
				// 4 crisp hot-pink target-lock corner brackets
				drawfill ([sx - r, sy - r, 0], [arm, th, 0], col, 0.96, 0);
				drawfill ([sx - r, sy - r, 0], [th, arm, 0], col, 0.96, 0);
				drawfill ([sx + r - arm, sy - r, 0], [arm, th, 0], col, 0.96, 0);
				drawfill ([sx + r - th, sy - r, 0], [th, arm, 0], col, 0.96, 0);
				drawfill ([sx - r, sy + r - th, 0], [arm, th, 0], col, 0.96, 0);
				drawfill ([sx - r, sy + r - arm, 0], [th, arm, 0], col, 0.96, 0);
				drawfill ([sx + r - arm, sy + r - th, 0], [arm, th, 0], col, 0.96, 0);
				drawfill ([sx + r - th, sy + r - arm, 0], [th, arm, 0], col, 0.96, 0);
				// Inner diamond-like lock ticks
				drawfill ([sx - 4, sy - 0.8, 0], [8, 1.6, 0], col, 0.92, 0);
				drawfill ([sx - 0.8, sy - 4, 0], [1.6, 8, 0], col, 0.92, 0);
				BM_Centered (sx, sy + r + 3, "LOCKED", 5.0, col, 0.96);
			}
		}
	}
};
