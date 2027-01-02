extends Node
## Every tuning number in one place, each with a short note, like the
## prototype's named settings objects. Values match the 2D prototype unless
## a note says otherwise. Change a number here and the whole game follows.

const STATS := ["swim", "fly", "run", "power", "stamina"]
const VISITORS_MOST := 24                 # friends' dinos kept, at most (visitors.gd)
const NEEDS := ["affection", "rest", "fullness"]
const STAT_MAX := 4000
const OPPONENT_BEST := 1700   # no rival's best skill is higher than this, anywhere, so a well-trained dino beats the game
const NEED_MAX := 100.0

# ---- Needs ----
const DRAIN := {
	"FULLNESS_PER_MIN": 1.5,   # a full belly empties in about an hour
	"REST_PER_MIN": 1.2,       # fully rested → sleepy in about an hour
	"AFFECTION_PER_MIN": 0.6,  # missing you, slowly
	"ASLEEP_HUNGER": 0.5,      # napping dinos get hungry at half speed
	"AWAY_SPEED": 0.25,        # while the game is closed needs drain at a quarter speed...
	"AWAY_FLOOR": 10.0,        # ...and never below this
	"AWAY_LOVE": 12.0,         # they miss you only a little: the most Love lost each time you're away (four pets' worth)...
	"AWAY_LOVE_FLOOR": 50.0,   # ...and it never takes them below this
}
const SLEEPY_AT := 20.0              # at or below this Rest, a dino dozes off
const NAP_REST_PER_SEC := 6.6        # Rest a napping dino gets back each second (2 per 0.3 s)
const WAKE_PENALTY_MAX := 6.0        # Affection lost waking a dino with ~0 Rest (min 1)
const FULL_THRESHOLD := 90.0         # at or above this, a dino turns food down
const PLAY_MIN_FULLNESS := 10.0      # too hungry to play / paddle / fly below this

# ---- Stat levels ----
const LEVELING := {
	"SECTIONS": 8,    # exp sections to fill for one level up
	"MAX_LEVEL": 99,  # a stat stops leveling up here (the meter turns gold)
	# Points per level up, [lowest, highest], for each grade. In one life (level
	# 99) an E ends up near 1780 (just past the best rivals: OPPONENT_BEST) and an
	# S near 3600; only an S reborn a couple of times (keeping LIFE.REBORN_STATS)
	# gets to STAT_MAX.
	"GAIN": {"E": [17, 19], "D": [20, 23], "C": [24, 26], "B": [28, 30], "A": [31, 34], "S": [35, 38]},
	# how likely each grade is when a dino hatches (out of 100)
	"ODDS": {"E": 20, "D": 30, "C": 27, "B": 14, "A": 7, "S": 2},
}
const GRADE_COLORS := {
	"S": Color("#e040b0"), "A": Color("#e2463f"), "B": Color("#f08a24"),
	"C": Color("#e8be1c"), "D": Color("#3fae4a"), "E": Color("#3a7fe0"),
}

# ---- How a dino moves, by how good it is (gait.gd) ----
# Four styles for each skill, reached at AT, blending from one to the next.
# (Angles in radians, + pitch = nose down; lengths in m; speed: × how fast it gets about in the garden.)
const GAITS := {
	"AT": [0, 120, 600, 1500],
	"run": {
		"NAMES": ["toddles", "jogs", "runs", "gallops like the wind"],
		"speed": [0.85, 1.05, 1.3, 1.65],
		"amp": [0.32, 0.6, 0.95, 1.0],       # how far the legs swing
		"cadence": [1.25, 1.0, 1.0, 1.0],     # how quick its steps are
		"bob": [0.6, 1.0, 1.8, 1.5],
		"waddle": [0.17, 0.04, 0.0, 0.0],     # rocking side to side
		"pitch": [-0.07, 0.0, 0.13, 0.17],
		"gallop": [0.0, 0.0, 0.2, 1.0],      # front legs together, then the back ones
		"tail": [0.25, 0.12, 0.08, 0.04],     # its tail's sway: a toddler's swings about, a galloper's streams out behind
		"sweep": [0.0, 0.0, 0.2, 0.7],        # wings pressed back
	},
	"swim": {
		"NAMES": ["dog-paddles", "paddles", "swims a smooth crawl", "swims like a dolphin"],
		"speed": [0.8, 1.05, 1.45, 1.95],
		"pitch": [-0.5, -0.22, -0.03, 0.0],   # nose held up out of the water
		"sink": [0.10, 0.04, 0.0, 0.0],
		"rate": [13.0, 8.0, 5.5, 5.0],        # strokes: how quick…
		"stroke": [0.4, 0.55, 0.95, 0.12],    # …and how long
		"roll": [0.05, 0.06, 0.24, 0.04],     # rolling into each stroke
		"wave": [0.0, 0.0, 0.03, 0.26],       # up and under…
		"dive": [0.0, 0.0, 0.04, 0.42],       # …nose first
		"trail": [0.0, 0.0, 0.25, 0.95],      # legs streaming out behind
		"tail": [0.1, 0.2, 0.3, 0.55],
	},
	"fly": {
		"NAMES": ["flutters", "flaps along", "flies strongly", "soars"],
		"speed": [0.8, 1.0, 1.35, 1.8],
		"pitch": [-0.42, -0.14, 0.07, 0.13],
		"rate": [31.0, 23.0, 15.0, 9.0],      # wingbeats: how quick…
		"flap": [0.75, 0.9, 1.0, 1.0],        # …and how big
		"glide": [0.0, 0.0, 0.35, 0.9],       # holding its wings out between beats
		"wobble": [0.17, 0.09, 0.05, 0.12],   # up and down
		"roll": [0.15, 0.06, 0.05, 0.24],     # a flutterer wobbles; a soarer banks
		"sway": [5.5, 3.0, 1.6, 1.1],         # how quickly it does those two
		"dangle": [1.0, 0.55, 0.0, 0.0],      # legs hanging and kicking
		"height": [0.0, 1.0, 1.7, 2.4],       # practising in the garden: how high it gets (0: flutter-hops)
	},
	"SPREAD": {"flyno": -0.72},   # the angle that holds a kind's wings out wide (a flyno's stand up tall at rest); others: SPREAD_REST
	"SPREAD_REST": 0.2,
	"HURRY": 1.7,        # going at least this fast (m/s) it moves as well as it can; slower is just a stroll (style STROLL at most)
	"STROLL": 0.9,
	"SHOW_OFF": 0.17,    # chance, per style, that a wander is a run, just because it can
}

# ---- The lawn ----
# Painted patches of lighter and darker grass with blades standing along
# their far edges, from the owner's grass sketch (scripts/lawn.gd). ★: run
# tools/bake_lawn.gd after changing it.
const LAWN := {
	"GARDENS": ["orchard", "hero", "neon"],        # ★ the grassy gardens
	# A garden whose grass isn't green: its own color (KEY, as in make_models.py THEMES) and what its patches do to it.
	"LOOKS": {"neon": {"KEY": Vector3(0.31, 0.27, 0.58), "LIGHT": Vector3(1.20, 1.14, 1.12), "DARK": Vector3(0.78, 0.78, 0.86), "DEEP": Vector3(0.62, 0.62, 0.76), "TIPS": 0.12, "TIP_GLOW": Color(0.35, 0.80, 1.0, 0.55)}},
	"SIZE": 48.0,                          # ★ m across before the patches repeat
	"LEVELS": Vector3(0.55, 0.56, 0.63),   # ★ dark, light, deep: higher = smaller and fewer patches
	"DARK": Vector3(0.80, 0.88, 0.86),     # each patch's color, times the lawn's own…
	"LIGHT": Vector3(1.12, 1.06, 0.92),
	"DEEP": Vector3(0.66, 0.78, 0.80),
	"SOFT": Vector2(0.22, 0.34),           # how gently patches blend into each other: at the far edge, toward the front (0.01: crisp)
	"STROKES": 0.3,                        # m: blade-shaped nicks painted in the patches' far edges
	"EVERY": 0.42,                         # ★ m between clumps along an edge: higher = fewer blades
	"EDGE": 0.36,                          # ★ m: how deep the strip of blades along an edge is
	"STRAY": 0.008,                        # ★ chance of a clump anywhere else
	"BLADES": 6,                           # ★ in a clump
	"TALL": [0.20, 0.42],                  # ★ m, shortest and tallest
	"TIPS": 0.07,                          # how much paler the tips are
	"SWAY": 0.05,                          # m they sway at the tips
	"CLEAR": 0.9,                          # no blades this close to a decoration (× its radius)
}

# ---- How wings turn (Gait.wing) ----
const WING_TURN := {
	"TOP": {"flyno": 0.24}, "TOP_REST": 0.42,   # an upstroke never gets past this (rad): about upright, clear of the head and of each other
	"DOWN": 1.25,                       # a downstroke goes this much further, so a beat is still a big one
	"SWEPT": Vector3(0.37, 0.5, 0.85),  # pressed back: how much of it turns them in toward the tail, tips them back, and lowers them so they don't cross
}

# ---- Wings grow with Fly ----
const WING_STAGES := [["nub", 0], ["small", 25], ["medium", 45], ["big", 70]]
const WINGS := {
	"FULL_AT": 150,              # Fly where wings reach full size
	# Between stages a wing grows smoothly into the next one, another round
	# swoop budding out of it (the "grow" shape in each wing). The last keeps
	# getting bigger, up to:
	"BIGGEST": 1.15,             # × its drawn size, at FULL_AT
	"FIXED_GROWTH": [1.15, 1.35, 300],  # fixed wings (Flyno, shown extra big) grow 115% → 135% by Fly 300
}

# ---- Care actions ----
const PLAY := {"RUN": 1, "STAMINA": 1, "AFFECTION": 5, "REST": 5, "FULLNESS": 8}
const POND := {
	# (Where each garden's pond is comes from its map: GardenMap.pond_center / pond_radius.)
	"WATER_DROP": 0.32,             # how far the water's surface sits below the grass (make_models.py's water_y)
	"LAPS": 3,                      # little laps per paddle (in the sea, back and forth)
	"EXP_EVERY": 3.0,               # seconds in the water per Swim exp section, like the workouts (TOYS)...
	"STAMINA_EVERY": 6.0,           # ...and per Stamina one (swimming is hard work)
	"SWIM_EXP": 2,                  # a paddle you ask for is worth at least this much Swim, however quick...
	"STAMINA_EXP": 1,               # ...and this much Stamina
	"REST": 5, "FULLNESS": 5, "AFFECTION": 2,  # what a paddle costs / gives
	"DIP_LAPS": 2, "DIP_SWIM_EXP": 1,   # a dip on its own (EXERCISE): laps, and at least this much Swim
	"LAP": 3.1,                     # how far a lap goes round the pond (m): all the same way round, so they don't bump
	"APART": 1.9,                   # dinos who are floating pick spots this far from each other
}
# Floating about in the water, just because it's nice: no exp at all, and it costs
# nothing. A little rest and a happier dino is all that comes of it.
const FLOAT := {
	"CHANCE": 0.02,                 # chance per idle moment (more for a tired or shy dino, less for a brave one)...
	"JOIN": 0.06,                   # ...if a friend's floating already
	"STAY": 0.25,                   # how often a dino has a float after its swim
	"SECONDS": [25.0, 50.0],        # how long
	"REST": 0.3, "AFFECTION": 3,    # Rest a second (a nap gives 6.6); Love, once
	"FRIEND": 3.4, "FRIENDSHIP": 0.08,   # floating within this many m of each other: friendlier, this much a second
	"ON_BACK": 0.5,                 # how often it's on its back, toes up (playful dinos more; never in a swim ring)
	"TIP": 1.92, "TIPS": {"swim_dino": 2.2, "flyno": 2.15}, "HIGH": 0.12,      # on its back: how far it tips (rad), and how high its tummy floats (of its size)
	"BOB": 0.035, "ROCK": 0.05, "DRIFT": 0.16,   # up and down (m), side to side (rad), m a second
}
# What dinos do to keep fit when nobody asks: a dip, a run round the lawn, flapping about or bonking a tree. Each
# is about as likely as the others and worth about as much, so a dino left to itself grows evenly (once a dip was the only
# one always on offer, and nine tenths of what they learned by themselves was Swim). They cost nothing.
const EXERCISE := {
	"CHANCE": 0.05,                 # chance per idle moment (playful and brave dinos more)
	"OFTEN": {"swim": 1.0, "run": 0.5, "fly": 1.2, "power": 1.6},   # (tag is running too; and there isn't always a tree near)
	"OWN": {"swim_dino": "swim", "run_dino": "run", "flyno": "fly", "triceratops": "power"},
	"LIKES": 0.3,                   # its own kind's is this much likelier…
	"LEANS": 0.5,                   # …and what it leans toward (a second evolution), up to this much: your training still decides
	"AGAIN": 0.3,                   # what it did last time is this much as likely: a bit of everything
	"SECONDS": [12.0, 18.0],        # a run, or a while in the air
	"EXP_EVERY": 3.0, "STAMINA_EVERY": 6.0,   # seconds per exp section, like the workouts (TOYS) and swimming
	"BONKS": 5, "TREE": 20.0,       # bonks against a tree (one section each), and how far off it can be (m)
}
const FLY_PRACTICE := {"FLY": 2, "STAMINA": 1, "REST": 6, "FULLNESS": 6, "AFFECTION": 2}
const BASH := {"POWER_EXP": 2, "UNRIPE_POWER_EXP": 1}

# ---- Touch ----
# ---- Screens: phones, tablets, computers (the Screen autoload) ----
const SCREEN := {
	"BASE": Vector2(1280, 720),   # the layout's design size: bigger windows show it scaled up to fit
	"MIN_SCALE": 0.75,            # but never smaller than this x the browser's own text size (readable on phones); past that, screens rearrange to fit
	"MAX_SCALE": 3.0,
	"SOFTER": [1.0, 0.85, 0.72, 0.6],   # phones: how sharp the 3D is drawn, a step softer while a place runs slower than SMOOTH_FPS…
	"SMOOTH_FPS": 50.0, "SOFTEST": 1.5,   # …but never under this many pixels per browser pixel
	"MARGIN": 12.0,               # room between things and the screen's edge
	"FOV_ASPECT": 16.0 / 9.0,     # cameras show what they were made for at this shape or wider...
	"FOV_KEEP_WIDTH": 0.5,        # ...on narrower screens they widen to keep this share of the side-to-side view (0 none, 1 all)
	"PINCH_TILT": 0.25,           # degrees of tilt per pixel two fingers move up or down together
	# Laying out the garden screen (in interface units: 1280 x 720 on a computer)
	"TRAY_SIDE_W": 480.0, "TRAY_SHARE": 0.7,   # with a dino zoomed in on: this wide at the side, or at most this share of the height
	"TRAY_W": 660.0,              # trays at most this wide
	"CARD_SIDE_ROOM": 420.0,      # the dino card sits beside the dino if this much room is left beside it, else along the bottom
	"CARD_BOTTOM_W": 560.0,       # along the bottom: at most this wide...
	"CARD_BOTTOM_SHARE": 0.63,     # ...and this share of the screen's height 
	"CARD_MIN_SCALE": 0.85,       # on short screens the card shrinks to this at most, then its stat rows scroll
}

const TOUCH := {
	"PICK_RANK": {"memorial": 2, "hole": 2, "practice": 3, "fruit": 0, "dino": 1, "egg": 1, "plant": 2, "decor": 3, "bell": 3},   # what a click prefers when several things are under the pointer (lower wins)
	"DRAG_PX": 8.0,          # moving this far while pressing picks a dino up (or drags fruit)
	"HOLD_MS": 350,          # pressing this long without moving starts a long pet
	"PET_THEN_CARRY_PX": 16.0,   # moving this far during a long pet picks the dino up after all
	"PET_EVERY": 0.7,        # seconds between pats while holding
	"PET_AFFECTION": 3.0,    # Affection per pat (a sleeping dino: 1)
	"CARRY_AFFECTION": 2.0,  # dinos like a cuddle
	"DOUBLE_TAP_MS": 350,    # a second tap on the same dino this soon zooms in on it
	"CARRY_LIFT": 0.9,       # how high a carried dino dangles above the grass (m)
}

# ---- Food ----
# stamina: Stamina exp sections from eating one (handed out bite by bite)
const FRUITS := {
	"apple": {"label": "apple", "plural": "apples", "fullness": 25, "stamina": 2, "color": Color("#d9776b")},
	"peach": {"label": "peach", "plural": "peaches", "fullness": 22, "stamina": 2, "color": Color("#eba36a")},
	"blueberry": {"label": "blueberry", "plural": "blueberries", "fullness": 12, "stamina": 1, "color": Color("#7f86c9")},
	"raspberry": {"label": "raspberry", "plural": "raspberries", "fullness": 12, "stamina": 1, "color": Color("#d97c9c")},
	# Special: bought in the shop or won. Lots of Affection and a burst of
	# hearts (breeding will use it too, once it's in). Quick feed skips it.
	"heart": {"label": "heart fruit", "plural": "heart fruit", "fullness": 10, "stamina": 0, "affection": 30,
		"special": true, "color": Color("#f27aa6")},
	# Dye fruit: bought in bundles in the shop (🥚 tab). Each nudges the dino's
	# main color (never its tummy) a little toward its dye. Special: Quick feed skips them.
	"dye_red": {"label": "red dye fruit", "plural": "red dye fruit", "fullness": 15, "stamina": 0, "special": true, "dye": "red", "color": Color("#e8453c")},
	"dye_yellow": {"label": "yellow dye fruit", "plural": "yellow dye fruit", "fullness": 15, "stamina": 0, "special": true, "dye": "yellow", "color": Color("#f6cf3a")},
	"dye_blue": {"label": "blue dye fruit", "plural": "blue dye fruit", "fullness": 15, "stamina": 0, "special": true, "dye": "blue", "color": Color("#3b7be0")},
	"dye_white": {"label": "white dye fruit", "plural": "white dye fruit", "fullness": 15, "stamina": 0, "special": true, "dye": "white", "color": Color("#f4f4f4")},
	"dye_black": {"label": "black dye fruit", "plural": "black dye fruit", "fullness": 15, "stamina": 0, "special": true, "dye": "black", "color": Color("#2c2a33")},
	# Dragonfruit: each one grows a dino a little more dragon (DRAGON below).
	"dragon_pitaya": {"label": "pink dragonfruit", "plural": "pink dragonfruit", "fullness": 10, "stamina": 1, "special": true, "dragon": "pitaya", "color": Color("#f5458a")},
	"dragon_golden": {"label": "golden dragonfruit", "plural": "golden dragonfruit", "fullness": 10, "stamina": 1, "special": true, "dragon": "golden", "color": Color("#ffd045")},
	"dragon_moon": {"label": "moon dragonfruit", "plural": "moon dragonfruit", "fullness": 10, "stamina": 1, "special": true, "dragon": "moon", "color": Color("#8054cc")},
}
# Dragonfruit: a dino grows dragon parts as it eats them, one part at a time,
# each in the look of the fruit that grew it. A different dragonfruit turns
# one part it already has into that fruit's look, so looks can be mixed.
# Parts can be tucked away on the card's 🧣 Wear page. Only looks: no stats.
const DRAGON := {
	"PARTS": ["horns", "spines", "tail", "wings"],
	"AT": {"horns": 1, "spines": 3, "tail": 4, "wings": 6},   # fruit eaten by when each part sprouts
	"HORNS_FULL": 3,             # little horn buds until this many
	"FULL": 10,                  # a full dragon: the wings have finished growing
	"WING_START": 0.55,          # how big the wings are when they sprout (1 = full size)
	"LOOKS": {   # word: "moon horns"; wing / horn / …: what each part is, in words
		"pitaya": {"label": "Pitaya dragon", "word": "pink", "horns": "swept horns", "spines": "leafy spines", "tail": "a tiny dragonfruit tail", "wings": "bat wings", "puff": Color("#f5458a")},
		"golden": {"label": "Golden dragon", "word": "golden", "horns": "antlers and whiskers", "spines": "a cloud mane", "tail": "a flame tail", "wings": "flame wings", "puff": Color("#ffb347")},
		"moon": {"label": "Moon dragon", "word": "moon", "horns": "ram horns", "spines": "crystal spines", "tail": "a crescent tail", "wings": "starry wings", "puff": Color("#a88bea")},
	},
	"PART_LABELS": {"horns": "Horns", "spines": "Spines", "tail": "Tail", "wings": "Wings"},
	"NO_FINS_WITH": ["earmuffs", "headphones"],   # cheek fins tuck away under these
	"PRICE": 150,                # in the shop, each
	"INHERIT": 0.35,             # chance each dragon parent passes horn buds on to a baby
	"INHERIT_FROM": 6,           # …once the parent has had this many fruit
	"QUIRK_AT": 3,               # from this many fruit: now and then a smoky hiccup or a tiny flame sneeze…
	"QUIRK_EVERY": [70.0, 160.0],  # …this many seconds apart
}

const DYE := {
	"ORDER": ["red", "yellow", "blue", "white", "black"],
	"BUNDLE": 5, "BUNDLE_PRICE": 120,   # bought five at a time
	"STEPS": 75.0,         # the hue turns half way round the color wheel in this many fruit (π / STEPS each)
	"CHROMA_STEP": 0.004,  # how much more (or less) colorful each fruit makes it
	"LIGHT_STEP": 0.02,    # white and black: how much lighter or darker each makes it
}
# Too many dye fruit too fast: a hidden buildup (one per fruit, halving every
# HALF_LIFE_MIN of play). Past each of TIERS the quirks grow: a little much
# (burps, a fidgety tail, hiccups, glitter sneezes), too much (+ the zoomies
# then a crash nap, a dye-colored shimmer, distracted training), way too
# much (+ tummy aches: won't eat for TUMMY_MIN). Nothing lasting.
const DYE_BUZZ := {
	"HALF_LIFE_MIN": 8.0,
	"TIERS": [3.0, 6.0, 10.0],
	"CHECK_S": 6.0,              # how often a quirk might happen...
	"CHANCE": [0.18, 0.25, 0.32],  # ...and how likely, by tier
	"GAP_S": 18.0,               # at least this long between quirks
	"DISTRACTED": 0.6,           # training exp while it's too much
	"TUMMY_MIN": 3.0,            # minutes a tummy ache lasts
	"ZOOMIES_LAPS": 5,
	"ZOOMIES_SPEED": 1.8,        # times its running speed
	"ZOOMIES_REACH": 6.0,        # metres each dash goes, at most
}
const HUGE := {"CHANCE": 1.0 / 12.0, "SCALE": 1.45}   # huge fruit: twice the fullness and Stamina exp
const FAVORITE_STAMINA := 1      # extra Stamina sections for eating the favorite
const EATING := {
	"BITES": 4, "BITE_TIME": 0.65,   # four bites per fruit, seconds per bite
	# Eating off the grass: the head tips down (HEAD, radians) and the chest
	# bows on bent front legs (BOW, radians, round the back feet, FEET m
	# behind the middle); PAST: the fruit lies this far past its mouth, so you
	# can see it. Per species: SPECIES "eat". HANDS: it picks the
	# fruit up in its little arms instead: how far the arms swing UP and IN and
	# how much longer they reach (STRETCH); HOLD is where the fruit is held
	# (height, forward) and STOOP how far it leans to pick one off the grass.
	"POSE": {"HEAD": 0.60, "BOW": 0.21, "FEET": 0.30, "PAST": 0.10},
	# Out of someone's hand (sheepy girl's): the head tips down to it for each bite, and up this much past level to chew.
	"HAND": {"HEAD": 0.30, "LIFT": 1.55, "LEAN": 0.10},   # (LEAN: and it leans in this far)
	"DOWN_S": 0.4,          # seconds to bend down (and back up)
	"LIFT": 0.4,           # between bites the head comes up this much of the way to chew
	"SIDE": 1.0,            # fed by you, it turns this far from facing you, so you can see it eat
	"TOSS_S": 0.38,         # the fruit's little arc from you to the grass (or its hands)
}
const FRUIT_GROWTH := {"BUD_SECONDS": 45.0, "RIPEN_SECONDS": 150.0}
const FALLEN := {
	"LIE_FOR": 20.0,      # seconds fruit stays on the grass before rolling into the basket
	"EAT_BELOW": 60.0,    # a dino whose Fullness is below this eats fallen fruit
	"GRAZE_CHANCE": 0.6,  # chance per idle moment that a peckish dino goes for some
}

# ---- The garden (metres; x right, z toward the camera) ----
const GARDEN := {
	"WANDER_ISLAND": 0.25, # chance an idle wander heads across the bridge to the other side
}
# (The lawn's shape, the river, the island and the bridge come from
# models/garden_layout.json: see GardenMap.)

# ---- Decor and the garden shop ----
# Everything you can buy and place in the garden. Hold anything placed to
# pick it up and move it; drop it on 📦 to put it away (it's kept in "Your
# things"). radius: how much room it needs; plant: fruit trees and bushes
# grow fruit; walk_over: dinos don't walk around it; line: ink outline width
# (0: none).
# Fruit trees come in a few shapes and everything that grows fruit varies a bit in size, so no two
# beside each other look the same. Each is given its own when it's first planted, and keeps it
# (Plant._settle_on). The shapes: tools/plant_models.py ("" is the plain one, apple_tree.glb).
const PLANT_SHAPES := {
	"tree": ["", "_umbrella", "_windswept", "_twin"],
	"bush": [""],
	"SIZES": [0.92, 1.08],
}

# They're bought as seeds and grow up (the owner's pick of the drafts in concepts/growing_plants/; models:
# tools/plant_stages.py, <kind>_<stage>.glb). from: seconds in the garden until it's that far ("": grown, and it bears
# fruit); called: its name then (%s: the fruit); room: how much of the ground it takes up for now (when placing
# things it always gets the room it'll need grown); tap: how far round it and how high a tap counts; shadow: how wide.
# Nothing ever wilts. A plant that's growing has its "age" (seconds) saved; one without is grown.
const PLANT_STAGES := {
	"tree": [
		{"id": "seed", "from": 0.0, "called": "%s seed", "room": 0.7, "tap": [0.85, 0.7], "shadow": 0.42},
		{"id": "sprout", "from": 90.0, "called": "%s sprout", "room": 0.7, "tap": [0.85, 0.9], "shadow": 0.5},
		{"id": "sapling", "from": 600.0, "called": "%s sapling", "room": 0.7, "tap": [0.85, 2.0], "shadow": 0.62},
		{"id": "young", "from": 1260.0, "called": "young %s tree", "room": 0.9, "tap": [1.1, 3.1], "shadow": 0.85},
		{"id": "", "from": 2100.0, "called": "%s tree", "tap": [1.45, 4.2]},
	],
	"bush": [
		{"id": "seed", "from": 0.0, "called": "%s seed", "room": 0.7, "tap": [0.85, 0.7], "shadow": 0.42},
		{"id": "sprout", "from": 60.0, "called": "%s sprout", "room": 0.7, "tap": [0.85, 0.9], "shadow": 0.5},
		{"id": "little", "from": 360.0, "called": "little %s bush", "room": 0.75, "tap": [0.9, 1.0], "shadow": 0.72},
		{"id": "", "from": 900.0, "called": "%s bush", "tap": [0.95, 1.45]},
	],
	"FAST": 20.0,         # with "Fast growing" on in Settings (for testing): this many times as fast
	"FIRST_FRUIT": 0.3,   # just grown, its blossoms have set: the first fruit are up to this far along
	"LOOK_S": 2.5,        # a dino may come and look at what's changed after this long
}

# ---- The scrapbook (scripts/book.gd what's in it, scrapbook.gd the screen, snaps.gd its photos) ----
const BOOK := {
	"EVERY": 3.0,            # it looks for something new this often (seconds)
	"EVOLVED": 0.5,          # a second evolution gets its sticker once this much of it shows (see LEANING)
	"PHOTOS": 36,            # this many photos at most: then an older everyday one makes room
	"PHOTO": [480, 454], "PHOTO_QUALITY": 0.8,
	"AGAIN_DAYS": 7.0,       # everyday moments: a new photo of the same thing after this many days…
	"GAP_MIN": 8.0,          # …and never two everyday ones within this many minutes
	# What gets its picture taken. always: every time; the others once in a while.
	"MOMENTS": {
		"hatch": {"always": true, "say": "Hello, %s!"}, "reborn": {"always": true, "say": "Welcome back, %s!"},
		"grown": {"always": true, "say": "%s grew up"}, "birthday": {"always": true, "say": "%s turns %s"},
		"cup": {"always": true, "say": "%s wins the %s cup!"}, "tree": {"say": "Grown from a seed: %s"},
		"huddle": {"say": "Everybody's noses!"}, "nap": {"say": "%s and %s, all tired out"}, "sing": {"say": "A song for the %s"},
		"castle": {"say": "%s's sandcastle"}, "splat": {"say": "%s couldn't help it"}, "snowman": {"say": "%s and the snowman"},
	},
	# A full page's prize. (egg: what's rolled for it, Eggs.roll; things: these go to your storage.)
	"PRIZES": {
		"dinos": {"word": "a Pearl egg", "icon": "🥚", "egg": {"finish": "shiny"}},
		"evolved": {"word": "an Opal egg", "icon": "🥚", "egg": {"finish": "jewel"}},
		"rivals": {"word": "a trophy", "icon": "🏆", "things": ["trophy"], "said": "A golden trophy! Put it in your garden from Decorate, under Put away. 🏆"},
		"garden": {"word": "4 seeds", "icon": "🌱", "things": ["apple_tree", "peach_tree", "blueberry_bush", "raspberry_bush"], "said": "One of every seed! They're in Decorate, under Put away. 🌱"},
	},
	# Each kind's page: how babies become one (a hint until you've had one).
	"KINDS": {
		"blob": {"about": "Babies who like a bit of everything grow up to be blobs.", "hint": "Every baby starts out as one of these…"},
		"triceratops": {"about": "A baby that trains Power most grows into one.", "hint": "Some babies never walk past a tree without bashing it…"},
		"flyno": {"about": "A baby that trains Fly most grows into one.", "hint": "Some babies keep looking up at the sky…"},
		"swim_dino": {"about": "A baby that trains Swim most grows into one.", "hint": "Some babies won't come out of the pond…"},
		"run_dino": {"about": "A baby that trains Run most grows into one.", "hint": "Some babies just can't sit still…"},
	},
	"TURNS": {"swim": "Never leaves the pond…", "fly": "Loves a good breeze…", "run": "Can't sit still…", "power": "Never skips a tree…"},   # hints for second evolutions
	# What rivals write beside their names.
	"SIGNED": {"bramble": "…fine. You win.", "thistle": "Lucky wind.", "burr": "Again! AGAIN!", "nettle": "I let you win!",
		"holly": "Well raced!", "edelweiss": "Fine flying!", "teasel": "0.2 seconds!", "sundew": "Zzz… well swum."},
}


# Tools for looking after plants, won with your first and second Beginner cups (any dino's, any kind: Cups.give_tool),
# and yours for good (Game.unlocks). They only ever make things grow faster: nothing needs them. faster: how many times
# as fast a plant grows. The shovel works by itself whenever a seed is planted, and its plant keeps growing faster all
# the way up; water lasts until the plant's next stage (a tap on it, or 💧 in Decorate). Models: tools/garden_tools.py.
const TOOLS := {
	"ORDER": ["shovel", "watering_can"],
	"shovel": {"a": "a shovel", "faster": 1.25, "news": "🎁 You won a shovel! It digs your seeds in for you, so they grow a quarter faster."},
	"watering_can": {"a": "a watering can", "faster": 2.0, "news": "🎁 You won a watering can! Tap a growing plant to water it: it grows twice as fast until its next stage."},
	"DROPS": 30, "POUR_S": 1.1,        # the can's sprinkle: how many drops, for how long
	"WET": Color(0.60, 0.55, 0.60),    # how dark watered earth gets
}

# Dinos looking after growing plants, each in its own way (scripts/plant_care.gd): by themselves now and then, or when
# you tap a plant that doesn't need water. It's always the same help, whoever gives it: no personality is better at it.
const CARE := {
	"CHANCE": 0.16, "REACH": 16.0,     # each idle moment; how far off it notices a plant (m)
	"GROWS_S": 60.0,                   # a visit is worth this many more seconds of growing…
	"GAP_S": 120.0,                    # …but the same plant not again for this long
	"AFFECTION": 3,
	"MANNER": 1.5, "PLAIN": 0.15,      # how surely it's its strongest trait's way; how likely just a pat is, if it has none
	"SWAYS": 8, "SING_WITH": 12.0, "PAL_REACH": 14.0, "FRIENDSHIP": 2.0,   # singing: with a friend at least this close, this near
	"HOPS": 8, "STOMPS": 3, "PATS": 5,
	# gap: how far from the earth round it the dino stands (times its size).
	"WAYS": {
		"": {"gap": 0.72, "say": "%s is patting down the earth round the %s. 🐾"},
		"social": {"gap": 0.78, "say": "%s is singing to the %s. 🎵"},
		"curious": {"gap": 0.65, "say": "%s is checking how tall the %s is today. 🔍"},
		"playful": {"gap": 0.6, "say": "%s is dancing round the %s. 🎈"},
		"shy": {"gap": 0.8, "say": "%s is quietly keeping the %s company. 🌱"},
		"brave": {"gap": 0.6, "say": "%s is standing guard over the %s. 🦁"},
		"bossy": {"gap": 0.72, "say": "%s is telling the %s to grow. NOW. 😤"},
	},
}

const DECOR := {
	"apple_tree": {"label": "Apple tree", "price": 150, "icon": "🍎", "plant": "tree", "fruit": "apple", "radius": 1.3, "about": "Grows apples. Tap it to send your dino to bash it."},
	"peach_tree": {"label": "Peach tree", "price": 150, "icon": "🍑", "plant": "tree", "fruit": "peach", "radius": 1.3, "about": "Grows peaches."},
	"blueberry_bush": {"label": "Blueberry bush", "price": 90, "icon": "🫐", "plant": "bush", "fruit": "blueberry", "radius": 0.9, "about": "Grows blueberries."},
	"raspberry_bush": {"label": "Raspberry bush", "price": 90, "icon": "🍓", "plant": "bush", "fruit": "raspberry", "radius": 0.9, "about": "Grows raspberries."},
	"nest": {"label": "Cozy nest", "price": 300, "icon": "🪺", "radius": 0.9, "use": "nap", "walk_over": true, "line": 1.4, "about": "Dinos rest twice as fast in here, and wake up well rested. Put a few together, and friends nap side by side."},   # (line: a thin ink line, the straws are fine)
	"pine_tree": {"label": "Pine tree", "price": 150, "icon": "🌲", "radius": 1.5, "line": 3.0, "smooth_line": true, "about": "A big pine (the owner's model)."},
	"little_pine": {"label": "Little pine", "price": 80, "icon": "🌲", "radius": 0.9, "line": 3.0, "smooth_line": true, "about": "A small pine."},
	"flowers": {"label": "Daisies", "price": 50, "icon": "🌼", "radius": 0.45, "walk_over": true, "about": "A clump of daisies."},
	"trophy": {"label": "Rivals' trophy", "icon": "🏆", "radius": 0.5, "prize": true, "low": true, "about": "Golden and very shiny. Every rival signed for it."},   # (prize: never sold)
	"rock": {"label": "Mossy rock", "price": 90, "icon": "🪨", "radius": 0.8, "about": "A round boulder with moss on top."},
	"lantern": {"label": "Lantern", "price": 120, "icon": "🏮", "radius": 0.9, "scale": 2.25,   # scale: about 3/4 of a fruit tree's height
		"about": "A glowing lamp: a paper lantern, a tiki torch, a snow lantern, a brazier or a neon orb, to suit its garden."},
	"fence": {"label": "Fence", "price": 40, "icon": "🪵", "radius": 0.5, "about": "A piece of fence. Pieces side by side join up; each garden has its own style."},
	# Toys ("toy": what dinos do with it; Tune.TOYS).
	"ball": {"label": "Starry ball", "price": 60, "icon": "🔮", "radius": 0.35, "toy": "ball", "walk_over": true, "low": true,
		"about": "A pastel ball full of stars (a beach ball at the Beach). Tap it to kick it, or hold it and fling it. Dinos love to chase it (Run)."},
	"trampoline_plain": {"label": "Trampoline", "price": 250, "icon": "🤸", "radius": 1.05, "toy": "bounce", "low": true, "no_snow": true,   # (snow would hide its dark mat)
		"about": "The classic: a springy mat with a blue rim. Dinos bounce on it (Stamina and Fly). Tap it to send your dino."},
	"trampoline": {"label": "Cloud trampoline", "price": 250, "icon": "🤸", "radius": 1.05, "toy": "bounce", "low": true, "cloud": true,   # cloud: it puffs at every bounce
		"about": "A bouncy cloud with stars drifting round it. Dinos bounce on it (Stamina and Fly). Tap it to send your dino."},
	"treadmill": {"label": "Neon treadmill", "price": 300, "icon": "🏃", "radius": 1.3, "toy": "run", "low": true, "garden": "neon",
		"about": "A wide glowing treadmill: dinos run on it to train Run. Tap it to send your dino."},
	# Garden-themed things ("garden": the shop shows each garden's own first;
	# "low": short, so tapping above it doesn't pick it).
	"hay_bale": {"label": "Hay bale", "price": 70, "icon": "🌾", "radius": 1.0, "low": true, "garden": "orchard", "about": "A round bale of sweet hay."},
	"birdhouse": {"label": "Birdhouse", "price": 110, "icon": "🐦", "radius": 0.35, "garden": "orchard", "about": "A little red-roofed birdhouse on a post."},
	"palm_tree": {"label": "Palm tree", "price": 180, "icon": "🌴", "radius": 0.6, "line": 3.0, "garden": "beach", "about": "A leaning palm with coconuts."},
	"neon_palm": {"label": "Neon palm", "price": 220, "icon": "🌴", "radius": 0.6, "line": 3.0, "garden": "neon", "about": "A night-time palm with glowing pink and cyan bands round its trunk."},
	"beach_umbrella": {"label": "Beach umbrella", "price": 90, "toy": "lounge", "smooth_line": true, "icon": "⛱️", "radius": 0.3, "garden": "beach", "about": "A big scalloped umbrella with a towel in its shade, for a lazy dino. Tap it to send yours."},
	"sandcastle": {"label": "Sandcastle", "price": 100, "toy": "castle", "smooth_line": true, "icon": "🏰", "radius": 0.95, "low": true, "garden": "beach", "about": "Bucket towers, a gate and a flag. Dinos add to it, or flatten it and build it again. Tap it to send yours."},
	"deck_chair": {"label": "Deck chair", "price": 120, "toy": "lounge", "smooth_line": true, "icon": "🪑", "radius": 0.85, "low": true, "garden": "beach", "about": "A striped sling and a pillow. Dinos put their feet up in it. Tap it to send yours."},
	"starfish": {"label": "Starfish", "price": 30, "icon": "⭐", "radius": 0.45, "walk_over": true, "low": true, "line": 1.6, "garden": "beach", "about": "A coral starfish with pale spots."},
	"seashell": {"label": "Seashell", "price": 30, "icon": "🐚", "radius": 0.4, "walk_over": true, "low": true, "line": 1.6, "garden": "beach", "about": "A scallop shell."},
	"snowman": {"label": "Snowman", "price": 120, "toy": "snowman", "smooth_line": true, "line_push": 0.65, "icon": "⛄", "radius": 0.62, "garden": "frost", "about": "Two fat snowballs, a scarf and a bobble hat. Dinos think he's wonderful company. Tap it to send yours."},
	"snowy_pine": {"label": "Snowy pine", "price": 150, "icon": "🌲", "radius": 1.5, "garden": "frost", "model": "pine_tree", "snow": 1.0, "smooth_line": true, "about": "A big pine under powdery snow, wherever you plant it."},
	"ice_crystals": {"label": "Ice crystals", "price": 90, "icon": "🧊", "radius": 0.55, "low": true, "garden": "frost", "about": "Tall blue crystals growing out of the snow."},
	"sled": {"label": "Sled", "price": 110, "toy": "sled", "smooth_line": true, "icon": "🛷", "radius": 0.85, "low": true, "garden": "frost", "about": "A red sled with curly runners. Dinos hop on for a ride. Tap it to send yours."},
	"igloo": {"label": "Igloo", "price": 300, "toy": "igloo", "smooth_line": true, "icon": "🧱", "radius": 2.4, "scale": 1.3, "garden": "frost", "about": "Snow blocks and a stripy rug. Dinos play peekaboo in it, and sleepy ones nap inside. Tap it to send yours."},
	"pillar": {"label": "Greek pillar", "price": 160, "icon": "🏛️", "radius": 0.5, "garden": "hero", "about": "A fluted marble column with scrolls and gold trim."},
	"broken_pillar": {"label": "Broken pillar", "price": 120, "toy": "statue", "smooth_line": true, "low": true, "icon": "🏛️", "radius": 0.8, "garden": "hero", "about": "The foot of an old column, just right for posing on like a statue. Tap it to send your dino."},
	"amphora": {"label": "Amphora", "price": 90, "icon": "🏺", "radius": 0.42, "garden": "hero", "about": "A painted clay vase with two handles."},
	"stone_bench": {"label": "Stone bench", "price": 130, "toy": "lounge", "smooth_line": true, "icon": "🪨", "radius": 0.9, "low": true, "garden": "hero", "about": "A marble bench with scroll feet and a cushion. Dinos rest on it. Tap it to send yours."},
	# Each garden's own scenery (make_models.py scenery_<garden>.glb: its props,
	# flower clumps, grass patches, plants and stones), placed where it was
	# built and movable like any decoration; not sold ("scenery"). Each piece's
	# entry has "piece" ("<garden>/<name>") and its own radius "r".
	# "tiny": things can be put down over it, and it never fades.
	"scn_flowers": {"label": "Flower clump", "icon": "🌸", "radius": 0.55, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_tufts": {"label": "Grass clump", "icon": "🌱", "radius": 0.55, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_plant": {"label": "Leafy plant", "icon": "🌿", "radius": 0.5, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_stone": {"label": "Stepping stone", "icon": "🪨", "radius": 0.35, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_rock": {"label": "Boulder", "icon": "🪨", "radius": 0.55, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_terrarium": {"label": "Terrarium", "icon": "🔮", "radius": 0.65, "scenery": true, "garden": "scenery"},
	"scn_neon_palm": {"label": "Neon palm", "icon": "🌴", "radius": 0.6, "scenery": true, "garden": "scenery", "line": 3.0},
	"scn_crystal": {"label": "Glowing crystal", "icon": "💎", "radius": 0.6, "scenery": true, "garden": "scenery", "low": true},
	"scn_mushroom": {"label": "Glowing mushroom", "icon": "🍄", "radius": 0.6, "scenery": true, "garden": "scenery", "low": true},
	"scn_boombox": {"label": "Boombox", "icon": "📻", "radius": 1.0, "scenery": true, "garden": "scenery", "low": true, "music": true},
	"scn_neon_sign": {"label": "Neon sign", "icon": "💖", "radius": 0.6, "scenery": true, "garden": "scenery"},
	"scn_star_lamp": {"label": "Star lamp", "icon": "⭐", "radius": 0.6, "scenery": true, "garden": "scenery"},
	"scn_portal": {"label": "Portal", "icon": "🌀", "radius": 1.0, "scenery": true, "garden": "scenery"},
	"scn_palm": {"label": "Palm tree", "icon": "🌴", "radius": 0.6, "scenery": true, "garden": "scenery", "line": 3.0},
	"scn_umbrella": {"label": "Beach umbrella", "toy": "lounge", "smooth_line": true, "icon": "⛱️", "radius": 0.4, "scenery": true, "garden": "scenery"},
	"scn_castle": {"label": "Sandcastle", "toy": "castle", "smooth_line": true, "icon": "🏰", "radius": 0.85, "scenery": true, "garden": "scenery", "low": true},
	"scn_starfish": {"label": "Starfish", "icon": "⭐", "radius": 0.45, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_shell": {"label": "Seashell", "icon": "🐚", "radius": 0.4, "scenery": true, "garden": "scenery", "walk_over": true, "tiny": true, "low": true},
	"scn_snow_pine": {"label": "Snowy pine", "icon": "🌲", "radius": 1.5, "scenery": true, "garden": "scenery",   # (the owner's two pines, powdered with snow like the other trees there; little: which pieces are the small one)
		"model": "pine_tree", "snow": 1.0, "smooth_line": true, "little": {"model": "little_pine", "radius": 0.9, "pieces": ["S1_snow_pine", "S3_snow_pine"]}},
	"scn_snowman": {"label": "Snowman", "toy": "snowman", "smooth_line": true, "line_push": 0.65, "icon": "⛄", "radius": 0.6, "scenery": true, "garden": "scenery"},
	"scn_ice": {"label": "Ice crystals", "icon": "🧊", "radius": 0.6, "scenery": true, "garden": "scenery", "low": true},
	"scn_pillar": {"label": "Greek pillar", "icon": "🏛️", "radius": 0.6, "scenery": true, "garden": "scenery"},
	"scn_broken_pillar": {"label": "Broken pillar", "toy": "statue", "smooth_line": true, "low": true, "icon": "🏛️", "radius": 0.8, "scenery": true, "garden": "scenery"},
}
const GEAR_PULSE := 1.6   # glowing accessories (Neon Night's) swell this much on each beat of the music (0: steady)
const FADE_IN_FRONT := 0.85   # zoomed in on a dino: trees, decor and props in front of it fade this much (dot pattern)
# Where decor and plants may be put down (garden.spot_problem).
const PLACING := {
	"OVERLAP": 0.55,        # two things may overlap until their centers are this share of their radii apart (was .75)
	"WATER_SHARE": 0.25,    # keep this share of its radius...
	"WATER_GAP": 0.1,       # ...plus this many metres from the water's edge (was half its radius + .2)
	"EDGE": 1.0,            # metres in from the cliffs and the disk's rim (anywhere on the ground inside them is fine)
	"PLANT_REACH": 3.0,     # fruit plants: at most this far from where dinos walk, so they can get the fruit
}
const NEST_REST_BONUS := 2.0     # napping in a nest fills Rest this much faster
# Waking up on its own from a proper nap in a nest (or the igloo), a dino is well
# rested: for a while it gets tired more slowly.
const COZY := {
	"NAP": 25.0,       # Rest it has to have slept back in there (so a quick lie-down doesn't count)
	"MINUTES": 40.0,   # how long it lasts (of play)
	"TIRES": 0.5,      # Rest drains this much as fast meanwhile
}
const SHOP := {
	"START_COINS": 600,          # a new game starts with this many
	"HEART_PRICE": 300,          # heart fruit, always for sale
	"EGG_SLOTS": 3,              # eggs on sale at a time
	"GEAR_SLOTS": 6,             # accessories on sale at a time (each one kind in one color, all different kinds)
	"GEAR_HOME_WEIGHT": 3.0,     # a garden's own accessories (Neon Night's) turn up this much more often there
	"GEAR_NEW_WEIGHT": 2.0,      # (…and one you have none of yet)
	"RESTOCK_MIN": [5.0, 6.0],   # minutes between restocks (picked at random between these)
}
# A new garden: the four fruit plants plus a few pines and flowers,
# with the island across the bridge left mostly open for decorating.
const STARTING_DECOR := [
	{"id": "apple_tree", "x": -10.5, "z": -5.5},
	{"id": "peach_tree", "x": -1.0, "z": -9.8},
	{"id": "blueberry_bush", "x": -10.6, "z": -1.2},
	{"id": "raspberry_bush", "x": 3.4, "z": -8.4},
	{"id": "pine_tree", "x": 13.0, "z": -8.3},
	{"id": "little_pine", "x": 11.2, "z": -4.6},
	{"id": "little_pine", "x": -13.0, "z": -8.6},
	{"id": "flowers", "x": 12.0, "z": 0.6},
	{"id": "flowers", "x": -2.6, "z": -6.2},
	{"id": "rock", "x": -12.6, "z": 4.0},
]

# The gardens (make_models.py's LAYOUTS: each has its own land, map and
# props). Each keeps its own dinos, eggs and decorations; time only passes
# in the one you're in. decor: what a new garden starts with. water: its
# water colors (null: the usual). spawn: where a dino moved here arrives.
const GARDEN_ORDER := ["orchard", "beach", "frost", "hero", "neon"]
const GARDENS := {
	"orchard": {"label": "Orchard", "the": true,   # (said "the Orchard"; the others are names on their own)
		"icon": "🍎", "decor": STARTING_DECOR, "water": null, "spawn": Vector2(-2.0, 2.0),
		"about": "Fruit trees, a river round an island, two waterfalls."},
	"beach": {"label": "Sunny Shores", "icon": "🏖️", "view": [5.0, -17.0, 5.0], "spawn": Vector2(-2.0, 4.0),
		"about": "Warm sand, palm trees and the open sea to swim in, spilling off the edge of the world.",
		"water": {"shallow": Color("#8ff2e4"), "deep": Color("#18b0c8"), "ripple": Color("#f2fffd")},
		"decor": [{"id": "peach_tree", "x": -5.5, "z": -3.0}, {"id": "raspberry_bush", "x": 10.5, "z": -5.0},
			{"id": "rock", "x": -12.0, "z": 3.0}, {"id": "flowers", "x": -1.5, "z": 8.0}]},
	"frost": {"label": "Frosty Field", "icon": "❄️", "view": [5.0, -9.5, 2.5], "spawn": Vector2(2.0, 2.0),
		"plants": {"snow": 1.0},   # trees, bushes and decor wear powdery snow here
		"about": "Snow, icy cliffs, a chilly river and a snowman.",
		"water": {"shallow": Color("#c6e9f6"), "deep": Color("#6aa2d4"), "ripple": Color("#f1fbff")},
		"decor": [{"id": "apple_tree", "x": 10.0, "z": -5.0}, {"id": "blueberry_bush", "x": 10.6, "z": -1.2},
			{"id": "little_pine", "x": 13.0, "z": -5.5}, {"id": "rock", "x": 12.6, "z": 4.0}]},
	"hero": {"label": "Temple Terrace", "icon": "🏛️", "view": [-1.5, 9.5, -0.8], "spawn": Vector2(0.0, 2.5),
		"about": "A long pond with stone overpasses, Greek pillars and a bell to ring.",
		"water": {"shallow": Color("#86e6ec"), "deep": Color("#2a9bd8"), "ripple": Color("#f0fdff")},
		"decor": [{"id": "apple_tree", "x": -10.5, "z": -0.8}, {"id": "peach_tree", "x": 10.0, "z": -0.5},
			{"id": "blueberry_bush", "x": -5.8, "z": -10.4}, {"id": "raspberry_bush", "x": 5.8, "z": -10.4},
			{"id": "flowers", "x": 3.0, "z": 1.0}, {"id": "flowers", "x": -3.0, "z": 0.5}]},
	# Always night ("look": Tune.DAY.LOOKS.neon instead of the clock).
	"neon": {"label": "Neon Night", "icon": "🌴", "spawn": Vector2(-1.5, 3.5), "look": "neon",
		"plants": {"leaf": "#1f5a70", "leaf_amount": 0.9},   # leaves in the neon palms' dark teal
		"falls": {"water": Color("#6c63e8"), "foam": Color("#e4dcff")},   # violet-blue waterfalls with pale lavender streaks
		"about": "A dreamy synthwave night: glowing palms, crystals and mushrooms, a striped sunset and a boombox to dance to.",
		"water": {"shallow": Color("#36c2e0"), "deep": Color("#1c2f86"), "ripple": Color("#ffa6ea")},
		"decor": [{"id": "peach_tree", "x": 3.4, "z": -4.4}, {"id": "blueberry_bush", "x": 8.4, "z": -9.6},
			{"id": "raspberry_bush", "x": -11.4, "z": -2.8}, {"id": "treadmill", "x": -9.0, "z": 5.4, "rot": 0.0}]},
}

# Dancing to the music (Neon Night's boombox, make_models.py NEON "music"):
# dinos who can hear it now and then trot over and groove on the beat
# (Music.beat): bobbing, swaying side to side, stomping, tail in time.
const DANCE := {
	"HEAR": 14.0,               # m: dinos this close to the boombox may come and dance
	"CHANCE": 0.3,              # each idle moment within hearing (playful dinos more)
	"RING": [1.6, 3.0],         # how far from the boombox they dance (m)
	"SECONDS": [8.0, 16.0],     # how long a dance lasts
	"BOB": 0.16,                # nodding forward on each beat (radians)
	"SWAY": 0.12,               # leaning side to side over two beats (radians)
	"BOUNCE": 0.09,             # a little bounce on each beat (m)
	"STOMP": 0.3,               # leg stomps
	"HOP_PLAYFUL": 0.6,         # dinos at least this playful hop on every other bar's downbeat
	# Dance skill (DinoData.dance, 0–100): grows while dancing, faster next
	# to a better dancer (they teach). Clumsy dancers trip (a >~< face) and
	# the others react; dancing side by side makes friends.
	"TICK": 2.0,                # seconds between dance-skill moments
	"LEARN": 0.6,               # skill per tick dancing
	"TEACH_GAP": 15.0,          # a dancer this much better nearby teaches...
	"TEACH_MULT": 2.5,          # ...and you learn this much faster
	"TEACH_FRIENDS": 0.6,       # friendship per tick for teacher and student
	"TOGETHER": 0.5,            # friendship per tick for each pair dancing side by side
	"NEAR": 4.5,                # m: dancing "together"
	"TRIP": 0.22,               # chance per tick of tripping at skill 0...
	"TRIP_POW": 1.6,            # ...falling off fast as it gets better (none at 100)
	"OOPS_S": 1.8,              # seconds of the >~< face
	"REACT_NEAR": 7.0,          # m: others this near react to a trip
	"FANCY_AT": 60.0,           # skilled dancers spin and hop in time
	"INVITE_CHANCE": 0.4,       # starting to dance, it may call a Pal over to join
	"INVITE_AT": 12.0,          # (friendship)
	"INVITE_REACH": 12.0,       # m
}

# Neon Night (make_models.py NEON; the "Neon…" meshes, shaders/neon.gdshader).
# Glowing things swell on every beat of the music (Music.beat).
const NEON := {
	"GLOW": 1.3,                # how brightly neon things glow (over 1 blooms)
	"PULSE": 0.45,              # how much brighter on each beat (0.45: +45%, then easing off)
	"GRID": 0.0,                # the lawn's faint glowing grid (0 off: the owner's concept has none; 1 on)
	"GRID_STEP": 2.0,           # metres between the lawn's grid lines
	"GRID_COLOR": Color("#6fd8ff"),
	"BLOOM": 0.55,              # the soft glow round bright things (0 off)
	"BLOOM_FROM": 0.95,         # only things brighter than this bloom
	# Glowing things light up what's round them (scripts/glow.gd,
	# shaders/glow_light.gdshaderinc): each strip, band, bulb string,
	# mushroom, crystal and star is a soft pool of its own color on the
	# lawn, the dinos, the water and everything else nearby.
	"LIGHT": {
		"REACH": 3.4,           # metres each glow reaches
		"STRENGTH": 1.0,        # how bright (the light's color times this)
		"WEB": 0.8,             # times this in the browser's renderer (it lights in screen colors)
		"SPILL": 0.15,          # how much colored light lands even on dark things (the night lawn)
		"PULSE": 0.35,          # brighter on each beat, like the neon itself
		"EVERY": 0.05,          # seconds between looks at whether something glowing has moved
	},
	"SUN": {"at": Vector3(0, 26, -150), "size": 58.0},   # the big striped sun, low behind the garden
	# Two rings of soft purple mountains: the far one paler (hazier).
	"MOUNTAINS": [
		{"radius": 125.0, "base": -12.0, "height": [20.0, 40.0], "peaks": 34, "body": Color("#3a2468"), "haze": Color("#6a3d8e")},
		{"radius": 100.0, "base": -14.0, "height": [12.0, 26.0], "peaks": 42, "body": Color("#25164a"), "haze": Color("#4a2b78")},
	],
	"FLOAT": {"bob": 0.18, "sway": 0.35, "size": 0.8, "tube": 0.06},   # neon outlines by the cliffs: bob (m), turn back and forth (rad), size, line thickness (m)
}
const GARDEN_MAX := 6   # dinos and eggs per garden
const BELL := {"SWING": 0.35, "RINGS": 3}   # the temple garden's bell: how far it swings, how many dongs

# ---- The Fortune Teller ----
# Take a dino (🔮 on its card) to have its fortune told: pick one of three
# face-down tarot cards. One card per lifetime (rebirth will bring a new
# one; every life's card is remembered). A card drawn reversed (upside
# down) gives a quirk instead: a bit of good with a bit of bother.
# Effects: "grade": a stat's grade goes up one; "exp": {stat or "all":
# times as much exp}; "drain": {need: times as fast it runs down};
# "friend": friendships grow this many times as fast; "coins": race coins
# times this; "luck": race coins anywhere between these two times;
# "traits": {trait: added to its personality}; "weakest": its lowest grade
# goes up one.
const TAROT := {
	"PRICE": 150,              # coins for a reading
	"REVERSED_CHANCE": 0.3,    # how often a card turns up reversed
	"OFFER": 3,                # face-down cards to pick from
	# Drawing the same card (same way up) again in a later life: its helpful
	# effects grow this much more per earlier time (+10% training, 10% less
	# hungry...), counting at most STACK_MAX earlier draws. Grades and
	# personality nudges stack on their own (each draw gives them again).
	"STACK": 0.1,
	"STACK_MAX": 4,
}
const TAROT_DECK := {
	"fool": {"n": "0", "name": "The Fool", "icon": "🃏", "color": Color("#ffd166"),
		"up": {"say": "A carefree spirit! Every day's an adventure.", "traits": {"playful": 0.25}, "exp": {"stamina": 1.2}},
		"rev": {"say": "Plays until it drops…", "traits": {"playful": 0.35}, "drain": {"rest": 1.15}}},
	"magician": {"n": "I", "name": "The Magician", "icon": "🪄", "color": Color("#c77dff"),
		"up": {"say": "A quick learner: a little extra from all training.", "exp": {"all": 1.1}},
		"rev": {"say": "A show-off: learns fast, but needs an audience.", "exp": {"all": 1.15}, "drain": {"affection": 1.2}}},
	"priestess": {"n": "II", "name": "The High Priestess", "icon": "📖", "color": Color("#7aa2ff"),
		"up": {"say": "Deep wisdom and a curious mind.", "traits": {"curious": 0.3}, "exp": {"all": 1.05}},
		"rev": {"say": "Curious, but keeps its secrets.", "traits": {"curious": 0.4, "shy": 0.15}}},
	"empress": {"n": "III", "name": "The Empress", "icon": "🌸", "color": Color("#ff8fab"),
		"up": {"say": "Plenty and comfort: gets hungry more slowly.", "drain": {"fullness": 0.75}},
		"rev": {"say": "A big appetite for a big heart: hungrier, but stronger.", "drain": {"fullness": 1.25}, "exp": {"power": 1.2}}},
	"emperor": {"n": "IV", "name": "The Emperor", "icon": "👑", "color": Color("#e85d5d"),
		"up": {"say": "Born to lead: its Power grade rises!", "grade": "power"},
		"rev": {"say": "Strong-willed and a little bossy.", "exp": {"power": 1.3}, "friend": 0.85}},
	"lovers": {"n": "VI", "name": "The Lovers", "icon": "💞", "color": Color("#ff6fb5"),
		"up": {"say": "Makes friends wherever it goes.", "friend": 1.5, "traits": {"social": 0.2}},
		"rev": {"say": "A hopeless romantic: makes friends fast, wants cuddles more.", "friend": 1.6, "drain": {"affection": 1.2}}},
	"chariot": {"n": "VII", "name": "The Chariot", "icon": "🏇", "color": Color("#ff9e4a"),
		"up": {"say": "Swift as the wind: its Run grade rises!", "grade": "run"},
		"rev": {"say": "Restless legs: trains running hard, tires sooner.", "exp": {"run": 1.3}, "drain": {"rest": 1.15}}},
	"strength": {"n": "VIII", "name": "Strength", "icon": "🦁", "color": Color("#f4a259"),
		"up": {"say": "A brave heart that never gives up: its Stamina grade rises!", "grade": "stamina", "traits": {"brave": 0.2}},
		"rev": {"say": "Tough and tireless, and always snacking.", "exp": {"stamina": 1.3}, "drain": {"fullness": 1.15}}},
	"hermit": {"n": "IX", "name": "The Hermit", "icon": "🏮", "color": Color("#9b8cff"),
		"up": {"say": "Calm and restful: tires more slowly.", "drain": {"rest": 0.75}},
		"rev": {"say": "A lone wanderer: learns well, warms to others slowly.", "exp": {"all": 1.1}, "friend": 0.75, "traits": {"shy": 0.15}}},
	"wheel": {"n": "X", "name": "Wheel of Fortune", "icon": "🎡", "color": Color("#5ad1c4"),
		"up": {"say": "Lady Luck smiles: more coins from races.", "coins": 1.25},
		"rev": {"say": "Feast or famine: race coins could be anything!", "luck": [0.75, 1.6]}},
	"star": {"n": "XVII", "name": "The Star", "icon": "⭐", "color": Color("#ffe066"),
		"up": {"say": "Destined for the skies: its Fly grade rises!", "grade": "fly"},
		"rev": {"say": "Head in the clouds: loves flying, less keen on running.", "exp": {"fly": 1.3, "run": 0.85}}},
	"moon": {"n": "XVIII", "name": "The Moon", "icon": "🌙", "color": Color("#6c8cff"),
		"up": {"say": "Moves with the tides: its Swim grade rises!", "grade": "swim"},
		"rev": {"say": "A dreamer: swims beautifully, naps a lot.", "exp": {"swim": 1.3}, "drain": {"rest": 1.15}}},
	"sun": {"n": "XIX", "name": "The Sun", "icon": "☀️", "color": Color("#ffb703"),
		"up": {"say": "Always sunny: rarely feels lonely.", "drain": {"affection": 0.6}},
		"rev": {"say": "Too cheerful to sit still for stamina training.", "drain": {"affection": 0.7}, "exp": {"stamina": 0.85}}},
	"world": {"n": "XXI", "name": "The World", "icon": "🌍", "color": Color("#4cc38a"),
		"up": {"say": "Whole and complete: its weakest grade rises!", "weakest": true},
		"rev": {"say": "A world traveller: a little more of everything.", "exp": {"all": 1.05}, "coins": 1.1}},
}

# ---- Idle life ----
const IDLE := {
	"WAIT_MIN": 2.5, "WAIT_MAX": 5.5,  # seconds between idle actions
	"QUIET_AFTER_ACTION": 3.0,         # a dino stays put this long after you touch it
	"WALK_SPEED": 1.1,                 # m per second
	"RUN_SPEED": 2.4,                  # hurrying (to a tree, to play)
	"WALK_CHANCE": 0.55,
	"HOP_CHANCE": 0.25,                # the rest is "look around"
	"RAID_BELOW": 35.0,                # hungry dinos raid a tree or bush on their own
}

# Lanterns glow: a warm light on the grass and anything near, a soft halo
# round the paper, and a gentle candle flicker.
# Time of day, from the computer's clock (scripts/daylight.gd). LOOKS are
# the four moods; KEYS say which mood each hour has, blended in between.
# height: the sun's angle (more negative = higher); yaw: where it shines from
# (kept toward the front so shadows fall behind things).
const DAY := {
	"CHECK_S": 5.0,             # how often the light is updated
	"SKY_STEP_H": 0.08,         # the sky is redrawn after this much of an hour (~5 min)
	"KEYS": [[0.0, "night"], [5.0, "night"], [6.5, "dawn"], [9.0, "day"], [16.5, "day"],
		[18.5, "dusk"], [20.5, "night"], [24.0, "night"]],
	"LOOKS": {
		"night": {"sun": Color("#a9bcff"), "sun_energy": 0.38, "height": -55.0, "yaw": 165.0,
			"ambient": Color("#8d9be0"), "ambient_energy": 0.6, "sky_top": Color("#04051a"),
			"sky_low": Color("#1b1a48"), "cloud": Color("#8f9ccc"), "lantern": 1.0},
		"dawn": {"sun": Color("#ffc4a0"), "sun_energy": 0.68, "height": -24.0, "yaw": 125.0,
			"ambient": Color("#f3d3dc"), "ambient_energy": 0.52, "sky_top": Color("#251f55"),
			"sky_low": Color("#e5879d"), "cloud": Color("#ffd8cc"), "lantern": 0.35},
		"day": {"sun": Color("#fff8ec"), "sun_energy": 0.75, "height": -64.0, "yaw": 152.0,
			"ambient": Color("#dfe8f5"), "ambient_energy": 0.55, "sky_top": Color("#121233"),
			"sky_low": Color("#4d387a"), "cloud": Color("#ffffff"), "lantern": 0.0},
		# Neon Night's own: always night, a lavender moon, a purple horizon glow.
		"neon": {"sun": Color("#c3b3ff"), "sun_energy": 0.42, "height": -42.0, "yaw": 165.0,
			"ambient": Color("#9488ea"), "ambient_energy": 0.72, "sky_top": Color("#0b0626"),
			"sky_low": Color("#6a2c8c"), "cloud": Color("#c8a2ea"), "lantern": 1.0},
		"dusk": {"sun": Color("#ffb07a"), "sun_energy": 0.62, "height": -22.0, "yaw": 182.0,
			"ambient": Color("#f1c8bb"), "ambient_energy": 0.5, "sky_top": Color("#1d1748"),
			"sky_low": Color("#ee8a5e"), "cloud": Color("#ffc39e"), "lantern": 0.6},
	},
	"LANTERN_BOOST": 0.9,       # lanterns at night: this much brighter (+90%)
}

# Turning decorations while placing or holding them.
const DECOR_TURN := {
	"SPEED": 120.0,             # degrees per second while Q / E or ⟲ ⟳ is held
	"WHEEL_STEP": 15.0,         # degrees per click of the mouse wheel
}

# Personal space: dinos are gently eased apart where their bodies would
# overlap (garden.gd _keep_apart). Each body is two circles (chest and rump).
const PERSONAL_SPACE := {
	"WIDTH": 0.95,              # circle size vs the body's width (smaller: they can get closer)
	"OVERLAP_OK": 0.08,         # this much touching is fine (m): noses can boop
	"EASE": 8.0,                # how quickly an overlap is undone (higher = snappier)
	"MAX_STEP": 0.5,            # most it's moved in one go (m)
	"SETTLED_GIVE": 0.12,       # asleep, eating or bashing: barely budges (the other steps aside)
	# Traffic: dinos keep to their right over the bridge. One that's walking
	# but not getting anywhere (others in its way) squeezes past them.
	"LANE": 0.42,               # m right of the bridge's middle
	"CLOSE_ENOUGH": 0.4,        # m: a turn on the way counts as reached from here
	"STUCK_S": 1.0,             # no headway for this long…
	"SQUEEZE_S": 2.5,           # …and nobody pushes it for this long
}

# 3D clouds: puffs of round blobs drifting past above the cliffs.
const CLOUDS := {
	"COUNT": 7,
	"PUFFS": [5, 8],            # blobs per cloud (fewest, most)
	"SIZE": [2.2, 3.6],         # a blob's radius (m)
	"HEIGHT": [15.0, 22.0],     # how high they float
	"DEPTH": [-48.0, -32.0],    # how far back (z)
	"SPEED": [0.25, 0.5],       # m per second, left to right
	"WRAP": 65.0,               # past this x they come back round from the other side
}

const LANTERN := {
	"COLOR": Color("#ffc77a"),
	"ENERGY": 2.0,           # how bright
	"RANGE": 8.0,            # m it reaches
	"HALO": 0.7,             # the halo's size round the lantern (grows with the lantern's scale)
	"FLICKER": 0.12,         # how much it flickers (0: steady)
	"AT": Vector3(0.3, 1.0, 0.0),   # where the paper lantern hangs on its post (in the model, before scaling)
	# Each garden's own lantern (lantern_<garden>.glb): its light's color and where it shines from.
	"THEMES": {
		"beach": {"COLOR": Color("#ff9a4a"), "AT": Vector3(0.0, 1.38, 0.0)},   # tiki torch
		"frost": {"COLOR": Color("#ffd9a0"), "AT": Vector3(0.0, 0.95, 0.0)},   # snow lantern
		"hero": {"COLOR": Color("#ffa04a"), "AT": Vector3(0.0, 1.22, 0.0)},    # brazier
		"neon": {"COLOR": Color("#ff7ad9"), "AT": Vector3(0.3, 1.0, 0.0)},     # neon orb
	},
}
# Toys in the garden (Tune.DECOR "toy"). Dinos play with them on their own
# now and then (playful ones more), or when you tap them.
const TOYS := {
	"NEAR": 10.0,   # m: how far a dino notices a toy to play with on its own
	"BALL": {
		"RADIUS": 0.32,          # (make_models.py TOY_BALL_R)
		"KICK": 5.0,             # m/s a tap kicks it
		"THROW_MAX": 10.0,       # m/s at most when flung
		"FRICTION": 1.1,         # how quickly it slows down rolling
		"BOUNCE": 0.6,           # speed kept bouncing off things
		"HOP": 2.6,              # how high a kick pops it up
		"NOTICE": 7.0,           # m: a free dino this near may chase it when you kick or throw it...
		"CHASE_CHANCE": 0.75,    # ...this likely
		"PLAY_CHANCE": 0.06,     # chance per idle moment a dino goes to play with it (playful more)
		"BOPS": [1, 3],          # nose-bops per chase
		"NOSE": 3.5,             # m/s a dino's nose-bop sends it
		"RUN": 1, "AFFECTION": 2, "REST": 2,
	},
	# Workouts (trampoline, treadmill): every EXP_EVERY seconds on it is one
	# exp section (Fly bouncing, Run running), plus Stamina every
	# STAMINA_EVERY. A session lasts SECONDS, longer for a bored dino (it's
	# been idling) or one full of energy (high Rest): up to +BORED_EXTRA and
	# +ENERGY_EXTRA of it. It costs Rest and Fullness by the second and stops
	# early once Rest is down to STOP_REST.
	"TRAMPOLINE": {
		"MAT": 0.42,             # mat height (make_models.py TOY_MAT_Z)
		"HOP": 5.2,              # how hard each bounce (up to ~1 m)
		"PUFFS": ["#ffc2dc", "#cdb6ff", "#a9d3ff", "#fff0c0"],   # a puff of cloud in one of these at every bounce
		"PLAY_CHANCE": 0.04,
		"SECONDS": [10.0, 16.0], "EXP_EVERY": 3.0, "STAMINA_EVERY": 6.0,
		"BORED_EXTRA": 1.0, "ENERGY_EXTRA": 0.8,
		"REST_PER_S": 0.35, "FULLNESS_PER_S": 0.2, "STOP_REST": 25.0,
		"AFFECTION": 3,
	},
	"TREADMILL": {
		"BELT": 0.25,            # belt height (make_models.py TOY_BELT_Z)
		"SPEED": 2.6,            # how fast the legs (and the belt) go
		"STRIPES": 0.26,         # (the belt stripes' spacing in the model)
		"PLAY_CHANCE": 0.04,
		"SECONDS": [10.0, 16.0], "EXP_EVERY": 3.0, "STAMINA_EVERY": 6.0,
		"BORED_EXTRA": 1.0, "ENERGY_EXTRA": 0.8,
		"REST_PER_S": 0.45, "FULLNESS_PER_S": 0.3, "STOP_REST": 25.0,
		"AFFECTION": 1,
	},
	# Working out together: dinos on treadmills this close egg each other on.
	"GROUP": {
		"NEAR": 4.5,             # m between treadmills that count as together
		"INVITE_CHANCE": 0.6,    # starting a run, a dino asks someone nearby to take the next treadmill
		"INVITE_REACH": 10.0,    # m
		"EXP_EVERY": 2.4,        # seconds per exp section side by side (vs 3 alone)...
		"RIVAL_EXP_EVERY": 2.0,  # ...and against a rival (they push each other hardest)
		"SPEED_UP": 1.25,        # legs (and belts) go faster racing someone
		"FRIENDS": 0.8,          # friendship per exp tick together (pairs who get along)
		"RIVALRY": 3.0,          # rivalry per tick for pairs who don't (they one-up each other)
		"RESPECT": 0.3,          # ...and a little grudging respect (friendship) for rivals
		"RIVAL_AT": 30.0,        # rivalry this high: Rivals (🔥 on the card)
	},
}
# Bored: a dino that's only idled or wandered this long is fully bored
# (keener on toys and workouts, and stays on them longer).
const BORED := {"FULL_AFTER": 120.0}
# The boombox (Neon Night's, or anywhere you put it): it bounces to the
# beat and music notes float up off it and trail away. Dinos dance round it.
# ---- Garden minigames (scripts/minigame.gd) ----
# Quick games right in the garden, one per stat: you steer your dino (hold a
# finger or the mouse where it should go); its stat sets how fast it goes,
# your steering sets the score. Score gives exp and coins; each game keeps
# today's best and the best ever (Game.minigames).
# The mysterious hole in every garden (scripts/hole.gd).
const HOLE := {
	"HOW_MANY": 3,       # dinos down it before the lights come on
	"GROWS": 0.24,       # …and each of them makes it this much bigger, groaning (it was only making room: it goes back once the lights are on)
	"GROAN_S": 3.2,
	"KEEP_OFF": 0.45, "WALK_ROUND": 0.85,   # a dino's middle never comes this close to its rim (m), and how far round it they like to walk
	"SPOTS": {"orchard": Vector2(-4.4, 5.6), "beach": Vector2(2.4, 3.4), "frost": Vector2(-3.6, 6.4), "hero": Vector2(4.4, 6.2), "neon": Vector2(3.6, 6.8)},   # about where (x, z); the nearest free ground
}

# Dino Storage, done up as a parking garage (scripts/garage.gd): how dark it
# is, and the spotlight over the dino you've picked.
const GARAGE := {
	"BAY": 2.7,          # how wide a bay is (m)
	"SPARE": 4,          # empty bays past each end
	"SEE": 4,            # dinos this many bays either side of the picked one are there
	"BLACK": Color("#07060d"), "DARK_LIGHT": Color("#7f8fe0"),
	"DARK": 0.30, "AMBIENT": 0.22,   # the light from behind, and everywhere
	"FLOOR": Color("#6f6a7c"), "LINE": Color("#f4efe2"), "BAND": Color("#c2478f"), "NEON": Color("#ff6fc4"),
	"SPOT_COLOR": Color("#ffe3b0"), "SPOT": 5.0, "WEB": 0.5,   # WEB: times this in the browser's renderer
	"SPILL": 0.95,        # …and what lands on the wall behind
	"BEAM": 0.34, "POOL_LIGHT": 0.30, "POOL": 1.35,            # the beam you see, the round light on the floor, and how big that is (m)
	"LAMP_Y": 3.75, "LAMP_Z": 0.55,
	"WAIT": 0.38,        # seconds in the dark before it clicks on
	"VIEW": Vector2(3.2, 4.2),   # metres of garage the open part of the screen shows at least (across, up)
	"PANEL_W": 340.0,
}

# How dinos get back up from Dino Storage: the enormous bronto (scripts/bronto.gd,
# lift.gd), a square of the garage's floor taped to his head.
const LIFT_Y := 0.03   # how much the lid sticks up from the garage's floor (m)
const LIFT := {
	"SKIN": Color("#b4dbe6"), "PALE": Color("#e8f8fd"), "BUMPS": Color("#8fb9d6"), "CARD": Color("#d3a068"), "TAPE": Color("#f3e2b4"),
	"LID": 2.9, "LID_Z": 0.25,   # the square of floor (m), and how far towards you it lies in a bay
	"HEAD_Y": -2.5, "BEND_Y": -4.7, "BOW": 0.9,   # as in tools/make_bronto.py: change them there too
	"UP": 4.9,           # how high out of the garden's hole his lid comes (m)
	"OPEN": 3.0,         # how many times its size the hole opens for him
	"LAND": 4.9,         # how far from the hole your dino lands (m)
	"ROOM": 3.6,         # dinos and eggs this close to the hole get out of the way first (m)
	"FILL": 0.4,         # the light on his face down there
}

# The race track on the gardens' front lawns (scripts/practice.gd). Each
# garden's is bought on its own in the shop: something to save up for.
const PRACTICE := {
	"PRICE": {"orchard": 1500, "beach": 2500, "frost": 3500, "hero": 5000, "neon": 7500},
	# Where the loop lies: its middle (x, z), half a straight's length and the
	# bends' radius (m). Sunny Shores' is shorter, between the dunes and the sea.
	"SPOTS": {
		"orchard": {"at": Vector2(0, 13.4), "half": 5.2, "bend": 3.4}, "frost": {"at": Vector2(0, 13.4), "half": 5.2, "bend": 3.4},
		"hero": {"at": Vector2(0, 13.4), "half": 5.2, "bend": 3.4}, "neon": {"at": Vector2(0, 13.4), "half": 5.2, "bend": 3.4},
		"beach": {"at": Vector2(-8.0, 7.4), "half": 2.3, "bend": 2.9},
	},
	"LANE": 1.9,                 # how wide the lane is
	"RINGS": [0.34, 0.6, 0.86], "LOGS": [0.2, 0.5, 0.8],   # how far along their straights
	# The painted roads (raceway_track.gdshader) and their kerbs. The other gardens' lanes
	# are planks, flagstones and light: tools/bake_practice.gd.
	"ROADS": {
		"orchard": {"Road": {"run": Color("#e8bd86")}, "Kerb": {"run": Color("#f0837c")}},
		"frost": {"Road": {"run": Color("#a9d9f2"), "line": Color("#ffffff")}},
	},
	"WATER": {"oval": Vector2(1.15, 1.15), "depth_for_deep": 0.4, "foam_width": 0.1, "ripple_size": 1.5},   # the pool's (water_toon.gdshaderinc)
	"PACE": [2.5, 6.0], "PACE_FULL": 2000.0,   # m per second with the part's stat at 0 … at PACE_FULL
	"TRIP": 0.18,                # chance a beginner trips on a log (none left by Run 300)
	"REPEATS": 3,                # practising one part: this many goes
	"REST": 7.0, "FULLNESS": 8.0, "AFFECTION": 4.0,   # what a lap costs / gives (one part or a bout: a share)
	"EXP": {"lap": {"run": 2, "swim": 1, "fly": 1, "power": 1, "stamina": 1}, "swim": {"swim": 2, "stamina": 1},
		"fly": {"fly": 2, "stamina": 1}, "power": {"power": 2, "stamina": 1}, "spar": {"power": 2, "stamina": 1}},   # (half when they go by themselves)
	"BOUT_MOST": 12, "SHOVE": [0.22, 0.42], "SPAR_FRIENDS": 3.0,   # a bout: bonks at most, how far each shoves (m), friendship
	"OWN_CHANCE": 0.02,         # chance per idle moment a dino goes over by itself (more if bored)
}

const MINIGAMES := {
	"ORDER": ["star", "fish", "balloon", "boulder"],
	"GAMES": {
		"star": {"label": "Star Dash", "icon": "⭐", "stat": "run", "about": "Stars pop up all over the lawn. Grab them before they fade!"},
		"fish": {"label": "Fish Catch", "icon": "🐟", "stat": "swim", "about": "Fish dart about the water. Swim after them!"},
		"balloon": {"label": "Balloon Pop", "icon": "🎈", "stat": "fly", "about": "Fly over the garden popping balloons. Keep clear of storm clouds!"},
		"boulder": {"label": "Boulder Bash", "icon": "🪨", "stat": "power", "about": "Boulders roll in at the fruit basket. Bash them away!"},
	},
	"SECONDS": 45.0,          # how long a game lasts
	"COUNTDOWN": 3.0,         # 3, 2, 1, go
	"SPEED": [3.2, 7.0],      # m/s: the dino's speed with its stat at 0 ... at STAT_FULL
	"STAT_FULL": 1500.0,
	"SIZE": 1.25,             # how big stars, fish and balloons are
	"FLY_HEIGHT": 1.7,        # balloon pop: how high it flies (and the balloons float)
	"REACH": 0.95,            # m: how close counts as grabbing something (about where its ring meets the dino's)
	"COMBO_S": 1.6,           # grab the next thing within this many seconds and the combo goes up
	"COMBO_MOST": 4,          # x4 at most
	"GOLD_CHANCE": 0.16,      # a golden one (worth GOLD points, quicker to fade)
	"GOLD": 3,
	# Everything has a shadow and a ring on the ground right below it, so you
	# can see where it is: line it up with the dino's own gold ring.
	"MARK": {"RADIUS": 0.36, "SHADOW": 0.5, "DARK": 0.5, "CATCH": Color("#ffffff"), "GOLD": Color("#ffc21f"), "AVOID": Color("#ff4f7b")},
	"LIT": [0.2, 0.55],       # how much they shine by themselves: by day ... at night (so they're easy to spot)
	"FISH_SIZE": 0.8,         # × SIZE
	"BALLOONS": [Color("#ff5a78"), Color("#4fb4ff"), Color("#ff8fd0"), Color("#5fe0a8"), Color("#b58cff")],
	"STAR": {"EVERY": [0.7, 1.2], "MOST": 5, "LIFE": 4.5, "GOLD_LIFE": 3.0, "NEAR": [2.0, 9.0]},
	# The camera follows the dino: [how close (share of the usual distance), degrees from above].
	"CAMERA": {"star": [0.65, 35.0], "fish": [0.52, 42.0], "balloon": [0.72, 36.0], "boulder": [0.72, 40.0]},
	# Fish: at the Beach they stay within SEA_OUT m of the shore.
	"FISH": {"SEA_OUT": 7.0, "EVERY": [0.9, 1.5], "MOST": 4, "LIFE": 7.0, "SPEED": 1.3, "GOLD_SPEED": 2.1, "TURN": [0.7, 1.5]},
	"BALLOON": {"EVERY": [0.7, 1.1], "MOST": 5, "LIFE": 5.0, "DRIFT": 0.5,
		# Storm clouds: at most STORMS at a time, never popping up nearer than STORM_FROM m; they
		# start after the dino STORM_WAIT s later. One that gets it (within STORM_REACH m) costs
		# STORM_HIT points and one step of the combo, and is used up.
		"STORM_CHANCE": 0.2, "STORMS": 2, "STORM_FROM": 3.0, "STORM_WAIT": 0.8, "STORM_REACH": 0.85,
		"STORM_LIFE": 6.5, "STORM_SPEED": 0.8, "STORM_HIT": 2, "DIZZY_S": 0.8},
	"BOULDER": {"SIZE": 0.8, "BIG_SIZE": 1.2, "EVERY": [1.6, 2.4], "EVERY_END": [0.8, 1.3], "MOST": 6, "FROM": [7.0, 10.0], "SPEED": [0.8, 1.5],
		"BIG_CHANCE": 0.3, "BIG": 3, "ONE_HIT_POWER": 400.0, "SPILL": 2},   # big ones take two bashes below ONE_HIT_POWER
	# Hold boost (Space, or the button) to go faster while the bar lasts, like
	# in races: its length from Stamina against the game's stat
	# (RACE.HOLD_SECONDS), between MIN_S and MAX_S seconds. Run it right out and
	# the dino's tired, at TIRED of its speed, until the bar's full again.
	"BOOST": {"SPEED": 0.5, "MIN_S": 2.5, "MAX_S": 9.0, "TIRED": 0.6, "REFILL": 1.1},
	"POINTS_PER_SECTION": 8,  # exp: a section of the game's stat per this many points
	"MOST_SECTIONS": 8,
	"STAMINA_SHARE": 0.5,     # and half as many Stamina sections
	"COINS_PER_POINT": 1,
	"BEST_BONUS": 30,         # coins for beating today's best
	"REST": 12.0,             # what a game costs
	"FULLNESS": 8.0,
	"AFFECTION": 6.0,         # (playing with you is lovely)
}

const BOOMBOX := {
	"SQUASH": 0.06, "STRETCH": 0.14,   # squash and stretch on each beat
	"ROCK": 0.06,                      # rocking side to side (radians)
	"NOTES": ["♪", "♫", "♬", "♩"],
	"COLORS": [Color("#ff7ad9"), Color("#6fe8ff"), Color("#ffe66d"), Color("#b78bff")],
	"FROM": 1.0,                       # m up where a note appears
	"RISE": 1.9,                       # m it floats up
	"DRIFT": 0.9,                      # m it drifts sideways
	"LIFE": 2.6,                       # seconds before it's faded away
}
const FENCE := {
	"CELL": 1.0,   # m: fence pieces sit on a grid this size and join to the pieces next to them
}

# The web version: browsers only get Godot's simpler renderer
# (Compatibility), which mixes light in screen colors, so the same light
# comes out brighter. Every light is dimmed by this there to match.
const WEB := {
	"LIGHT": 0.45,           # sun, sky light and lanterns (1: as on the computer)
}

# How each fruit shines (from the owner's fruit models: the apple has a
# glossy coat, the peach a velvety sheen). gloss: a crisp white highlight,
# sheen: a soft light rim.
const FRUIT_SHINE := {
	"apple": {"gloss": 0.9, "sheen": 0.15},
	"peach": {"gloss": 0.35, "sheen": 0.7},
	"blueberry": {"gloss": 0.5, "sheen": 0.3},
	"raspberry": {"gloss": 0.5, "sheen": 0.2},
	"heart": {"gloss": 0.9, "sheen": 0.3},
	"dragon_pitaya": {"gloss": 0.3, "sheen": 0.25},
	"dragon_golden": {"gloss": 0.3, "sheen": 0.25},
	"dragon_moon": {"gloss": 0.4, "sheen": 0.3},
}

# ---- Friendship and breeding ----
# Every pair of dinos has a friendship (-100 to 100). It grows while they
# spend time near each other and when one goes over to say hi; a grumpy
# dino (hungry or very tired) may squabble instead, and that sours it.
const FRIENDS := {
	"LEVELS": [[-30.0, "Not getting along 💢"], [0.0, "Strangers"], [12.0, "Pals"],
		[30.0, "Friends"], [55.0, "Good friends"], [80.0, "Best friends"]],   # [from, name]
	"START": 0.0,
	"NEAR": 3.0,               # m: this close counts as spending time together...
	"NEAR_PER_MIN": 1.5,       # ...worth this much a minute (both awake)
	"HELLO_CHANCE": 0.12,      # an idle dino goes over to say hi to another
	"HELLO": 4.0,              # a friendly hello
	"GRUMPY_BELOW": 22.0,      # Fullness or Rest below this: grumpy
	"SQUABBLE_CHANCE": 0.5,    # a grumpy hello turns into a squabble this often...
	"SQUABBLE": -6.0,          # ...which sours it this much
	# A wish to see a friend (dino.go_see): it goes after it, whatever little thing the friend's up to. Only these
	# can't be called on; these stop for a moment; any other goes on with what it's doing and is greeted there.
	"SEE_NOT": ["sleep", "cocoon", "carried", "party", "minigame", "court", "fly", "practice", "spar"],
	"SEE_STOPS": ["walk", "inspect", "follow", "peek", "greet", "what_now"],
	"SEE_S": 25.0, "SEE_SPEED": 3.4,   # how long it'll keep after it, how fast (m/s)
	"SEE_NEAR": 2.2, "SEE_OVER_WATER": 4.5,   # this near is there (m), and from the bank to one that's swimming
	"SEE_DROP": 4.0,           # set down this near each other counts as well
}
# Things dinos do together (dino.gd "Together"; garden.gd checks).
const TOGETHER := {
	# Tag: a dino asks a friend to play; they take turns chasing.
	"PLAY_CHANCE": 0.10,       # an idle dino looks for a playmate (more if playful)
	"PLAY_FRIENDS_AT": 12.0,   # friendship needed (Pals)
	"PLAY_ROUNDS": [3, 5],     # chases, taking turns
	"PLAY_REACH": 4.0,         # m: how far each dash goes
	"PLAY_FRIENDS": 3.0,       # friendship after a game
	# Sharing: a friend who isn't hungry brings a hungry dino a fruit
	# (off the grass, or shaken from a tree or bush).
	"SHARE_CHECK_S": 6.0,
	"SHARE_HUNGRY": 30.0,      # Fullness below this: hungry
	"SHARE_GIVER_FULL": 45.0,  # the giver needs at least this Fullness
	"SHARE_FRIENDS_AT": 30.0,  # Friends (shy dinos only share with Good friends)
	"SHARE_SHY_AT": 55.0,
	"SHARE_FRIENDS": 5.0,      # friendship for sharing (double if it's the friend's favorite)
	# Bonks: two dinos walking into each other.
	"BONK_DIST": 0.75,         # m between them (times their size)
	"BONK_CHANCE": 0.6,        # most near-misses are a bonk
	"BONK_COOLDOWN": 25.0,     # s before the same two can bonk again
	"BONK_LAUGH": 0.55,        # base chance they laugh it off (more as friends, playful; less grumpy, shy)
	"BONK_GIGGLE": 2.0,        # friendship for laughing it off...
	"BONK_SOUR": -4.0,         # ...or lost for being cross
	# Huddles: three to five friends gather in a circle and touch noses.
	"HUDDLE_CHANCE": 0.18,     # an idle dino calls one (more if social)…
	"HUDDLE_GAP": 150.0,       # …at most this often in a garden (s)
	"HUDDLE_FRIENDS_AT": 12.0, # friendship with the one calling (Pals)
	"HUDDLE_REACH": 12.0,      # m: how far friends come from (same side of the river)
	"HUDDLE_SIZE": [3, 5],
	"HUDDLE_S": 7.0,           # how long they stay nose to nose
	"HUDDLE_HEAD": [0.42, 0.34], # a head's half width, and how far behind the nose it's widest (m, times size): how close they fit
	"HUDDLE_FRIENDS": 2.0,     # friendship each pair gains
	"HUDDLE_AFFECTION": 6.0,
	# Napping together: Good friends curl up side by side.
	"SNUGGLE_AT": 55.0,        # friendship needed (Good friends)
	"SNUGGLE_REST": 70.0,      # the friend joins if its Rest is below this
	"SNUGGLE_REST_BONUS": 1.4, # rest comes faster snuggled up
	"NEST_NEAR": 4.5,          # a free nest this close to the sleeping friend (m): it curls up in that, not on the grass
	"SNUGGLE_PER_MIN": 2.0,    # friendship while they sleep side by side
}

const BREED := {
	"FRIENDS_AT": 30.0,        # friendship needed to court (Friends)
	"MATE_FILL_MIN": 120.0,    # minutes of play for a grown dino's Mate to fill up (hidden)
	"MATE_MAX": 100.0,
	"CHECK_S": 4.0,            # how often full-Mate pairs are looked for
	"COURT_S": 4.0,            # the courting dance
	"MATE_AFTER": 0.0,         # Mate after laying an egg
	"FRIENDS_AFTER": 6.0,      # and the parents get a bit closer
	# The baby's color: one parent's, the other's, or a mix of the two.
	"COLOR_ODDS": {"parent_a": 0.35, "parent_b": 0.35, "mix": 0.30},
	"TUMMY_INHERIT": 0.75,     # a two-tone parent passes its tummy color on this often
	# Each stat's grade comes from one parent or the other (half and half),
	# or now and then a fresh roll neither parent has to offer.
	"GRADE_MUTATION": 1.0 / 8.0,
}

# ---- Camera ----
# ---- Accessories ----
# Things dinos wear, sold in the shop's 🧣 Accessories tab in every dino
# color. slot: one per slot is worn at a time. trim: the stripes/dots/rims
# ("same" = a darker shade of the item's color). part: lenses or the
# pompom. glass: the part gets a glint. default: the color it's shown in
# wherever a kind is listed once for all its colors (or its "first").
const ACCESSORIES := {
	"bandana": {"default": "yellow", "label": "Bandana", "icon": "🔻", "slot": "neck", "price": 150, "pattern": 1,
		"about": "A plain kerchief round the neck, like Bramble's."},
	# Bramble's own, patched where he's caught it on something (never sold or won: only he has it).
	"mended_bandana": {"default": "yellow", "label": "Mended bandana", "icon": "🔻", "slot": "neck", "price": 150, "pattern": 1, "mesh": "bandana", "mended": true, "prize": true,
		"trim": "#4d3329", "part": "#b88557", "about": "Bramble's own."},
	# Patterned bandanas: the same kerchief, opened by beating Bramble in his
	# rival races (Tune.CUPS.CAST "opens").
	"bandana_dots": {"default": "red", "label": "Polka dot bandana", "icon": "🔴", "slot": "neck", "price": 180, "mesh": "bandana",
		"pattern": 2, "trim": "#fffaf0", "locked": true, "about": "A kerchief with little white dots."},
	"bandana_stripes": {"default": "blue", "label": "Striped bandana", "icon": "🟥", "slot": "neck", "price": 180, "mesh": "bandana",
		"pattern": 3, "trim": "#fffaf0", "locked": true, "about": "A kerchief with jaunty white stripes."},
	"bandana_checks": {"default": "red", "label": "Gingham bandana", "icon": "🏁", "slot": "neck", "price": 200, "mesh": "bandana",
		"pattern": 4, "trim": "#fffaf0", "locked": true, "about": "A picnic-blanket check kerchief."},
	"scarf": {"default": "forestGreen", "label": "Winter scarf", "icon": "🧣", "slot": "neck", "price": 175, "trim": "#fffaf0",
		"about": "A chunky striped scarf, one end hanging down."},
	"party_hat": {"default": "red", "label": "Party hat", "icon": "🥳", "slot": "head", "price": 150, "trim": "#fffaf0", "part": "#fff3c4",
		"about": "A striped cone hat with a pompom."},
	"earmuffs": {"default": "forestGreen", "label": "Earmuffs", "icon": "🎧", "slot": "head", "price": 175, "trim": "#d6dae2",
		"about": "Two fluffy muffs on a silver band."},
	# (Its name in saves is "pilot_goggles": "aviator_goggles" was the swimming goggles' old one, Gear.RENAMED.)
	"pilot_goggles": {"default": "brown", "label": "Aviator goggles", "icon": "🥽", "slot": "face", "price": 220, "trim": "#d9a441", "part": "#ffffff",
		"about": "Round brass-rimmed lenses in soft leather. Ready for take-off."},
	"swim_goggles": {"default": "blue", "label": "Swimming goggles", "icon": "🥽", "slot": "face", "price": 200, "trim": "#f2b92f", "part": "#ffffff",
		"about": "A chunky gold frame on a strap. Ready for a dip."},
	"sunglasses": {"default": "black", "label": "Sunglasses", "icon": "🕶️", "slot": "face", "price": 200, "trim": "#c3c9d8", "part": "#20242f",   # (trim: the shine on the lenses)
		"about": "Sharp, dark and very cool."},
	"round_glasses": {"default": "black", "label": "Round glasses", "icon": "👓", "slot": "face", "price": 180,
		"about": "No lenses in them. Somebody just thought they looked cute."},
	# Opened by Riff's rival races.
	"slick_shades": {"default": "black", "label": "Slick shades", "icon": "🕶️", "slot": "face", "price": 240, "trim": "#150f28", "part": "#b38aff", "locked": true,
		"part_pale": ["black"],   # (the gleam is a paler version of the frames' color, except on black: it keeps Riff's light purple)
		"about": "Slanted lenses with a bright gleam. Riff had them first."},
	# Opened by the Run and Swim rivals' races (CAST "opens").
	"nose_bandage": {"label": "Nose bandage", "icon": "🩹", "slot": "face", "price": 120, "part": "#fff3e0", "locked": true, "first": "classic",
		"looks": {"classic": {"label": "classic", "main": "#f0b58a", "trim": "#d99a6c"}},
		"about": "Stuck across the bridge of the nose. Burr swears it makes him faster."},
	"eyepatch": {"label": "Eyepatch", "icon": "⚓", "slot": "face", "price": 200, "locked": true, "first": "black",
		"about": "A soft patch on a cord, for captains and anyone who feels like one."},
	"sweatband": {"label": "Sweatband", "icon": "🏃", "slot": "head", "price": 160, "trim": "#fffaf0", "locked": true, "first": "teal",
		"about": "Stretchy, stripy and very serious. Teasel approved."},
	"lily_pad": {"label": "Lily pad hat", "icon": "🪷", "slot": "head", "price": 230, "trim": "self", "part": "#f48fb4", "locked": true, "first": "forestGreen",
		"about": "A leaf for shade, a lotus for looks. Perfect for napping under."},
	"holly_sprig": {"label": "Holly sprig", "icon": "🌿", "slot": "head", "price": 170, "trim": "#6bad70", "part": "#24613f", "locked": true, "first": "red", "view": Vector3(-0.7, 0.5, 1.0),
		"about": "Three leaves, three berries, very good manners. Holly insists."},
	"flying_cap": {"label": "Flying cap", "icon": "🪽", "slot": "head", "price": 240, "trim": "#bfe4f5", "part": "#e6ad4c", "locked": true, "first": "brown",
		"about": "Soft leather, brass goggles. Edelweiss says it makes you braver. A bit."},
	"sweater": {"default": "red", "label": "Sweater", "icon": "🧶", "slot": "body", "price": 225, "trim": "#f6efdf", "wrap": true, "over": true,
		"about": "A cozy knit with cream cuffs and a zigzag band."},
	# The outfits (tools/outfits.py). cloth: open cloth with an ink line.
	# over: scarves and bandanas go on top of it. trim_else / part_else: used
	# instead on colors the usual one would vanish against.
	"overalls": {"default": "blue", "label": "Overalls", "icon": "👖", "slot": "body", "price": 230, "trim": "#f3c969", "trim_else": "#fffaf0", "part": "#fffaf0", "part_else": "#ff9fb8",
		"cloth": true, "over": true, "side_view": true, "about": "Turned-up legs, and a daisy in the front pocket."},
	"raincoat": {"default": "yellow", "label": "Raincoat", "icon": "☔", "slot": "body", "price": 230, "part": "#fffaf0", "part_else": "#6d7690",
		"cloth": true, "over": true, "side_view": true, "about": "Big buttons and a little hood. For splashing, mostly."},
	"tutu": {"frill": true, "default": "pink", "label": "Tutu", "icon": "🩰", "slot": "body", "price": 240, "trim": "self", "part": "#fffaf0", "part_else": "#f7a8c4",
		"cloth": true, "over": true, "about": "Three layers of frill and a bow at the back. Made for dancing."},
	"swim_ring": {"default": "red", "label": "Swim ring", "icon": "🛟", "slot": "body", "price": 200, "trim": "#fffaf0", "part": "#ffd23f",
		"garden": "beach", "about": "Stripy and squeaky. Nobody has to know if you can't swim yet."},
	"puffer_vest": {"default": "orange", "label": "Puffer vest", "icon": "🦺", "slot": "body", "price": 230, "trim": "#7ad1c9", "trim_else": "#fff0c8",
		"cloth": true, "over": true, "garden": "frost", "about": "Like wearing a very small duvet."},
	"island_shirt": {"default": "lagoon", "looks": {"lagoon": {"label": "lagoon blue", "main": "#3fb8c4"}}, "label": "Island shirt", "icon": "🌺", "slot": "body", "price": 220, "trim": "#fffaf0", "part": "#ff7d9c", "part_else": "#fff3c4", "pattern": 6,
		"cloth": true, "over": true, "garden": "beach", "side_view": true, "about": "Flowers all over. On holiday, permanently."},
	# Never sold (so no price): each color is won in one of the toughest contests (Tune.CUPS.JACKETS).
	"champion_jacket": {"default": "blue", "label": "Champion's jacket", "icon": "🏆", "slot": "body", "trim": "#f6efdf", "part": "#f2b92f", "part_else": "#fffaf0", "prize": true,
		"cloth": true, "over": true, "side_view": true, "about": "A gold star on each side. You can't buy one: you win it."},
	"hero_cape": {"default": "red", "label": "Hero cape", "icon": "🦸", "slot": "back", "price": 250, "trim": "#f2b92f", "trim_else": "#fffaf0",
		"cloth": true, "flutters": true, "view": Vector3(0.8, 0.55, -0.7), "about": "It streams out behind when they run. Whoosh!"},
	"winter_hat": {"default": "red", "label": "Winter hat", "icon": "🧶", "slot": "head", "price": 175, "trim": "#f6efdf",
		"about": "A knitted hat with a fluffy pompom. Goes with a sweater of the same color."},
	# From the owner's sketchover. looks: colors of its own ([shell, band]),
	# besides the usual ones; the shop has "first" till you own it.
	"snail_shell": {"label": "Snail shell", "icon": "🐚", "slot": "back", "price": 260, "part": "#2b1b1a", "side_view": true, "first": "brown",
		"looks": {"brown": {"main": "#9b7e70", "trim": "#874134"}, "cream": {"label": "cream and coral", "main": "#fbe8c4", "trim": "#ff9f88"}},
		"about": "An oversized shell for a dino's back. Slow and steady!"},
	# Bows, hats and things for the back (tools/make_wear.py; wear: fitted over the finished dinos, Gear.ride).
	"bow": {"wear": true, "default": "pink", "label": "Bow", "icon": "🎀", "slot": "head", "price": 140,
		"view": Vector3(-0.5, 0.45, 0.7), "about": "One plump bow, just by the ear."},
	"bow_dots": {"wear": true, "default": "red", "label": "Polka dot bow", "icon": "🎀", "slot": "head", "price": 160, "mesh": "bow", "pattern": 2, "trim": "#fffaf0",
		"view": Vector3(-0.5, 0.45, 0.7), "about": "The same plump bow, only dottier."},
	"ribbon_bow": {"wear": true, "default": "purple", "label": "Ribbon bow", "icon": "🎀", "slot": "head", "price": 170,
		"view": Vector3(-0.5, 0.45, 0.7), "about": "Tied from one long ribbon, with both ends left hanging."},
	"big_bow": {"wear": true, "default": "pink", "label": "Great big bow", "icon": "🎀", "slot": "head", "price": 190,
		"view": Vector3(-0.5, 0.45, 0.7), "about": "More bow. Sometimes that's what's needed."},
	"flower_crown": {"wear": true, "default": "pink", "label": "Flower crown", "icon": "🌸", "slot": "head", "price": 210, "trim": "#ffd9e6", "trim_else": "#fff0a8",
		"about": "Roses and daisies, picked that very morning."},
	"straw_hat": {"wear": true, "default": "red", "label": "Straw hat", "icon": "👒", "slot": "head", "price": 190,
		"about": "Wide, floppy and full of summer. The ribbon comes in every color."},
	"top_hat": {"wear": true, "label": "Tiny top hat", "icon": "🎩", "slot": "head", "price": 220, "trim": "#f58fb2", "trim_else": "#fffaf0", "first": "midnight",
		"looks": {"midnight": {"label": "midnight", "main": "#4a4560"}}, "about": "Very small, very proper, with a daisy in the band."},
	"little_crown": {"wear": true, "label": "Little crown", "icon": "👑", "slot": "head", "price": 400, "part": "#c9485f", "part_else": "#7a5bb0", "first": "golden",
		"looks": {"golden": {"label": "golden", "main": "#f2b92f"}}, "about": "Pearls on every point. Royalty, or close enough."},
	"propeller_cap": {"wear": true, "default": "red", "label": "Propeller cap", "icon": "🧢", "slot": "head", "price": 220, "trim": "#ffd05a", "trim_else": "#ff9c5b", "part": "#5fb7e6", "part_else": "#fffaf0",
		"about": "It whirls when they run. It doesn't really help them fly. Don't tell them."},
	"toadstool": {"wear": true, "default": "red", "label": "Toadstool cap", "icon": "🍄", "slot": "head", "price": 210, "trim": "#fffaf0",
		"about": "Spotty, round and rainproof."},
	"bowtie": {"wear": true, "default": "blue", "label": "Bowtie", "icon": "🎀", "slot": "neck", "price": 150,
		"about": "For when a dino means business."},
	"bowtie_dots": {"wear": true, "default": "red", "label": "Polka dot bowtie", "icon": "🎀", "slot": "neck", "price": 170, "mesh": "bowtie", "pattern": 2, "trim": "#fffaf0",
		"about": "For when a dino means funny business."},
	"smart_bowtie": {"wear": true, "default": "black", "label": "Bowtie and collar", "icon": "🎀", "slot": "neck", "price": 190, "trim": "#fffaf0",
		"about": "A crisp white collar and everything. Very grown up."},
	"backpack": {"wear": true, "default": "orange", "label": "Backpack", "icon": "🎒", "slot": "back", "price": 240, "trim": "#7c5a48", "trim_else": "#f6efdf", "part": "#7ec4c1", "part_else": "#ffb3c4",
		"view": Vector3(0.4, 0.35, -1.0), "about": "A blanket rolled up on top, and snacks inside. Probably."},
	"wind_up_key": {"wear": true, "label": "Wind-up key", "icon": "🗝️", "slot": "back", "price": 230, "first": "brass",
		"looks": {"brass": {"label": "brass", "main": "#f2b92f"}}, "view": Vector3(-0.8, 0.32, 0.51), "about": "It turns as they walk. Nobody remembers winding it."},
	"back_bow": {"wear": true, "default": "pink", "label": "Sash with a bow", "icon": "🎀", "slot": "back", "price": 220,
		"view": Vector3(0.3, 0.35, -1.0), "about": "A sash round the tummy, tied in a great big bow behind."},
	"balloons": {"wear": true, "default": "pink", "label": "Balloons", "icon": "🎈", "slot": "back", "price": 250, "trim": "#ffcf5c", "trim_else": "#fffaf0", "part": "#74bdea", "part_else": "#8bd08a",
		"view": Vector3(0.6, 0.2, 0.8), "about": "Three of them, tied on tight so nobody floats away."},
	# 🌴 Neon Night things (garden: turn up more often in the shop while
	# you're there). glow_*: how much that part shines, pulsing to the music.
	# base: a fixed cloth color, the item's color going to its trim instead.
	"neon_bandana": {"default": "pink", "label": "Equalizer bandana", "icon": "🎚️", "slot": "neck", "price": 220, "mesh": "bandana",
		"pattern": 5, "base": "#231c45", "trim": "self", "glow_trim": 1.1, "garden": "neon",
		"about": "A midnight kerchief with glowing equalizer bars that bounce to the music."},
	"shutter_shades": {"default": "pink", "label": "Shutter shades", "icon": "🕶️", "slot": "face", "price": 200, "glow_main": 0.6, "garden": "neon",
		"about": "Slatted party glasses with a soft neon glow."},
	"headphones": {"default": "blue", "label": "Neon headphones", "icon": "🎵", "slot": "head", "price": 240, "trim": "#2c2748",
		"part": "#3a3260", "glow_main": 0.85, "garden": "neon",   # (the cups' shells glow in the headphones' color; the speaker faces dark)
		"about": "Big comfy headphones, glowing in their color to the beat."},
}
# How the moving ones move (Gear.ride).
const WEAR := {
	"SPIN": {"propeller_cap__blades": [0.5, 17.0], "wind_up_key": [0.0, 2.2]},   # how fast they turn standing about, and going fast (radians a second)
	"BALLOONS": {"TRAIL": 0.42, "SWAY": 0.055},   # how far they lean back when it runs, and sway (radians)
}

const GEAR := {
	"PALE": [0.42, 0.92],             # a paler version of a color (the slick shades' gleam): this × as colorful, and this far toward full brightness
	"RICHER": 1.35,                   # accessory colors: the dino palette, this much more colorful
	"SLOTS": {"head": "Head", "face": "Face", "neck": "Neck", "body": "Body", "back": "Back"},
}

## Soft shadows right under dinos, plants, decor and eggs.
# ---- Waterfall spray (the mist where a waterfall lands) ----
const SPRAY := {
	"PER_M": 34,                  # puffs per metre of waterfall width
	"LIFE": 1.8,                  # seconds each puff lasts
	"PUFF": 1.9,                  # puff size (x the old 0.45 m)
	"SIZE": Vector2(0.6, 1.5),    # each puff this much smaller or bigger
}

# ---- Ink lines (the dark outline round everything) ----
const INK := {
	"THICKER": 1.2,     # every line this much thicker than its own setting
	"REF_DIST": 20.0,   # at this distance (m, the whole-garden view) a line is just its width...
	"ZOOM_K": 0.5,      # ...and it grows as (REF_DIST / distance) ^ this as the camera comes closer
	"MIN": 0.8,         # (never thinner than this share far off...)
	"MAX": 1.6,         # (...nor thicker than this up close: zoomed in on a dino it reaches this)
	"BEHIND": 8.0,      # a dino's line sits this many times its own thickness behind it, so no bits poke out through its skin
	"WET": 2.5,         # ...this many in the water, or the line dips under the surface and stops short...
	"GEAR_BEHIND": 2.0, # ...and what it wears
	"GEAR": 0.045,      # hats, glasses and such: their line is never thicker than this (m)...
	"CLOTH": 0.075,     # ...outfits...
	"HORN": 0.035,      # ...and horns, whose line...
	"HORN_PUSH": 0.02,  # ...sits just this far back (m), so it touches the horn even seen from the front
	"LEG": 0.04,        # legs have a second, fine line this thick (m), where they cross the body or each other
	"CROWN_PUSH": 0.7,  # a tree's or bush's line sits this far behind it (m): only round the outside
}

const SHADOW := {
	"COLOR": Color("#2f5a2a"),        # a deep grass green, not black
	"STRENGTH": 0.42,                 # how dark at the middle
	"DINO": 0.78,                     # radius under a grown dino (meters, scales with size)
	"TREE": 1.05, "BUSH": 0.95,       # under trees and bushes
	"DECOR": 0.75,                    # × the decor's room (Tune.DECOR radius)
	"EGG": 0.27,
	"FLY_SHRINK": 0.25,               # how fast it shrinks as the dino rises (per meter)
}

const CAMERA := {
	"FOV": 38.0,
	"TARGET": Vector3(-5.0, 1.4, -1.0),  # the whole-garden view (the owner's favorite angle) looks here...
	"DISTANCE": 17.5,                 # ...from this far away...
	"PITCH": 26.0,                    # ...this many degrees from above...
	"YAW": 9.5,                       # ...turned this many degrees...
	"NARROW_X": -2.5,                 # ...and nearer the middle (x) on phones held upright, so the dinos stay in view. (A garden can have its own: "view" in GARDENS, [x, yaw, x upright])
	"MIN_DISTANCE": 6.0, "MAX_DISTANCE": 32.0,   # mouse wheel / + and - zoom
	"MIN_PITCH": 4.0, "MAX_PITCH": 70.0,         # right-drag / R and F tilt
	"YAW_LIMIT": 70.0,                # right-drag / Q and E turn (degrees each way; the garden is open at the front)
	"BOUNDS": Rect2(-13, -11, 26, 25),  # where the view's center can go (x, z)
	"TURN_SPEED": 80.0,               # degrees per second with Q / E or the buttons
	"TILT_SPEED": 40.0,
	"MOVE_SPEED": 9.0,                # m per second with W A S D
	"ZOOM_STEP": 1.12,                # each wheel click
	"DRAG_TURN": 0.3,                 # degrees per pixel of right-drag
	"EDGE": 0.04,                     # mouse this close to a side pans (share of the width)
	"EDGE_SPEED": 6.0,                # m per second
	"FOCUS_VIEW": 1.8,                # zoomed in on a dino: the open space beside its card shows at least this many m of garden top to bottom...
	"FOCUS_VIEW_W": 1.75,              # ...and this many across
	"FOCUS_PITCH": 25.0,              # ...this many degrees from above (and shifted so the dino sits in the open space beside or above its card)
	"FOCUS_WATER": 16.0,              # ...and this much more from above while it's in the water, to see over the bank
	"SMOOTH": 4.0,                    # how quickly the camera eases (higher = snappier)
	"SMOOTH_FLYING": 7.0, "FLYING_BACK": 1.3,   # following a dino that's flying: quicker than that, and from this many times as far
	"GLIDE": 0.92,                    # drag-panning glides on, slowing by this each frame
}

# ---- Card ----
const CARD := {"LOW_NEED": 25.0}

# ---- Colors (the prototype's palette) ----
const COLORS := {
	"teal": {"label": "teal", "hex": "#80a8a0"},
	"red": {"label": "red", "hex": "#c9716b"},
	"orange": {"label": "orange", "hex": "#d69a66"},
	"yellow": {"label": "yellow", "hex": "#d9c070"},
	"lightGreen": {"label": "light green", "hex": "#a7c98a"},
	"forestGreen": {"label": "forest green", "hex": "#5b8763"},
	"blue": {"label": "blue", "hex": "#7797c9"},
	"purple": {"label": "purple", "hex": "#9a86c2"},
	"pink": {"label": "pink", "hex": "#dea3b9"},
	"black": {"label": "black", "hex": "#4a4c52"},
	"white": {"label": "white", "hex": "#eeebe4"},
	"brown": {"label": "brown", "hex": "#9c7458"},
}
# A dino's colors (the owner's rules; Look.paint puts them on):
#   main     its own color
#   wings    much lighter and less colorful (PALE), never plain white
#   tummy    only half as much lighter (TUMMY), or an egg's special second color
#   accent   one of the main color's harmonies (HARMONY), picked when it hatches: the end of the
#            tail (its ball fades on to the wings' color), and fading in on the feet and the tips of frills, crests, spikes and ears
#   band     where it starts on legs, arms, tail and frill: a soft band of the main color, richer (BAND)
#   nails    horns and nails: from white to black (NAILS), as light as the main color, so they never stand out much
const TUMMY := 0.5       # the tummy goes this much of the way from the main color to the wings' (0 to 1)
const TUMMY_SHOWS := {   # …but on a pale dino that would hardly show, so there:
	"APART": 0.08,       # it's about this much lighter than the main color…
	"TO": 0.97,          # …no lighter than this (0 black, 1 white)
	"COLORFUL": 0.35,    # and up to this much less colorful, so next to a pale pink it's nearly cream
	"ALIKE": 0.06,       # an egg's special tummy color this close to the main one (0 to 1) counts as none
}
const HARMONY := [30, 330, 90, 180, 270, 120, 240, 150, 210]   # degrees round the color wheel: analogous (30, 330), square with complementary (90, 180, 270), triadic (120, 240), split (150, 210)
const ACCENT := {
	"SOFT": 0.6,         # this much as colorful as the main color…
	"COLORFUL": 0.3,     # …but at least this colorful (0 to 1), so gray, white and brown dinos get a real color too
	"APART": 0.12,       # analogous ones are this much lighter or darker too, or they'd hardly show
	"LIGHT": [0.67, 0.8],   # as light as the main color, but no darker or lighter than these
}
# The soft band where the accent color starts (ankles, wrists, the tail, along the frill): the main color, richer (Look.rich).
# Where it sits and how wide it is: tools/accents.py.
const BAND := {
	"MORE": 1.35,             # this much more colorful than the main color…
	"COLORFUL": [0.42, 0.8],  # …but at least and at most this colorful (0 to 1), so it always shows and never looks neon
	"DEEPER": 0.04,           # a little darker
	"LIGHT": [0.45, 0.82],    # …within these (0 black, 1 white)
	"AWAY": 0.022,            # its hue leans this far from the accent color's (1 = once round the color wheel)
	"PLAIN": [0.12, 0.3],     # dinos less colorful than this (white, gray, black) get a richer accent color instead
}
const NAILS := ["#f8f5f0", "#e6d5b8", "#94765c", "#2d292d"]   # white, beige, brown, black: a dino's are along these
const NAIL_LIFT := [-0.15, 0.24]   # …no lighter than a black dino, a bit paler than the rest (the owner likes them toward beige)
# TO stays below white, because the sun brightens everything on top.
const PALE := {
	"UP": 0.86,          # this far from the dino's own lightness…
	"TO": 0.91,          # …toward this one (0 black, 1 white)
	"COLORFUL": 0.75,    # and this much of its colorfulness
}

# Curling up to sleep, like a cat: the big head and short neck tip down to
# the side as one piece, chin on the ground. The head/neck numbers must match
# CURL in tools/make_models.py (they move the eyes, horns and wings with the
# body). PLANE = a slanted line through the neck (Blender y, z of a point,
# its direction y, z, and the soft edge) that tells head from body.
const CURL := {"TURN": 0.9, "OUT": 0.22, "DROP": 0.40, "PIVOT_Y": -0.25,
	"PLANE": [-0.10, 0.82, -0.406, 0.914, -0.05, 0.12],
	"PITCH": 0.0, "PITCH_AT": [0.0, 0.0],   # a long neck also tips forward and down round here (y, z)
	"TUCK": 1.25,         # how far the legs fold in
	"SINK": 0.26,         # how far the body lowers onto the ground
	"TAIL_TURN": -1.85,   # the tail swings round the head's side toward the front
	"TAIL_DOWN": -0.95,
	"WING_FOLD": 0.75}     # the wings fold back along the body (radians)   # ...and lies down flat (it normally tilts up)

# The shape of a grown blob (scripts/grown.gd). Its measurements are make_models.py's
# GROWN; HEAD and CHIN are the same numbers there: keep them in step.
const GROWN := {
	"HEAD": 1.08,                            # the whole model is drawn this much bigger, so its head is too
	"CHIN": -0.0186,                         # asleep, its head comes down this much further (minus: less far)
	"BABY": [0.3, 1.0, 0.6],                 # a baby starts to stretch out this far through childhood … until, and by then this much of the way
	"SECONDS": 2.5,                          # growing up, it stretches out all the way in this long
	"EAT": {"HEAD": 0.60, "BOW": 0.21, "FEET": 0.30},   # bending down to the grass (EATING.POSE's names)
	"LINE": 0.14,                            # its ink line sits this far behind it (m; other dinos: Look.DINO_LINE_PUSH)
}

# ---- Species ----
# How big every dino is beside the world around it (the owner's wish: half of what it was, 1.0,
# before sheepy girl came along). Anything that has to fit a dino is measured with this too.
const DINO_SIZE := 0.5
# Being so little: quicker steps, a bit slower over the ground, hops that suit it (1: as when they were big).
# What's made for them (nests, eggs, and these toys) is this much of the size its model was made.
const FITS := {"NEST": 0.65, "EGG": 0.6, "TOYS": {"ball": 0.65, "bounce": 0.65, "run": 0.62, "igloo": 0.65, "sled": 0.65, "lounge": 0.7}}
const LITTLE := {"STEPS": 1.5, "PACE": 0.8, "HOPS": 0.75}

# scale: how big the model shows; speed: walk speed multiplier.
const SPECIES := {
	# model: which 3D model; shape: hint shapes shown in full (0 to 1);
	# fixed_wings: always this wing stage (grows gently with Fly instead);
	# wings_to: at full size (WINGS.FULL_AT) its wings are only as big as others' are
	# at this Fly (the triceratops: bigger ones grow into its frill);
	# mouth: where fruit goes (height, forward, before scaling); curl: its
	# own sleepy curl (CURL's names; make_models.py's CURLS, same numbers).
	# Every model is built on the baby (the owner's baby paintover): a grown
	# blob is the same model, stretched out (GROWN); the triceratops adds
	# its frill and horns. The run dino and swim dino have their own models
	# from the owner's drawings, and Flyno from the owner's concept
	# (flyno_teal.psd: feather crest, angel wings, puffball tail).
	"blob": {"label": "Blob", "scale": 1.2, "model": "blob"},
	"triceratops": {"label": "Triceratops", "scale": 1.26, "model": "triceratops", "wings_to": 46},
	"flyno": {"label": "Flyno", "scale": 1.2, "model": "flyno", "fixed_wings": "big",
		"eat": {"HEAD": 0.46, "PAST": 0.16}},
	"run_dino": {"label": "Run dino", "scale": 1.12, "model": "run_dino", "mouth": Vector2(1.06, 0.86),
		"arm_swing": 0.45,   # its tiny arms swing less than legs do
		"eat": {"HEAD": 0.24, "BOW": 0.0, "FEET": 0.05, "HANDS": true, "UP": 0.95, "IN": 0.3, "STRETCH": 1.8, "HOLD": Vector2(0.69, 0.88), "STOOP": 0.62},
		"curl": {"TURN": 0.85, "OUT": 0.24, "DROP": 0.52, "PIVOT_Y": -0.25,
			"PLANE": [-0.20, 0.96, -0.406, 0.914, -0.06, 0.12], "SINK": 0.30},
		"swing": {"PIVOT": [-0.20, 0.90], "PLANE": [-0.20, 0.96, -0.406, 0.914, -0.12, 0.12]}},
	"swim_dino": {"label": "Swim dino", "scale": 1.28, "model": "swim_dino", "mouth": Vector2(0.87, 0.80),
		"eat": {"HEAD": 0.95, "BOW": 0.14, "FEET": 0.4, "PAST": 0.08},
		"curl": {"TURN": 0.95, "OUT": 0.14, "DROP": 0.20, "PIVOT_Y": -0.25,
			"PLANE": [-0.25, 0.56, -0.30, 0.954, -0.02, 0.26], "PITCH": 0.70, "PITCH_AT": [-0.25, 0.50],
			"SINK": 0.14, "TUCK": 0.4},   # (flippers tuck in less)
		"swing": {"PIVOT": [-0.25, 0.62], "PLANE": [-0.25, 0.56, -0.30, 0.954, -0.02, 0.26]}},
}

# ---- The tail ball ----
# It's the dino's most expressive part: it bounces with the wag, perks up
# when the dino is happy, droops when it's lonely or sleepy, and pops into a
# heart while it's being petted or is very happy.
const TAIL := {
	"HEART_POP": 0.18,        # seconds the ball takes to pop into a heart (and back)
	"HEART_BEAT": 2.4,        # heartbeats per second while it's a heart
	"PERK": 1.15,             # ball size when happy...
	"DROOP": 0.85,            # ...and when affection or rest is low
	"LOW": 25.0,              # "low" for the droop
}

# ---- Growing up and evolving ----
# What a baby trains most over its childhood decides what it grows into.
# Babies already lean toward it: their bodies take on a mix of the hint
# shapes (power, run, swim, fly) by how their training is split, more
# strongly as they grow, and the evolved dino shows its one shape in full.
const EVOLVE := {
	"CHILDHOOD_MIN": 60.0,        # minutes of play from hatching to grown up
	"FAST_CHILDHOOD_MIN": 3.0,    # ...with "Fast growing" on in Settings (for testing)
	"START_SIZE": 0.6,            # a new baby is this big
	"FEED_SECONDS": 0.8,          # each point of Fullness eaten moves growing up this many seconds sooner
	"MIN_SECTIONS": 4,            # exp sections of a stat needed for it to decide an evolution
	"COCOON_SECONDS": 15.0,       # how long an evolving dino stays in its blue cocoon
	"BABY_LEAN": [0.3, 0.85],     # how strongly a baby shows its hints, just hatched → about to grow up
	"INTO": {"power": "triceratops", "fly": "flyno", "run": "run_dino", "swim": "swim_dino"},
	"GRADE_BONUS": {"blob": "stamina"},   # grade raised on growing up when nothing stood out
}
# Second evolutions (scripts/evolved.gd, DinoData.leaning; the shapes: tools/trike_evolutions.py).
# A triceratops, a grown blob, a swim dino, a run dino or a flyno keeps changing with what it trains: toward Swim, Fly, Run or Power, or a bit
# of each. How much shows = how far its training has turned it that way × how old it is.
const LEANING := {
	"SPECIES": ["triceratops", "blob", "swim_dino", "run_dino", "flyno"],
	"STATS": ["swim", "fly", "run", "power"],
	"STEP": 0.006,               # each section of exp turns it this much of the way that's left toward its stat (about 115 sections, 14 levels, to get halfway)
	"AGE": [0.33, 1.5],          # years: it shows least at the first (about when they grow up), and fully from the second
	"YOUNG": 0.35,               # …and this much of it shows then
	"FAST": 10.0,                # with "Fast growing" on in Settings (for testing): turns this many times as fast, and age doesn't matter
	"SHOWS": 0.08, "FULL": 0.75, # the dino card mentions it from here, and calls it evolved from here
	"TALLER": {"triceratops": {"swim": 0.14, "fly": 0.24, "run": 0.22, "power": 0.24},   # m: how much higher its horns and frill, or its crest, reach then (the zoomed-in camera and its portrait leave room)
		"blob": {"swim": 0.16, "fly": 0.38, "run": 0.24, "power": 0.0},
		"swim_dino": {"swim": 0.36, "fly": 0.0, "run": 0.0, "power": 0.02},
		"run_dino": {"swim": 0.0, "fly": 0.24, "run": 0.42, "power": 0.12},
		"flyno": {"swim": 0.0, "fly": 0.03, "run": 0.05, "power": 0.08}},
	"SLOWLY": 0.25,              # the shape itself changes this much a second at most, so it's never sudden
}
const GRADE_ORDER := ["E", "D", "C", "B", "A", "S"]

# ---- Personality ----
const TRAITS := ["social", "curious", "playful", "shy", "brave", "bossy"]
# Bossy is rare: most dinos hatch with little of it (rolled as randf()^POW * MAX).
const BOSSY_ROLL := {"POW": 2.2, "MAX": 0.95}
# How personality grows, shows and passes on (dino_data.gd "Personality",
# scripts/nature.gd). A trait starts to show at LEAN[0] and shows fully at LEAN[1].
# Games with the ball and pounces (scripts/play.gd).
const POUNCE := {
	"NOTICE": 8.0, "NOTICE_PLAYFUL": 6.0,   # m: how near a dino notices a ball you throw or kick; playful ones farther
	"MOOD": [0.25, 0.7],         # chance it's in the mood to fetch: anyone, plus this much for how playful it is
	"HALF_HEARTED": 0.5,         # …or else that it runs after it for a bit and gives you a look ("what now?")
	"SECOND": 0.3,               # someone else does that as well
	"FOR_A_BIT": [0.9, 1.6],     # s of running before it loses interest
	"WAITS": 8.0,                # s it waits for you to throw it again
	"ROUNDS": [4, 8],            # times it'll bring it back before it's played out: from … at most
	"RUN": 1, "AFFECTION": 3.0, "REST": 2.0,   # each time
	"GIVES_UP": 12.0,            # s of running after a ball it can't catch
	"POUNCE_FROM": [1.3, 3.2],   # m: how far off it pounces from
	"POUNCES": 0.7,              # chance it pounces when playing by itself
	"MISSES": 0.3,               # chance the ball squirts away
	# Creeping up on each other: chance each idle moment, times how playful it is.
	"STALK": 0.10, "STALK_GAP": 50.0, "STALK_REACH": 11.0,
	"NOTICED": 0.25,             # chance the other one's known all along
	"POUNCE_FRIENDS": 2.5, "THEN_TAG": 0.5,
	"TAG_POUNCE": 0.5,           # catching someone at tag with a pounce, not a tap
	# The crouch: chest down (rad), the rest of it (m), the head up again (rad), the wiggle (rad, a second).
	"BOW": 0.28, "LOW": 0.05, "HEAD": 0.12, "WIGGLE": 0.17, "WIGGLES": 2.6,
}

# What dinos do with the decorations (pastimes.gd). CHANCE: how likely in an
# idle moment, times (0.5 + how much of each LIKES trait shows) and up to twice
# that when bored. LIVE: which of NATURE.FROM it counts as.
const PASTIMES := {
	"castle": {"CHANCE": 0.112, "LIKES": {"playful": 0.9, "curious": 0.6}, "LIVE": "castle", "AFFECTION": 4, "EXP": {"power": 1},
		"POUNCE": 0.25,          # how likely it's squashed first (playful and bossy dinos more, shy ones less)
		"PATS": 5, "MENDS_S": 12.0},   # pats to build it; seconds a squashed one left alone takes to be mended
	"snowman": {"CHANCE": 0.096, "LIKES": {"shy": 0.9, "playful": 0.6, "social": 0.4}, "LIVE": "snowman", "AFFECTION": 4,
		"BONK": 0.35, "SECONDS": [8.0, 13.0], "REST": 1.0},   # BONK: how likely it's a bonk rather than a sit-down
	"igloo": {"CHANCE": 0.096, "LIKES": {"playful": 0.9, "shy": 0.4, "social": 0.4}, "LIVE": "peekaboo", "AFFECTION": 4, "EXP": {"stamina": 1},
		"BOOS": 3, "NOTICED": 7.0, "FRIENDS": 1.5, "NAP_BELOW": 60.0},   # NAP_BELOW: tapped with less Rest than this, it goes in for a nap
	"sled": {"CHANCE": 0.096, "LIKES": {"brave": 0.9, "playful": 0.7}, "LIVE": "sled", "AFFECTION": 5, "EXP": {"stamina": 1},
		"LOOPS": [3.4, 2.8, 2.2, 1.7], "ROUNDS": 2, "SPEED": 5.2},   # LOOPS: how wide a circle (m, the first with room); m/s
	"lounge": {"CHANCE": 0.112, "LIKES": {"shy": 0.4, "bossy": 0.5, "social": 0.2}, "LIVE": "lounge", "AFFECTION": 3,
		"SECONDS": [10.0, 16.0], "REST": 1.2},   # REST: a second
	"statue": {"CHANCE": 0.096, "LIKES": {"brave": 0.7, "bossy": 0.8, "playful": 0.3}, "LIVE": "statue", "AFFECTION": 4, "EXP": {"stamina": 1},
		"POSES": 3, "HOLD": [1.6, 2.4], "NOTICED": 7.0},
	"bell": {"CHANCE": 0.056, "NEAR": 9.0, "STEP": 0.24, "HANGS": 0.74, "LIVE": "bell", "AFFECTION": 4, "EXP": {"power": 1}},   # STEP: the shrine's floor; HANGS: from where it hangs down to where a head meets it
}

const WISHES := {
	"OPEN": 2,                 # at most this many dinos wishing in a garden at a time
	"FIRST_AFTER": 14.0,       # seconds after a garden opens before the first
	"NEXT_AFTER": 45.0,        # …and between one dino's idea and the next
	"PETS": 6,                 # how many pets "lots of pets" is
	"PAL_AT": 15.0,            # friendly enough to wish for each other's company
	"DECOR_COINS": 150,        # enough to buy something new for the garden
	"COINS": 50, "AFFECTION": 20, "BOND": 2.0,   # when one comes true
	"TREAT_EVERY": 5,          # every so many wishes from the same dino: a heart fruit too
	"SHOW": 6.0, "EVERY": [22.0, 40.0],   # seconds the thought bubble shows, and until it's back
	"SAY_GAP": 60.0,           # petting it says the wish in words, at most this often
	"ANYONE": 0.15,            # how likely any wish is, before what the dino's like
	# say: after its name. likes: which traits make it likelier.
	"KINDS": {
		"swim": {"icon": "🌊", "say": "wants to go swimming today", "hint": "Tap Go, or drop it in the water.", "likes": {"curious": 0.4, "playful": 0.3}},
		"fly": {"icon": "🪽", "say": "wants to practice flying today", "hint": "Tap Go to send it up.", "likes": {"brave": 0.8}},
		"play": {"icon": "🎉", "say": "wants to play today", "hint": "Tap Go for a zoom round the garden.", "likes": {"playful": 0.8, "social": 0.3}},
		"pets": {"icon": "🤗", "say": "would love lots of pets today", "hint": "%d more pets to go.", "likes": {"social": 0.8, "shy": 0.7}},
		"game": {"icon": "🎮", "say": "wants to play a minigame with you", "hint": "Any of the games will do.", "likes": {"playful": 0.7, "curious": 0.4}},
		"race": {"icon": "🏁", "say": "wants to race today", "hint": "Any race. It doesn't have to win!", "likes": {"brave": 0.9, "bossy": 0.4}},
		"tree": {"icon": "🌳", "say": "wants to bonk a tree today", "hint": "Tap Go, or tap a tree.", "likes": {"bossy": 0.8, "brave": 0.3}},
		"fruit": {"icon": "🍎", "say": "is dreaming of a %s", "hint": "Feed it one. Any size!", "likes": {"curious": 0.3, "shy": 0.3}},
		"dress": {"icon": "🎀", "say": "wants to wear something else today", "hint": "Put anything on it from the Wear page.", "likes": {"bossy": 0.6, "social": 0.3}},
		"pal": {"icon": "💛", "say": "wants to see %s today", "hint": "Tap Go, or set one down beside the other.", "likes": {"social": 0.9, "shy": 0.4}},
		"miss": {"icon": "💛", "say": "misses %s", "hint": "", "likes": {"social": 0.7, "shy": 0.7}},
		"fetch": {"icon": "🏐", "say": "wants to play fetch today", "hint": "Hold the ball and fling it.", "likes": {"playful": 0.9}},
		"bounce": {"icon": "🤸", "say": "wants to go bouncing today", "hint": "Tap Go, or tap the trampoline.", "likes": {"playful": 0.7}},
		"run": {"icon": "🏃", "say": "wants a good workout today", "hint": "Tap Go, or tap the treadmill.", "likes": {"brave": 0.6, "bossy": 0.3}},
		"castle": {"icon": "🏰", "say": "wants to play in the sand today", "hint": "Tap Go, or tap the sandcastle.", "likes": {"playful": 0.7, "curious": 0.5}},
		"snowman": {"icon": "⛄", "say": "wants to visit the snowman", "hint": "Tap Go, or tap the snowman.", "likes": {"shy": 0.7, "social": 0.4}},
		"sled": {"icon": "🛷", "say": "wants a sled ride today", "hint": "Tap Go, or tap the sled.", "likes": {"brave": 0.8, "playful": 0.4}},
		"lounge": {"icon": "😌", "say": "wants to put its feet up today", "hint": "Tap Go, or tap a chair, towel or bench.", "likes": {"shy": 0.4, "bossy": 0.6}},
		"dance": {"icon": "💃", "say": "wants to dance today", "hint": "Tap Go to send it to the music.", "likes": {"social": 0.4, "playful": 0.6}},
		"lap": {"icon": "⏱", "say": "wants to run a lap of the track", "hint": "Tap Go, or drop it on the track.", "likes": {"brave": 0.8}},
		"cards": {"icon": "🔮", "say": "wonders what the cards say", "hint": "Take it to the Fortune Teller.", "likes": {"curious": 0.9}},
		"tend": {"icon": "🌱", "say": "wants to help a plant grow today", "hint": "Tap Go, or tap a plant that's growing.", "likes": {"social": 0.4, "curious": 0.4, "shy": 0.5}},
		"decor": {"icon": "🪴", "say": "wants to see something new in the garden", "hint": "Place anything from Decorate.", "likes": {"curious": 0.9}},
	},
}

const NATURE := {
	"LEAN": [0.25, 0.75],
	# Raising: what each thing nudges, before it slows down near the top. The
	# others drift back toward how the dino was born meanwhile (DRIFT), so what
	# you do most is what it becomes.
	"FROM": {
		"pet": {"social": 0.004, "shy": -0.002}, "hand_fed": {"social": 0.005}, "hello": {"social": 0.002}, "huddle": {"social": 0.006},
		"play": {"playful": 0.012}, "tag": {"playful": 0.006, "social": 0.003}, "bounce": {"playful": 0.004}, "ball": {"playful": 0.004}, "fetch": {"playful": 0.006, "social": 0.002}, "pounce": {"playful": 0.005}, "castle": {"playful": 0.004, "curious": 0.003}, "snowman": {"social": 0.004}, "peekaboo": {"playful": 0.005}, "lounge": {"shy": -0.002}, "minigame": {"playful": 0.012}, "prank": {"playful": 0.005},
		"fly": {"brave": 0.012}, "race": {"brave": 0.012}, "won": {"brave": 0.010}, "bout": {"brave": 0.015}, "comfort": {"brave": 0.008}, "bash": {"brave": 0.003}, "jog": {"playful": 0.004}, "flutter": {"brave": 0.004}, "sled": {"brave": 0.006}, "statue": {"brave": 0.004}, "bell": {"brave": 0.003, "curious": 0.003},
		"inspect": {"curious": 0.003}, "explore": {"curious": 0.012}, "paddle": {"curious": 0.006}, "float": {"shy": -0.002, "social": 0.002}, "track": {"curious": 0.008}, "new_garden": {"curious": 0.03}, "strange_food": {"curious": 0.010},
		"tend": {"social": 0.003, "curious": 0.002}, "coaxed": {"shy": -0.012, "curious": 0.004}, "soothed": {"shy": -0.008}, "scared": {"shy": 0.004}, "lonely": {"shy": 0.004},
	},
	"BABY": 2.5,                 # childhood counts this much more
	"PER_HOUR": [0.08, 0.30],    # at most this much for each trait in an hour of play: grown, a baby
	"DRIFT": 0.6,
	"MARKS": [0.5, 0.7, 0.9],    # passing one of these up, you're told
	"WORDS": {"social": "friendlier 💛", "curious": "more curious 🔍", "playful": "more playful 🎈", "shy": "shyer 🌱", "brave": "braver 🦁", "bossy": "bossier 😤"},
	# Babies: this much from a parent (one or the other for each trait), the rest their own…
	"INHERIT": 0.6, "INHERIT_WOBBLE": 0.08,
	"SURPRISE": 0.125, "SURPRISE_UP": 0.3,   # …and now and then a trait neither of them has much of
	"MANNER": [0.35, 0.04],      # its strongest trait shows this much, and stands out this much: that's its manner (races)
	# What it gets up to (nature.gd): chances each idle moment, times how much the trait shows.
	"TIRED": 30.0, "HUNGRY": 25.0,   # Rest or Fullness under this: not in the mood
	"TELL_GAP": 40.0,            # s between saying what dinos you haven't chosen are up to
	"INSPECT": [0.015, 0.22], "INSPECT_REACH": 12.0,      # sniffing at things: anyone, plus this much for curious ones
	"NEWS_S": 600.0, "NEWS_CHANCE": 0.7, "NEWS_REACH": 20.0,   # something you placed is news for this long
	"CLING": 0.30,               # shy: goes to stay beside its favorite
	"STARTLE": 1.0, "STARTLE_GAP": 45.0,                  # shy: hides at a sudden noise
	"LEAD": 0.07, "LEAD_GAP": 100.0, "LEAD_REACH": 13.0,  # brave: leads friends somewhere far
	"COAX": 0.12, "COAX_GAP": 80.0,                       # brave: talks a shy one into something
	"PRANK": 0.06, "PRANK_FROM": 0.35, "PRANK_GAP": 120.0,   # two playful ones: BOO!
	"HOG": 0.06, "HOG_FROM": 0.45, "HOG_GAP": 180.0, "HOG_S": 26.0,   # bossy: claims a nest
	"OBJECT": 0.35, "GIVE_IN": 0.55,                      # ...someone near objects (every 2 s); it gives in
	"GREET_AFTER": 2.2, "GREET_GAP_S": 300.0, "GREET_FROM": 0.4,   # s after you arrive; not again for a while; how friendly to come running
	# Trust: a shy dino's comes with its Bond (0: wary, 1: adores you).
	"TRUST": [35.0, 65.0], "WARY_BELOW": 0.25, "SHY_FROM": 0.5,
}

# ---- Faces (scripts/dino_face.gd; models from tools/make_faces.py) ----
# Most dinos look the way they always have: round eyes and no mouth. The more
# one trait stands out from its others, the likelier it has special eyes or a
# mouth, of a kind that goes with that trait (`traits`; `odds`: for anyone).
const FACES := {
	"STANDS_OUT": [0.12, 0.25],   # its strongest trait this far above its average: hardly a leaning … a clear one
	"EYES_CHANCE": [0.05, 0.85], "MOUTH_CHANCE": [0.08, 0.75],   # …and how often it then has special eyes / a mouth
	"LEAN": 12.0,                 # how much its traits decide which kind, next to luck
	"EYES": {
		"round": {"label": "round eyes", "odds": 0.0, "traits": {"curious": 1.2}},
		"sleepy": {"label": "sleepy eyes", "odds": 1.4},
		"cheerful": {"label": "cheerful eyes", "odds": 0.15, "never": ["caret", "frown"], "traits": {"social": 1.4, "playful": 1.2}},
		"shy": {"label": "shy eyes", "odds": 0.1, "traits": {"shy": 2.2}},
		"brave": {"label": "bold eyes", "odds": 0.1, "traits": {"brave": 2.2, "bossy": 0.5}},
	},
	"MOUTHS": {
		"none": {"label": "", "odds": 0.0},
		"vee": {"label": "a tiny smile", "odds": 0.3, "traits": {"social": 1.4, "curious": 0.8}},
		"smile": {"label": "a smile", "odds": 0.2, "traits": {"playful": 1.8, "social": 1.0}},
		"caret": {"label": "a tiny frown", "odds": 0.15, "traits": {"shy": 1.0, "brave": 0.9}},
		"frown": {"label": "a frown", "odds": 0.1, "traits": {"bossy": 0.8, "brave": 0.6}},
		"squiggle": {"label": "a squiggly mouth", "odds": 0.15, "traits": {"shy": 1.8, "curious": 0.4}},
		"wobbly": {"label": "a wonky mouth", "odds": 0.15, "traits": {"curious": 1.5, "playful": 0.5}},
	},
}

# Grumpy moments and bullying. Dinos are never cruel, but they can be
# bothered by each other and drift apart. A bossy dino that really doesn't
# get along with another may push it around; a brave dino or the target's
# friend may step in and stand up for it.
const MEAN := {
	"BOTHER_CHANCE": 0.05,      # an idle tired or grumpy dino near a noisy one (dancing, bouncing, running) gets bothered...
	"BOTHER_REST": 40.0,        # (tired: Rest below this)
	"BOTHER_NEAR": 5.0,         # m
	"BOTHER": -3.0,             # ...friendship
	"TEASE_BELOW": -10.0,       # friendship under this: a trip gets a snicker, not a giggle
	"TEASE": -2.0,
	"BULLY_BOSSY": 0.65,        # bossy at least this...
	"BULLY_AT": -30.0,          # ...and friendship at most this ("Not getting along")...
	"BULLY_CHANCE": 0.08,       # ...each idle moment, if the target's in reach...
	"BULLY_REACH": 12.0,        # m
	"BULLY_COOLDOWN": 150.0,    # s between a bully's pushes
	"BULLY_AFFECTION": -6.0,    # the target's Affection
	"BULLY_SOUR": -4.0,         # friendship (if nobody steps in)
	"SULK_S": 10.0,             # how long the target sulks (droopy, slow) afterwards
	"DEFEND_REACH": 10.0,       # m: who might step in...
	"DEFEND_FRIENDS_AT": 30.0,  # ...the target's Friends...
	"DEFEND_BRAVE": 0.5,        # ...or a brave dino...
	"DEFEND_CHANCE": 0.55,      # ...this likely (more the braver)
	"BACK_DOWN": 0.6,           # the bully backs down this likely (more for brave defenders; else a huffy stand-off)
	"DEFEND_FRIENDS": 8.0,      # friendship between target and defender
	"DEFEND_SOUR": -5.0,        # between bully and defender
	"BRAVE_UP": 0.02,           # standing up makes a dino a little braver...
	"BOSSY_DOWN": 0.03,         # ...and being stood up to a bully a little less bossy
}

# ---- A dino's life (scripts/life.gd) ----
const LIFE := {
	"YEAR_MIN": 180.0,           # a dino year: this many minutes of play with it in the garden you're in
	"LIFESPAN": [4.0, 8.0],      # years it lives with a Bond of 0 … 100 (usual care lands around 5 to 7)
	"OLD_FROM": 0.8,             # the last fifth of its life it shows its age…
	"OLD_WALK": 0.72,            # …walks at this speed
	"OLD_SLEEPY": 1.35,          # …and gets sleepy this much faster
	"GROWS": 0.03, "GROWS_MOST": 0.12,   # grown dinos get this much bigger a year, up to this much
	"CHECK_S": 3.0,              # how often the garden looks whether somebody's big day has come
	"FRIEND_AT": 55.0,           # Good friends come to a birthday (and help a dino come back)
	"PARTY_FRIENDS": 3, "CAKE_FULLNESS": 6.0, "PARTY_FRIENDSHIP": 5.0, "PARTY_BOND": 3.0, "PARTY_AFFECTION": 15.0,
	"REBORN_BOND": 60.0,         # with "Passing on" switched on: it takes this much Bond to come back
	"REBORN_STATS": 0.1,         # the reborn baby starts with this share of each stat…
	"REBORN_BOND_KEPT": 0.6,     # …and of its Bond
	"EGG_S": 45.0,               # seconds until its egg hatches (rocking helps)
	# Bond (hidden): care adds to it, at most PER_HOUR; a need below NEGLECT_BELOW costs some.
	"BOND_PER_LOVE": 0.05, "BOND_PER_FOOD": 0.02, "PER_HOUR": 15.0, "NEGLECT_BELOW": 15.0, "NEGLECT_PER_MIN": 0.15,
}
const SAVE := {"EVERY": 5.0, "BACKUPS": 4, "BACKUP_DAYS": 6}   # seconds between saves; the newest backups kept, and days with one each


# ---- Eggs ----
# Sold in the shop (restocked every few minutes) and won as race prizes.
# Priced by rarity: common colors are cheap and
# turn up often, rare ones cost more and turn up less (weight). A mix of two
# colors, a two-tone egg (a second color for the pale parts: it shows as
# speckles) and a special finish each add to the price. The baby that hatches
# keeps all of it.
# Every egg hatches into its own tint of its color: hue, colorfulness and
# brightness each nudged by up to this much (hue in turns, the others ×/±),
# as unlike the dinos you have as TRIES tries find. Laid eggs: BRED of it, so a
# family stays recognizable. Grays (black, white) get a hint of a color (GRAY).
const TINT := {"HUE": 0.042, "SAT": 0.32, "VALUE": 0.09, "BRED": 0.5, "GRAY": 0.11, "TRIES": 8}
# A new game: two eggs, about to hatch (seconds each has left; rocking them helps).
const STARTER_EGGS := [16.0, 30.0]
# Who hatches: a name nobody has yet.
const NAMES := ["Bean", "Sprout", "Pebble", "Mochi", "Bloop", "Tater", "Nibs", "Pudding", "Gumdrop", "Sprinkle", "Waffles", "Biscuit",
	"Pip", "Clover", "Dumpling", "Noodle", "Pickle", "Button", "Toffee", "Maple", "Truffle", "Peanut", "Muffin", "Marbles", "Crumpet",
	"Tofu", "Radish", "Fig", "Olive", "Poppy", "Juniper", "Hazel", "Acorn", "Chestnut", "Pumpkin", "Turnip", "Parsnip", "Kiwi", "Mango",
	"Papaya", "Lychee", "Plum", "Quince", "Cocoa", "Nougat", "Taffy", "Jellybean", "Doodle", "Squiggle", "Widget", "Gizmo", "Pogo",
	"Bongo", "Banjo", "Kazoo", "Ziggy", "Dottie", "Freckles", "Boots", "Mittens", "Pockets", "Bubbles", "Puddle", "Drizzle", "Breezy",
	"Comet", "Cosmo", "Luna", "Nova", "Stardust", "Moss", "Fern", "Pinecone", "Twig", "Cricket", "Bumble", "Peaches", "Snickerdoodle",
	"Ravioli", "Gnocchi", "Pretzel", "Bagel", "Scone", "Custard", "Tapioca", "Wobbles", "Chonk", "Smidge", "Tuppence", "Binky"]
const EGGS := {
	"HATCH_SECONDS": 120.0,      # an egg hatches this long after it's set down...
	"ROCK_SOONER": 12.0,         # ...each rock (tap it) makes it this many seconds sooner...
	"MAX_SOONER": 0.95,          # ...up to this share of its time
	"RARITY": {
		"common": {"label": "Common", "price": 250, "weight": 5.0},
		"uncommon": {"label": "Uncommon", "price": 400, "weight": 3.0},
		"rare": {"label": "Rare", "price": 600, "weight": 1.5},
		"mix": {"label": "Rare mix", "price": 800},
	},
	"COLOR_RARITY": {"brown": "common", "orange": "common", "yellow": "common", "lightGreen": "common",
		"blue": "common", "teal": "common", "red": "uncommon", "pink": "uncommon", "purple": "uncommon",
		"forestGreen": "uncommon", "black": "rare", "white": "rare"},
	"RARE_MIX_CHANCE": 1.0 / 5.0,    # an egg is a mix of two colors
	"TWO_TONE_CHANCE": 1.0 / 8.0,    # an egg is two-tone
	"TWO_TONE_PRICE": 500,
	# Finishes: Pearl has the soft drifting colors of the inside of a shell; Opal is pearl with glitter that flashes where
	# the light catches it. (Saves and share codes call them "shiny" and "jewel", their first names: keep those.)
	"FINISHES": {
		"plain": {"label": "", "price": 0, "chance": 0.0},
		"shiny": {"label": "Pearl", "icon": "🐚", "baby": "What a pearly baby! 🐚", "price": 600, "chance": 1.0 / 10.0},
		"jewel": {"label": "Opal", "icon": "✨", "baby": "What a glittering baby! ✨", "price": 900, "chance": 1.0 / 16.0},
	},
}
const FINISH_IDS := {"plain": 0.0, "shiny": 1.0, "jewel": 2.0}   # the shader's numbers

# ---- Races ----
# Like the prototype: speed comes from the race's stat, the boost bar from
# Stamina compared with it, and every race is shown at about the same length
# whatever the stats (only how they compare matters). Hold Space or the boost
# button to boost; empty the bar and your dino is winded until it refills.
const RACE := {
	# Speed grows with the stat on a gentle curve, (stat + SOFT) ^ CURVE: what
	# counts is how many times better you are. Twice a rival's stat is about 15%
	# faster, five times is about 38%.
	"SOFT": 30.0, "CURVE": 0.2,
	"HOLD_BOOST": 0.5,           # +50% speed while boosting
	"HOLD_SECONDS": 6.0,         # seconds of boost in a full bar when Stamina = the rivals' skill...
	"HOLD_CURVE": 0.4,           # ...(4 times theirs: ×1.7; a quarter: ×0.6)
	"MIN_HOLD": 1.6,             # ...never shorter than this...
	"MAX_HOLD": 12.0,            # ...or longer than this
	"DRAIN_SPEED": 1.0 / 1.05,   # how fast the bar empties while boosting
	"REFILL_VS_DRAIN": 1.1,      # and refills this much faster when you let go
	"WINDED_SPEED": 0.8,         # emptied it: 80% speed until the bar is full again
	"FINAL_DASH": 0.85,          # rivals spend whatever's left after this share of the course
	"AI": {                      # how each rival style boosts (from, start when this full, stop at)
		"all-rounder": [0.1, 0.6, 0.2],
		"steady": [0.2, 0.4, 0.05],
		"sprinter": [0.0, 0.7, 0.3],
	},
	"PACE_VARIANCE": 0.12,       # random pace swings of up to ±12%...
	"PACE_CHANGE": [2.0, 4.0],   # ...every few seconds
	"FORM_SPEED": 0.05,          # each race, everyone has a slightly good or bad day: ±5% speed
	"FORM_STAMINA": 0.15,        # ±15% stamina
	"CARE_SHIFT": 0.8,           # a well-fed, rested, happy dino is more likely to be on form
	"MIN_FULLNESS": 15.0,        # too hungry to race below this
	"REST_COST": 5.0,            # what a race costs
	"FULLNESS_COST": 8.0,
	# Exp goes by the way it takes, so long races are worth their time (the owner's idea).
	"PIECE_EXP": 2,              # exp sections for each piece of the course, in that piece's stat...
	"WIN_STAT_EXP": 1,           # ...plus this in the race's own stat for winning
	"STAMINA_EXP": 0.5, "STAMINA_LEAST": 2,   # Stamina for each piece, and at least
	"PLACE_COINS": [1.0, 0.5, 0.25, 0.1],   # share of the race's coins by place
	"LANE_W": 2.4,               # meters between lanes
	"LINGER": 5.0,               # seconds after you finish before the rest are placed
}

# Timing presses in races (⬆: the Up arrow, W, or the on-screen button).
const RACE_SKILL := {
	# Run: jump each log. Miss one and you trip.
	"JUMP_S": 0.42,              # how long a jump stays in the air (matches the hop)
	"PERFECT_M": 0.5,            # log this close to the middle of the jump = a nice jump...
	"NICE_BURST_S": 0.7,         # ...worth a little burst of speed for this long
	"TRIP_S": 0.9,               # tripped: slowed this long...
	"TRIP_SPEED": 0.45,          # ...to this share of its speed
	# Fly: every ring gives a burst; ⬆ right as you go through doubles it.
	"RING_BURST_S": 1.0,
	"BURST_SPEED": 0.3,          # bursts (rings, nice jumps): +30% speed
	"RING_WINDOW_S": 0.3,        # press this close (before or after) to the ring
	"RING_PERFECT": 2.0,         # a perfect ring's burst lasts this many times longer
	# The ring's flying-fast burst (racer.gd `rush`), just for show: it spins
	# (SPIN_S a turn; twice, quicker, for a perfect ring; the show lasts SECONDS or
	# PERFECT_S however long the burst of speed is), wings swept back, stretched
	# out nose first, with streaks rushing past; the camera moves in
	# (CLOSER, a share of its distance) as its view widens (FOV).
	"RUSH": {"SECONDS": 0.45, "PERFECT_S": 0.65, "SPIN_S": 0.38, "PERFECT_SPIN_S": 0.29, "SWEEP": 0.95, "DIVE": 0.2, "STRETCH": 0.16, "STREAKS": 12, "FOV": 10.0, "CLOSER": 0.34},
	# Power: run up to the ball and shove it, again and again. Power sets
	# how far each shove sends it; ⬆ just before you reach it adds oomph.
	"KICK": 4.0,                 # meters a shove sends the ball (at the field's average Power)
	"RUN_UP": 1.6,               # running up to the ball, × the race's usual pace
	"CLIMB_SPEED": 0.6,          # climbing the wall, × the race's usual pace
	"SHOVE_PAUSE": 0.2,          # a breath after each shove
	"OOMPH_S": 0.35,             # press within this many seconds before reaching the ball...
	"OOMPH": 1.35,               # ...and the shove goes this much farther
	"BOOST_KICK": 1.15,          # boosting shoves a bit farther; winded ones fall short
	"WINDED_KICK": 0.75,
	# Swim: stroke on the beat (⬆ as the button pulses). Each stroke on the
	# beat glides you forward; strokes in a row build a streak that glides
	# farther. Miss a beat or stroke off it and the streak starts over.
	"BEAT_S": 0.6,               # seconds between strokes (two beats of the race music: tools/make_music.py)
	"BEAT_WINDOW_S": 0.15,       # this close to the beat counts
	"GLIDE": 0.08,               # speed from one stroke on the beat (+8%)...
	"GLIDE_STEP": 0.03,          # ...plus this per stroke in the streak...
	"GLIDE_MAX_STREAK": 5,       # ...up to this streak (+23%)
	"RIVAL_BEAT": 0.55,          # how often rivals hit each beat
	# Rivals: how often they time it right (and miss a log).
	"RIVAL_PERFECT": 0.35,
	"RIVAL_TRIP": 0.12,
}

# Special moves, one for each kind of dino (E, ↓ or the button). Its meter fills
# as you race (all of it in FILL of a course, sooner for good timing: TIMING
# each) and lasts LASTS of the race's usual time. "skill": what it's best at: there it's HOME
# faster, anywhere else AWAY. Rivals from the Rival races up have theirs too.
# What each does besides: race.gd (_use_special, and where r.special is checked).
const SPECIAL := {"FILL": 0.42, "TIMING": 0.02, "LASTS": 0.075, "SECONDS": [1.5, 3.6], "HOME": 0.48, "AWAY": 0.17, "KICK": 1.6,
	# Sky Glide's wings: so many beats, how long each takes, then a glide; how far they swing (round MIDDLE: a flyno's stand up tall at rest) and tilt, and how much each beat lifts it (m).
	"GLIDE": {"BEATS": 3, "BEAT_S": 0.44, "HOLD_S": 0.75, "MIDDLE": -0.32, "SWING": 0.8, "TILT": 0.28, "LIFT": 0.15},
}
const SPECIALS := {
	"blob": {"name": "Roly-Poly", "skill": "", "speed": 0.26, "color": "#ffcb1f",
		"about": "Tucks in and tumbles along anywhere, and its boost bar fills right up."},
	"triceratops": {"name": "Horn Charge", "skill": "power", "color": "#ff6f78",
		"about": "Head down and charging: best with a ball to shove or a wall to climb. Nothing trips it."},
	"flyno": {"name": "Sky Glide", "skill": "fly", "color": "#c765f2",
		"about": "One long glide on wide wings: best in the air, where every ring is perfect. Over land it sails above the logs."},
	"run_dino": {"name": "Stampede", "skill": "run", "color": "#35d583",
		"about": "A thundering sprint: best on foot, where it smashes straight through the logs."},
	"swim_dino": {"name": "Dolphin Dive", "skill": "swim", "color": "#2fc4ea",
		"about": "Leaps and dives like a dolphin: best in the water, with every stroke on the beat. On land it belly-slides."},
}

# 🏛️ The Colosseum: bonking, mostly Power. Two dinos
# clash head to head; the harder bonk pushes the meeting point toward the
# other's edge. A dino pushed to the edge teeters there and is only out if
# it loses the next clash too. Each tier is five bouts in a row; lose one and
# the run ends. Your stamina carries over between bouts (BOUT_REFILL back).
# (The prototype's Bonk Ring, same numbers.)
# The bonk (racer.gd's `act`; the Colosseum): the head rears back on the neck,
# then swings down into the other dino, whose head snaps back as it's knocked
# off its feet. Angles in radians (+ = nose down), times in seconds.
const BONK := {
	"REAR": 0.55, "REAR_LEAN": 0.14,     # winding up: how far the head tips back, and the body leans
	"DOWN": 0.62, "DOWN_LEAN": 0.12,     # the hit: how far the head swings down
	"STRIKE": 0.10,                      # the swing itself takes this long
	"STOP": 0.07,                        # both freeze this long as it lands
	"HOLD": 0.14,                        # the bonker keeps its head down this long after
	"SNAP": 0.60, "SNAP_LEAN": 0.30,     # knocked back: the head snaps back and the body tips up
	"AIR": 0.34, "HEIGHT": 0.42,         # …off its feet this long, this high (m)
	"SQUASH": 0.16,                      # …and squashes this much as it lands
	"NAP_DROOP": 0.4,                    # power-napping: the head hangs this far
	"SOFTEST": 0.35,                     # the gentlest knock is this share of the hardest
}
# How the head turns on the neck (make_models.py's SWING, same numbers: keep
# them in step). PIVOT (y, z), PLANE like CURL's; A, B: how far the models'
# swing_a / swing_b shapes go at full. Per species: Tune.SPECIES "swing".
# Dinos with a model of their own (DinoData.look), worn over their species:
# model: the .glb; accent: the pale parts; dark: the lower legs. SHADES: how
# far they go up on the forehead (height, back, tip in radians) and how fast.
# FACES: which way it looks in its portrait (the smirk's side).
# The Run and Swim rivals (tools/make_rivals.py): before / after: parts that
# show until it's fond of you / from then on (names starting like this);
# swap: parts that take turns, race by race (Nettle's eyepatch); sleeps: its
# eyes are shut till then; hops: a part that hops when it's excited. REVEAL:
# just: drops that fly for a moment as it shows its other side, and later
# whenever it's in the mode named in just_when. REVEAL:
# how it shows its other side after its fifth race ("drum": a drum roll
# first, "soft": it just happens, "nap": it drops off to sleep).
const LOOKS := {
	"thistle": {"model": "thistle", "wings": "#c4b9f3", "dark": "#5049ab", "SHADES": [0.235, 0.10, -0.42], "SHADES_S": 1.1, "FACES": -0.55, "BIG_WINGS": true, "REVEAL": "drum"},
	"burr": {"model": "burr", "wings": "#dfd9a0", "FACES": 0.5, "REVEAL": "nap"},
	"nettle": {"model": "nettle", "wings": "#f3b598", "FACES": 0.5, "REVEAL": "drum", "swap": ["Paint_PatchR", "Paint_PatchL"]},
	"teasel": {"model": "teasel", "wings": "#fbd9a6", "FACES": 0.5, "REVEAL": "soft", "before": ["Ink_BrowStern", "Ink_MouthStern"], "after": ["Ink_BrowHappy", "Ink_MouthHappy"]},
	"sundew": {"model": "sundew", "wings": "#f2aabf", "FACES": 0.5, "REVEAL": "drum", "before": ["Ink_Sleep"], "sleeps": true, "hops": "Paint_Frog"},
	# The top Power and Fly rivals (tools/make_top_rivals.py).
	"holly": {"model": "holly", "horns": "#f6f3ee", "wings": "#cfe6c6", "FACES": -0.55, "REVEAL": "soft", "before": ["Paint_Was", "Plain_Was", "Ink_Was"], "after": ["Paint_Now", "Plain_Now", "Ink_Now"]},
	"edelweiss": {"model": "edelweiss", "FACES": 0.5, "REVEAL": "drum", "before": ["Paint_Was", "Plain_Was", "Ink_Was"], "after": ["Paint_Now", "Plain_Now", "Ink_Now"], "just": "Paint_Just", "just_when": "fly"},
}
const HEAD_SWING := {"PIVOT": [-0.12, 0.74], "PLANE": [-0.10, 0.82, -0.406, 0.914, -0.12, 0.12], "A": 0.4, "B": 0.4}

# 🌸 The race plaza's garden square (tools/bake_plaza.gd).
const PLAZA := {
	"PETALS": 44,               # drifting down at once
}

const COLOSSEUM := {
	"TIERS": [   # scales: the rivals' Power in each bout; coins: a win's coins
		{"id": "beginner", "label": "Beginner", "icon": "🥉", "scales": [6, 14, 26, 42, 62], "coins": [40, 55, 70, 90, 120]},
		{"id": "novice", "label": "Novice", "icon": "🥈", "scales": [90, 130, 180, 240, 310], "coins": [130, 160, 200, 240, 290]},
		{"id": "intermediate", "label": "Intermediate", "icon": "🥇", "scales": [360, 440, 530, 640, 770], "coins": [320, 380, 450, 530, 620]},
		{"id": "champion", "label": "Champion", "icon": "👑", "scales": [920, 1090, 1280, 1480, 1700], "coins": [700, 800, 920, 1060, 1250]},
	],
	# The five opponents in order (Bramble last): name, color, what they do
	# once out of stamina ("push" on softly, or "nap"), and their habit in words.
	"LINEUP": [
		["Tadpole", "yellow", "push", "scrappy: pushes on when tired"],
		["Puddles", "lightGreen", "nap", "patient: takes power naps"],
		["Moss", "forestGreen", "push", "stubborn: pushes on when tired"],
		["Juniper", "purple", "nap", "patient: takes power naps"],
		["Bramble", "brown", "push", "meek, but he never gives up"],
	],
	# Clearing a tier the first time (per dino) wins these.
	"PRIZES": {
		"beginner": {"fruit": {"heart": 1, "dragon_pitaya": 1}},
		"novice": {"egg": {"two_tone": true}, "fruit": {"dragon_pitaya": 2}},
		"intermediate": {"egg": {"finish": "shiny"}, "fruit": {"dragon_golden": 3}},
		"champion": {"egg": {"finish": "jewel", "two_tone": true}, "fruit": {"dragon_moon": 5}},
	},
	"BOUT_REFILL": 0.5,         # between bouts, stamina refills by this share of the full bar
	"LOSS_COINS": 0.25,         # a lost bout still pays this share
	"EDGE": 100.0,              # the ring's edge, measured from the middle
	"PUSH": 160.0,              # how far one clash would push if one side had all the force…
	"MAX_SHIFT": 40.0,          # …but no single clash pushes more than this
	"MOMENTUM": 0.3,            # +30% force per clash won in a row…
	"MOMENTUM_MAX": 3,          # …for up to this many
	"POWER_EFFECT": 0.9,        # how much a Power edge counts (lower = more upsets)
	"VARIANCE": 0.5,            # each bonk up to ±50% harder or softer
	"FORM_POWER": 0.08,         # a good or bad day: ±8% Power…
	"FORM_STAMINA": 0.15,       # …±15% Stamina (tilted by care, like races)
	"BIG_BONK_CHANCE": 0.12,    # now and then a bonk lands extra hard…
	"BIG_BONK": 1.7,            # …this many times harder…
	"BEHIND_AT": 0.4,           # …twice as likely once pushed past this share of the way back
	"BEHIND_MULT": 2.0,
	"STAMINA_PER_BONK": 0.2,    # stamina each bonk uses, × this bout's level (the rival's Power), the same for both
	"SOFT": 20.0,               # (added to both sides' Power and Stamina: a brand-new dino still has a chance)
	"TIRED_FORCE": 0.55,        # out of stamina and pushing on: bonks this hard
	"NAP_CLASHES": 2,           # a rival's power nap lasts this many clashes…
	"NAP_REFILL": 0.35,         # …each giving back this share of stamina
	"MASH_REFILL": 0.04,        # your power nap: each tap gives back this share…
	"MASH_PER_CLASH": 0.4,      # …at most this much per clash
	"NAP_NUDGE": 0.5,           # a nudge on a napping dino pushes this share of PUSH…
	"TIRED_NUDGE": 0.75,        # …× this if the nudger is worn out too
	"MAX_CLASHES": 18,          # then time's up: whoever holds more of the ring wins
	"WIND_UP": 0.42, "CHARGE": 0.24, "IMPACT": 0.72, "SETTLE": 0.22,   # seconds, as watched
	"RING_R": 3.1,              # the mat's radius in meters
	"HEELS": 0.58,              # pushed all the way, its middle is this far inside the edge (heels right on it)
	"GAP": 0.24,                # between clashes each stands this far (m) from where they meet
	"STEP_BACK": 0.14,          # …and steps back this much more to wind up
	"KNOCK_PAST": 0.3,          # a knocked-back dino flies up to this much farther, then steps in again
	"OUT_PAST": 1.05,           # out of the ring: it lands this far past the edge, on the lower ring
	# The koi: each swims round its own oval. [its middle x, z, half its width, half its depth (m), size, way round (1 or -1)]
	"KOI_SPEED": 0.55,          # m a second
	"KOI": [[0, 0.2, 6.9, 5.2, 0.9, 1], [0, 0.3, 6.2, 4.6, 0.8, 1], [0, 0.3, 7.3, 5.6, 0.95, -1], [0, 0.2, 6.0, 4.7, 0.75, -1],
		[0, 0.3, 6.5, 4.9, 0.85, 1], [0, 0.2, 7.1, 5.5, 0.8, -1], [-3.4, 5.6, 1.5, 0.7, 0.8, 1], [3.4, 5.8, 1.5, 0.7, 0.85, -1],
		[0, 5.2, 1.0, 0.55, 0.75, 1], [-6.9, 1.0, 0.8, 1.7, 0.75, 1], [6.9, 0.8, 0.8, 1.6, 0.8, -1]],
	"MIN_FULLNESS": 15.0,
	"REST_COST": 6.0,           # what a bout costs
	"FULLNESS_COST": 8.0,
	"POWER_EXP": 2, "WIN_POWER_EXP": 1, "STAMINA_EXP": 1,
}

# Cups: each level has a cup per event, five races from easy to hard. The
# first race is open; winning one opens the next. Winning a cup's last race
# the first time wins its prize. Intermediate cups open once that event's
# Beginner cup is won; the Mixed cup once all four Beginner cups are.
# scales: the rivals' best stat in each race (their others are OTHERS of it:
# everyone has a specialty); coins: a win's coins in each.
# Raceway island (scripts/raceway.gd), where races are run.
const RACEWAY := {
	"HOVER": 1.1,                # flying racers go this high over their path (m)
	# Off the top of the Waterfall Slide: a dino with any Fly at all glides down
	# (one with none swims down it). [with hardly any Fly, with BEST_AT or more]
	"LEAP": {
		"BEST_AT": 1000.0,       # Fly for the longest leap (half as good at a quarter of this)
		"RUN_OUT": [2.0, 14.0],  # it comes down this far past the foot of the falls (m along the course)
		"SPEED": [0.04, 0.14],   # it goes this much faster in the air
		"UP": [1.1, 2.3],        # a spring off the top, this high (m)…
		"UP_BY": 0.42,           # …over this share of the way
		"CAMERA": {"BACK": 3.4, "SIDE": -7.6, "UP": 1.7, "AHEAD": 0.6,   # from out over the sea, so you see the falls and its wings…
			"TILL": 0.62, "SWING_S": 0.6},   # …till this far across; how long it takes to swing round (s)
		"WINGS_AT": [8.0, 45.0],  # Fly where it glides on held-out wings; below, it flaps for all it's worth
	},
	"FOAM": 0.15,                # foam round whatever's in the water: this much wider than it (m)
	"MIST": 9.0,                 # puffs of spray per metre where the Waterfall Slide lands (the gardens' falls: Tune.SPRAY.PER_M)
	"FLAG_EVERY": 7.0,           # flags (or balloons) down both sides of a race's way, this far apart (m)
	"NEXT_S": 4.5,               # the "Next" sign comes up this long before a new piece (s)
	"HOOP": 4.6,                 # the hoops' size (m from the middle)
	"CAMERA": {"BACK": 5.9, "SIDE": 1.3, "UP": 3.3, "AHEAD": 3.6},   # behind your dino (m)
	"MAP_FOV": 24.0,             # the view of the whole island before a race
	"OWN_RIVALS": [6.0, 1.0],    # a race of your own: rivals at least this good, else this × your dino
	# Your dinos against each other: how far apart they are is squeezed (1: not at
	# all, 0: all the same speed), so a champion and a beginner still make a race.
	"FAMILY_SQUEEZE": 0.2, "FAMILY_COINS": 0.5, "FAMILY_FRIENDS": 3.0, "FAMILY_LINGER": 14.0,
	"OWN_COINS": 0.28,           # …and coins per meter for winning it
	# Each cup's courses: [where it starts, the way each turntable points].
	# Ways: meadow → wall or cave, quarry → clouds or bridge, cliffs → falls or
	# canyon, lagoon → sea or shore; after the last one it goes home.
	# One for all five races, or a list they go through.
	"COURSES": {
		"beginner_run": [["meadow", []]], "beginner_power": [["quarry", []]], "beginner_fly": [["cliffs", []]], "beginner_swim": [["lagoon", []]],
		"rival_power": [["quarry", []], ["quarry", []], ["meadow", ["wall"]], ["quarry", []], ["meadow", ["wall"]]],
		"rival_fly": [["cliffs", []], ["cliffs", []], ["quarry", ["clouds"]], ["cliffs", []], ["quarry", ["clouds", "canyon"]]],
		"rival_run": [["meadow", []], ["meadow", []], ["lagoon", ["shore"]], ["meadow", []], ["lagoon", ["shore", "cave"]]],
		"rival_swim": [["lagoon", []], ["lagoon", []], ["cliffs", ["falls"]], ["lagoon", []], ["cliffs", ["falls", "sea"]]],
		"toprival_run": [["lagoon", ["shore"]], ["meadow", ["cave"]], ["cliffs", ["canyon", "shore"]], ["lagoon", ["shore", "cave"]], ["meadow", ["cave", "bridge"]]],
		"toprival_swim": [["cliffs", ["falls"]], ["cliffs", ["canyon"]], ["quarry", ["bridge", "falls"]], ["cliffs", ["falls", "sea"]], ["quarry", ["clouds", "falls"]]],
		"toprival_fly": [["quarry", ["clouds"]], ["cliffs", ["canyon"]], ["meadow", ["wall", "clouds"]], ["meadow", ["cave", "clouds"]], ["quarry", ["clouds", "canyon"]]],
		"toprival_power": [["meadow", ["cave"]], ["quarry", []], ["lagoon", ["sea", "wall"]], ["meadow", ["wall"]], ["lagoon", ["shore", "wall"]]],
		"intermediate_run": [["lagoon", ["shore"]], ["meadow", ["cave"]]],
		"intermediate_power": [["meadow", ["wall"]], ["meadow", ["cave"]]],
		"intermediate_fly": [["quarry", ["clouds"]], ["quarry", ["bridge"]]],
		"intermediate_swim": [["cliffs", ["falls"]], ["cliffs", ["canyon"]]],
		"intermediate_mixed": [["quarry", ["bridge", "falls"]], ["cliffs", ["canyon", "shore"]], ["lagoon", ["sea", "wall"]], ["meadow", ["cave", "bridge"]], ["quarry", ["clouds", "falls"]]],
		"expert_run": [["meadow", ["cave", "bridge"]], ["lagoon", ["shore", "cave"]], ["cliffs", ["canyon", "shore"]]],
		"expert_power": [["lagoon", ["shore", "wall"]], ["lagoon", ["sea", "wall"]]],
		"expert_fly": [["meadow", ["cave", "clouds"]], ["quarry", ["clouds", "canyon"]], ["meadow", ["wall", "clouds"]]],
		"expert_swim": [["quarry", ["bridge", "falls"]], ["cliffs", ["falls", "sea"]], ["quarry", ["clouds", "falls"]]],
		"grand_mixed": [["lagoon", ["shore", "cave", "bridge"]], ["meadow", ["wall", "clouds", "falls"]], ["cliffs", ["canyon", "sea", "wall"]], ["cliffs", ["falls", "sea", "wall"]], ["quarry", ["clouds", "falls", "sea"]]],
	},
	# Courses with a name of their own (others are named after the ways they take).
	"NAMES": [
		["Meadow Dash", "meadow", []], ["Boulder Bowl", "quarry", []], ["Breezy Glide", "cliffs", []], ["Lily Paddle", "lagoon", []],
		["Up and Over", "meadow", ["wall"]], ["Down the Burrow", "meadow", ["cave"]], ["Head in the Clouds", "quarry", ["clouds"]], ["Bridge and Breeze", "quarry", ["bridge"]],
		["Big Splash", "cliffs", ["falls"]], ["Swoop and Swim", "cliffs", ["canyon"]], ["Beach Day", "lagoon", ["shore"]], ["Salty Socks", "lagoon", ["sea"]],
		["Rock and Rope", "meadow", ["cave", "bridge"]], ["Out of the Dark", "meadow", ["cave", "clouds"]], ["Climb and Fly", "meadow", ["wall", "clouds"]],
		["Sky to Sea", "quarry", ["clouds", "falls"]], ["Rope to Rapids", "quarry", ["bridge", "falls"]], ["The Big Swoop", "quarry", ["clouds", "canyon"]],
		["Canyon Coast", "cliffs", ["canyon", "shore"]], ["Slide and Tide", "cliffs", ["falls", "sea"]],
		["Salt and Stone", "lagoon", ["sea", "wall"]], ["Sandstone Scramble", "lagoon", ["shore", "wall"]], ["Tide and Tunnel", "lagoon", ["shore", "cave"]],
		["The Long Way Round", "meadow", ["wall", "clouds", "falls"]], ["Dino Marathon", "lagoon", ["shore", "cave", "bridge"]],
		["Champion Circuit", "quarry", ["clouds", "falls", "sea"]], ["Island Loop", "cliffs", ["canyon", "sea", "wall"]], ["Waves and Walls", "cliffs", ["falls", "sea", "wall"]],
	],
}
# The audience in the raceway's stands and the Colosseum (scripts/crowd.gd).
const CROWD := {
	"SIZE": 0.65,          # how big a grown dino in the stands is
	"BABIES": 0.16,        # this share of them are little ones
	"FULL": 0.9,          # how many of the raceway's seats are taken…
	"COLOSSEUM": 0.6,      # …and of the Colosseum's
	"INK": 1.7,            # their ink line
	"NEAR_END": 22.0,      # they start cheering when your dino's this close to the finish (m)
	"SEEN": 85.0,          # during a race they're only drawn this near the camera (m): easier on phones
	"IDLE": 0.12,          # how lively they are just watching
}
const CUPS := {
	"LEVELS": [
		{"id": "beginner", "label": "Beginner", "icon": "🌱", "events": ["run", "swim", "fly", "power"],
			"scales": [8, 22, 42, 70, 105], "coins": [30, 45, 60, 80, 110], "pace": 3.4},   # (pace: about how fast races run, meters a second)
		# One-on-one with a rival (who: CAST), one for each event here. Each
		# opens once that event's Beginner cup is won. Wins open things in
		# the shop (CAST "opens"). Beat one in all five and that event's Top
		# rival turns up, tougher.
		{"id": "rival", "label": "Rivals", "icon": "⚔️", "events": ["run", "swim", "fly", "power"], "rival": {"run": "burr", "swim": "nettle", "fly": "thistle", "power": "bramble"},
			"scales": [150, 220, 320, 450, 600], "coins": [90, 120, 160, 210, 280], "pace": 3.6},
		{"id": "intermediate", "label": "Intermediate", "icon": "⭐", "events": ["run", "swim", "fly", "power", "mixed"],
			"scales": [150, 210, 290, 390, 510], "coins": [140, 180, 230, 290, 360], "pace": 4.0},
		# "needs": the level whose cup of the same kind (or the cup named) opens it.
		{"id": "toprival", "label": "Top rivals", "icon": "👑", "events": ["run", "swim", "fly", "power"], "rival": {"run": "teasel", "swim": "sundew", "fly": "edelweiss", "power": "holly"}, "needs": ["rival"],   # (stronger than the Expert cups, under the Grand Tour's last: the owner's wish)
			"scales": [700, 860, 1040, 1250, 1500], "coins": [250, 300, 360, 430, 540], "pace": 4.2},
		{"id": "expert", "label": "Expert", "icon": "🔥", "events": ["run", "swim", "fly", "power"], "needs": ["intermediate"],
			"scales": [580, 700, 830, 980, 1150], "coins": [280, 340, 410, 490, 600], "pace": 4.4},
		{"id": "grand", "label": "Grand Tour", "icon": "🏆", "events": ["mixed"], "needs": ["intermediate", "mixed"],
			"scales": [980, 1130, 1300, 1490, 1700], "coins": [380, 470, 570, 690, 850], "pace": 4.7},
		# Races of your own: you flip the turntables.
		{"id": "custom", "label": "Your own", "icon": "🔀", "events": ["free", "family"], "scales": [10], "coins": [0], "pace": 4.0},
	],
	"EVENTS": {
		"run": {"label": "Run", "icon": "💨", "stat": "run", "about": "Mostly running: jump the logs."},
		"swim": {"label": "Swim", "icon": "🌊", "stat": "swim", "about": "Mostly swimming: stroke on the beat."},
		"fly": {"label": "Fly", "icon": "🪽", "stat": "fly", "about": "Mostly flying: dash through the rings."},
		"power": {"label": "Power", "icon": "💪", "stat": "power", "about": "Mostly Power: push the ball to the goal, climb."},
		"mixed": {"label": "Mixed", "icon": "🏅", 
			"about": "A bit of everything."},
		"family": {"label": "Friendly race", "icon": "🏡", "about": "Your own dinos and friends' dinos, side by side."},
		"free": {"label": "Your own", "icon": "🔀", "about": "Flip the turntables and make your own race."},
	},
	# Prizes for winning a cup's last race (the first time, per dino). Eggs:
	# "two_tone", "rare" (black or white), "mix", "finish": "shiny" (Pearl) / "jewel" (Opal).
	"PRIZES": {
		"beginner_run": {"egg": {"two_tone": true}},
		"beginner_swim": {"fruit": {"heart": 2}},
		"beginner_fly": {"egg": {"rare": true}},
		"beginner_power": {"egg": {"finish": "shiny"}},
		"rival_power": {"egg": {"finish": "shiny", "two_tone": true}, "fruit": {"heart": 1}},
		"rival_fly": {"egg": {"finish": "shiny", "mix": true}, "fruit": {"heart": 1}},
		"rival_run": {"egg": {"finish": "shiny", "two_tone": true}, "fruit": {"heart": 1}},
		"rival_swim": {"egg": {"finish": "shiny", "mix": true}, "fruit": {"heart": 1}},
		"toprival_run": {"egg": {"finish": "jewel", "two_tone": true}, "fruit": {"heart": 2}},
		"toprival_swim": {"egg": {"finish": "jewel", "mix": true}, "fruit": {"heart": 2}},
		"toprival_fly": {"egg": {"finish": "jewel", "mix": true}, "fruit": {"heart": 2}},
		"toprival_power": {"egg": {"finish": "jewel", "two_tone": true}, "fruit": {"heart": 2}},
		"intermediate_run": {"egg": {"finish": "shiny", "two_tone": true}},
		"intermediate_swim": {"egg": {"finish": "jewel"}},
		"intermediate_fly": {"egg": {"finish": "jewel", "two_tone": true}},
		"intermediate_power": {"egg": {"finish": "shiny", "rare": true}},
		"expert_run": {"egg": {"finish": "jewel", "rare": true}},
		"expert_swim": {"egg": {"finish": "jewel", "mix": true}},
		"expert_fly": {"egg": {"finish": "jewel", "rare": true, "two_tone": true}},
		"expert_power": {"egg": {"finish": "jewel", "mix": true, "two_tone": true}},
		"grand_mixed": {"egg": {"finish": "jewel", "mix": true, "two_tone": true}, "fruit": {"heart": 5}},
		"intermediate_mixed": {"egg": {"finish": "jewel", "mix": true, "two_tone": true}, "fruit": {"heart": 3}},
	},
	# The champion's jacket, in all twelve colors, comes only from the toughest
	# contests there are: a win in a cup's fifth race, or clearing the
	# Colosseum's Champion tier. The two hardest have two colors each, one
	# per win.
	"JACKETS": {
		"expert_run": ["orange"], "expert_swim": ["pink"], "expert_fly": ["yellow"], "expert_power": ["brown"],
		"toprival_run": ["forestGreen"], "toprival_swim": ["white"], "toprival_fly": ["purple"], "toprival_power": ["lightGreen"],
		"grand_mixed": ["black", "teal"], "colosseum_champion": ["red", "blue"],
	},
	# Rivals by event (style decides how they boost). At the last race of the
	# Intermediate cups they're the event's own kind of dino.
	"RIVALS": {
		"run": [["Pebble", "brown", "all-rounder"], ["Juniper", "purple", "steady"], ["Dash", "yellow", "sprinter"], ["Clementine", "orange", "steady"]],
		"swim": [["Marina", "blue", "all-rounder"], ["Puddles", "lightGreen", "steady"], ["Tadpole", "yellow", "sprinter"], ["Bubbles", "pink", "all-rounder"]],
		"fly": [["Wren", "blue", "all-rounder"], ["Puffin", "white", "steady"], ["Zephyr", "orange", "sprinter"], ["Gust", "purple", "all-rounder"]],
		"power": [["Bramble", "brown", "all-rounder"], ["Moss", "forestGreen", "steady"], ["Brick", "red", "sprinter"], ["Cobble", "yellow", "steady"]],
		"mixed": [["Bramble", "brown", "all-rounder"], ["Wren", "blue", "sprinter"], ["Marina", "pink", "steady"], ["Dash", "yellow", "all-rounder"]],
		"free": [["Pebble", "brown", "all-rounder"], ["Moss", "forestGreen", "steady"], ["Dash", "yellow", "sprinter"], ["Wren", "blue", "all-rounder"]],
	},
	"TOP_SPECIES": {"run": ["run_dino"], "swim": ["swim_dino"], "fly": ["flyno"], "power": ["triceratops"],
		"mixed": ["run_dino", "flyno", "swim_dino", "triceratops"], "free": ["blob"]},
	"STYLE_STAMINA": {"all-rounder": 1.0, "steady": 1.2, "sprinter": 1.05},   # rivals' Stamina vs their speed stat
	# Bramble, the first rival (the owner's bramble.psd): a pale brown
	# triceratops with a meek little frown, a plaster on one horn and a gold
	# bandana that's been mended (the owner's picks: keep it this subtle), a bit
	# smaller than most (BUILD). In the Beginner races and the Colosseum's
	# Beginner tier he's still a baby: a blob nearly grown (BABY_GROW) and
	# leaning hard toward Power (its frill and horn buds showing: EVOLVE.BABY_LEAN,
	# as much of the shape as shows), smaller than the grown blobs he faces.
	"BRAMBLE": {"color": "#948775", "tummy": "", "accent": 330, "wear": {"neck": "mended_bandana:yellow"},
		"BUILD": 0.95, "BABY_BUILD": 0.88, "BABY_GROW": 0.95},
	# Everyone you can race one-on-one (LEVELS' "rival"). NAME: rename them
	# here (and in their accessory's "about"). look: Tune.LOOKS. style: how
	# they boost in the cups they join ("joins": the Intermediate and Expert
	# cups of their kind, instead of the sprinter). boost: their stats are
	# this much over the race's scale. opens: race won (0-4) -> what it opens
	# in the shop. accent: their accent color (from HARMONY).
	# Riff (the owner's drawing and name, concepts/rival; "thistle" in the code and in saves, his first name): an edgy looking flyno in
	# black-rimmed shades with a permanent smug smirk, friendlier than he seems.
	# The Run and Swim ones: concepts/run_swim_rivals. Holly and Edelweiss:
	# concepts/fly_power_rivals.
	"CAST": {
		"bramble": {"NAME": "Bramble", "boost": 1.08, "opens": {0: "bandana_dots", 2: "bandana_stripes", 4: "bandana_checks"}},
		"thistle": {"NAME": "Riff", "species": "flyno", "color": "#7779cc", "tummy": "#b4a8ea", "accent": 30, "look": "thistle", "style": "sprinter", "joins": "fly", "boost": 1.05, "opens": {2: "slick_shades"}},
		"burr": {"NAME": "Burr", "species": "run_dino", "color": "#a9a661", "tummy": "", "accent": 330, "look": "burr", "build": 0.9, "style": "sprinter", "joins": "run", "boost": 1.05, "opens": {2: "nose_bandage"}},
		"nettle": {"NAME": "Nettle", "species": "swim_dino", "color": "#c8605a", "tummy": "", "accent": 30, "look": "nettle", "style": "sprinter", "joins": "swim", "boost": 1.05, "opens": {2: "eyepatch"}},
		"teasel": {"NAME": "Teasel", "species": "run_dino", "color": "#e58c4f", "tummy": "", "accent": 270, "look": "teasel", "style": "steady", "boost": 1.05, "opens": {2: "sweatband"}},
		"sundew": {"NAME": "Sundew", "species": "swim_dino", "color": "#93bd9c", "tummy": "", "accent": 210, "look": "sundew", "style": "steady", "boost": 1.05, "opens": {2: "lily_pad"}},
		"holly": {"NAME": "Holly", "species": "triceratops", "color": "#5f9c78", "tummy": "", "accent": 330, "look": "holly", "build": 0.9, "style": "steady", "boost": 1.05, "opens": {2: "holly_sprig"}},
		"edelweiss": {"NAME": "Edelweiss", "species": "flyno", "color": "#a9b6cd", "tummy": "", "accent": 180, "look": "edelweiss", "build": 1.04, "style": "steady", "boost": 1.05, "opens": {2: "flying_cap"}},
	},
	"OTHERS": {"mixed": 0.72, "one": 0.55},   # rivals' other stats: in the Mixed races and Grand Tour, and in races mostly about one
	# What a rival says, each as [their words, for the speech bubble; what
	# they do or how it looks, on its own line under it ("" for nothing)]:
	# before each race ("meet"; "fond" once you've beaten them in all five),
	# when you win it ("again": once they've shown you their other side), when
	# they win; and the news when their races open.
	"RIVAL_LINES": {
		"bramble": {
			"meet": [["Oh. Um. Hi. I practised a lot.", ""], ["Ready! I think.", "Bramble tied his bandana twice."], ["That's… a really tall wall.", "Bramble gulps."],
				["I ate a whole peach for this.", ""], ["This is my best one.", "Bramble takes a big breath."]],
			"fond": [["You came back! I mean… hi.", ""]],
			"won": [["Good race…", "Bramble sniffles and wipes his nose with his bandana."], ["I almost had it.", "Bramble's frown gets a little frownier."],
				["Next time…", "Bramble kicks a pebble."], ["You're really good at this.", "Bramble hides behind his bandana."], ["Can we race again? Please?", "Bramble's frown isn't so frowny any more."]],
			"lost": [["I… I won?", "Bramble checks the board twice."], ["I won! I won!", "Bramble is so happy he forgets to frown. Almost."]],
			"opens": "⚔️ Bramble wants a rematch! His rival races are open."},
		"thistle": {
			"meet": [["Try to keep up.", ""], ["Back for more? Bold.", ""], ["Love the wings. Shame about the timing.", ""],
				["I barely even warmed up.", "He's been here since sunrise."], ["Don't you dare go easy on me.", "%s straightens his shades."]],
			"fond": [["Oh good, it's you! I mean… whatever.", ""], ["I saved you the good lane. Don't mention it.", "No, really. He'd like you not to mention it."]],
			"won": [["Huh. Not bad.", "%s might be looking right at you. With those shades, who can tell?"], ["I had something in my eye.", "He was wearing sunglasses."],
				["You want shades like mine? Fine. But I had them first.", ""], ["Okay. That was kind of amazing.", "%s's smirk is starting to look a lot like a smile."], ["…Okay. You've earned this.", "%s takes a deep breath, and slides his shades up."]],
			"again": [["Same time tomorrow? …No reason.", ""], ["You're getting good at beating me.", "He doesn't seem to mind one bit."]],
			"lost": [["Don't feel bad. I do this all the time.", "He practised all week."], ["There's snacks, if you want. Whatever.", "%s saved you a spot at the snack table."],
				["Too easy.", "%s fluffs up his chest and hopes you don't notice he's out of breath."]],
			"opens": "🕶️ Somebody in sunglasses has been watching you fly… %s's rival races are open!"},
		"burr": {
			"meet": [["Are we starting? Did we start? I started!", "%s has already run three laps."], ["You're my favorite! After running. No, before running! Tied!", ""], ["I'm so fast today. Watch! Did you see? I'll do it again!", "%s has a burr stuck to each foot."],
				["I didn't sleep AT ALL. I was too excited!", "%s is vibrating slightly."], ["Last one! Unless we do more. Can we do more?", "%s's tail is just a blur."]],
			"fond": [["YOU'RE HERE! Again! Best day!", "%s runs a circle round you. Then another."]],
			"won": [["That was AMAZING! You went ZOOM!", "%s isn't sure who won, and doesn't mind."], ["AGAIN AGAIN AGAIN!", ""], ["Do you want my bandage? I've got lots! You can be fast like me!", "%s sticks one on you anyway."],
				["You're SO good! Teach me! Teach me now!", ""], ["That was the best race EVER, and tomorrow we should do it agai…", "%s finally sits still. And is fast asleep."]],
			"again": [["I had a NAP and now I'm even FASTER!", "You still won."], ["Can I sit next to you? I'll sit still. For a bit.", "Four seconds."]],
			"lost": [["I WON? I WON! Did you see? Let's do it again so you can see!", ""], ["You nearly had me! Your turn to win next!", "%s means it, too."]],
			"opens": "🩹 Something small and very excited wants to race you… %s's rival races are open!"},
		"nettle": {
			"meet": [["Arr! That's MY lane!", "They're all her lanes."], ["Captain %s, at your service. Well. At mine.", ""], ["I once raced a whale. Nearly won, too.", "It was a rock."],
				["No splashing the captain.", "%s splashes you."], ["This one's for all the treasure!", "%s has drawn a map. It leads to the finish line."]],
			"fond": [["Ahoy, first mate! Yes, you. I've decided.", ""]],
			"won": [["I LET you win. Captains do that.", "%s claps louder than anyone."], ["The wind was against me!", "There was no wind."], ["Take an eyepatch. Every crew needs a uniform.", ""],
				["Best two out of… how many is it now?", "%s's patch is on the other eye. Nobody says anything."], ["Fine. You've earned the truth.", "%s takes off the patch. Both eyes are fine. She just likes it."]],
			"again": [["Beaten by my own first mate! I'm so proud.", ""], ["Don't tell anyone about the eye.", "Everyone knows about the eye."]],
			"lost": [["Victory! Swab something!", ""], ["You swim like a true pirate. A slow one.", "%s saved you half her snack."]],
			"opens": "⚓ Somebody in a very big hat says this is her pond… %s's rival races are open!"},
		"teasel": {
			"meet": [["I've planned my breathing.", ""], ["You're four seconds early. Good.", "%s writes that down."], ["I timed my nap. Twelve minutes, exactly.", ""],
				["You beat Burr. I've seen the numbers.", "%s has seen them many times."], ["Today I run a perfect race.", "%s checks the stopwatch. Then checks it again."]],
			"fond": [["No stopwatch today. …Maybe a small one.", ""]],
			"won": [["{gap}", ""], ["Interesting. I'll need a new chart.", "%s is almost smiling. Almost."], ["Wear a sweatband. It saves 0.2 seconds.", "It does not."],
				["Again. For science.", "%s's tail gives a very small wag."], ["My time was… oh. I forgot to press it.", "%s was having too much fun."]],
			"again": [["No idea how fast that was. Wasn't it great?", ""], ["I've been timing how long I smile. It's going up.", ""]],
			"lost": [["As calculated.", "%s does a tiny victory hop when she thinks you aren't looking."], ["Your start was better than mine. I noticed.", ""]],
			"opens": "👑 Somebody has been timing you from the stands… %s, the top Run rival, wants a race!"},
		"sundew": {
			"meet": [["Zzz… oh. Did we start?", "The frog says no."], ["Mm. Nice splashing.", "Her eyes are shut."], ["Wake me at the finish.", ""],
				["I had a dream about this race. You were in it.", "%s won't say who won."], ["Zzz…", "The frog looks you up and down, and nods."]],
			"fond": [["I stayed awake for this!", "The frog is very proud."]],
			"won": [["Mm? Oh. Well swum.", "%s hasn't noticed the race is over."], ["You made waves. Lovely ones.", ""], ["Have a lily pad. Good for naps.", "The frog stays with her."],
				["Zzz… faster… zzz…", "The frog writes something down."], ["Oh! So that's what you look like!", "%s is wide awake, and thrilled."]],
			"again": [["That was even better with my eyes open.", ""], ["Look at all the water! Has it always been this blue?", ""]],
			"lost": [["Did I win? How nice.", "The frog takes a bow."], ["Zzz…", "%s swam the whole way asleep."]],
			"opens": "👑 Something is drifting down the lane, fast asleep… %s, the top Swim rival, wants a race!"},
		"holly": {
			"meet": [["How lovely to meet you. After you, please.", ""], ["I've brought biscuits for afterwards.", "%s also brought the picnic table. By herself."], ["Bramble speaks so highly of you.", "Bramble waves from behind a tree."],
				["I do hope I didn't dent the wall.", "%s dented the wall."], ["Do tell me if I push too hard.", "%s nudges a boulder out of your way. With one toe."]],
			"fond": [["You're here! I saved you the biggest biscuit.", "%s hasn't even straightened her bow."]],
			"won": [["Beautifully done. Do have a biscuit.", ""], ["Oh, well pushed!", "%s stamps her feet politely. The ground shakes."], ["You simply must have a sprig of holly. I insist.", ""],
				["Goodness. Next time I shall have to try.", "She means it kindly. Probably."], ["Oh… oh dear… ha! HA HA HA!", "%s laughs so hard she snorts, and her bow goes all crooked."]],
			"again": [["Well won! Ha! Oh, pardon me. HA!", "%s snorts again."], ["I haven't laughed like this in years.", "Her bow is crooked. She leaves it that way."]],
			"lost": [["Thank you, that was such fun.", "%s isn't even out of breath."], ["Shall we go again? Do finish your biscuit first.", ""]],
			"opens": "👑 You've been sent a very polite invitation… %s, the top Power rival, would love a race!"},
		"edelweiss": {
			"meet": [["I remember this wind when it was a breeze.", ""], ["Chin up, eyes forward. Never look down.", "He says it twice."], ["I taught young Riff everything he knows.", "Riff is pretending not to listen."],
				["In my day the clouds were higher. And uphill.", ""], ["One more flight, then. Straight there, straight back.", "%s is looking very hard at the horizon."]],
			"fond": [["Ah, my wingmate! You'll tell me when it's over?", "%s stands a little closer to you than he used to."]],
			"won": [["Fine flying! I was saving my knees.", ""], ["You've a touch of the old days about you.", "%s's moustache twitches. That's high praise."], ["Every ace needs a proper cap. Take one.", ""],
				["Fast? Of course I'm fast. I was on my way down.", "%s changes the subject."], ["I'm terrified of heights. There! I've said it.", "%s pulls down his goggles. So that's why he's so fast: he wants to land."]],
			"again": [["Is it over? Are we down? Oh, marvelous.", ""], ["I looked down today. Only once. It was rather pretty.", ""]],
			"lost": [["Experience, my dear. And a great wish to land.", ""], ["You'll have me one day soon. I feel it in my feathers.", ""]],
			"opens": "👑 Riff's old teacher has been watching the sky… %s, the top Fly rival, wants a race!"},
	},
}
