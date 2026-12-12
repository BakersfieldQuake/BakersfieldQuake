// ================================================================
// SKY-PARACHUTE SPAWN SYSTEM — DEFINITIONS (parachute_defs.qc)
// ================================================================

var float	autocvar_bm_paraspawn		= 1;		// 1 = sky-parachute spawns active on bakersfielddowntown
var float	autocvar_bm_parakart		= 0.27;		// share of downtown spawns in a sky-dropped vehicle (kart / van / tank)
var float	autocvar_bm_paraveh_kind	= 0;		// 0 = random (kart/van/tank), 1 = Go-Kart, 2 = LAN Van, 3 = Mega Man Tank
var float	autocvar_bm_parabot			= 0.45;		// share of downtown bot spawns that parachute from the sky

float	PARA_NONE	= 0;
float	PARA_GLIDE	= 1;
float	PARA_DIVE	= 2;

float	PARA_MAX_AIR	= 18;					// seconds: a sky drop that has not landed by then drops its chute and lands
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
.float	para_carve_spd;		// bonus airspeed built while strafing/carving
.vector	para_bot_tgt;		// bot sky-glide target XY

// Go-Kart & LAN Van sky-drop fields (stored on the vehicle entity)
.float	gk_para_on;			// TRUE while vehicle has an active sky-drop parachute
.float	gk_para_state;		// PARA_GLIDE or PARA_DIVE
.entity	gk_para_ent;		// progs/parachute_kart.md3 synced to the vehicle
.float	gk_para_open_t;		// timestamp when canopy opened
.float	gk_para_spawn_t;	// brief launch grace
.float	gk_para_hop_guard;	// suppress kart hop right after touchdown
.float	gk_para_rest;		// vehicle (kart, van or tank) came to rest on something under its chute: land it
.float	gk_para_wind_t;		// next wind refresh time

// Mega Man Tank sky-drop fields (stored on the tank entity)
.float	mmt_para_on;		// TRUE while tank has an active sky-drop parachute
.float	mmt_para_state;		// PARA_GLIDE or PARA_DIVE
.entity	mmt_para_ent;		// progs/parachute_kart.md3 synced to the tank
.float	mmt_para_open_t;	// timestamp when canopy opened
.float	mmt_para_spawn_t;	// brief launch grace
.float	mmt_para_wind_t;	// next wind refresh time
.float	mmt_para_vz;		// airborne vertical velocity

// Public API
void() Para_Precache;
float(entity ent, vector mins, vector maxs) Para_GroundDistHull;
float(entity v, vector mins, vector maxs, float zofs, float dt) Para_AirSlideMove;
float(entity p) Para_Active;
float() Para_IsDowntown;
void(entity p) Para_Reset;
void(entity p, entity ground_spot) Para_CheckSpawn;
float(entity p, vector sky_org, float yaw, vector vel0) Para_StartFootDrop;
float(entity p, entity ground_spot) Para_StartKartDrop;
float(entity p, entity ground_spot) Para_StartVanDrop;
float(entity p, entity ground_spot) Para_StartTankDrop;
float() Para_Frame;
void() Para_BotSteer;
void(entity v) Para_KartSync;
void(entity v, float land_fx) Para_KartDetach;
void(entity p, entity v) Para_KartBailToChute;
float(entity p, entity v, float dt, float thr, float brk, float steer_in, float spc_edge, float crouch_edge, float is_boosted) Para_KartDriveStep;
void(entity tank) Para_TankSync;
void(entity tank, float land_fx) Para_TankDetach;
void(entity p, entity tank) Para_TankBailToChute;
float(entity p, entity tank, float dt, float thr, float steer_in, float spc_edge, float crouch_edge) Para_TankDriveStep;
