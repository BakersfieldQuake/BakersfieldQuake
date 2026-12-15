#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
JESS JET - Definitions & Entity Fields (Combat+)

  1. Standing Jess Power-Up (`misc_jess_powerup`):
     - Animated 3D model (`progs/jess_jet.md3`, frames 0..31) with spinning pink aura (`progs/jj_aura.md3`).
     - Touching her turns you into Jess-on-Mega-Man in 3rd-person (`jj_onfoot = TRUE`, 560 u/s).
     - Click FIRE (M1) or press H while on foot to trigger a 2-beat Transformers transformation!
  2. Ridiculous Flying Jess Jet (`misc_jess_jet`):
     - Randomly spawns 1 of 3 absurd Jess-powered contraptions:
         1: Pink Quad-Drone PVC Rig (`progs/jj_rig_1.md3` + `progs/jj_fx_1.md3`)
         2: Merry-Go-Round Tea-Cup Copter (`progs/jj_rig_2.md3` + `progs/jj_fx_2.md3`)
         3: Stretched Pink Bedframe Jet (`progs/jj_rig_3.md3` + `progs/jj_fx_3.md3`)
     - 4 synced child `progs/jess_jet.md3` pods driven by `jess_jet_poses.qc`.
     - Gunship hover controls (WASD 620 u/s, SPACE up / C or M2 down 380 u/s, auto-hover).
     - Rapid-fire homing Milky Rockets (`progs/pinklady.md3`) + "Milky Milky" soundtrack!
================
*/

float	JJ_SCALE			= 0.80;
float	JJ_ONFOOT_SPEED		= 440;
float	JJ_MAX_HSPEED		= 780;		// matches John Bird cruise speed (JB_SPEED_CRUISE)
float	JJ_SPEED_SWOOP		= 1280;		// SHIFT (+button4) boost speed (matches JB_SPEED_SWOOP)
float	JJ_SPEED_CARVE_MAX	= 440;		// extra airspeed from sweeping/carving mouse
float	JJ_SPEED_STRAFE		= 500;		// lateral strafe speed
float	JJ_MAX_VSPEED		= 460;		// SPACE / C vertical climb & dive speed (matches JB_SPEED_CLIMB)
float	JJ_REFIRE			= 0.62;
float	JJ_ROCKET_SPEED		= 920;
float	JJ_ROCKET_DMG		= 42;
float	JJ_ROCKET_RADIUS	= 115;
float	JJ_MAX_AMMO			= 10;
float	JJ_AMMO_RECHARGE_DELAY = 0.90;
float	JJ_AMMO_RECHARGE_TIME = 1.65;
float	JJ_MAX_FUEL			= 25.0;
float	JJ_FUEL_REGEN		= 4.0;

float	JJ_TRANS_NONE		= 0;
float	JJ_TRANS_CHARGE		= 1;
float	JJ_TRANS_SPLIT		= 2;
float	JJ_TRANS_CHARGE_DUR	= 0.6667;	// 16 frames (ArmsUp0..ArmsUp15) @ 24 fps
float	JJ_TRANS_SPLIT_DUR	= 1.6667;

float	JJ_STATE_IDLE		= 0;
float	JJ_STATE_SPIRAL		= 1;
float	JJ_STATE_WRECK		= 2;

vector	JJ_HULL_MIN			= '-48 -48 0';
vector	JJ_HULL_MAX			= '48 48 76';

var float	autocvar_jj_hp			= 120;
float	JJ_LOW_HP			= 60;
var float	autocvar_jj_respawn		= 45;

float	jj_precached;
float	jj_spawn_scanned;
float	jj_fx_sparkle;
float	jj_fx_magic;
float	jj_fx_transform;
float	jj_fx_rocket_trail;
float	jj_fx_milk_boom;

entity	jj_jet_head;

// Player fields
.float	jj_onfoot;
.float	jj_trans_state;			// JJ_TRANS_*
.float	jj_trans_start;
.float	jj_trans_variant;		// 1..3
.float	jj_btn_lock;
.float	jj_jump_lock;
.float	jj_ram_cd;
.entity	jj_vis;
.entity	jj_aura;
.entity	jj_cam;
.float	jj_cam_mode;			// 0=close 3rd-person, 1=wide 3rd-person
.entity	jj_jet;					// Currently piloted misc_jess_jet
.float	jj_notarget;
.float	jj_hint_shown;
.float	jj_prompt_t;
.entity	jj_prompt_ent;
.float	jj_bail_safe_t;
.float	jj_mi_full, jj_mi_stat;	// pickup: modelindex of the animated model and of its one-frame copy
.float	jj_fx_t;
.float	jj_motor_snd_t;
.float	jj_vis_yaw;
.float	jj_drip_t;
.float	jj_smoke_t;
.float	jj_bump_t;
.float	jj_spiral_dir;

// CSQC stats (165..173)
.float	jj_st_mode;				// 0=off, 1=onfoot, 2=transforming, 3=flying
.float	jj_st_variant;			// 1..3
.float	jj_st_hp;
.float	jj_st_speed;
.float	jj_st_lock;
.float	jj_st_tx;
.float	jj_st_ty;
.float	jj_st_tz;
.float	jj_st_reload;			// 0..100
.float	jj_st_ammo;				// ammo left (0..JJ_MAX_AMMO)
.float	jj_st_fuel;				// flight fuel % (0..100)

// Power-up, Jet, and Rocket fields
.float	jj_variant;				// 1..3
.float	jj_state;				// JJ_STATE_*
.float	jj_temp;
.float	jj_respawn_at;
.vector	jj_home_org;
.float	jj_home_yaw;
.entity	jj_pilot;
.entity	jj_list_next;
.entity	jj_fx_ent;
.entity	jj_pod0;
.entity	jj_pod1;
.entity	jj_pod2;
.entity	jj_pod3;
.float	jj_anim_t;
.float	jj_fire_t;
.float	jj_ammo;
.float	jj_ammo_t;
.float	jj_fuel;
.float	jj_fuel_empty_t;
.float	jj_song_t;
.float	jj_rotor_snd_t;
.float	jj_pad_scan_t;
.float	jj_skypad_until;
.float	jj_wreck_t;
.entity	jj_lock_ent;
.float	jj_lock_scan_t;
.entity	jj_last_inflictor;
.float	jj_last_inflictor_t;
.entity	jj_shooter;
.entity	jj_rocket_jet;
.entity	jj_seek;
.float	jj_safe_t;
.float	jj_born;
.float	jj_prev_yaw;
.float	jj_prev_pitch;
.float	jj_carve_spd;
.float	jj_spin_end;
.float	jj_spin_cd;

void() JJ_Precache;
void() JJ_MapInit;
void() JJ_StartFrame;
float() JJ_Frame;
void() JJ_Impulse;
float() JJ_TryEnterKey;
float(entity p) JJ_Active;
float(entity p) JJ_Hidden;
void(entity p) JJ_Reset;
void() JJ_ClientGone;
float(entity e) JJ_IsVehicle;
void(entity jet, entity p, float forced) JJ_LeaveJet;
void(entity jet, float forced) JJ_Wreck;
void() misc_jess_powerup;
void() misc_jess_jet;
void(entity pad, entity jet) SkyPad_LaunchJessJet;
