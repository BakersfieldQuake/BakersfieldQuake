// Parkour Mode constants, fields, and prototypes (parkour.qc)

float PK_IMPULSE = 110;

// Active trick IDs (matching the 18 parkour animations in progs/player_id1.mdl)
float PK_TRICK_COUCH_FLOP   = 1;
float PK_TRICK_SOMERSAULT   = 2;
float PK_TRICK_CAR_THUMBSUP = 3;
float PK_TRICK_LEAPFROG     = 4;
float PK_TRICK_GAINER_360   = 5;
float PK_TRICK_BOX_CRASH    = 6;
float PK_TRICK_SPEED_PLANK  = 7;
float PK_TRICK_JAZZ_STICK   = 8;
float PK_TRICK_PIGGYBACK    = 9;
float PK_TRICK_CARTWHEEL    = 10;
float PK_TRICK_BREAKDANCE   = 11;
float PK_TRICK_DESK_SCRAMBLE = 12;
float PK_TRICK_MOONWALK     = 13;
float PK_TRICK_BANANA_SLIP  = 14;

// Player state fields
.float pk_on;
.float pk_was_chase;
.float pk_combo;
.float pk_combo_t;
.float pk_trick;
.float pk_trick_t;
.float pk_trick_start_f;
.float pk_trick_end_f;
.vector pk_trick_dir;
.float pk_trick_seq;
.float pk_air_jumped;
.float pk_wall;          // 0 = ground/air, 1 = wall-crawling, 2 = ceiling-crawling
.vector pk_wall_n;       // outward surface normal
.float pk_wall_style;    // 0 = casual upright power-walk, 1 = frantic spider crawl
.float pk_detach_until;
.float pk_vault_cd;
.float pk_last_b0;
.float pk_last_b2;
.float pk_last_b4;
.float pk_last_crouch;
.float pk_sound_t;
.float pk_peak_fall_z;
.float pk_was_onground;
.entity pk_vis;
.vector pk_vis_angles;
.entity pk_cam;

// CSQC HUD stat fields (BM_Stats slots 161..164)
.float pk_st_on;
.float pk_st_combo;
.float pk_st_speed;
.float pk_st_trick;

void() Parkour_Precache;
void() Parkour_Impulse;
void(entity p) Parkour_Reset;
float() Parkour_WeaponFrame;
void() Parkour_Jump;
void() Parkour_PreThink;
void() Parkour_PostThink;
