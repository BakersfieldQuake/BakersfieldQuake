"""Will in Quake space, with the same mesh and poses as the Blender turntable.

Reference coordinates are right, down and toward the camera in a 288x432 image.
The source UV atlas is a text PPM from the supplied turntable. No video or
Blender dependency is needed by the release builder.
"""
from pathlib import Path
from math import pi, sin, cos, acos, atan2, hypot, exp
import numpy as np
from PIL import Image
import md3lib

verts, tex, weights, faces = [], [], [], []
skin = (376,220,132,104)
sleeve = (376,128,132,88)
cloth = (1,128,372,174)
denim = (1,305,164,186)
def vertex(p,mat,u,v,bone):
    if isinstance(mat,int):
        uv=(mat*20+10,503)
    else:
        x,y,w,h=mat
        uv=(x+.5+(w-1)*u,y+.5+(h-1)*min(1,max(0,v)))
    verts.append(tuple(p))
    tex.append(tuple(c/512 for c in uv))
    weights.append((bone,bone,0) if isinstance(bone,str) else bone)
    return len(verts)-1

def rings(rows,n,mat,bone,adjust=None,mirror=1):
    # Each contour specifies its height, center, half-width and sagittal radius.
    for j,(y,x,z,w,d) in enumerate(rows):
        ring=[]
        for i in range(n+1):
            a=(i/n-.5)*2*pi
            p=[x+w*sin(a)*mirror,y,z+d*cos(a)]
            if adjust:
                adjust(p,a,j)
            b=bone(y) if callable(bone) else bone
            ring.append(vertex(p,mat,i/n,(y-rows[0][0])/(rows[-1][0]-rows[0][0]),b))
        if j:
            for i in range(n):
                l,r=prev[i:i+2]
                q,t=ring[i:i+2]
                faces.extend([(l,r,q),(r,t,q)] if mirror==1 else [(l,q,r),(r,q,t)])
        if j==0 or j==len(rows)-1:
            for k in range(1,n-1):
                a,b=ring[k:k+2]
                faces.append((ring[0],a,b) if (j==0)==(mirror==1) else (ring[0],b,a))
        prev=ring

def patch(points,mat,bone):
    ids=[vertex(p,mat,u,v,bone) for p,(u,v) in zip(points,[(0,0),(1,0),(1,1),(0,1)])]
    faces.extend([(ids[0],ids[1],ids[2]),(ids[2],ids[3],ids[0])])

def ball(x,y,z,w,h,d,mat,bone,n=8):
    rings([(y+h*k,x,z,w*r,d*r) for k,r in [(-1,.28),(-.58,.86),(.18,1),(.78,.7),(1,.26)]],n,mat,bone)

def blend(a,b,t):
    return a,b,max(0,min(1,t))

def face(p,a,i):
    x,y,z=p
    if cos(a)>0:
        # Brow, orbital recesses, cheekbones, bridge, nose tip and muzzle.
        def g(cx,cy,w,h):
            return exp(-((abs(x)-cx)/w)**2-((y-cy)/h)**2)
        p[2]+=cos(a)*(2.3*g(8,37,7,3)-1.5*g(8,42,5,2.7)+2*g(11,49,6,5)
                    +4*g(0,45,3.4,7)+4.7*g(0,50,4.5,2.7)+2*g(0,59,10,5))
    if y<26:
        p[1]+=.37*sin(7*a+i*2)
        p[2]+=.44*sin(11*a+i)
rings([(y,0,z,w,d) for y,z,w,d in [
    (15,8,3,4),(17,8,11,13),(21,8,16,19),(26,8,19,22),(33,8,20,23),
    (37,8,20,23),(42,8,20,22),(46,9,20,22),(50,9,20,22),(53,10,20,21),
    (57,11,20,21),(61,12,19,20),(66,14,18,18),(71,18,15,15),
    (76,22,12,11),(79.8,23,7,7)]],26,(1,1,256,124),'head',face)
rings([(50,0,5,16,16),(63,0,6,21,19),(80,0,10,21,24),(92,0,11,15,25)],16,(332,330,128,75),'chest')

def torso(p,a,j):
    p[1]-=sin(a)**2*11*max(0,(p[1]-204)/31)
    p[2]+=sin(8*a+j*.9)*.8+cos(13*a)*.5
    if j<4 and cos(a)>.75:
        p[1]+=max(0,1-abs(a)*2.1)*[32,26,20,12][j]
        p[2]+=max(0,1-abs(a)*2.1)*[11,9,5,2][j]
rings([(y,0,z,w,d) for y,z,w,d in [
    (63,4,22,21),(72,3,34,26),(79,1,48,30),(90,1,55,34),
    (110,2,54,39),(139,4,51,44),(160,6,52,47),(181,6,51,48),
    (197,5,49,47),(208,5,52,48),(214,5,50,47),(225,5,53,49),(235,5,52,49)]],
    24,cloth,lambda y:blend('root','chest',(222-y)/75),torso)
# Open collar, undershirt and placket.
patch([(-10,89,37),(10,89,37),(0,102,40),(-1,102,40)],3,'chest')
for s in (-1,1):
    ball(19*s,47,6,3,7,4,(369,1,90,110),'head')
    patch([(s*18,62,16),(s*33,84,28),(s*22,82,34),(0,102,42)],2,'chest')
    patch([(s*18,62,16),(s*22,82,34),(0,102,42),(s*13,82,34)],2,'chest')
    patch([(s*18,62,16),(s*33,84,28),(s*27,74,-12),(s*19,58,-8)],2,'chest')
    patch([(s*19,58,-8),(s*27,74,-12),(0,76,-25),(0,57,-15)],2,'chest')
for y,z in [(108,41),(132,47),(155,53),(177,54),(199,53),(218,54)]:
    ball(0,y,z,1.45,1.55,.85,4,blend('root','chest',(222-y)/75),6)
rings([(212,0,2,45,36),(234,0,1,46,37),(247,0,0,39,29),(255,0,1,21,13)],14,(1,335,164,50),'root')

for s in (-1,1):
    b,e,h,l,k,f=[name+str(s) for name in ('arm','fore','hand','thigh','shin','foot')]
    def arm(y):
        return blend('chest',b,(y-79)/20)
    def cuff(p,a,j):
        p[1]-=sin(a)*6*min(1,j/3)
    rings([(79,42*s,0,8,14),(88,48*s,0,15,21),(103,53*s,0,18,23),
           (132,63*s,0,18,22),(141,66*s,0,18,22),(143,66*s,0,19,23),
           (148,67*s,0,18,22)],12,sleeve,arm,cuff,s)
    def elbow(y):
        return blend(b,e,(y-155)/11) if y<190 else blend(e,h,(y-199)/11)
    rings([(128,62*s,0,13,17),(146,66*s,0,12,16),(154,68*s,0,12,14),
           (160,69*s,1,12,14),(167,70*s,3,12,14),(177,70*s,7,11,13),
           (196,69*s,14,8,10),(207,68*s,18,7,9),(217,68*s,21,8,11),
           (225,68*s,22,7,11),(229,68*s,22,5,9)],10,skin,elbow,None,s)
    ball(69*s,160,1,11,11,12,skin,b,7)
    for j in range(4):
        z=14+j*5.25
        end=[237,241,243,241][j]
        rings([(222,69*s,z,3.2,3),(231,69*s,z,3,2.8),(end-3,68*s,z,2.65,2.47),
               (end,65*s,z+.6,1.8,2)],6,skin,h)
    rings([(213,65*s,26,4,5),(222,62*s,31,3.8,4),(231,60*s,32,3,3),(234,60*s,31,2,2)],7,skin,h)

    def knee(y):
        return blend('root',l,(y-215)/29) if y<268 else blend(l,k,(y-286)/35)
    def crease(p,a,j):
        p[1]+=sin(2*a+j)*1.8
        p[2]+=sin(5*a+j)*.85
    rings([(y,x*s,z,w,d) for y,x,z,w,d in [
        (215,23,0,22,32),(236,24,0,24,36),(254,25,0,24,33),(273,27,1,22,29),
        (288,28,2,20,26),(301,29,3,18,23),(310,30,3,18,21),(326,31,0,18,22),
        (349,33,-1,17,20),(360,34,0,18,20),(365,34,1,16,19),(370,35,0,19,22),
        (375,35,0,17,20),(383,35,0,18,22),(388,35,0,17,21)]],12,denim,knee,crease,s)
    def pocket(p,a,j):
        p[1]+=sin(a)*2
    for y1,y2,w,mat in [(253,296,6,(260,1,105,102)),(251,263,7,(260,1,105,29))]:
        rings([(y1,46*s,0,w,18),(y2-3,46*s,0,w+.3,18),(y2,46*s,0,w-1,16)],10,mat,l,pocket,s)
    def toe(p,a,j):
        p[0]+=s*p[2]*.23
        p[1]-=max(0,p[2]-39)*.18
    for rows,mat in [
        ([(372,0,12,15),(384,6,13,22),(389,13,14,30),(395,15,14,33),(400,15,14,33)],(168,305,160,83)),
        ([(398,15,14.6,33),(401,15,15,34)],7),
        ([(401,15,15,34),(405,15,14.6,33)],6)]:
        rings([(y,s*35,z,w,d) for y,z,w,d in rows],14,mat,f,toe,s)
    for i in range(3):
        z=26+4*i
        x=(35+.23*z)*s
        y=382+i*1.35
        patch([(x-7,y,z),(x+7,y,z),(x+7,y+1,z+2),(x-7,y+1,z+2)],5,f)



def T(p):
    m=np.eye(4)
    m[:3,3]=p
    return m

def R(axis,r):
    m=np.eye(4)
    i,j={'X':(1,2),'Y':(2,0),'Z':(0,1)}[axis]
    m[i,i]=m[j,j]=cos(r)
    m[i,j]=-sin(r)
    m[j,i]=sin(r)
    return m

def pivot(p,r): return T(p)@r@T(-np.array(p))
def ease(t): return .5-.5*cos(pi*max(0,min(1,t)))

def pose(action,t):
    phi=2*pi*t
    walk=action=='Walk'
    idle=action=='Idle'
    wave=action=='Wave'
    sway=sin(phi)
    rise=(-6.6-2.9*cos(2*phi)) if walk else 0
    root=T(((-3.4*sway if walk else 1.2*sway if idle else 0),rise,0))
    breathe=sin(phi) if idle or wave else 0
    chest=root@T((0,-1.2*breathe,0))@pivot((0,209,0),R('Y',.085*cos(phi)*walk)@R('X',-.012*breathe))
    transforms={'root':root,'chest':chest,'head':chest@pivot((0,70,6),R('Y',-.07*sway)@R('X',.024*breathe))}
    if action=='Still': transforms['head']=chest
    for s in (-1,1):
        b,e,h,l,k,f=[name+str(s) for name in ('arm','fore','hand','thigh','shin','foot')]
        raise_arm=ease(min(t,1-t)*3.55) if wave and s==-1 else 0
        flutter=raise_arm*sin(8*phi)
        swing=-cos(phi)*s*walk
        shoulder=(50*s,100,0)
        elbow=(69*s,160,1)
        wrist=(68*s,207,18)
        upper=R('Z',1.11*raise_arm-.024*s*breathe)@R('X',.32*swing+.19*raise_arm)
        # Bend in front of the elbow while raising the palm.
        lower=(R('Z',3.25*raise_arm+.22*flutter)@R('X',.32*swing+.10*walk+.25*raise_arm)
               @R('Y',-1.45*raise_arm)@R('X',-.34*raise_arm))
        transforms[b]=chest@pivot(shoulder,upper)
        transforms[e]=transforms[b]@pivot(elbow,upper.T@lower)
        transforms[h]=transforms[e]@pivot(wrist,R('X',.17*flutter)@R('Y',.3*raise_arm))
        # Two-link leg solve for a level planted foot, then a lifted return arc.
        u=(t+(.5 if s==1 else 0))%1
        dz=(40-160*u if u<.5 else -40*cos(2*pi*(u-.5))) if walk else 0
        lift=16*sin(2*pi*u)**2 if walk and u>.5 else 0
        hip=(24*s,228,0)
        dy=156-lift-rise
        angle=atan2(dz,dy)
        bend=acos(min(1,hypot(dy,dz)/156))
        thigh=angle+bend
        shin=angle-bend
        transforms[l]=root@pivot(hip,R('X',thigh))
        transforms[k]=transforms[l]@pivot((29*s,306,0),R('X',shin-thigh))
        transforms[f]=T((0,-lift,dz))@pivot((35*s,384,0),R('X',-.012*lift))
        # Keep the ankle centered over its foot during lateral weight transfer.
        transforms[k]=T((-root[0,3],0,0))@transforms[k]
    return transforms


def build_player(progs):
    progs.mkdir(parents=True,exist_ok=True)
    with Image.open(Path(__file__).parent/"ref/will_skin.ppm") as atlas:
        # Compensate for the mod's overbright lighting and gamma.
        Image.fromarray(np.rint(np.asarray(atlas)*.56).astype(np.uint8)).save(progs/"will_player.png")
    bones=list(pose("Idle",0))
    j,k,w=np.array([(bones.index(a),bones.index(b),t) for a,b,t in weights]).T
    j,k,w=j.astype(int),k.astype(int),w[:,None,None]
    local=np.column_stack((verts,np.ones(len(verts))))
    tri=np.asarray(faces)
    names,frames=[],[]
    # Frame offsets are shared with will_dozer.qc. 12 samples per second.
    for clip,count in [("Idle",36),("Walk",14),("Wave",30)]:
        for i in range(count):
            transforms=pose(clip,i/count)
            m=np.array([transforms[b][:3] for b in bones])
            p=np.einsum("ijk,ik->ij",m[j]*(1-w)+m[k]*w,local)
            # Both the pickup trigger and the on-foot attachment use the soles as origin.
            xyz=(p[:,[2,0,1]]*[1,1,-1]+[0,0,405])*(54/390)
            a,b,c=xyz[tri].transpose(1,0,2)
            norm=np.zeros_like(xyz)
            for ids in tri.T:
                np.add.at(norm,ids,np.cross(c-a,b-a))
            names.append(f"{clip}{i}")
            frames.append((xyz.tolist(),norm.tolist()))
    surface=dict(name="body",shader="progs/will_player",st=tex,tris=faces,frames=frames)
    md3lib.write(progs/"will_player.md3",dict(name="will_player",frame_names=names,surfaces=[surface]))
