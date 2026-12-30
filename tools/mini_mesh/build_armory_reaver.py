"""Armory reaver with a studded brow band, painted harness and paired axes."""
from kit import *
from build_trial_reaver import build, limb, axe

f=build(True)
f.paints.update(skin=("Skin","#a7a441"),shade=("Skin","#807c31"),hair=("Hair","#aa341f"),
                light=("Hair","#e55328"),iris=("Cloth","#875220"),fur=("Cloth","#d3a373"),
                under=("Cloth","#946745"),wood=("Cloth","#905135"))
for s in [-1,1]:
    strap(f,"hide",(-s*.13,.463),(s*.141,.642),"chest",.024,.011,5,True)
    f.stud("stud","edge",f.surface_points([(s*.131,.343)],"tasset",.001)[0],(s*.5,0,1),.021,.016,n=4)
f.stud("crossing","edge",(0,.552,-.164),(0,0,-1),.021,.015,n=5)
strap(f,"rust",(-.159,.561),(.148,.642),"chest",.034,.015,7)
strap(f,"pants",(-.062,.46),(-.062,.629),"chest",.021,.027,5)
buckle(f,"gold","pants",(-.064,.442,.136),(.036,.027))
buckle(f,"gold","hide",(.102,.624,.124),(.036,.025),(.85,.2,-.48),(-.22,1,-.23))
f.stud("badge","edge",(.021,.61,.166),(0,.3,1),.025,.018,n=4)
f.emblem("paint","bone",[(0,.578),(.043,.578),(.093,.53),(.065,.53),(.105,.479),(.021,.533),(.046,.533)],"chest",.009)
f.plate("patch","bone",[(-.04,-.018),(.04,-.018),(.04,.018),(-.04,.018)],(0,.252,.172),(1,0,0),(0,1,-.14),.005)
f.plate("slot","pants",[(-.025,-.006),(.025,-.006),(.025,.006),(-.025,.006)],(0,.252,.176),(1,0,0),(0,1,-.14),.003)
pauldron(f,"rust","iron",-1,(.214,.62,0),1.24,0,axis=(.5,-.86,0))
for z in [-.052,.045]:
    f.stud("spike","edge",(-.275,.669,z),(-.77,1,z*5),.033,.1,n=5)
star(f,"bone","bone",(-.245,.618,.12),(.1,.36,1),2,.042,.032,.009)
hand=(.274,.396,.241)
axis=(-.052,1,.32)
limb(f,1,(.302,.445,.04),hand,axis,True)
axe(f,hand,axis,True)
limb(f,-1,(-.305,.458,-.04),(-.272,.383,.134),(.04,1,-.14),True)
with f.at((-.272,.383,.134),aimed((.04,1,-.14),(1,0,1))):
    pole(f,"wood","iron",-.238,.097,.022)
    blade(f,"iron",[(-.008,-.096),(-.134,-.066),(-.177,-.201),(-.101,-.306),(0,-.212)],.026,edge="edge",keep=.76)
    f.plate("cheek","rust",[(-.004,-.09),(-.113,-.075),(-.144,-.19),(-.09,-.246),(0,-.205)],(0,0,.015),(1,0,0),(0,1,0),.013)

    for x,y in [(-.033,-.121),(-.094,-.143)]:
        f.stud("rivet","edge",(x,y,.028),(0,0,1),.015,.012,n=5)
f.run()
