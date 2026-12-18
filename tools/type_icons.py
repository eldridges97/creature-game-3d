# Type symbols: white glyph on a round badge in the type's colour
# (drawn 4x and scaled down). Output assets/types/<type>.png, 64 px.
import math, os
from PIL import Image, ImageDraw
S = 256
COL = {"NORMAL": (158,153,128), "FIRE": (230,107,51), "WATER": (77,133,230), "GRASS": (102,179,77),
	"ELECTRIC": (230,191,38), "ICE": (115,199,209), "FIGHTING": (184,61,51), "POISON": (153,77,158),
	"GROUND": (199,166,89), "FLYING": (153,140,230), "PSYCHIC": (235,89,128), "BUG": (153,173,38),
	"ROCK": (173,153,77), "GHOST": (107,89,153), "DRAGON": (107,64,230), "DARK": (97,77,66),
	"STEEL": (158,163,184), "FAIRY": (224,140,184)}
W = (255, 255, 255, 255)
def P(pts): return [(x * S, y * S) for x, y in pts]
def star(cx, cy, r1, r2, n, rot=-math.pi/2):
	return [(cx + (r1 if i % 2 == 0 else r2) * math.cos(rot + i * math.pi / n), cy + (r1 if i % 2 == 0 else r2) * math.sin(rot + i * math.pi / n)) for i in range(2 * n)]
def glyph(d, t):
	if t == "NORMAL":
		d.ellipse(P([(.3,.3),(.7,.7)]), outline=W, width=int(S*.07))
	elif t == "FIRE":
		d.polygon(P([(.5,.18),(.66,.42),(.7,.6),(.62,.76),(.5,.82),(.38,.76),(.3,.6),(.36,.44),(.44,.52)]), fill=W)
	elif t == "WATER":
		d.polygon(P([(.5,.18),(.64,.44),(.36,.44)]), fill=W); d.ellipse(P([(.33,.4),(.67,.76)]), fill=W)
	elif t == "GRASS":
		d.polygon(P([(.26,.74),(.3,.46),(.5,.28),(.76,.24),(.72,.5),(.54,.7)]), fill=W)
		d.line(P([(.26,.76),(.6,.4)]), fill=COL[t] + (255,), width=int(S*.04))
	elif t == "ELECTRIC":
		d.polygon(P([(.56,.16),(.3,.54),(.48,.54),(.42,.84),(.7,.44),(.52,.44),(.6,.16)]), fill=W)
	elif t == "ICE":
		for a in range(3):
			ang = a * math.pi / 3
			dx, dy = .3 * math.cos(ang), .3 * math.sin(ang)
			d.line(P([(.5-dx,.5-dy),(.5+dx,.5+dy)]), fill=W, width=int(S*.07))
		d.ellipse(P([(.44,.44),(.56,.56)]), fill=W)
	elif t == "FIGHTING":
		d.rounded_rectangle(P([(.3,.36),(.7,.74)]), radius=int(S*.08), fill=W)
		for k in range(3): d.line(P([(.4+k*.1,.38),(.4+k*.1,.5)]), fill=COL[t]+(255,), width=int(S*.025))
		d.rounded_rectangle(P([(.3,.3),(.7,.44)]), radius=int(S*.06), fill=W)
	elif t == "POISON":
		d.ellipse(P([(.3,.22),(.7,.58)]), fill=W)
		d.ellipse(P([(.22,.6),(.38,.76)]), fill=W); d.ellipse(P([(.5,.64),(.62,.76)]), fill=W)
		d.ellipse(P([(.66,.68),(.76,.78)]), fill=W)
	elif t == "GROUND":
		d.polygon(P([(.18,.72),(.42,.32),(.56,.54),(.64,.44),(.82,.72)]), fill=W)
	elif t == "FLYING":
		d.polygon(P([(.2,.62),(.34,.34),(.5,.46),(.84,.26),(.66,.6),(.46,.7)]), fill=W)
	elif t == "PSYCHIC":
		d.ellipse(P([(.2,.36),(.8,.64)]), fill=W); d.ellipse(P([(.4,.4),(.6,.6)]), fill=COL[t]+(255,))
		d.ellipse(P([(.46,.46),(.54,.54)]), fill=W)
	elif t == "BUG":
		d.ellipse(P([(.34,.34),(.66,.8)]), fill=W); d.ellipse(P([(.4,.2),(.6,.38)]), fill=W)
		for y in (.46,.58,.7):
			d.line(P([(.24,y-.04),(.76,y+.0)]), fill=W, width=int(S*.035)); d.line(P([(.76,y-.04),(.24,y)]), fill=W, width=int(S*.035))
	elif t == "ROCK":
		d.polygon(P([(.3,.36),(.5,.22),(.72,.34),(.78,.6),(.6,.78),(.34,.74),(.22,.54)]), fill=W)
		d.line(P([(.5,.24),(.46,.5),(.74,.58)]), fill=COL[t]+(255,), width=int(S*.03))
	elif t == "GHOST":
		d.ellipse(P([(.3,.2),(.7,.6)]), fill=W); d.rectangle(P([(.3,.4),(.7,.7)]), fill=W)
		d.polygon(P([(.3,.7),(.37,.8),(.43,.7),(.5,.8),(.57,.7),(.63,.8),(.7,.7)]), fill=W)
		d.ellipse(P([(.38,.36),(.46,.46)]), fill=COL[t]+(255,)); d.ellipse(P([(.54,.36),(.62,.46)]), fill=COL[t]+(255,))
	elif t == "DRAGON":
		d.polygon(P([(.22,.7),(.4,.22),(.5,.44),(.6,.22),(.78,.7),(.5,.56)]), fill=W)
	elif t == "DARK":
		d.ellipse(P([(.24,.24),(.72,.72)]), fill=W); d.ellipse(P([(.38,.18),(.82,.62)]), fill=COL[t]+(255,))
	elif t == "STEEL":
		d.polygon(star(.5*S,.5*S,.3*S,.24*S,8), fill=W); d.ellipse(P([(.38,.38),(.62,.62)]), fill=COL[t]+(255,))
	elif t == "FAIRY":
		d.polygon(star(.5*S,.5*S,.32*S,.12*S,4, rot=-math.pi/2), fill=W)
		d.polygon(star(.5*S,.5*S,.2*S,.08*S,4, rot=-math.pi/4), fill=W)
os.makedirs('assets/types', exist_ok=True)
for t, c in COL.items():
	im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
	d = ImageDraw.Draw(im)
	d.ellipse((4, 4, S - 4, S - 4), fill=c + (255,))
	d.ellipse((4, 4, S - 4, S - 4), outline=tuple(min(255, v + 60) for v in c) + (255,), width=10)
	glyph(d, t)
	im.resize((64, 64), Image.LANCZOS).save('assets/types/%s.png' % t.lower())
print('ok')
