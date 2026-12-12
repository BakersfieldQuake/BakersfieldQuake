/*
================
WILL DOZER CSQC HUD (will_dozer_hud.qc)

Reads clientstats 161..164 sent from progs.dat (bm_match.qc BM_Stats):
  161 WDST_MODE   0=off, 1=walking as Will, 2=driving Will Dozer, 3=MAGNET ABSORBING!
  162 WDST_HP     Will / Will Dozer HP
  163 WDST_COUNT  absorbed objects + bullets queued for launch
  164 WDST_FLAGS  bit 1 = caught in enemy Will Dozer's magnet

Obeys CLAUDE.md HUD rules: clean corner drop-shadowed text stacked via bm_topright_y,
zero dark opaque panels over the viewport.
================
*/

float	WDST_MODE	= 161;
float	WDST_HP		= 162;
float	WDST_COUNT	= 163;
float	WDST_FLAGS	= 164;

void(float w, float h) WD_DrawHUD =
{
	local float mode, hp, cnt, fl, rx, ry, row_step, pulse;
	local string lbl;

	mode = getstati (WDST_MODE);
	fl = getstati (WDST_FLAGS);
	if (mode <= 0 && !(fl & 1))
		return;

	hp = max (0, floor (getstati (WDST_HP) + 0.5));
	cnt = max (0, floor (getstati (WDST_COUNT) + 0.5));
	rx = w - 8;
	ry = (bm_topright_y > 8) ? bm_topright_y : 8;
	row_step = (BM_GetUIFont () > 0) ? 10.5 : 9;

	if (fl & 1)
	{
		pulse = 0.72 + 0.28 * (0.5 + 0.5 * sin (time * 12));
		BM_ShadowColorRight (rx, ry, "^1*** CAUGHT IN WILL DOZER MAGNET! ***", 5.2, pulse);
		ry = ry + row_step;
		bm_topright_y = ry;
	}

	if (mode == 1)
	{
		BM_ShadowColorRight (rx, ry, strcat ("^3WILL MODE ^7HP ", ftos (hp), " ^3| ^2M1/H: SUMMON WILL DOZER"), 5.0, 0.95);
		bm_topright_y = ry + row_step;
		return;
	}

	if (mode == 2)
	{
		lbl = strcat ("^3WILL DOZER ^7HP ", ftos (hp), " ^3| ^7MAGNET: ^5", ftos (cnt), " / 42");
		BM_ShadowColorRight (rx, ry, lbl, 5.0, 0.95);
		ry = ry + row_step;
		BM_ShadowColorRight (rx, ry, "^7M1: KIRBY SUCK/LAUNCH  ^3|  ^7SPACE: JUMP  ^3|  ^7SHIFT: BOOST+HORN", 4.2, 0.85);
		bm_topright_y = ry + row_step;
		return;
	}

	if (mode == 3)
	{
		pulse = 0.75 + 0.25 * (0.5 + 0.5 * sin (time * 16));
		lbl = strcat ("^5*** KIRBY SUCKING! ^7LOAD: ^3", ftos (cnt), " / 42 ^5(RELEASE M1 TO LAUNCH!) ***");
		BM_ShadowColorRight (rx, ry, lbl, 5.2, pulse);
		ry = ry + row_step;
		BM_ShadowColorRight (rx, ry, strcat ("^3WILL DOZER ^7HP ", ftos (hp), " ^3| ^7SPACE: JUMP"), 4.6, 0.90);
		bm_topright_y = ry + row_step;
	}
};
