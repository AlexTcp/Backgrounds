@tool
extends Node

# =============================================================================
# BakeMarbleNoise — editor-only baker for marble_background's seamless noise.
# =============================================================================
# Purpose:
#   Generates the same NoiseTexture2D resources that `marble_background.gd`
#   builds at runtime in `_make_noise_texture`, and saves them once to
#   `res://resources/marble_noise_a.tres` / `marble_noise_b.tres`. The
#   marble background then preloads the baked .tres files instead of
#   regenerating the noise on every scene load (~100-200 ms cold-start cost
#   on mobile per `PERFORMANCE_AUDIT.md` Step 10).
#
# How to use:
#   1. In the Godot editor, attach this script to any temporary Node in any
#      open scene (or use Scene → New Scene → Node → Attach Script with the
#      `Run Mode = Tool` flag implicit from `@tool` above).
#   2. Toggle the inspector's "Bake Now" button (see _bake_now setter), OR
#      run the containing scene once in the editor (the @tool _ready will
#      bake automatically on entry).
#   3. Detach / discard the helper node. The baked .tres files are committed
#      with the project and used by `marble_background.gd` from now on.
#
# The bake itself MUST be triggered from the Godot editor — `ResourceSaver`
# and the NoiseTexture2D's internal image generation rely on the editor
# server's image-thread infrastructure, and `FastNoiseLite` resources
# cannot be reliably generated headlessly via `dotnet build`.
# =============================================================================

const NOISE_TEX_SIZE := 512
const OUTPUT_DIR := "res://resources"
const NOISE_A_PATH := OUTPUT_DIR + "/marble_noise_a.tres"
const NOISE_B_PATH := OUTPUT_DIR + "/marble_noise_b.tres"

# Stable seeds. Using fixed seeds rather than randi() so re-baking always
# produces byte-identical .tres files and version control diffs stay clean.
const SEED_A := 1469473823
const SEED_B := 982344551

@export_tool_button("Bake marble noise now", "Save") var bake_now: Callable = _bake


func _ready() -> void:
	if Engine.is_editor_hint():
		_bake()


func _bake() -> void:
	if not Engine.is_editor_hint():
		push_warning("BakeMarbleNoise: refusing to bake outside the editor.")
		return
	_ensure_dir()
	var tex_a := _make_noise_texture(SEED_A)
	var tex_b := _make_noise_texture(SEED_B)
	var err_a := ResourceSaver.save(tex_a, NOISE_A_PATH)
	var err_b := ResourceSaver.save(tex_b, NOISE_B_PATH)
	if err_a != OK:
		push_error("BakeMarbleNoise: failed to save %s (err %d)" % [NOISE_A_PATH, err_a])
	if err_b != OK:
		push_error("BakeMarbleNoise: failed to save %s (err %d)" % [NOISE_B_PATH, err_b])
	if err_a == OK and err_b == OK:
		print("[BakeMarbleNoise] Saved %s and %s (%dx%d, seamless, seeds %d / %d)" % [
			NOISE_A_PATH, NOISE_B_PATH, NOISE_TEX_SIZE, NOISE_TEX_SIZE, SEED_A, SEED_B
		])


func _ensure_dir() -> void:
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(OUTPUT_DIR)):
		return
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	if err != OK:
		push_warning("BakeMarbleNoise: could not create %s (err %d)" % [OUTPUT_DIR, err])


# Mirrors marble_background.gd::_make_noise_texture. Kept in sync manually —
# if you change the noise parameters there, change them here too and re-bake.
func _make_noise_texture(seed_value: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = seed_value
	noise.frequency = 0.002
	noise.fractal_octaves = 6
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5

	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = NOISE_TEX_SIZE
	tex.height = NOISE_TEX_SIZE
	tex.seamless = true
	tex.seamless_blend_skirt = 0.1
	tex.normalize = true
	tex.generate_mipmaps = false
	return tex
