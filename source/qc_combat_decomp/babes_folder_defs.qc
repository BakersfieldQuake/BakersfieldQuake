#ifndef COMBATPLUS
#define COMBATPLUS
#endif
/*
================
WINDOWS 98 "BABES FOLDER" 3D PROPS - definitions (Combat+)

Map entity:
  misc_babes_folder : Spawnable 3D Windows 98 "BABES FOLDER" prop
    cnt = 1 (Classic 98, default), 2 (Voxel 98), 3 (Win98 Plus! Deluxe)
    frame 0 = closed, frame 1 = open (toggled by shooting or .use)

Cheat showcase impulse (sv_cheats 1):
  impulse 163 : Spawn all 3 Windows 98 "BABES FOLDER" models ahead of the player
================
*/

float	babes_folder_precached;
.float	bf_temp;
.float	bf_cooldown;

void() BabesFolder_Precache;
void() BabesFolder_Impulse;
void() misc_babes_folder;
