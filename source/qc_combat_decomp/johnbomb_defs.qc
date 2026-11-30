#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
THE JOHN BOMB (powerup, Combat+)

A map pickup: John's big head with a pink and a yellow can of hairspray strapped to it and a wick on top. Grab it and
it is in your hand (fun-gun slot 9, impulse 69, the old Garand slot). Hold fire: the left hand lights the wick (the
fuse starts when it catches, JBM_FUSE seconds). Let go: you throw it. Hold it too long and it drops at your feet.

The thrown head bounces and rolls like a grenade. Just before it goes off it rises, spins and sings "SUPERWAVE".
Then, while the head sits on the ground:
  phase 1  a fiery blast; hairspray cans fly off in every direction and ricochet off the walls exactly like the CCC
           Laser Cannon's C's (HIP_LaserTouch), but every can bounces JBM_CAN_BOUNCES times before it bursts; each
           hit hurts and slows (the Winged John sticky slow). Three BMX riders orbit the head; touch one and you are
           sucked in toward it. John's voice lines play.
  phase 2  a wavy water tornado rises out of the ground, pulls everyone near into it and spins them round while a
           slow-motion "Superwave" plays.
  finale   one last explosion of money.

The held model is a skin-animated card (progs/v_johnbomb_c.md3, frames in johnbomb_vm.qc, like THE DISK). The vote
picked set C "Full Take" (JBM_SET); the builders can still make A and B.
Assets: source/mm_tools/johnbomb/ (build_jbm_view.py, build_jbm_world.py, build_jbm_sounds.py, build_jbm_pk3.py).
================
*/

float	FG_JOHNBOMB		= 9;		// fun-gun slot of the John Bomb (impulse 69)
float	JBM_IMPULSE_GIVE	= 161;		// sv_cheats / single player: a John Bomb in your hand
float	JBM_IMPULSE_SPAWN	= 162;		// sv_cheats / single player: a John Bomb pickup in front of you

float	JBM_FUSE		= 5.4;		// seconds from the wick catching to the blast
float	JBM_PRE			= 0.95;		// the last part of the fuse: rise, spin, "SUPERWAVE"
float	JBM_SPEED		= 720;		// throw speed (plus JBM_UP straight up)
float	JBM_UP			= 200;
float	JBM_FOLLOW		= 0.18;		// the empty hand drops away after the throw clip
float	JBM_BOT_HOLD	= 0.35;		// bots let go this long after the wick catches

float	JBM_BLAST_DMG	= 120;		// the first blast (T_RadiusDamage)
float	JBM_CAN_SPEED	= 1250;		// the CCC's C's fly at 1500
float	JBM_CANS		= 48;		// every third one spirals round the head, the rest ricochet
float	JBM_CAN_DMG		= 9;		// a can hit; a can that has banked off a wall does JBM_CAN_BANK (48 of them: less each than the CCC's 14 / 21)
float	JBM_CAN_BANK	= 12;
float	JBM_SPIRAL_LIFE	= 2.8;		// out round the head and back in
float	JBM_SWELL		= 2.8;		// swell.wav (the reversed Superwave) peaks this far in: start it this long before the blast
float	JBM_SET			= 3;		// the held animation that won the vote: C "Full Take"
float	JBM_RIDER_SCALE	= 0.55;
float	JBM_CAN_BOUNCES	= 4;		// wall bounces every can makes; it bursts on the next wall
float	JBM_CAN_SLOW	= 1.6;		// seconds of the sticky slow per can hit
float	JBM_CAN_LIFE	= 6;

float	JBM_P1			= 6.0;		// phase 1 length (cans, riders)
float	JBM_P2			= 12.0;		// phase 2 length (tornado)
float	JBM_CRESC		= 4.5;		// the end of phase 2: head and wave grow huge, riders flat out, sounds slow down
float	JBM_AFTER		= 8.0;		// after the finale the riders land and chase people this long, money floating down
float	JBM_FINALE_DMG	= 110;		// the head going off at the end
float	JBM_MONEY_N		= 120;		// pieces of money
float	JBM_BIKE_COOL	= 1.2;		// a player is hit by bikes at most this often
float	JBM_BIKE_KNOCK	= 520;		// bounced back this fast
float	JBM_CHASE_SPEED	= 390;		// the riders after the finale: faster than you run
float	JBM_SPRAY_TIME	= 3.0;		// hairspray in your eyes
float	JBM_CLOUD_R		= 230;		// the hairspray cloud round the head in phase 1
float	JBM_ORBIT_R		= 150;		// rider orbit radius (three of them)
float	JBM_ORBIT_R2	= 255;		// ... and three more on a wider circle, riding the other way
float	JBM_FLOAT_AT	= 3.6;		// into phase 1: the head floats up, says FLOATING; it stays up through the wave
float	JBM_FLOAT_H		= 96;		// how high it floats
float	JBM_FLY_RISE	= 1.1;		// in the wave the riders take this long to be swept up
float	JBM_FLY_DMG		= 8;		// a flying bike smacking someone who is also in the tornado
float	JBM_CRAZY_N		= 14;		// wild clips in the tornado barrage
float	JBM_ORBIT_DPS	= 140;		// rider orbit speed, degrees a second
float	JBM_RIDER_DMG	= 30;		// riding into one of them
float	JBM_BIG_ATTN	= 0.15;		// the spin and explosion sounds carry across the map
float	JBM_QUAKE_R		= 620;		// the earth shakes this far round the head
float	JBM_SUCK_TIME	= 1.5;		// touched a rider: pulled toward the head this long
float	JBM_SUCK_SPEED	= 430;
float	JBM_TOR_R		= 560;		// the tornado grabs players this close
float	JBM_TOR_CORE	= 110;		// ... and spins them at this radius
float	JBM_TOR_DPS		= 330;		// degrees a second round the tornado
float	JBM_PICKUP_N	= 14;		// random sounds for picking it up
float	JBM_FOLDERS		= 10;		// floating Win98 BABES FOLDERs in phase 1 & tornado
float	JBM_FOLDER_DMG	= 10;		// light slap damage when a floating folder hits a player
float	JBM_HEADGRENS	= 5;		// floating 3D John head grenades in the tornado wave
float	JBM_HEADGREN_DMG = 35;		// splash damage when a floating John head grenade pops
float	JBM_RIDER_HP	= 60;		// easy-to-kill bike rider HP during post-wave chase

var float	autocvar_jbm_spawn	= 1;	// 1 = place John Bomb pickups on maps
var float	autocvar_jbm_respawn = 60;	// deathmatch respawn of a pickup

// the player
.float	jbm_state;			// 0 nothing lit, 1 lighting (ignite clip), 2 lit and held (hold loop), 3 throwing
.float	jbm_ign_t, jbm_lit_t, jbm_hold_t, jbm_throw_t, jbm_threw_t, jbm_want_throw, jbm_raise_t, jbm_launched;
.float	jbm_clicked, jbm_act_t;		// the lighter click, and when "good good good" starts
.float	jbm_trick, jbm_trick_t, jbm_rest_t, jbm_wait;
.float	jbm_suck_t;			// sucked toward a John Bomb by a rider until this time
.entity	jbm_suck_ent;
.entity	jbm_tor_ent;		// caught in this tornado
.float	jbm_tor_ang, jbm_tor_r, jbm_tor_z, jbm_tor_t0, jbm_tor_hurt, jbm_dcp, jbm_fx_t;
// the viewmodel entity
.float	jbmvm_on;
// the world entities
.float	jbm_t0, jbm_next, jbm_n, jbm_spin, jbm_rise_t, jbm_phase, jbm_swell_t;
.float	jbm_ang0, jbm_dps, jbm_rad, jbm_rise;		// spiral cans (jbm_ang0 also: a rider's place on the circle)
.float	jbm_hit_t, jbm_die_t;						// the riders
.float	jbm_boom_snd, jbm_quake_t;					// which blast sound this one drew; the next dust burst
.float	jbm_floated, jbm_last, jbm_bike_t;		// the head has gone up; its last think; a player's next rider hit
.float	jbm_fly_t, jbm_fly_h, jbm_fly_dps, jbm_crazy_t, jbm_crazy_last;	// the riders aloft; the barrage
.float	jbm_army_t;												// when the second clone army starts
.float	jbm_cres_t, jbm_end_t, jbm_top, jbm_burn;				// the crescendo and finale times; ceiling; wick burned
.float	jbm_knock_t, jbm_spray_t, jbm_tint_t, jbm_tinted;		// bounced; hairspray in the eyes
.float	jbm_dive_t, jbm_dive_next, jbm_chase_t, jbm_think_t;	// a rider's swoop and chase
.entity	jbm_thrower, jbm_victim;
.vector	jbm_from;
.entity	jbm_head, jbm_tor, jbm_vis;
.vector	jbm_spawn_org, jbm_center;

void() JBM_Precache;
void() JBM_Press;
void() JBM_Frame;
void() JBM_PlayerFrame;
void(entity p) JBM_ResetPlayer;
void(entity p) JBM_PlayerDie;
void(entity vm, float is_quad) JBM_ViewFrame;
void() JBM_Impulse;
void() JBM_MapSpawn;
float(entity p) JBM_HasBomb;
string(entity p) JBM_VModel;
