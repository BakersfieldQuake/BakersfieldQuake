// ================================================================
// SKY-PARACHUTE SPAWN SYSTEM — DEFINITIONS (parachute_defs.qc)
// ================================================================

var float	autocvar_bm_paraspawn	= 1;		// 1 = sky-parachute spawns active on bakersfielddowntown
var float	autocvar_bm_parakart	= 0.20;		// share of downtown spawns in a sky-dropped Go-Kart with parachute
var float	autocvar_bm_parabot		= 0.45;		// share of downtown bot spawns that parachute from the sky

float	PARA_NONE	= 0;
float	PARA_GLIDE	= 1;
float	PARA_DIVE	= 2;

float	PARA_CHUTE_CHAN	= 6;					// dedicated sound channel for canopy open/cut & wind rush

float	para_precached;
float	para_fx_smoke;

// Player / kart parachute state fields
.float	para_on;			// TRUE while player is parachuting/skydiving on foot
.float	para_state;			// PARA_NONE, PARA_GLIDE, PARA_DIVE
.entity	para_body;			// progs/para_ranger.md3 synced body
.entity	para_chute;			// progs/parachute.md3 synced canopy + harness
.entity	para_cam;			// 3rd-person follow camera (svc_setview)
.float	para_open_t;		// timestamp when canopy opened (plays 0..7 bloom)
.float	para_spawn_t;		// timestamp when sky-drop began (brief ground-touch grace)
.float	para_safe_t;		// fall-damage immunity until time >= para_safe_t
.float	para_jump_prev;		// edge-detect SPACE / crouch
.float	para_crouch_prev;
.float	para_bank;			// visual roll degrees
.float	para_pitch;			// visual pitch degrees
.float	para_yaw;			// visual heading degrees
.float	para_cam_dist;		// smoothed 3P camera distance
.float	para_wind_t;		// next wind loop refresh time
.float	para_hint_t;		// next HUD hint refresh time
.vector	para_bot_tgt;		// bot sky-glide target XY

// Go-Kart sky-drop fields (stored on the kart entity)
.float	gk_para_on;			// TRUE while kart has an active sky-drop parachute
.float	gk_para_state;		// PARA_GLIDE or PARA_DIVE
.entity	gk_para_ent;		// progs/parachute_kart.md3 synced to the kart
.float	gk_para_open_t;		// timestamp when kart canopy opened
.float	gk_para_spawn_t;	// brief launch grace
.float	gk_para_hop_guard;	// suppress kart hop right after touchdown
.float	gk_para_wind_t;		// next wind refresh time

// Public API
void() Para_Precache;
float(entity p) Para_Active;
float() Para_IsDowntown;
void(entity p) Para_Reset;
void(entity p, entity ground_spot) Para_CheckSpawn;
float(entity p, vector sky_org, float yaw, vector vel0) Para_StartFootDrop;
float(entity p, entity ground_spot) Para_StartKartDrop;
float() Para_Frame;
void() Para_BotSteer;
void(entity v) Para_KartSync;
void(entity v, float land_fx) Para_KartDetach;
void(entity p, entity v) Para_KartBailToChute;
float(entity p, entity v, float dt, float thr, float brk, float steer_in, float spc_edge, float crouch_edge, float is_boosted) Para_KartDriveStep;
