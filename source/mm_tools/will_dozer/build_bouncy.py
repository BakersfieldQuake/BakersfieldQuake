"""Monster tires and red horseshoe on the blade."""
import math
from PIL import Image
from mmw_geometry import MeshPart, rot_y, vadd

# Swatches, sampled away from boundaries to tolerate mip filtering.
PALETTE = [(18, 20, 24), (40, 44, 50), (170, 85, 8), (193, 129, 49),
           (169, 12, 10), (142, 137, 124), (4, 4, 6), (83, 87, 97)]


def paint(progs):
    image = Image.new("RGB", (256, 32))
    for i, color in enumerate(PALETTE):
        image.paste(color, (32*i, 0, 32*i+32, 32))
    image.save(progs / "wd_bounce.png")


def uv(i):
    return ((i+.4)/8, .4, (i+.6)/8, .6)


def wheel():
    # Local axis +Y faces out of the vehicle.
    part = MeshPart("balloon")
    def lathe(color, profile, segs=16):
        part.add_lathe((0, 0, 0), (0, 1, 0), profile, segs=segs, uv_rect=uv(color))
    lathe(0, [(-17, 0), (-17, 21), (-13, 30), (-8, 34), (8, 34),
              (13, 30), (17, 23), (17, 16), (13, 15), (13, 0)])
    lathe(1, [(16.5, 20), (17.8, 21), (17.8, 22), (16.5, 23)])
    lathe(2, [(14, 16), (18, 16), (19, 14), (17, 11), (17, 0)])
    lathe(3, [(16, 8), (21, 7), (22, 5), (22, 0)], 10)
    for i in range(5):
        angle = math.tau*i/5
        part.add_tube([(11*math.cos(angle), y, 11*math.sin(angle)) for y in (17,20)],
                      [1.8,1.5], segs=5, uv_rect=uv(7))
    # Staggered chevrons wrap over the rounded shoulders.
    for i in range(12):
        for side in (-1, 1):
            def point(a, y, r):
                return rot_y((r, y*side, 0), i*30+a)
            a,b,c,d = point(-5,0,37),point(6,0,37),point(11,13,33),point(0,13,33)
            e,f,g,h = point(-5,0,33),point(6,0,33),point(11,13,28),point(0,13,28)
            for quad in [(a,b,c,d),(a,d,h,e),(b,f,g,c),(c,g,h,d)]:
                part.add_quad(*quad, *((uv(1)[:2],)*4))
    return part


TIRE = wheel()


def accessories(fi, t, pitch, dx, dz):
    part = MeshPart("bounce")
    # Keep tread contact at ground level while the two axles compress out of phase.
    phase = math.tau*t
    travel = 8 <= fi < 20
    pulling = 20 <= fi < 30
    kick = math.sin(math.pi*t) if 30 <= fi < 36 else 0
    for axle in (-1, 1):
        pulse = math.sin(phase*2 + axle*.95)
        squash = 1 + pulse*(.135 if travel else .105 if pulling else .035) + axle*.13*kick
        if fi >= 36:
            squash = .65
        spin = -360*t if travel else 7*pulse if pulling else 0
        for side in (-1, 1):
            base = len(part.verts)
            part.append_part(TIRE, ry=spin*side, rz=180 if side < 0 else 0)
            for i in range(base, len(part.verts)):
                x,y,z = part.verts[i]
                part.verts[i] = (axle*42-7+x, side*51+y*(2-squash), (z+37)*squash)
    magnet = MeshPart("poles")
    # Broad red U across the blade with contrasting steel tips.
    magnet.add_chamfer_box(99,114,-39,39,13,29,ch=3,uv_rect=uv(4))
    for s in (-1, 1):
        y = 30*s
        magnet.add_chamfer_box(100,116,y-10,y+10,18,49,ch=2,uv_rect=uv(4))
        magnet.add_chamfer_box(100,118,y-10,y+10,48,65,ch=2,uv_rect=uv(5))
    part.append_part(magnet, offset=(dx,0,dz), ry=pitch*.4)
    return part
