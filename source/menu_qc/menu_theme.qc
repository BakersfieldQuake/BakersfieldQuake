// BakersfieldQuake MenuQC - theme song on the menu
//
// sound/bako/theme.ogg (zz_theme.pk3) is tagged LOOPSTART=0, so one localsound loops until the engine stops all sounds
// (map load, connect, disconnect). It has a sound channel of its own, and snd_channel97volume sets its level while it
// plays. It does not use bgmvolume: that drives the CD / deathmatch tracks, and many players keep it at 0.
// "volume" (SOUND VOLUME) and mastervolume still apply on top.

void(string s, float chan, float vol) BM_LocalSoundChan = #65;	// localsound with a channel

float CVAR_SAVED = 32;		// Zircon CF_ARCHIVE: written to config.cfg (1 would only mean "client cvar")
float THEME_CHANNEL = 97;	// snd_channel97volume below has the same number
float THEME_DEFAULT_VOL = 0.6;
float THEME_START_DELAY = 0.5;	// lets startup commands (+connect, disconnect) run first
float SL_THEME = 90;		// slider id, apart from the Options sliders

float g_theme_playing;
float g_theme_start_t;
float g_theme_state;

void() BM_Theme_Init =
{
	registercvar("bm_theme_volume", ftos(THEME_DEFAULT_VOL), CVAR_SAVED);
	registercvar("bm_theme_muted", "0", CVAR_SAVED);
	registercvar("snd_channel97volume", "0", 0);
	g_theme_playing = FALSE;
	g_theme_start_t = 0;
	g_theme_state = -1;
};

// the level the player hears: 0 when muted
float() BM_Theme_Level =
{
	if (cvar("bm_theme_muted") != 0)
		return 0;
	return bound(0, cvar("bm_theme_volume"), 1);
};

void(float v) BM_Theme_SetVolume =
{
	cvar_set("bm_theme_volume", sprintf("%.2f", bound(0, v, 1)));
	cvar_set("bm_theme_muted", "0");
};

void() BM_Theme_ToggleMute =
{
	if (BM_Theme_Level() > 0)
	{
		cvar_set("bm_theme_muted", "1");
		return;
	}
	cvar_set("bm_theme_muted", "0");
	if (cvar("bm_theme_volume") <= 0)
		BM_Theme_SetVolume(THEME_DEFAULT_VOL);
};

void() BM_Theme_Reset =
{
	BM_Theme_SetVolume(THEME_DEFAULT_VOL);
};

// Menu open with no game behind it (the Character Studio's backdrop map does not count as a game).
float() BM_Theme_Wanted =
{
	if (!g_menu_open)
		return FALSE;
	if (cvar("bm_char_bg_owned") > 0)
		return TRUE;
	return (clientstate() <= CS_DISCONNECTED && !isserver());
};

// every frame, menu open or not
void() BM_Theme_Frame =
{
	local float state, level;

	if (!BM_Theme_Wanted())
	{
		// no stopsound for one channel: silence it, and start from the top next time (replaces the same channel)
		if (cvar("snd_channel97volume") != 0)
			cvar_set("snd_channel97volume", "0");
		g_theme_playing = FALSE;
		g_theme_start_t = 0;
		return;
	}

	// a connect, disconnect or map load stops every sound: start again
	state = clientstate() + 10 * isserver();
	if (state != g_theme_state)
	{
		g_theme_state = state;
		g_theme_playing = FALSE;
		g_theme_start_t = 0;
	}

	level = BM_Theme_Level();
	if (fabs(cvar("snd_channel97volume") - level) > 0.001)
		cvar_set("snd_channel97volume", ftos(level));

	// muted from the start: nothing to play yet
	if (g_theme_playing || level <= 0)
		return;
	if (g_theme_start_t <= 0)
		g_theme_start_t = gettime() + THEME_START_DELAY;
	else if (gettime() >= g_theme_start_t)
	{
		BM_LocalSoundChan("sound/bako/theme.ogg", THEME_CHANNEL, 1);
		g_theme_playing = TRUE;
	}
};

// main menu row: mute button + volume slider
void(float x, float y, float w, float h, float clicked) BM_Theme_DrawRow =
{
	local float level, nv, hov;

	level = BM_Theme_Level();
	hov = BM_DrawButton(x, y, 62, h, "", level <= 0, FALSE);
	BM_DrawTextCentered(x + 31, y + floor((h - 7.5) * 0.5), (level > 0) ? "MUSIC (M)" : "MUTED (M)", 7.5, (level > 0) ? COL_TEXT : COL_BAD, 0.98);
	if (clicked && hov)
	{
		g_click_consumed = TRUE;
		BM_Theme_ToggleMute();
		BM_PlaySound("sound/misc/menu1.wav");
		return;
	}
	nv = BM_DrawSlider(SL_THEME, x + 64, y, w - 64, h, "", level, 0.0, 1.0, 0.05, 3, clicked);
	if (fabs(nv - level) > 0.005)
		BM_Theme_SetVolume(nv);
};
