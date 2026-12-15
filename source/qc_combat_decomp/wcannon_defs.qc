#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
THE WHEELMAN CANNON (fun gun 6, impulse 66, key G). Replaced the old impulse-18 Wheelman monster (2026-11-01).

Hold fire: the cannon charges for WC_CHARGE_TIME seconds (it fires by itself at full charge; let go earlier for a weaker shot).
It blasts a 1.5x HD naked Wheelman along your aim (fast driving/screaming/turbo-wheelie frames of progs/wheelman.spr32;
zero idle look, zero fire-wheels, no fire effects). Where he crashes he blows up with a normal rocket explosion (plus
flying wheels, bars, gibs and sparks), and immediately bursts out running around at crazy speed cycling through all 10
wild 360-degree Wheelman animations (progs/wheelman_dance.spr32).

Frames of progs/wheelman.spr32 (200 frames, 216x153 1.5x HD tight-cropped, type 2 SPR_VP_PARALLEL, scale 0.6945):
  0..63    (0..7) driving fast 8f (d*8 + k)      64..95   (0..7) screaming 4f (64 + d*4 + k)
  96..119  (0..7) above90 3f (centered)          120..143 (0..7) below90 3f
  144..175 (0..7) turbo wheelie 4f               176..199 (0..7) above45 3f (centered)
Frames of progs/wheelman_dance.spr32 (696 frames, 128x128 lean HD tight-cropped, type 2 SPR_VP_PARALLEL, scale 0.875):
  0..39    (0..7) sprint 5f       40..79   (0..7) stand & surf 5f       80..127 disco dance
  128..167 (0..7) comedy wheelie  168..215 spin_bar  216..263 weightlift  264..311 throw_rig
  312..367 (0..7) cowboy rodeo    368..399 death plank   400..423 above45 3f  424..447 above90 3f
  448..487 (0..7) welding mask visor peek-a-boo    488..527 factory welding w/ sparks
  528..575 (0..7) skateboard kickflip (6f)         576..615 360 backflip
  616..655 (0..7) tucked forward super cannonball  656..695 ninja bo-staff flying kick
  (d = 0..7: 0 = seen from the front, 4 = seen from behind)

Hooks: funguns.qc (tables, FunGun_Attack, FunGun_ViewFrame), bm_reload.qc (BM_FG6 magazine). Damage is dealt in the shooter's
name with fg_inflicting = FG_WCANNON, so frags and the obituary just work (wcannon.qc).
================
*/

float	WC_CHARGE_TIME	= 1.0;		// snappy hold time for a full charge
float	WC_MIN_CHARGE	= 0.12;		// let go before this and the shot is a fizzle (no Wheelman, no ammo spent)
float	WC_SPEED_MIN	= 600;		// units a second at the lowest charge (a rocket is 1000; was 1300 before the 2026-11-01 review)
float	WC_SPEED_MAX	= 1200;		// at full charge (was 2700)
float	WC_LIFE			= 6;		// a Wheelman that has not crashed by then blows up where he is
float	WC_HEALTH		= 80;		// he can be shot (he is a driving projectile, not a rocket): shot down, he blows up where he is
float	WC_STEPUP		= 32;		// he drives over curbs and downtown steps this high
float	WC_COOLDOWN		= 0.65;		// snappy post-shot cooldown before reload/next charge
float	WC_DMG_DIRECT	= 100;		// extra damage to whoever he rams (+40/tier: T0=360 dir/260 spl, T3=750 dir/530 spl)
float	WC_DMG_BASE		= 260;		// radius damage of a quick tap (playtest: the Woo Cannon must hit extremely hard)
float	WC_DMG_STEP		= 90;		// more per tier (tier 3 = 530 splash, reaching about 570 units)
float	WC_DOWN			= 0.7;		// aim this steeply down (the sine of the pitch) near the floor and he crashes at once under you: a rocket jump
float	WC_DANCE_LIFE	= 6.5;		// seconds Larry tears around playing crazy animations & shouting lines after exploding (progs/wheelman_dance.spr32)
float	WC_DANCE_SPEED	= 215;		// comedic slower chase speed (was 540) so he clearly runs at people
float	WC_SCALE		= 0.6945;	// 1.5x HD 216x153 progs/wheelman.spr32 projectile scale (1.0417 / 1.5)

float	WC_LINE_VOL		= 0.55;		// Larry's explosion clips and shouted lines
float	WC_SCREAM_VOL	= 0.5;		// his scream in flight
float	WC_REMIX_VOL	= 0.8;		// the beat remix after the blast (ATTN_NONE: by then he has sprinted well away)
float	WC_SCREAM_GAP	= 3;		// seconds from one scream to the next (the clip is 1.4)
.float	wc_charging;	// player: when this charge began (0 = not charging)
.float	wc_msg;			// player: when the charge bar was last printed
.float	wc_cool;		// player: next charge may start at this time

.float	wc_air;			// shot: no floor under him (he screams)
.float	wc_speed;		// shot / survivor: his driving or sprinting speed
.float	wc_t;			// shot / survivor: when his physics last ran
.float	wc_anim;		// shot: 0..3; survivor: 0..7 (the 8 crazy post-crash animations)
.float	wc_dbg;			// shot: next position log line (cvar wc_debug)
.float	wc_anim_t;		// shot / survivor: when the animation is picked again
.vector	wc_dir;			// shot / survivor: the way he is heading (horizontal, unit)
.float	wc_tier;		// shot: 0..3 charge tier
.float	wc_t0;			// survivor: when the current crazy animation started
.float	wc_snd;			// shot / debris / survivor: when the next sound may play
.float	wc_until;		// debris / survivor: lifetime end
.float	wc_remix;		// survivor: which beat remix he still has to play (1 trap, 2 yodel, 0 none)

void() WC_Precache;
void() WC_PrecacheSprites;
void() WC_Press;
void() WC_Frame;
