class_name Tuning
extends RefCounted
## All gameplay numbers in one place. World units are sprite pixels (camera zoom 3).

const ZOOM := 3.0
const WORLD_W := 240.0
const WALL_L := 28.0            # inner face of the left trunk
const WALL_R := 212.0           # inner face of the right trunk
const PX_PER_M := 32.0 / 3.0    # 1 m = 32 screen px
const GRAVITY := 1100.0

# Spider
const SPIDER_HALF := Vector2(9, 9)
const HURTBOX_SHRINK := 2.0      # hazards use a box this much smaller per side
const CLING_INSET := 14.0
const LEAP_VX := 380.0
const LEAP_VY := 360.0
const TAP_BUFFER := 0.08
const LEAP_CUT := 0.75           # quick tap: releasing while rising keeps this much upward speed
const LEAVE_GRACE := 0.12        # spikes on the wall you just left can't snag you

# Grip fatigue
const GRIP_TIME := 2.5
const MOSS_GRIP_TIME := 0.5
const STRUGGLE_LEAD := 0.5      # tremble starts this long before slipping
const SLIP_ACCEL := 70.0
const MOSS_SLIP_ACCEL := 220.0
const SLIP_MAX := 240.0

# Vine / branch launch
const LAUNCH_K := 9.0
const LAUNCH_MIN := 260.0
const LAUNCH_MAX := 600.0
const DEFAULT_LAUNCH := Vector2(140, -470)
const TAP_MAX_DRAG := 6.0
const PREVIEW_FRACTION := 0.6
const HANG_FRAY_TIME := 4.5
const HANG_SNAP_TIME := 6.0
const REGRAB_COOLDOWN := 0.35

# Helpers / hazards
const BOUNCE_V := Vector2(260, -540)
const STUN_TIME := 0.4
const KNOCKBACK := Vector2(170, -220)   # pops up a little so a hit costs ~30 px, not ~100
const INVULN_TIME := 1.0
const REVIVE_INVULN := 2.0
const RECOVER_V := Vector2(300, -340)
const DROP_WARN_TIME := 1.0
const DROP_GRAVITY := 520.0

# Camera
const SCROLL_START_DELAY := 2.0
const SCROLL_RESUME_EASE := 0.3
const SCROLL_TABLE := [[0.0, 40.0], [250.0, 60.0], [750.0, 80.0], [1500.0, 105.0], [2500.0, 130.0], [3000.0, 140.0]]
const SCROLL_PER_KM_AFTER := 8.0
const SCROLL_MAX := 200.0
const PLAYER_SCREEN_OFFSET := 0.1  # camera centre sits this fraction of view height above the spider

# Level
const CHUNK_M := 40.0
const BREATHER_MIN_M := 150.0
const BREATHER_MAX_M := 250.0
const COIN_EVERY_M := 100.0
const MILESTONES := [250, 500, 750, 1000, 1500, 2000, 2500, 3000]


static func cling_x(side: int) -> float:
	return WALL_L + CLING_INSET if side < 0 else WALL_R - CLING_INSET


static func chunk_px() -> float:
	return CHUNK_M * PX_PER_M


## Auto-scroll speed in world px/s for a given height.
static func scroll_speed(height_m: float) -> float:
	var screen_speed: float = SCROLL_TABLE[-1][1]
	var last_h: float = SCROLL_TABLE[-1][0]
	if height_m >= last_h:
		screen_speed = minf(screen_speed + (height_m - last_h) / 1000.0 * SCROLL_PER_KM_AFTER, SCROLL_MAX)
	else:
		for i in range(SCROLL_TABLE.size() - 1):
			var a: Array = SCROLL_TABLE[i]
			var b: Array = SCROLL_TABLE[i + 1]
			if height_m < b[0]:
				screen_speed = lerpf(a[1], b[1], (height_m - a[0]) / (b[0] - a[0]))
				break
	return screen_speed / ZOOM


static func next_milestone(after_m: int) -> int:
	for m in MILESTONES:
		if m > after_m:
			return m
	return (after_m / 1000 + 1) * 1000


## 1.0 at the bottom, up to 2.0 by 2500 m. Scales hazard speeds at spawn.
static func hazard_speed_mult(height_m: float) -> float:
	return 1.0 + clampf(height_m / 2500.0, 0.0, 1.0)

# Power-ups (spec §4.3)
const POWERUP_CHANCE := 0.35       # per "power" slot in a chunk
const TAXI_M := 75.0
const TAXI_SPEED := 320.0          # world px/s
const SLOWMO_TIME := 5.0
const SLOWMO_SCALE := 0.4
const LANTERN_TIME := 10.0
const POWERUP_TABLE := [            # [type, min height m, weight]
	["helmet", 0.0, 3.0],
	["slowmo", 400.0, 2.0],
	["taxi", 600.0, 1.5],
	["lantern", 2200.0, 2.5],
]

# Hive Hollow honey: clinging is fine but the next leap is shorter (spec §16.4 #7)
const HONEY_LEAP := 0.7

# Storm Crown: rain makes bark slippery
const STORM_GRIP_MULT := 0.6


## allow_taxi: only biomes with a taxi character spawn the taxi (spec §16.4.1);
## elsewhere its weight goes to the other power-ups.
static func pick_powerup(height_m: float, rng: RandomNumberGenerator, allow_taxi := true) -> String:
	var total := 0.0
	for row in POWERUP_TABLE:
		if height_m >= row[1] and (allow_taxi or row[0] != "taxi"):
			total += row[2]
	var roll := rng.randf() * total
	for row in POWERUP_TABLE:
		if height_m >= row[1] and (allow_taxi or row[0] != "taxi"):
			roll -= row[2]
			if roll <= 0.0:
				return row[0]
	return "helmet"
