#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
CUSTOM FLYING VEHICLES (fly_vehicles_defs.qc)
  1. Janky Propeller Plane (FV_PLANE): progs/fv_jankyplane.md3  -> shoots progs/fv_janky_bolt.md3
  2. Eric's Head           (FV_ERIC) : progs/fv_erichead.md3    -> shoots progs/fv_fourloko.md3
  3. Will Riding Mega Man  (FV_WILL) : progs/fv_willmegaman.md3 -> shoots progs/fv_minibar.md3

180-frame MD3 clip layout matching Winged John (0..163) + crash_spin (164..179):
   0..15   : fly_cruise
  16..31   : windy_soar
  32..47   : hover_flutter
  48..59   : swoop_dive
  60..71   : idle_ground
  72..87   : combat_fly
  88..99   : combat_whip
  100..115 : fast_fly
  116..131 : hit_flail
  132..147 : skypad_hyper
  148..163 : crazy_flip
  164..179 : crash_spin

Impulses:
  147 : Summon & fly Janky Propeller Plane (or dismount)
  148 : Summon & fly Eric's Head (or dismount)
  149 : Summon & fly Will Riding Mega Man (or dismount)
  161/162/163 : (sv_cheats) Spawn parked Plane / Eric / Will ahead
  164/165/166 : (sv_cheats) Spawn AI dogfighter Plane / Eric / Will overhead
================
*/

float	FV_PLANE			= 1;
float	FV_ERIC				= 2;
float	FV_WILL				= 3;

float	FV_MAX_HP			= 140;
float	FV_LOW_HP			= 60;
float	FV_ROCKET_DMG		= 100;
float	FV_SPEED_CRUISE		= 780;
float	FV_SPEED_SWOOP		= 1280;
float	FV_SPEED_CARVE_MAX	= 440;
float	FV_SPEED_STRAFE		= 500;
float	FV_SPEED_CLIMB		= 460;
float	FV_SPEED_FAST_ANIM	= 950;
float	FV_SPEED_HYPER_ANIM	= 1500;
float	FV_HURT_ANIM_DUR	= 0.65;
float	FV_HURT_SKIN_FLASH	= 0.18;
float	FV_SPIN_ANIM_DUR	= 0.65;
float	FV_SPIN_COOLDOWN	= 1.0;
float	FV_MAX_AMMO			= 12;
float	FV_AMMO_RECHARGE_DELAY	= 0.65;
float	FV_AMMO_RECHARGE_TIME	= 1.15;
float	FV_MAX_FUEL			= 25.0;
float	FV_FUEL_RECHARGE_RATE	= 4.0;

float	fv_precached;
float	fv_has_vehicles;
float	fv_inflicting;

// Player fields
.entity	fv_vehicle;
.entity	fv_my_temp;
.entity	fv_summoner;
.float	fv_dying;
.float	fv_crashing;
.float	fv_crash_until;
.float	fv_oldmove;
.float	fv_oldsolid;
.float	fv_cam_mode;
.float	fv_prev_yaw;
.float	fv_prev_pitch;
.float	fv_cooldown_t;
.float	fv_prompt_scan_t;
.float	fv_prompt_t;
.entity	fv_prompt_ent;
.float	fv_hint_shown;

// Vehicle fields
.float	fv_kind;			// 1=Plane, 2=Eric, 3=Will
.entity	fv_pilot;
.entity	fv_cam;
.entity	fv_blast_pilot;
.entity	fv_last_inflictor;
.float	fv_last_inflictor_t;
.float	fv_temp;
.float	fv_ai;
.vector	fv_spawn_org;
.float	fv_spawn_yaw;
.float	fv_flap_t;
.float	fv_flap_idx;
.float	fv_voice_t;
.float	fv_voice_manual_t;
.float	fv_swoop_until;
.float	fv_ram_cd;
.float	fv_smoke_t;
.float	fv_anim_clock;
.float	fv_ai_phase;
.float	fv_carve_spd;
.float	fv_carve_snd_t;
.float	fv_boost_energy;
.float	fv_boosting;
.float	fv_boost_snd_t;
.float	fv_ammo;
.float	fv_ammo_regen_t;
.float	fv_dry_snd_t;
.float	fv_fire_t;
.float	fv_combat_until;
.float	fv_whip_until;
.float	fv_ai_fire_t;
.float	fv_ai_mode_t;
.float	fv_ai_strafe;
.float	fv_ai_scan_t;
.float	fv_pain_t;
.float	fv_hurt_until;
.float	fv_hurt_skin_until;
.float	fv_skypad_until;
.float	fv_skypad_fx_t;
.float	fv_pad_scan_t;
.float	fv_spin_until;
.float	fv_spin_cd;
.float	fv_cam_pull;
.float	fv_bump_t;
.vector	fv_last_safe_org;
.float	fv_voice_idx;
.float	fv_fuel;
.float	fv_fuel_empty_t;

vector	FV_HULL_MIN		= '-22 -22 -2';
vector	FV_HULL_MAX		= '22 22 52';

void(entity pad, entity fv) SkyPad_LaunchFlyVeh;

void() FlyVeh_Precache;
float(entity e) FV_IsVehicleClass;
float(entity p) FlyVeh_Flying;
float() FlyVeh_Frame;
void(entity p) FlyVeh_Reset;
void() FlyVeh_ClientGone;
entity(entity p) FlyVeh_NearParked;
void() FlyVeh_NearPrompt;
float() FlyVeh_TryEnterKey;
float(float kind) FlyVeh_SummonKind;
void() FlyVeh_DespawnIdleTemp;
void() FlyVeh_Impulse;
void() misc_vehicle_jankyplane;
void() misc_vehicle_erichead;
void() misc_vehicle_willmegaman;
