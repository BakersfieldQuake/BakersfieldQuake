#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
SHOOTABLE / EXPLODABLE 3D VEHICLES - definitions (Combat+)

Four unique early-2000s Bakersfield LAN era vehicles for maps (and spawnable via impulses 81..85; the van can also be
DRIVEN, see vehicle_drive.qc: H = impulse 86 gets in / out, K = impulse 87 camera, 88 = a running van right here, and the
sv_cheats test aids 89 = into the nearest van's cab, 90 = a sedan to ram), plus 3 intense wild-explosion vehicles
spawnable via impulses 91..94:
  1 = misc_vehicle_truck     : Cobalt Blue & Silver 4x4 Extended-Cab Pickup Truck (300 HP)
  2 = misc_vehicle_sedan     : Metallic Emerald Green Late-90s 4-Door Sedan (230 HP)
  3 = misc_vehicle_van       : Fleet Oxford White Ford Econoline Cargo Van (280 HP)
  4 = misc_vehicle_coupe     : Milano Red Early-2000s 2-Door Tuner Sport Coupe (210 HP)
  5 = misc_vehicle_hdtruck   : Flame-Crimson & Gunmetal Heavy-Duty Diesel Dually Rig (380 HP, 6 wheels)
  6 = misc_vehicle_schoolbus : Chrome Yellow Type-C Conventional School Bus (520 HP, 6 wheels)
  7 = misc_vehicle_gtcar     : Liquid Gunmetal V8 Street Muscle Fastback Car (250 HP, 4 wide wheels)

Lifecycle:
  VEH_STATE_IDLE  (0) : Unique mechanical engine idle animation (frames 0..15) + soft engine rumble;
                        metallic bullet sparks + clang & suspension flinch (frames 16..21) when shot.
  VEH_STATE_FIRE  (1) : Below 48% HP -> blistered/scorched skin (skin 1), hood pops ajar & rattles
                        violently (frames 22..35), roaring flames & dark smoke pour from engine bay,
                        cooks off until HP hits 0 (or explodes immediately under heavy fire).
  VEH_STATE_WRECK (2) : Catastrophic fuel-tank explosion -> fireball, 3D shock starburst, radius blast,
                        all 4/6 unique tires bounce & roll away on banked gyroscopic curves, hood/doors/
                        bumpers/signature parts/shrapnel fly & clang everywhere, and the vehicle
                        transforms into a leaping/flipping/rolling crumpled charred hulk!
================
*/

float	VEH_TRUCK		= 1;
float	VEH_SEDAN		= 2;
float	VEH_VAN			= 3;
float	VEH_COUPE		= 4;
float	VEH_HDTRUCK		= 5;
float	VEH_SCHOOLBUS	= 6;
float	VEH_GTCAR		= 7;
float	VEH_GOLFCART	= 8;
float	VEH_TUKTUK		= 9;
float	VEH_GOKART_1	= 10;
float	VEH_GOKART_2	= 11;
float	VEH_GOKART_3	= 12;
float	VEH_GOKART_4	= 13;
float	VEH_GOKART_5	= 14;
float	VEH_GOKART_6	= 15;

float	VEH_STATE_IDLE	= 0;
float	VEH_STATE_FIRE	= 1;
float	VEH_STATE_WRECK	= 2;

var float	autocvar_veh_respawn	= 30;	// > 0: seconds after wreck settles before map vehicle respawns fresh (0 = permanent charred wreck)
var float	autocvar_veh_debug		= 0;	// 1: log the driven van's speed / heading / steering / revs 4x a second (needs developer 1)

float	veh_inflicting;						// TRUE while an exploding vehicle deals T_RadiusDamage (for ClientObituary & chain stagger)
float	veh_fx_fire, veh_fx_smoke, veh_fx_explode, veh_fx_explode_sec, veh_fx_wreck, veh_fx_sparks, veh_fx_boost, veh_fx_drift, gk_fx_smoke;

.float	veh_kind;			// 1..7 on shootable vehicles, 0 on everything else
.float	veh_state;			// VEH_STATE_IDLE, VEH_STATE_FIRE, VEH_STATE_WRECK
.float	veh_anim;			// animation frame accumulator
.float	veh_mi_full, veh_mi_stat;	// modelindex of the animated body and of its one-frame copy (Veh_PickModel)
float	veh_static_ok;			// 1 zz_vehstatic.pk3 is there, -1 it is not
float() Veh_HasStatic;
void() Veh_PickModel;
.float	veh_flinch_end;		// timestamp until hit-flinch frames 16..21 finish
.float	veh_snd_t;			// next engine idle / fire loop timestamp
.entity	veh_prompt_van;	// the van whose "press H" prompt he has been shown
.float	veh_prompt_t;
.float	veh_pain_snd_t;		// rate-limit metallic hit sound under high-ROF fire
.float	veh_fx_t;			// next flame / ember particle emission
.float	veh_smoke_t;		// next smoke puff emission
.float	veh_cook_t;			// next cook-off self-damage tick
.float	veh_chain_t;		// > 0: domino chain-reaction detonation timestamp
.float	veh_wreck_t;		// timestamp when lingering wreck embers finish
.float	veh_temp;			// TRUE when spawned dynamically via test impulse 81..85 / 91..94
.entity	veh_igniter;		// player/attacker credited with igniting or blowing up this vehicle
.vector	veh_spawn_org;		// initial map origin (for optional respawn)
.vector	veh_spawn_ang;		// initial map angles
.vector	veh_orig_colormod;	// preserved custom map tint before burn/wreck clears it
.float	veh_has_cm;

// Per-wheel rolling geometry on blown-off tires
.float	veh_wheel_r;		// tire outer radius (16.5 / 13.0 / 14.8 / 12.6 / 18.0 / 17.5 / 13.8)
.float	veh_wheel_hw;		// tire half-width (6.2 / 4.6 / 5.4 / 5.0 / 6.1 / 5.5 / 5.1)
.float	veh_wheel_step;		// circumference / 16 spin frames

// Walk-in interior & driving foundation
.entity	veh_clip_head;		// linked list of child collision clip boxes for walk-in van interior
.entity	veh_driver;			// player currently in the driver's seat
.entity	veh_driverent;		// attached seated driver model while kart is driven (empty when parked)
.float	veh_drive_mode;		// TRUE if driver mode is active

// Driving (vehicle_drive.qc). On the van:
.entity	veh_cament;			// the camera entity the driver sees through
.float	veh_steer;			// steering wheel position -1 (full left) .. +1 (full right), eased toward the keys
.float	veh_yawrate;		// degrees/second the body is turning (+ = left, counter-clockwise)
.float	veh_rpm;			// engine speed 0..1, drives the engine note's pitch
.float	veh_boost;			// 0..1: how long he has held the throttle open; the van builds up to a higher top speed
.float	veh_gear;			// 1..5, for the shift dip in the engine note
.float	veh_shift_t;		// end of the post-upshift rev dip
.float	veh_vz;				// vertical speed while airborne (or the ground's rise rate while rolling)
.float	veh_air;			// TRUE while all four wheels are off the ground
.float	veh_eng_t;			// next engine-note grain
.float	veh_eng_ch;			// which of the two grain channels plays next
.float	veh_skid_t;			// next tyre-squeal grain
.float	veh_horn_t;			// horn may sound again at this time
.float	veh_music_t;		// the 6 man LAN van chant is over at this time (restart it then)
.float	veh_smoke_t2;		// next tyre-smoke puff
.float	veh_start_t;		// engine finishes cranking at this time (no drive before)
.float	veh_crash_t;		// rate limit for crash damage/sounds
.float	veh_coast_until;	// > 0 while empty vehicle is ghost-riding / coasting after a high-speed dive-bail
.float	veh_fx_boost_t;		// next turbo exhaust flame/spark emission
.float	veh_land_dip;		// temporary suspension pitch dip on landing
.float	veh_drift_t;		// continuous handbrake drift duration (fuels drift-exit mini-turbo)
.float	veh_pad_cool;		// jump pad / info_skypad trigger cooldown
.float	veh_pad_scan_t;		// 20 Hz jump/sky pad scan throttle
.float	veh_pad_spin;		// TRUE while airborne from a jump/launch pad stunt
.float	veh_pad_launch_t;	// brief launch grace before touchdown check
.float	veh_pad_horn_t;		// next comedy horn warble while spinning in mid-air
.float	veh_spin_yaw;		// deg/s airborne yaw spin
.float	veh_spin_pitch;		// deg/s airborne pitch flip
.float	veh_spin_roll;		// deg/s airborne barrel roll
// Go-kart Mario Kart mechanics (gokart.qc)
.float	gk_nitro;			// 0..100 rechargeable Shift nitro meter
.float	gk_spawned;			// a player spawned in this kart (client.qc Spawn_SeatInKart): it goes away once left alone
.float	gk_idle_t;			// ...at this time (0 = being driven, or not yet left)
.float	gk_boosting;		// TRUE while Shift (+button4) nitro boost is active
.float	gk_boost_t;			// timed burst end time (Mini-Turbo / Landing Boost)
.float	gk_boost_pwr;		// target top speed during timed burst
.float	gk_hop_prev;		// previous frame button2 state (edge-detect hop)
.float	gk_drift_dir;		// -1 left, 0 none, +1 right
.float	gk_drift_charge;	// continuous drift charge seconds
.float	gk_drift_tier;		// 0=none, 1=Blue, 2=Orange, 3=Purple
.float	gk_drift_fx_t;		// particle throttle for drift sparks
.float	gk_boost_snd_t;		// boost sound throttle
.float	gk_pad_cool;		// jump pad / skypad trigger cooldown
.float	gk_air_t;			// continuous airborne duration (nitro recharge + landing boost)
.float	gk_hud_t;			// centerprint nitro/drift meter refresh timer
.float	gk_speed;			// latest horizontal speed u/s (for idle/drive/super anim selection)
.float	gk_smoke_t;			// rear tire peel-out / skid smoke particle throttle
.float	gk_m1_prev;			// previous frame button0 state (tap horn vs hold rocket)
.float	gk_m1_hold_t;		// continuous M1 hold duration
.float	gk_rkt_aim;			// TRUE while MOUSE1 is held: the mouse aims the launcher
.float	gk_aim_enter;		// 1-frame flag to seed client v_angle when entering aim mode
.float	gk_rkt_armed;		// TRUE: the player in the brackets is locked, a rocket would follow him
.float	gk_rkt_cd;			// earliest time next rocket can fire
.entity	gk_kart;			// on fired kart rocket: firing kart entity
.entity	gk_shooter;			// on fired kart rocket: driver entity (attacker credit)
.float	gk_safe_t;			// on fired kart rocket: brief spawn hull-clear grace time
.float	gk_lock_scan_t;		// kart: next search for a new lock target (a trace per player in range; 10 a second is plenty)
.entity	gk_lock_ent;		// kart: the player the rocket crosshair is locked on (heat seeker, gokart.qc)
.entity	gk_seek;			// on fired kart rocket: the player it follows
.float	gk_combo_n;			// kart: consecutive ram hits within combo window
.float	gk_combo_t;			// kart: combo window expiry time
.float	gk_launch_until;	// victim: ballistic kart-throw window (disables prediction / bot jetpack cancel)
.entity	gk_thrown_by;		// victim: kart driver credited for wall-slam / crater kills
.float	gk_throw_slam_t;	// victim: wall-slam / hard-landing check window
.entity	gk_ram_next;		// scratch list node for GK_CheckOverlapRam
.float	gk_spin_cd;			// Spin Bump cooldown expiry time
.float	gk_spin_t;			// Spin Bump visual 360-spin end time
.float	gk_spin_ang;		// Spin Bump visual yaw offset (0..360) subtracted before physics, re-applied after
.float	gk_shield_t;		// Roadkill streak damage-shield expiry time
.float	gk_shield_pct;		// Roadkill streak damage reduction (0.25 or 0.40)
.float	gk_horn_t;			// Recent horn timestamp for "BEEP BEEP!" roadkill bonus
.float	gk_pad_fx_t;		// Boost pad toast throttle
.float	gk_btn3_prev;		// Previous frame button3 state
float	gk_horn_imp;		// a weapon key was pressed in the kart: the horn
float	gk_spin_imp;		// Transient Spin Bump impulse (R/V) passed from Veh_DriveFrame
float	gokart_spawn_cycle;	// cycles 1..6 for misc_gokart / impulse 136/138
// ... on the player:
.entity	veh_van;			// the vehicle he is driving (world = on foot)
.entity	veh_ride;			// the vehicle he is riding in as a drive-by passenger (world = not riding)
.float	veh_seat;			// passenger seat index 1..5 on veh_ride
.entity	veh_last_van;		// vehicle most recently exited via dive-bail / passenger hop
.float	veh_bail_safe_t;	// brief ram & self-blast immunity after diving clear of veh_last_van
.float	veh_oldmove;		// movetype / solid to give back when he gets out
.float	veh_oldsolid;
.float	veh_camera;			// 0 = cockpit view, 1 = chase view (default)
.float	veh_cam_yaw;		// smoothed yaw of the chase camera
.float	veh_cam_pitch;		// smoothed pitch of the chase camera
.float	veh_cam_dist;		// smoothed distance of the chase camera
.float	veh_cam_look;		// smoothed steering lead of the cockpit camera
.float	veh_prompt_scan_t;	// throttle Veh_NearPrompt spatial scan to 10 Hz
.float	veh_hint_shown;		// controls hint shown once per player
.float	veh_shake_amp;		// driver camera shake peak amplitude (degrees)
.float	veh_shake_t0;		// driver camera shake start time
.float	veh_shake_end;		// driver camera shake end time
// ... on anything a van can hit:
float	veh_boom_t, veh_boom_n;	// recent vehicle explosions (Veh_ExplodeNow): a chain reaction scatters less shrapnel per car
.entity	veh_blast_infl;		// vehicle: the explosion (inflictor) that last hit it, and when: one blast hits it once,
.float	veh_blast_t;		// not once for each of the van's 12 clip boxes in the radius (combat.qc T_Damage)
void(entity v) Veh_FreeClips;
float(entity v, entity p) Veh_ExitSpot;
.float	veh_hit_t;			// a van ran into this at this time (so a body is hit once per pass, not once per frame)

float	veh_runover;		// TRUE while a van deals ram damage (for ClientObituary)

void() Vehicles_Precache;
void() Veh_PrecacheEffects;
void(entity p, float amp, float dur) Veh_AddShake;
void(vector boom_org, float max_rad, float max_amp, float dur) Veh_ShakeNearby;
void(entity p, entity cam, entity veh) Veh_ApplyCamShake;
void() Vehicles_Impulse;
string(float kind) Veh_DisplayName;
float(float kind) Veh_HalfLen;
float(float kind) Veh_HalfWid;
float(float kind) Veh_BodyHeight;
float(entity p) Veh_Driving;				// TRUE while p is at the wheel (custom_effects.qc hides the gun on it)
void(entity v, vector pos, vector vel, float forced) Veh_Leave;
float(entity p) Veh_Riding;					// TRUE while p is riding shotgun / turret passenger
float() Veh_DriveFrame;						// W_WeaponFrame hook: TRUE while this player is driving (he does nothing else)
void() Veh_PassengerFrame;					// W_WeaponFrame hook: syncs passenger seat & handles H bail while keeping full weapons
void() Veh_SpawnReset;						// PutClientInServer: clear driver/passenger fields cleanly
void(entity v) Veh_SyncPassengers;			// lockstep passenger sync after vehicle moves
void(entity v, float exploding) Veh_AllPassengersBail;
void(entity v, float dt) Veh_CoastStep;		// ghost-riding empty vehicle coast & crash step
void(entity v) Veh_DriveWatch;				// van think: let the driver go if he died or dropped
void(entity v) Veh_DriverBail;				// the van is blowing up: throw the driver out at the seat
void() Veh_ClientGone;					// ClientDisconnect: a driver who drops leaves the van parked
void() Veh_NearPrompt;						// every frame on foot: the "Press H to drive" prompt beside a free van
void() Veh_EnterKey;						// impulse 86 on foot: get in if he is in the driver's seat
float() Veh_VanCustomize;					// customizeentityforclient on the van: the driver's skin (vehicle_drive.qc)
void() Veh_SpawnAndEnter;
void() Veh_TestSeat;						// impulse 89 (sv_cheats): into the nearest van's cab					// impulse 88: a running van right here
void() Veh_TestTarget;					// impulse 90 (sv_cheats): a sedan to ram, 700 units ahead
void() misc_vehicle;
void() misc_vehicle_truck;
void() misc_vehicle_sedan;
void() misc_vehicle_van;
void() misc_vehicle_coupe;
void() misc_vehicle_hdtruck;
void() misc_vehicle_schoolbus;
void() misc_vehicle_gtcar;
void() misc_vehicle_golfcart;
void() misc_vehicle_tuktuk;
float(float kind) Veh_IsKart;
void(entity v) GK_InitKart;
float(entity p, entity v, float dt) GK_DriveFrame;
void(entity p, entity v, float dt) GK_DriveCamera;
float(entity v, entity driver) GK_CheckPads;
void(entity v) GK_ThinkAnim;
float(entity v, entity hit, float spd) GK_RamLiving;
float(entity e) GK_IsLivingTarget;
void() GK_ThrownStep;
void() GK_SpawnAndEnter;
void() GK_SpawnAll6;
void() GK_SpawnNext;
void() misc_gokart;
void() misc_gokart_1;
void() misc_gokart_2;
void() misc_gokart_3;
void() misc_gokart_4;
void() misc_gokart_5;
void() misc_gokart_6;
float	gk_map_spawned;
float	gk_spawn_scanned;
void() GK_MapSpawn;
void() trigger_kart_boost;
void(entity p, entity v) GK_TriggerSpinBump;

// veh_feel.qc: sounds, milk, walls, flips, roof riding and damage effects shared by every drivable vehicle (2026-12-15)
float	vf_fresh, vf_headon;		// results of Veh_WallHit: first contact of this crash; a square hit that bounced
float	vf_fx_dsmoke, vf_fx_dfire, vf_fx_blaze, vf_fx_milk, vf_fx_scrape, vf_fx_dust, vf_fx_backfire, vf_fx_backblast;
float	VEH_BURN_AT		= 0.30;		// share of its health at which a vehicle is past saving and burns
.float	mmt_lat;			// tank: sideways speed of the hull (+ = left), what is left of the old direction in a turn
.float	mmt_slam;			// tank: speed of the landing just made, squashes whoever is under it
.float	veh_bfire_t;		// next exhaust backfire allowed
.float	veh_slick_t;		// sliding on milk until then
.float	veh_slick_scan_t;
.float	veh_slick_dir;		// which way the tail goes round on milk (+1 left)
.float	veh_wall_t;			// still the same contact with a wall until then
.float	veh_stun_t;			// after a square hit the throttle does little until then
.float	veh_peel_t;			// the nose swings away from a wall until then
.float	veh_peel_dir;		// ...this way (+1 left)
.float	veh_scrape_t, veh_scrape_fx_t;
.float	veh_padflight;		// thrown up by a pad: the landing does not hurt
.float	veh_tum_f, veh_tum_end, veh_tum_x0, veh_tum_z0, veh_tum_wob, veh_tum_scan_t;	// the planned flip (Veh_TumbleStart)
.float	veh_dfx_t, veh_dsnd_t;	// next damage smoke/flame tick, and its sound
.float	gk_fx_side;		// tyre smoke alternates between the rear wheels (one message a tick)
.entity	gk_rack;			// kart: the rocket launcher model on its tail (removes itself: GK_RackThink)
.float	gk_rack_up;			// ...time it started to rise out of the bodywork
.float	gk_lock_t;			// kart: locked on the same player since
.float	gk_ammo;			// kart: rockets in the rack (0..GK_RKT_RACK)
.float	gk_ammo_t;			// ...the next one is loaded at this time
// ... on a player:
.entity	veh_roof;			// the vehicle whose roof he stands on
.float	veh_roof_t;			// ...until then (renewed each frame)
.float	veh_roof_cd;		// thrown off: no new roof before this
string(float kind, string slot) Veh_SndName;
void(float kind) Veh_PrecacheSndKind;
void() Veh_PrecacheSndShared;
float(float kind) Veh_Weight;
float(entity v) Veh_HealthFrac;
void(entity v, float thr) Veh_EngineSound;
void(entity v) Veh_Backfire;
void(entity v, float pitch) Veh_HornSound;
void(entity v, float imp, vector at) Veh_CrashSound;
void(entity v, float slip) Veh_SkidSound;
float(entity v, float in_air, float rad, float yawrate, float spd) Veh_Slick;
void(entity v, vector n, float yaw, float steer_in, float back) Veh_WallPeel;
vector(entity v, vector vel, vector n, float rest) Veh_WallHit;
void(entity v) Veh_FlightHonk;
void(entity v, float vz) Veh_TumbleStart;
void(entity v, float vz) Veh_SpinStart;
void(entity v, entity drv) Veh_TestRoof;
void(vector spot, float left) Veh_WreckFire;
void(entity v, float dt) Veh_TumbleStep;
float(entity v, float imp, float w, float half) Veh_Touchdown;
vector(vector vel, float spd) Veh_PadClamp;
void(entity v, vector vel) Veh_RoofFling;
float(entity v, float lx) Veh_RoofZ;
void(entity v, entity hit, vector n, float imp, entity who) Veh_Shove;
float(entity v, entity hit) Veh_OnRoof;
void(entity v, entity drv, vector o0, float y0, vector vel, float hl, float hw) Veh_RoofCarry;
void(entity v, vector o0, float y0) Veh_RoofRide;
void(entity v, float f, float burning, vector spot, vector vel, float k) Veh_DamageFX;
void(entity v, float f, vector base) Veh_CharPaint;

// veh_unstick.qc: arcade ledge hop, stuck watch and recovery for vans, karts and the tank (audit 2026-12-10)
.float	veh_stk_t;			// when the stuck watch last re-anchored
.vector	veh_stk_org;		// where it was then
.float	veh_stk_yaw;		// and which way it faced
.float	veh_stk_n;			// unstick hops in a row
.float	veh_stk_last;		// time of the last unstick
.float	veh_hop_t;			// a ledge/unstick hop is rising until this time: blocked sweeps hold instead of crashing
.vector	veh_safe_org;		// last spot it drove freely on the ground
.float	veh_safe_t;			// next time veh_safe_org may be refreshed (0 = never set)
float	veh_hop_hold;
float(entity v, vector org0, float yaw0, vector org1, float yaw1, vector vel, float kind) Veh_HopCheck;
void(entity v, entity p, float dir) Veh_StuckWatch;
void(entity tank, entity p, float dir) MMT_StuckWatch;
