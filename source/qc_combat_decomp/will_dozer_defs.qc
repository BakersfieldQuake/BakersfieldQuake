#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
WILL DOZER - Definitions & Entity Fields (Combat+)

  1. Standing Will Power-Up (`misc_will_powerup`):
     - Animated 3D model (`progs/will_player.md3`).
     - Talks random nonsense ("Chicken milk", "duck butter", "Terminator sushi") as players approach.
     - Touching him transforms you into Will in 3rd-person (`wd_onfoot = TRUE`).
     - Click FIRE (M1) or press H while on foot as Will to slam-spawn the 3D Will Dozer!
  2. Playable 3D Will Dozer (`misc_will_dozer`):
     - Exaggerated cartoon yellow bulldozer (`progs/will_dozer.md3`) with 3D Will inside & WILL DOZER flag.
     - Tank skid-steer controls: W/S drive/reverse, A/D turn tracks, Mouse orbits 3rd-person cam & aims.
     - Hold M1: Pull nearby cargo onto the front plate and latch it in place.
     - Release M1: Reverse polarity to fling cargo without detonating it.
     - SPACE: Horn blast + turbo ram surge. K: Wide/close 3rd-person cam. H: Exit/enter Dozer.
================
*/

float	WD_STATE_IDLE		= 0;
float	WD_STATE_FIRE		= 1;
float	WD_STATE_WRECK		= 2;

float	WD_ORB_NONE			= 0;
float	WD_ORB_PROJ			= 1;
float	WD_ORB_BULLET		= 2;
float	WD_ORB_VEH			= 3;
float	WD_ORB_ACTOR		= 4;
float	WD_ORB_ITEM			= 5;
float	WD_ORB_JBM			= 6;

float	WD_MAX_ORBIT		= 56;
float	WD_MAX_BULLETS		= 100;

var float	autocvar_wd_hp			= 900;
var float	autocvar_wd_respawn		= 45;
var float	autocvar_wd_speed		= 280;
var float	autocvar_wd_rev			= 200;
var float	autocvar_wd_turn		= 128;
var float	autocvar_wd_mag_range	= 700;
var float	autocvar_wd_launch		= 2200;	// speed of everything the magnet fires

float	wd_precached;
float	wd_spawn_scanned;
float	wd_inflicting;		// 1=yeeted player/proj, 2=launched vehicle, 3=ram/wreck, 4=magnet bullet
float	wd_fx_vortex, wd_fx_suck, wd_fx_launch, wd_fx_exhaust, wd_fx_sparkle;
float	wd_fx_kirby_wind, wd_fx_wall_smash;
float	wd_fx_jbm_tornado, wd_fx_jbm_sparks, wd_fx_jbm_levitate;

// Linked list of active Will Dozers & Will power-ups
entity	wd_dozer_head;
entity	wd_yeet_head;

// Player fields
.float	wd_onfoot;			// TRUE while player is transformed into Will on foot
.entity	wd_vis;				// Animated Will mesh entity attached to player
.entity	wd_cam;				// 3rd-person camera entity (for Will on foot or Dozer)
.entity	wd_dozer;			// Currently driven Will Dozer
.entity	wd_my_temp;			// Per-player cheat-spawned Will / Dozer
.float	wd_cam_mode;		// 0=standard 3rd-person, 1=wide 3rd-person
.float	wd_notarget;		// Tracks if we added FL_NOTARGET while driving
.float	wd_btn_lock;		// Prevents M1 held across transformation from triggering immediately
.float	wd_voice_until;		// Next timestamp when Will can speak without cutting off a line
.float	wd_trans_t;			// Transformation spin sequence expiry
.entity	wd_aura;			// Glowing aura MD3 child attached to Will power-up
.float	wd_jump_held;		// Edge-trigger latch for SPACE jump
.float	wd_pad_t;			// Jump pad / skypad re-trigger cooldown
.vector	wd_ext_vel;			// External horizontal impulse from jump pads / explosions
.float	wd_hint_shown;
.float	wd_cam_yaw;
.float	wd_cam_pitch;
.float	wd_oldmove;
.float	wd_oldsolid;
.float	wd_saved_spd;

// CSQC stats (161..164)
.float	wd_st_mode;			// 0=off, 1=Will on foot, 2=Will Dozer, 3=MAGNET ON, 4=CAUGHT IN MAGNET!
.float	wd_st_hp;
.float	wd_st_count;
.float	wd_st_flags;

// Power-up & Will Dozer entity fields
.float	wd_state;			// WD_STATE_*
.float	wd_temp;			// TRUE if cheat-spawned (no map respawn)
.float	wd_respawn_at;		// > 0 when power-up is waiting to respawn
.vector	wd_home_org;
.float	wd_home_yaw;
.entity	wd_driver;
.entity	wd_summoner;
.entity	wd_list_next;
.float	wd_fwd_spd;
.float	wd_yawrate;
.float	wd_vz;
.float	wd_air;
.float	wd_anim;
.float	wd_eng_t;
.float	wd_eng_mode;		// 1=idle, 2=drive
.float	wd_horn_t;
.float	wd_boost_t;
.float	wd_smoke_t;
.float	wd_fx_t;
.float	wd_mag_on;			// TRUE while M1 held
.float	wd_mag_snd_t;
.float	wd_launch_anim_end;
.float	wd_bullet_bank;
.float	wd_orb_count;
.entity	wd_orb_head;
.vector	wd_aim_dir;
.vector	wd_aim_end;
.vector	wd_vortex_pos;
.float	wd_prompt_t;
.entity	wd_prompt_ent;
.float	wd_bail_safe_t;
.float	wd_wreck_t;
.float	wd_prox_t;

// Magnet pull, latch and flight state
.entity	wd_orb_owner;		// Dozer currently holding this entity
.entity	wd_orb_next;
.float	wd_orb_kind;
.float	wd_orb_idx;
.vector wd_pull_start;
.float wd_pull_time;
.float wd_pull_duration;
.float wd_latched;
.float wd_attach_yaw;
.float wd_chunk_time;
.float wd_slot_gap;
.vector wd_rest_angles;
.vector wd_saved_spin;
.float wd_mag_camera;
.float	wd_saved_move;
.float	wd_saved_solid;
.float	wd_saved_takedmg;
.float	wd_saved_scale;
.void()	wd_saved_touch;
.void()	wd_saved_think;
.float	wd_saved_nextthink;
.entity	wd_saved_owner;

.entity	wd_yeeted_by;		// Player who launched this actor/vehicle
.float	wd_yeet_t;			// Landing timeout
.float	wd_yeet_born;		// Time released
.entity	wd_yeet_next;
.float	wd_hit_t;
.entity	wd_launch_atk;		// Credited attacker when e.owner is set to dozer for muzzle collision skip
.entity	wd_launch_dozer;	// Launching Will Dozer immune to self-hit/splash during safety window
.float	wd_launch_safe_t;
.float	wd_dmg;				// damage this fired object still has to deal (0 = spent)
.vector	wd_prev;			// centre last frame, for the swept hit test
.float	wd_saved_gravity;
.float	wd_jbm_paused;		// TRUE on jbm_seq while its show is held/flying from a Will Dozer
.float	wd_jbm_hold_t;		// timestamp when jbm_seq was paused
.entity	wd_jbm_seq;			// owning jbm_seq for captured/flying John Bomb show pieces

void() WD_Precache;
void() WD_MapInit;
void() WD_StartFrame;
float() WD_Frame;
float(entity p) WD_Active;
float(entity p) WD_Hidden;
float() WD_TryEnterKey;
void() WD_Impulse;
void(entity p) WD_Reset;
void() WD_ClientGone;
float(entity dozer, entity attacker, entity inflictor, float damage) WD_CheckMagnetAbsorb;
void(entity dozer, entity p, float forced) WD_LeaveDozer;
void(entity dozer, float forced) WD_Wreck;
void() misc_will_powerup;
void() misc_will_dozer;
void() JBM_ItemRespawn;
void(entity p, vector org, vector vel, float fuse_left) JBM_SpawnBomb;
void(entity p, float fling) JBM_TornadoRelease;
void(entity p) JBM_Spray;
void(entity p, vector from, float power) JBM_Knock;
void() JBM_BombTouch;
void() JBM_BombThink;
void() JBM_HeadGrenPop;
string() JBM_VoiceLine;
void(entity jet, float f80) JJ_SyncChildren;
void(entity pad, entity dozer) SkyPad_LaunchWillDozer;
void(entity dozer, entity hit, float spd) BakoCity_OnRam;
void() BakoCity_Init;
void() BakoCity_Frame;
