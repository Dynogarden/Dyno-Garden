extends Node
## Every tuning number in one place, each with a short note, like the
## prototype's named settings objects. Values match the 2D prototype unless
## a note says otherwise. Change a number here and the whole game follows.

const STATS := ["swim", "fly", "run", "power", "stamina"]
const NEEDS := ["affection", "rest", "fullness"]
const STAT_MAX := 4000
const NEED_MAX := 100.0

# ---- Needs ----
const DRAIN := {
	"FULLNESS_PER_MIN": 1.5,   # a full belly empties in about an hour
	"REST_PER_MIN": 1.2,       # fully rested → sleepy in about an hour
	"AFFECTION_PER_MIN": 0.6,  # missing you, slowly
	"ASLEEP_HUNGER": 0.5,      # napping dinos get hungry at half speed
	"AWAY_SPEED": 0.25,        # while the game is closed needs drain at a quarter speed...
	"AWAY_FLOOR": 10.0,        # ...and never below this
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
	# points per level up, [lowest, highest], for each grade
	"GAIN": {"E": [10, 12], "D": [12, 14], "C": [14, 16], "B": [16, 18], "A": [18, 20], "S": [20, 23]},
	# how likely each grade is when a dino hatches (out of 100)
	"ODDS": {"E": 20, "D": 30, "C": 27, "B": 14, "A": 7, "S": 2},
}
const GRADE_COLORS := {
	"S": Color("#e040b0"), "A": Color("#e2463f"), "B": Color("#f08a24"),
	"C": Color("#e8be1c"), "D": Color("#3fae4a"), "E": Color("#3a7fe0"),
}

# ---- Wings grow with Fly ----
const WING_STAGES := [["nub", 0], ["small", 25], ["medium", 45], ["big", 70]]
const WINGS := {
	"FULL_AT": 150,              # Fly where wings reach full size
	"WITHIN_STAGE": [0.8, 1.0],  # each stage's wing grows from 80% to 100% of its drawn size
	"FIXED_GROWTH": [1.15, 1.35, 300],  # fixed wings (Flyno, shown extra big) grow 115% → 135% by Fly 300
}

# ---- Care actions ----
const PLAY := {"RUN": 1, "STAMINA": 1, "AFFECTION": 5, "REST": 5, "FULLNESS": 8}
const POND := {
	# (Where each garden's pond is comes from its map: GardenMap.pond_center / pond_radius.)
	"WATER_DROP": 0.32,             # how far the water's surface sits below the grass (make_models.py's water_y)
	"LAPS": 3,                      # little laps back and forth per paddle
	"SWIM_EXP": 2,                  # Swim exp sections for a paddle you ask for...
	"STAMINA_EXP": 1,               # ...plus Stamina (swimming is hard work)
	"REST": 5, "FULLNESS": 5, "AFFECTION": 2,  # what a paddle costs / gives
	"DIP_CHANCE": 0.05,             # chance per idle moment a dino goes for a dip (playful more)
	"DIP_SWIM_EXP": 1,              # ...which builds a little Swim
}
const FLY_PRACTICE := {"FLY": 2, "STAMINA": 1, "REST": 6, "FULLNESS": 6, "AFFECTION": 2}
const BASH := {"POWER_EXP": 2, "UNRIPE_POWER_EXP": 1}

# ---- Touch ----
const TOUCH := {
	"PICK_RANK": {"fruit": 0, "dino": 1, "egg": 1, "plant": 2, "decor": 3, "bell": 3},   # what a click prefers when several things are under the pointer (lower wins)
	"DRAG_PX": 8.0,          # moving this far while pressing picks a dino up (or drags fruit)
	"HOLD_MS": 350,          # pressing this long without moving starts a long pet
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
}
const HUGE := {"CHANCE": 1.0 / 12.0, "SCALE": 1.45}   # huge fruit: twice the fullness and Stamina exp
const FAVORITE_STAMINA := 1      # extra Stamina sections for eating the favorite
const EATING := {"BITES": 4, "BITE_TIME": 0.65}   # four bites per fruit, seconds per bite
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
const DECOR := {
	"apple_tree": {"label": "Apple tree", "price": 400, "icon": "🍎", "plant": "tree", "fruit": "apple", "radius": 1.3, "about": "Grows apples. Tap it to send your dino to bash it."},
	"peach_tree": {"label": "Peach tree", "price": 400, "icon": "🍑", "plant": "tree", "fruit": "peach", "radius": 1.3, "about": "Grows peaches."},
	"blueberry_bush": {"label": "Blueberry bush", "price": 250, "icon": "🫐", "plant": "bush", "fruit": "blueberry", "radius": 0.9, "about": "Grows blueberries."},
	"raspberry_bush": {"label": "Raspberry bush", "price": 250, "icon": "🍓", "plant": "bush", "fruit": "raspberry", "radius": 0.9, "about": "Grows raspberries."},
	"nest": {"label": "Cozy nest", "price": 300, "icon": "🪺", "radius": 0.9, "use": "nap", "walk_over": true, "line": 1.4, "about": "Sleepy dinos curl up here and rest faster."},   # (line: a thin ink line, the straws are fine)
	"pine_tree": {"label": "Pine tree", "price": 150, "icon": "🌲", "radius": 1.5, "line": 3.0, "about": "A big pine (the owner's model)."},
	"little_pine": {"label": "Little pine", "price": 80, "icon": "🌲", "radius": 0.9, "line": 3.0, "about": "A small pine."},
	"flowers": {"label": "Daisies", "price": 50, "icon": "🌼", "radius": 0.45, "walk_over": true, "about": "A clump of daisies."},
	"rock": {"label": "Mossy rock", "price": 90, "icon": "🪨", "radius": 0.8, "about": "A round boulder with moss on top."},
	"lantern": {"label": "Lantern", "price": 120, "icon": "🏮", "radius": 0.9, "scale": 2.25,   # scale: about 3/4 of a fruit tree's height
		"about": "A glowing paper lantern on a post."},
	"fence": {"label": "Fence", "price": 40, "icon": "🪵", "radius": 1.1, "about": "A short piece of picket fence."},
}
const NEST_REST_BONUS := 1.6     # napping in a nest fills Rest this much faster
const SHOP := {
	"START_COINS": 600,          # a new game starts with this many
	"HEART_PRICE": 300,          # heart fruit, always for sale
	"EGG_SLOTS": 3,              # eggs on sale at a time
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
const GARDEN_ORDER := ["orchard", "beach", "frost", "hero"]
const GARDENS := {
	"orchard": {"label": "Orchard", "icon": "🍎", "decor": STARTING_DECOR, "water": null, "spawn": Vector2(-2.0, 2.0),
		"about": "Fruit trees, a river round an island, two waterfalls."},
	"beach": {"label": "Beach", "icon": "🏖️", "spawn": Vector2(-2.0, 4.0),
		"about": "Warm sand, palm trees and a big blue lagoon to paddle in.",
		"water": {"shallow": Color("#9cf0e6"), "deep": Color("#2bb7c9"), "ripple": Color("#dcfdf8")},
		"decor": [{"id": "peach_tree", "x": -5.5, "z": -3.0}, {"id": "raspberry_bush", "x": 11.2, "z": 0.8},
			{"id": "rock", "x": -12.0, "z": 3.0}, {"id": "flowers", "x": -1.5, "z": 8.0}]},
	"frost": {"label": "Frostlands", "icon": "❄️", "spawn": Vector2(2.0, 2.0),
		"about": "Snow, icy cliffs, a chilly river and a snowman.",
		"water": {"shallow": Color("#c6e9f6"), "deep": Color("#6aa2d4"), "ripple": Color("#f1fbff")},
		"decor": [{"id": "apple_tree", "x": 10.0, "z": -5.0}, {"id": "blueberry_bush", "x": 10.6, "z": -1.2},
			{"id": "little_pine", "x": 13.0, "z": -5.5}, {"id": "rock", "x": 12.6, "z": 4.0}]},
	"hero": {"label": "Temple Garden", "icon": "🏛️", "spawn": Vector2(0.0, 2.5),
		"about": "A long pond with stone overpasses, Greek pillars and a bell to ring.",
		"water": {"shallow": Color("#8fd8f5"), "deep": Color("#3a8fdc"), "ripple": Color("#e4f6ff")},
		"decor": [{"id": "apple_tree", "x": -10.5, "z": -0.8}, {"id": "peach_tree", "x": 10.0, "z": -0.5},
			{"id": "blueberry_bush", "x": -5.8, "z": -10.4}, {"id": "raspberry_bush", "x": 5.8, "z": -10.4},
			{"id": "flowers", "x": 3.0, "z": 1.0}, {"id": "flowers", "x": -3.0, "z": 0.5}]},
}
const GARDEN_MAX := 6   # dinos and eggs per garden
const BELL := {"SWING": 0.35, "RINGS": 3}   # the temple garden's bell: how far it swings, how many dongs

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
const LANTERN := {
	"COLOR": Color("#ffc77a"),
	"ENERGY": 2.0,           # how bright
	"RANGE": 8.0,            # m it reaches
	"HALO": 0.7,             # the halo's size round the lantern (grows with the lantern's scale)
	"FLICKER": 0.12,         # how much it flickers (0: steady)
	"AT": Vector3(0.3, 1.0, 0.0),   # where the paper lantern hangs on its post (in the model, before scaling)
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
	# Napping together: Good friends curl up side by side.
	"SNUGGLE_AT": 55.0,        # friendship needed (Good friends)
	"SNUGGLE_REST": 70.0,      # the friend joins if its Rest is below this
	"SNUGGLE_REST_BONUS": 1.4, # rest comes faster snuggled up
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
# pompom. glass: the part gets a glint.
const ACCESSORIES := {
	"bandana": {"label": "Bandana", "icon": "🔻", "slot": "neck", "price": 150, "trim": "#fffaf0",
		"about": "A kerchief round the neck, with little white dots."},
	"scarf": {"label": "Winter scarf", "icon": "🧣", "slot": "neck", "price": 175, "trim": "#fffaf0",
		"about": "A chunky striped scarf, one end hanging down."},
	"party_hat": {"label": "Party hat", "icon": "🥳", "slot": "head", "price": 150, "trim": "#fffaf0", "part": "#fff3c4",
		"about": "A striped cone hat with a pompom."},
	"earmuffs": {"label": "Earmuffs", "icon": "🎧", "slot": "head", "price": 175, "trim": "#d6dae2",
		"about": "Two fluffy muffs on a silver band."},
	"aviator_goggles": {"label": "Aviator goggles", "icon": "🥽", "slot": "face", "price": 200, "trim": "#e3b84f", "part": "#bfe3f7", "glass": true,
		"about": "Glass lenses in gold rims, on a strap. Ready for take-off."},
	"sunglasses": {"label": "Sunglasses", "icon": "🕶️", "slot": "face", "price": 200, "trim": "same", "part": "#242a36", "glass": true,
		"about": "Cool dark lenses."},
	"sweater": {"label": "Sweater", "icon": "🧶", "slot": "body", "price": 225, "trim": "#f6efdf", "wrap": true,
		"about": "A cozy knit with cream cuffs and a zigzag band."},
}
const GEAR := {
	"RICHER": 1.35,                   # accessory colors: the dino palette, this much more colorful
	"SLOTS": {"head": "Head", "face": "Face", "neck": "Neck", "body": "Body"},
}

## Soft shadows right under dinos, plants, decor and eggs.
const SHADOW := {
	"COLOR": Color("#2f5a2a"),        # a deep grass green, not black
	"STRENGTH": 0.42,                 # how dark at the middle
	"DINO": 0.78,                     # radius under a grown dino (meters, scales with size)
	"TREE": 1.05, "BUSH": 0.95,       # under trees and bushes
	"DECOR": 0.75,                    # × the decor's room (Tune.DECOR radius)
	"EGG": 0.42,
	"FLY_SHRINK": 0.25,               # how fast it shrinks as the dino rises (per meter)
}

const CAMERA := {
	"FOV": 38.0,
	"TARGET": Vector3(0, 2.0, -3.0),  # the whole-garden view looks here...
	"DISTANCE": 20.0,                 # ...from this far away...
	"PITCH": 10.0,                    # ...this many degrees from above
	"MIN_DISTANCE": 6.0, "MAX_DISTANCE": 32.0,   # mouse wheel / + and - zoom
	"MIN_PITCH": 4.0, "MAX_PITCH": 70.0,         # right-drag / R and F tilt
	"YAW_LIMIT": 70.0,                # right-drag / Q and E turn (degrees each way; the garden is open at the front)
	"BOUNDS": Rect2(-13, -11, 26, 18),  # where the view's center can go (x, z)
	"TURN_SPEED": 80.0,               # degrees per second with Q / E or the buttons
	"TILT_SPEED": 40.0,
	"MOVE_SPEED": 9.0,                # m per second with W A S D
	"ZOOM_STEP": 1.12,                # each wheel click
	"DRAG_TURN": 0.3,                 # degrees per pixel of right-drag
	"EDGE": 0.04,                     # mouse this close to a side pans (share of the width)
	"EDGE_SPEED": 6.0,                # m per second
	"FOCUS_DIST": 5.8,                # zoomed in on a dino: this far away...
	"FOCUS_PITCH": 20.0,              # ...this many degrees from above
	"FOCUS_SIDE": 0.9,                # ...and shifted sideways so the dino sits beside its card
	"SMOOTH": 4.0,                    # how quickly the camera eases (higher = snappier)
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
const DEFAULT_TUMMY := "#efe9d8"   # the cream chest
const DEFAULT_ACCENT := "#d6ecfb"  # pale blue wings and tail ball (unused now: see ACCENT_PALE)
const ACCENT_PALE := 0.72           # wings and tail ball: the dino's own color, this much paler (owner's paintover)
const ACCENT_COOL := Color("#eaf4ff")   # ...mixed toward this soft cool white (teal → pale blue, pink → pale pink)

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
	"WING_FOLD": 1.2}     # the wings fold back along the body (radians)   # ...and lies down flat (it normally tilts up)

# ---- Species ----
# scale: how big the model shows; speed: walk speed multiplier.
const SPECIES := {
	# model: which 3D model; shape: hint shapes shown in full (0 to 1);
	# fixed_wings: always this wing stage (grows gently with Fly instead);
	# mouth: where fruit goes (height, forward, before scaling); curl: its
	# own sleepy curl (CURL's names; make_models.py's CURLS, same numbers).
	# Every model is built on the baby (the owner's baby paintover): a grown
	# blob is the same model as its babies, just bigger; the triceratops adds
	# its frill and horns. The run dino and swim dino have their own models
	# from the owner's drawings, and Flyno from the owner's concept
	# (flyno_teal.psd: feather crest, angel wings, puffball tail).
	"blob": {"label": "Blob", "scale": 1.2, "model": "blob"},
	"triceratops": {"label": "Triceratops", "scale": 1.26, "model": "triceratops"},
	"flyno": {"label": "Flyno", "scale": 1.2, "model": "flyno", "fixed_wings": "big"},
	"run_dino": {"label": "Run dino", "scale": 1.12, "model": "run_dino", "mouth": Vector2(1.06, 0.86),
		"arm_swing": 0.45,   # its tiny arms swing less than legs do
		"curl": {"TURN": 0.85, "OUT": 0.24, "DROP": 0.52, "PIVOT_Y": -0.25,
			"PLANE": [-0.20, 0.96, -0.406, 0.914, -0.06, 0.12], "SINK": 0.30}},
	"swim_dino": {"label": "Swim dino", "scale": 1.12, "model": "swim_dino", "mouth": Vector2(1.30, 0.72),
		"curl": {"TURN": 0.95, "OUT": 0.10, "DROP": 0.02, "PIVOT_Y": -0.25,
			"PLANE": [-0.28, 0.58, -0.30, 0.954, -0.02, 0.45], "PITCH": 1.25, "PITCH_AT": [-0.28, 0.52],
			"SINK": 0.14, "TUCK": 0.4}},   # (flippers tuck in less)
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
const GRADE_ORDER := ["E", "D", "C", "B", "A", "S"]

# ---- Personality ----
const TRAITS := ["social", "curious", "playful", "shy", "brave"]

const SAVE := {"EVERY": 5.0, "BACKUPS": 6}   # seconds between saves; backups kept


# ---- Eggs ----
# Sold in the shop (restocked every few minutes) and won as race prizes.
# Priced by rarity: common colors are cheap and
# turn up often, rare ones cost more and turn up less (weight). A mix of two
# colors, a two-tone egg (a second color for the pale parts: it shows as
# speckles) and a special finish each add to the price. The baby that hatches
# keeps all of it.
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
	# Finishes ("materials"): shiny has a glossy gleam, jewel is glassy and sparkles.
	"FINISHES": {
		"plain": {"label": "", "price": 0, "chance": 0.0},
		"shiny": {"label": "Shiny", "icon": "✨", "price": 600, "chance": 1.0 / 10.0},
		"jewel": {"label": "Jewel", "icon": "💎", "price": 900, "chance": 1.0 / 16.0},
	},
}
const FINISH_IDS := {"plain": 0.0, "shiny": 1.0, "jewel": 2.0}   # the shader's numbers

# ---- Races ----
# Like the prototype: speed comes from the race's stat, the boost bar from
# Stamina compared with it, and every race is shown at about the same length
# whatever the stats (only how they compare matters). Hold Space or the boost
# button to boost; empty the bar and your dino is winded until it refills.
const RACE := {
	"BASE_SPEED": 20.0,          # speed at stat 0...
	"STAT_SPEED": 0.5,           # ...plus this per point of the stat
	"HOLD_BOOST": 0.5,           # +50% speed while boosting
	"HOLD_SECONDS": 6.0,         # seconds of boost in a full bar when Stamina = the race's stat...
	"MIN_HOLD": 1.6,             # ...never shorter than this...
	"MAX_HOLD": 14.0,            # ...or longer than this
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
	"STAT_EXP": 2,               # exp sections in the race's stat for taking part...
	"WIN_STAT_EXP": 1,           # ...plus this for winning
	"STAMINA_EXP": 2,            # racing builds Stamina too
	"PLACE_COINS": [1.0, 0.5, 0.25, 0.1],   # share of the race's coins by place
	"LANE_W": 2.4,               # meters between lanes
	"LINGER": 5.0,               # seconds after you finish before the rest are placed
}

# Cups: each level has a cup per event, five races from easy to hard. The
# first race is open; winning one opens the next. Winning a cup's last race
# the first time wins its prize. Intermediate cups open once that event's
# Beginner cup is won; the Mixed cup once all four Beginner cups are.
# scales: the rivals' stat in each race; coins: a win's coins in each.
const CUPS := {
	"LEVELS": [
		{"id": "beginner", "label": "Beginner", "icon": "🌱", "events": ["run", "swim", "fly", "power"],
			"scales": [4, 9, 15, 23, 33], "coins": [30, 45, 60, 80, 110], "meters": 80.0, "seconds": 22.0},
		{"id": "intermediate", "label": "Intermediate", "icon": "⭐", "events": ["run", "swim", "fly", "power", "mixed"],
			"scales": [50, 75, 105, 140, 185], "coins": [140, 180, 230, 290, 360], "meters": 120.0, "seconds": 30.0},
	],
	"EVENTS": {
		"run": {"label": "Run", "icon": "💨", "stat": "run", "about": "A dash down the track, hopping the logs."},
		"swim": {"label": "Swim", "icon": "🌊", "stat": "swim", "about": "Paddle down the water lanes."},
		"fly": {"label": "Fly", "icon": "🪽", "stat": "fly", "about": "Leap off the cliff and fly through the rings."},
		"power": {"label": "Power", "icon": "💪", "stat": "power", "about": "Shove a big ball bit by bit into the goal."},
		"mixed": {"label": "Mixed", "icon": "🏅", "legs": ["run", "swim", "fly", "power"],
			"about": "Run, swim, fly, then climb the wall (Power)."},
	},
	# Prizes for winning a cup's last race (the first time, per dino). Eggs:
	# "two_tone", "rare" (black or white), "mix", "finish": shiny / jewel.
	"PRIZES": {
		"beginner_run": {"egg": {"two_tone": true}},
		"beginner_swim": {"fruit": {"heart": 2}},
		"beginner_fly": {"egg": {"rare": true}},
		"beginner_power": {"egg": {"finish": "shiny"}},
		"intermediate_run": {"egg": {"finish": "shiny", "two_tone": true}},
		"intermediate_swim": {"egg": {"finish": "jewel"}},
		"intermediate_fly": {"egg": {"finish": "jewel", "two_tone": true}},
		"intermediate_power": {"egg": {"finish": "shiny", "rare": true}},
		"intermediate_mixed": {"egg": {"finish": "jewel", "mix": true, "two_tone": true}, "fruit": {"heart": 3}},
	},
	# Rivals by event (style decides how they boost). At the last race of the
	# Intermediate cups they're the event's own kind of dino.
	"RIVALS": {
		"run": [["Bramble", "brown", "all-rounder"], ["Juniper", "purple", "steady"], ["Dash", "yellow", "sprinter"]],
		"swim": [["Marina", "blue", "all-rounder"], ["Puddles", "lightGreen", "steady"], ["Tadpole", "yellow", "sprinter"]],
		"fly": [["Wren", "blue", "all-rounder"], ["Puffin", "white", "steady"], ["Zephyr", "orange", "sprinter"]],
		"power": [["Boulder", "brown", "all-rounder"], ["Moss", "forestGreen", "steady"], ["Brick", "red", "sprinter"]],
		"mixed": [["Bramble", "brown", "all-rounder"], ["Wren", "blue", "sprinter"], ["Marina", "pink", "steady"]],
	},
	"TOP_SPECIES": {"run": ["run_dino"], "swim": ["swim_dino"], "fly": ["flyno"], "power": ["triceratops"],
		"mixed": ["run_dino", "flyno", "swim_dino"]},
	"STYLE_STAMINA": {"all-rounder": 1.0, "steady": 1.2, "sprinter": 1.05},   # rivals' Stamina vs their speed stat
}
