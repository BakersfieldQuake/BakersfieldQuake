// flyby_defs.qc — kinds and prototypes for the near-miss fly-by sounds (flyby.qc). The kind numbers match csqc/flyby_csqc.qc.

float	ENT_FLYBY	= 11;		// CSQC SendEntity type

float	FB_ROCKET	= 1;		// Rocket Launcher
float	FB_ZING		= 2;		// CCC Laser Cannon
float	FB_SNAP		= 3;		// Chaingun Cannon (hitscan)
float	FB_DASH		= 4;		// Rob Dob, only while dashing
float	FB_PICKLE	= 5;		// Pickle Surprise, only while thrown
float	FB_HEAVY	= 6;		// Wheelman Cannon
float	FB_NET		= 7;		// Cyrax Net

var float	autocvar_bm_flyby = 1;
var float	autocvar_bm_flyby_radius = 80;	// how close to your eyes a shot must pass

void(entity e, float kind) FB_Register;
void(vector start, vector end, entity attacker, entity struck, float kind) FB_Line;
