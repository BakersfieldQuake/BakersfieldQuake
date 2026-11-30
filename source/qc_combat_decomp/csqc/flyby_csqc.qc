// flyby_csqc.qc — plays the near-miss fly-by the server sends only to the player a shot just missed (see ../flyby.qc).

float	ENT_FLYBY	= 11;

float	FB_ROCKET	= 1;
float	FB_ZING		= 2;
float	FB_SNAP		= 3;
float	FB_DASH		= 4;
float	FB_PICKLE	= 5;
float	FB_HEAVY	= 6;
float	FB_NET		= 7;

void() FB_Precache =
{
	precache_sound ("flyby/rocket.wav");
	precache_sound ("flyby/zing.wav");
	precache_sound ("flyby/snap1.wav");
	precache_sound ("flyby/snap2.wav");
	precache_sound ("flyby/snap3.wav");
	precache_sound ("flyby/dash.wav");
	precache_sound ("flyby/pickle.wav");
	precache_sound ("flyby/heavy.wav");
	precache_sound ("flyby/net.wav");
};

void(float isnew) FB_EntUpdate =
{
	local float kind, vol, r;
	local vector at;
	local string snd;

	kind = ReadByte ();
	vol = ReadByte () / 255;
	at_x = ReadCoord ();
	at_y = ReadCoord ();
	at_z = ReadCoord ();
	if (!isnew)
		return;

	if (kind == FB_ROCKET)
		snd = "flyby/rocket.wav";
	else if (kind == FB_ZING)
		snd = "flyby/zing.wav";
	else if (kind == FB_SNAP)
	{
		r = random ();
		if (r < 0.34)
			snd = "flyby/snap1.wav";
		else if (r < 0.67)
			snd = "flyby/snap2.wav";
		else
			snd = "flyby/snap3.wav";
		vol = vol * 0.8;
	}
	else if (kind == FB_DASH)
		snd = "flyby/dash.wav";
	else if (kind == FB_PICKLE)
		snd = "flyby/pickle.wav";
	else if (kind == FB_HEAVY)
		snd = "flyby/heavy.wav";
	else if (kind == FB_NET)
		snd = "flyby/net.wav";
	else
		return;
	pointsound (at, snd, vol, ATTN_NORM);
};
