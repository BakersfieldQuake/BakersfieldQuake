#ifndef COMBATPLUS
#define COMBATPLUS
#endif
// written by mm_tools/johnbomb/build_jbm_view.py: the John Bomb held model, one card per set
// (progs/v_johnbomb_<set>.md3, skin = frame). JBVM_Load (s) fills the jbv_* globals for set s (1 A, 2 B, 3 C).
string	jbv_model;
float	jbv_loaded, jbv_tricks, jbv_raise_skin, jbv_raise_count, jbv_raise_fps, jbv_rest_skin, jbv_rest_count, jbv_rest_fps;
float	jbv_ign_skin, jbv_ign_count, jbv_ign_fps, jbv_ign_lit, jbv_hold_skin, jbv_hold_count, jbv_hold_fps;
float	jbv_throw_skin, jbv_throw_count, jbv_throw_fps, jbv_throw_rel;
float	jbv_t0_skin, jbv_t0_count, jbv_t0_fps, jbv_t0_pp, jbv_t0_back, jbv_t1_skin, jbv_t1_count, jbv_t1_fps, jbv_t1_pp, jbv_t1_back;
float	jbv_t2_skin, jbv_t2_count, jbv_t2_fps, jbv_t2_pp, jbv_t2_back;
float	jbc_skin, jbc_count, jbc_fps, jbc_pp, jbc_back;	// the trick playing (johnbomb.qc JBM_Trick)
void(float s) JBVM_Load =
{
	if (s == jbv_loaded)
		return;
	jbv_loaded = s;
	
	{
		jbv_model = "progs/v_johnbomb_c.md3";	// Full Take
		jbv_raise_skin = 0; jbv_raise_count = 16; jbv_raise_fps = 60;
		jbv_rest_skin = 16; jbv_rest_count = 31; jbv_rest_fps = 48;
		jbv_ign_skin = 117; jbv_ign_count = 104; jbv_ign_fps = 60; jbv_ign_lit = 85;
		jbv_hold_skin = 221; jbv_hold_count = 13; jbv_hold_fps = 48;
		jbv_throw_skin = 234; jbv_throw_count = 36; jbv_throw_fps = 60; jbv_throw_rel = 15;
		jbv_tricks = 2;
		jbv_t0_skin = 47; jbv_t0_count = 38; jbv_t0_fps = 48; jbv_t0_pp = 1; jbv_t0_back = 1.2;	// Side-Eye
		jbv_t1_skin = 85; jbv_t1_count = 32; jbv_t1_fps = 48; jbv_t1_pp = 1; jbv_t1_back = 1.25;	// Hype Face
		jbv_t2_skin = 85; jbv_t2_count = 32; jbv_t2_fps = 48; jbv_t2_pp = 1; jbv_t2_back = 1.25;	// Hype Face
	}
};
