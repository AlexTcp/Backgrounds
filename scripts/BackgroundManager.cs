// =============================================================================
// BackgroundManager
// =============================================================================
// Purpose:
//   The "Background switcher" for the showcase. Lives in main.tscn and owns the
//   single active background instance. Styles fall into kinds (see Kind enum):
//   the original marble scene, static procedural shaders, static particles
//   (bokeh), and the reactive set added later — live shaders (mouse / clicks /
//   clock), feedback-buffer simulations (SubViewport ping-pong), and reactive
//   particles (comet attractor, predator flock).
//
//   On top of the single active style sit three persistent layers that survive
//   SetBackground swaps, turning the showcase into a Balatro-style layered
//   compositor (brainstorm: "more complicated backgrounds"):
//     - secondary blend layer (item 9) — a second shader style composited over
//       the base via add/screen/multiply, rendered through a SubViewport.
//     - foreground motes layer (items 3,20) — themed ambient particles.
//     - overlay post stack (items 2,5,6,7,10..19) — a single fullscreen shader
//       reading the back-buffer that applies vignette/grain/bloom/leaks/
//       posterize/dither/paper/depth/grade/hue-drift/boss-wash/CRT/tap-ripple.
//   A global "intensity" mood (item 4) is fed to the base/secondary shaders and
//   the overlay. Curated Scene presets (item 21) set everything in one call.
//
//   Layer stack (CanvasLayer.Layer, lower = further back):
//     base = BgLayer (-5) · secondary blend = -4 · motes = -3 · overlay = -2 ·
//     confetti = -1. Strict layer numbers guarantee the overlay's back-buffer
//     read sees base+secondary+motes, and confetti pops above the overlay.
//
// Interactions:
//   - SettingsModal: lists Names as a "Style" section, the palettes, plus the
//     new Scenes / Effects / Ambient sections that route to the API below.
//   - DebugLog: bottom-left palette swatches (driven by PaletteCount).
//   - marble_background.gd: instanced for style 0; recolored via set_palette_index.
//
// ⚠️ The feedback sims + every new shader/overlay pass can't be runtime-verified
// in CI (no Godot binary on this host); they need an F5 check and likely live
// tuning. C# is validated with `dotnet build Vadosa.csproj`.
// =============================================================================

#nullable enable
using Godot;
using System;
using System.Collections.Generic;

public partial class BackgroundManager : Node
{
    public static BackgroundManager? Instance { get; private set; }

    private enum Kind
    {
        Marble, StaticShader, StaticParticle,
        LiveShader, Feedback, AttractorParticle, FlockParticle,
    }

    public enum MoteTheme { Off, Motes, Snow, Ash, Leaves, Sparks }

    // --- mobile gating -------------------------------------------------------
    // The 6 feedback-buffer sims store simulation state in 8-bit RGBA SubViewports
    // and ping-pong via hint_screen_texture. That 8-bit storage can't be made
    // precise on mobile GLES3 (no float render targets), and they're the dominant
    // mobile frame cost (UPDATE_ALWAYS) — so they're disabled on mobile rather than
    // shipped broken/slow. (The procedural shaders' separate mediump issue is fixed
    // in-shader via `highp` hashes, so those are NOT gated.)
    public static readonly bool IsMobile = OS.HasFeature("mobile");
    private static readonly HashSet<int> MobileExcludedStyles =
        new() { 18, 20, 25, 27, 34, 37 }; // Paint Trails, Reaction-Diffusion, Slime, Ripple Tank, Rain, Sand
    public static bool StyleAllowedOnPlatform(int idx) =>
        !IsMobile || !MobileExcludedStyles.Contains(idx);

    // Ordered style list (index = style id). 0..16 = the calm set; 17..40 = reactive.
    public static readonly string[] Names =
    {
        "Marble", "Aurora Veil", "Stained Glass", "Molten Gold", "Caustics",
        "Bokeh Dust", "Starfield", "Plasma", "Silk", "Ink in Water",
        "Hex Pulse", "Mandala", "God Rays", "Fog Banks", "Synthwave",
        "Magma", "Mesh Gradient",
        // reactive set
        "Gravity Lens", "Paint Trails", "Shockwaves", "Reaction-Diffusion",
        "Comet Swarm", "Field Lines", "Time of Day", "Julia Morph",
        "Slime Mold", "Black Hole", "Ripple Tank", "Spotlight",
        "Whirlpool", "Lightning", "Wind Streaks", "Live Kaleidoscope",
        "Parallax Depth", "Rain on Glass", "Ferrofluid", "Crack Glass",
        "Falling Sand", "Plasma Globe", "Predator Boids", "Sonar Sweep",
        // more visual styles (session 3) — indices 41..64
        "Spiral Galaxy", "Volumetric Clouds", "Matrix Rain", "Oil Slick",
        "Fireflies", "Cherry Blossom", "Circuit Board", "Op-Art Moiré",
        "Wormhole", "Lava Lamp", "DNA Helix", "Watercolor",
        "Rising Embers", "Tartan", "Flow Field", "Jellyfish",
        "Fireworks", "Topographic", "Frost", "Soap Bubbles",
        "Pinwheel", "Equalizer", "Sand Dunes", "Neon Sign",
        // brainstorm item 1
        "Vadosa Swirl",
    };

    private static readonly Kind[] Kinds =
    {
        Kind.Marble,        // 0
        Kind.StaticShader,  // 1 aurora
        Kind.StaticShader,  // 2 stained glass
        Kind.StaticShader,  // 3 molten
        Kind.StaticShader,  // 4 caustics
        Kind.StaticParticle,// 5 bokeh
        Kind.StaticShader,  // 6 starfield
        Kind.StaticShader,  // 7 plasma
        Kind.StaticShader,  // 8 silk
        Kind.StaticShader,  // 9 ink
        Kind.StaticShader,  // 10 hexpulse
        Kind.StaticShader,  // 11 mandala
        Kind.StaticShader,  // 12 godrays
        Kind.StaticShader,  // 13 fog
        Kind.StaticShader,  // 14 synthwave
        Kind.StaticShader,  // 15 magma
        Kind.StaticShader,  // 16 mesh gradient
        Kind.LiveShader,    // 17 gravity lens
        Kind.Feedback,      // 18 paint trails
        Kind.LiveShader,    // 19 shockwaves
        Kind.Feedback,      // 20 reaction-diffusion
        Kind.AttractorParticle, // 21 comet swarm
        Kind.LiveShader,    // 22 field lines
        Kind.LiveShader,    // 23 time of day
        Kind.LiveShader,    // 24 julia
        Kind.Feedback,      // 25 slime mold
        Kind.LiveShader,    // 26 black hole
        Kind.Feedback,      // 27 ripple tank
        Kind.LiveShader,    // 28 spotlight
        Kind.LiveShader,    // 29 whirlpool
        Kind.LiveShader,    // 30 lightning
        Kind.LiveShader,    // 31 wind streaks
        Kind.LiveShader,    // 32 live kaleidoscope
        Kind.LiveShader,    // 33 parallax depth
        Kind.Feedback,      // 34 rain on glass
        Kind.LiveShader,    // 35 ferrofluid
        Kind.LiveShader,    // 36 crack glass
        Kind.Feedback,      // 37 falling sand
        Kind.LiveShader,    // 38 plasma globe
        Kind.FlockParticle, // 39 predator boids
        Kind.LiveShader,    // 40 sonar sweep
        Kind.StaticShader,  // 41 spiral galaxy
        Kind.StaticShader,  // 42 volumetric clouds
        Kind.StaticShader,  // 43 matrix rain
        Kind.StaticShader,  // 44 oil slick
        Kind.StaticShader,  // 45 fireflies
        Kind.StaticShader,  // 46 cherry blossom
        Kind.StaticShader,  // 47 circuit board
        Kind.StaticShader,  // 48 op-art moiré
        Kind.StaticShader,  // 49 wormhole
        Kind.StaticShader,  // 50 lava lamp
        Kind.StaticShader,  // 51 dna helix
        Kind.StaticShader,  // 52 watercolor
        Kind.StaticShader,  // 53 rising embers
        Kind.StaticShader,  // 54 tartan
        Kind.StaticShader,  // 55 flow field
        Kind.StaticShader,  // 56 jellyfish
        Kind.StaticShader,  // 57 fireworks
        Kind.StaticShader,  // 58 topographic
        Kind.StaticShader,  // 59 frost
        Kind.StaticShader,  // 60 soap bubbles
        Kind.StaticShader,  // 61 pinwheel
        Kind.StaticShader,  // 62 equalizer
        Kind.StaticShader,  // 63 sand dunes
        Kind.StaticShader,  // 64 neon sign
        Kind.StaticShader,  // 65 vadosa swirl (item 1)
    };

    // Single-pass shader path for StaticShader / LiveShader kinds ("" otherwise).
    private static readonly string[] ShaderPaths =
    {
        "",                                       // 0
        "res://shaders/aurora.gdshader",          // 1
        "res://shaders/stained_glass.gdshader",   // 2
        "res://shaders/molten.gdshader",          // 3
        "res://shaders/caustics.gdshader",        // 4
        "",                                       // 5
        "res://shaders/starfield.gdshader",       // 6
        "res://shaders/plasma.gdshader",          // 7
        "res://shaders/silk.gdshader",            // 8
        "res://shaders/ink.gdshader",             // 9
        "res://shaders/hexpulse.gdshader",        // 10
        "res://shaders/mandala.gdshader",         // 11
        "res://shaders/godrays.gdshader",         // 12
        "res://shaders/fog.gdshader",             // 13
        "res://shaders/synthwave.gdshader",       // 14
        "res://shaders/magma.gdshader",           // 15
        "res://shaders/mesh_gradient.gdshader",   // 16
        "res://shaders/gravity_lens.gdshader",    // 17
        "",                                       // 18 feedback
        "res://shaders/shockwaves.gdshader",      // 19
        "",                                       // 20 feedback
        "",                                       // 21 particle
        "res://shaders/field_lines.gdshader",     // 22
        "res://shaders/timeofday.gdshader",       // 23
        "res://shaders/julia.gdshader",           // 24
        "",                                       // 25 feedback
        "res://shaders/blackhole.gdshader",       // 26
        "",                                       // 27 feedback
        "res://shaders/spotlight.gdshader",       // 28
        "res://shaders/whirlpool.gdshader",       // 29
        "res://shaders/lightning.gdshader",       // 30
        "res://shaders/wind.gdshader",            // 31
        "res://shaders/kaleido_live.gdshader",    // 32
        "res://shaders/parallax.gdshader",        // 33
        "",                                       // 34 feedback
        "res://shaders/ferrofluid.gdshader",      // 35
        "res://shaders/crack_glass.gdshader",     // 36
        "",                                       // 37 feedback
        "res://shaders/plasma_globe.gdshader",    // 38
        "",                                       // 39 particle
        "res://shaders/sonar.gdshader",           // 40
        "res://shaders/galaxy.gdshader",          // 41
        "res://shaders/clouds.gdshader",          // 42
        "res://shaders/matrix.gdshader",          // 43
        "res://shaders/oilslick.gdshader",        // 44
        "res://shaders/fireflies.gdshader",       // 45
        "res://shaders/sakura.gdshader",          // 46
        "res://shaders/circuit.gdshader",         // 47
        "res://shaders/moire.gdshader",           // 48
        "res://shaders/wormhole.gdshader",        // 49
        "res://shaders/lavalamp.gdshader",        // 50
        "res://shaders/dna.gdshader",             // 51
        "res://shaders/watercolor.gdshader",      // 52
        "res://shaders/embers.gdshader",          // 53
        "res://shaders/tartan.gdshader",          // 54
        "res://shaders/flowfield.gdshader",       // 55
        "res://shaders/jellyfish.gdshader",       // 56
        "res://shaders/fireworks.gdshader",       // 57
        "res://shaders/contours.gdshader",        // 58
        "res://shaders/frost.gdshader",           // 59
        "res://shaders/bubbles.gdshader",         // 60
        "res://shaders/sunburst.gdshader",        // 61
        "res://shaders/equalizer.gdshader",       // 62
        "res://shaders/dunes.gdshader",           // 63
        "res://shaders/neon.gdshader",            // 64
        "res://shaders/spin.gdshader",            // 65 vadosa swirl (item 1)
    };

    // Feedback styles → (sim shader, display shader).
    private static readonly Dictionary<int, (string sim, string disp)> FeedbackPaths = new()
    {
        { 18, ("res://shaders/paint_sim.gdshader",    "res://shaders/paint_display.gdshader") },
        { 20, ("res://shaders/reaction_sim.gdshader", "res://shaders/reaction_display.gdshader") },
        { 25, ("res://shaders/slime_sim.gdshader",    "res://shaders/slime_display.gdshader") },
        { 27, ("res://shaders/wave_sim.gdshader",     "res://shaders/wave_display.gdshader") },
        { 34, ("res://shaders/rain_sim.gdshader",     "res://shaders/rain_display.gdshader") },
        { 37, ("res://shaders/sand_sim.gdshader",     "res://shaders/sand_display.gdshader") },
    };

    // Mirror of marble_background.gd PALETTE_OFFSETS / PALETTES.
    // 0..5 = the original near-monochromatic ramps; 6..9 = bold two-tone ramps
    // (item 8) for the Balatro-style high-contrast paint look.
    private static readonly float[] Offsets = { 0.0f, 0.18f, 0.45f, 1.0f };
    private static readonly Color[][] Palettes =
    {
        new[] { new Color(0.497f,0.571f,0.579f), new Color(0.619f,0.711f,0.721f),
                new Color(0.688f,0.790f,0.801f), new Color(0.7647f,0.8784f,0.8902f) }, // 0 Teal
        new[] { new Color(0.507f,0.429f,0.585f), new Color(0.632f,0.535f,0.729f),
                new Color(0.702f,0.594f,0.810f), new Color(0.780f,0.660f,0.900f) },   // 1 Violet
        new[] { new Color(0.585f,0.403f,0.390f), new Color(0.729f,0.502f,0.486f),
                new Color(0.810f,0.558f,0.540f), new Color(0.900f,0.620f,0.600f) },   // 2 Crimson
        new[] { new Color(0.403f,0.481f,0.598f), new Color(0.502f,0.599f,0.745f),
                new Color(0.558f,0.666f,0.828f), new Color(0.620f,0.740f,0.920f) },   // 3 Cobalt
        new[] { new Color(0.605f,0.533f,0.358f), new Color(0.753f,0.664f,0.446f),
                new Color(0.837f,0.738f,0.495f), new Color(0.930f,0.820f,0.550f) },   // 4 Amber
        new[] { new Color(0.390f,0.559f,0.442f), new Color(0.486f,0.697f,0.551f),
                new Color(0.540f,0.774f,0.612f), new Color(0.600f,0.860f,0.680f) },   // 5 Emerald
        // --- item 8: bold two-tone ramps (dark anchor → contrasting bright) ---
        new[] { new Color(0.04f,0.10f,0.15f), new Color(0.09f,0.42f,0.49f),
                new Color(0.72f,0.16f,0.52f), new Color(1.00f,0.36f,0.80f) },         // 6 Neon (teal→magenta)
        new[] { new Color(0.07f,0.05f,0.17f), new Color(0.34f,0.17f,0.42f),
                new Color(0.90f,0.42f,0.22f), new Color(1.00f,0.82f,0.34f) },         // 7 Sunset (indigo→gold)
        new[] { new Color(0.09f,0.04f,0.13f), new Color(0.33f,0.10f,0.40f),
                new Color(0.44f,0.70f,0.14f), new Color(0.80f,1.00f,0.30f) },         // 8 Toxic (plum→lime)
        new[] { new Color(0.05f,0.03f,0.04f), new Color(0.30f,0.06f,0.07f),
                new Color(0.85f,0.20f,0.09f), new Color(1.00f,0.66f,0.20f) },         // 9 Ember (black→fire)
    };

    private const int BgLayer = -5;        // base style
    private const int SecondaryLayer = -4; // two-style blend (item 9)
    private const int MotesLayer = -3;     // ambient particles (items 3,20)
    private const int OverlayLayer = -2;   // post stack (items 2,5..19)
    private const int ConfettiLayer = -1;  // celebration burst (item 13)
    private const float ShockLife = 6f;

    private int _styleIndex;
    private int _paletteIndex;
    private Kind _kind = Kind.Marble;

    private CanvasLayer? _active;
    private ShaderMaterial? _activeMat;   // palette target (display / single-pass)
    private ShaderMaterial? _simMat;      // live-uniform target for feedback sims
    private Node? _activeMarble;
    private SubViewport? _subViewport;
    private CpuParticles2D? _attractor;   // comet
    private CpuParticles2D? _flock;       // boids

    // Particle bookkeeping (bokeh / comet / boids).
    private ColorRect? _bokehBg;
    private readonly List<CpuParticles2D> _bokehLayers = new();
    private Texture2D? _bokehSprite;

    // Persistent layers (survive SetBackground swaps).
    private CanvasLayer? _overlay;
    private ShaderMaterial? _overlayMat;
    private Texture2D? _paperTex;
    private CanvasLayer? _motesLayer;
    private readonly List<CpuParticles2D> _moteParticles = new();
    private MoteTheme _moteTheme = MoteTheme.Motes;

    // Two-style blend (item 9).
    private int _secondaryIndex = -1;
    private int _blendMode = 1; // 0 add, 1 screen, 2 mul
    private CanvasLayer? _secLayer;
    private ShaderMaterial? _secMat;
    private SubViewport? _secViewport;
    private ShaderMaterial? _combineMat;

    // Overlay / mood state (fed to overlay.gdshader each frame).
    private bool _overlayEnabled = true;
    private float _intensity = 0.3f;          // item 4
    private float _boss, _bossTarget;          // item 5
    private bool _hueDrift; private float _hueShift; // item 6
    private float _vigStrength = 0.42f, _vigPow = 2.2f, _vigTint;     // items 2,16
    private float _depthStrength = 0.30f, _depthBias = 0.5f;          // item 15
    private float _grain = 0.04f, _chroma = 0.0012f;                  // item 2
    private float _bloomStrength, _bloomThreshold = 0.6f;            // item 10
    private float _leakStrength;                                      // item 11
    private float _posterizeLevels;                                  // item 7
    private float _dither, _ditherLevels = 6f;                       // item 18
    private float _paperStrength, _paperScale = 3f;                  // item 12
    private float _temperature, _tint;                               // item 19
    private float _rippleStrength;                                   // item 17
    private float _crt, _crtScan;                                    // item 14
    private Color _vigColor = new(0, 0, 0);
    private Color _leakColor = new(1f, 0.82f, 0.55f);

    // Live input state.
    private Vector2 _mousePx = new(640, 360);
    private Vector2 _mouseUV = new(0.5f, 0.5f);
    private Vector2 _mouseVel = Vector2.Zero;
    private readonly Vector4[] _shocks = new Vector4[8];
    private int _shockCursor;
    private bool _pressed;

    public override void _Ready()
    {
        Instance = this;
        BuildPaperTexture();
        BuildOverlay();
        ApplyScene(0); // open on a curated "Calm Marble" look rather than bare marble
    }

    public override void _ExitTree()
    {
        if (Instance == this) Instance = null;
    }

    // ---- public API --------------------------------------------------------

    public void SetBackground(int idx)
    {
        idx = Mathf.Clamp(idx, 0, Names.Length - 1);
        if (!StyleAllowedOnPlatform(idx))
        {
            GD.Print($"BackgroundManager: style {idx} ({Names[idx]}) is disabled on mobile; falling back to Marble.");
            idx = 0;
        }
        _styleIndex = idx;
        _kind = Kinds[idx];

        _active?.QueueFree();
        _active = null;
        _activeMat = null;
        _simMat = null;
        _activeMarble = null;
        _subViewport = null;
        _attractor = null;
        _flock = null;
        _bokehBg = null;
        _bokehLayers.Clear();
        Array.Clear(_shocks, 0, _shocks.Length);

        switch (_kind)
        {
            case Kind.Marble:           BuildMarble(); break;
            case Kind.StaticParticle:   BuildBokeh(); break;
            case Kind.AttractorParticle:BuildComet(); break;
            case Kind.FlockParticle:    BuildBoids(); break;
            case Kind.Feedback:
                var fp = FeedbackPaths[idx];
                BuildFeedback(fp.sim, fp.disp);
                break;
            default:                    BuildShader(ShaderPaths[idx]); break; // Static/Live
        }

        // Rebuild the secondary blend so it re-stacks above the fresh base layer.
        BuildSecondary(_secondaryIndex, _blendMode);

        ApplyPalette();
    }

    public void SetPalette(int idx)
    {
        _paletteIndex = Mathf.Clamp(idx, 0, Palettes.Length - 1);
        ApplyPalette();
    }

    public int StyleIndex => _styleIndex;
    public int PaletteIndex => _paletteIndex;

    public static int PaletteCount => Palettes.Length;
    public static Color PaletteSwatch(int i) => Palettes[Mathf.Clamp(i, 0, Palettes.Length - 1)][3];

    // ---- per-frame live feed -----------------------------------------------

    public override void _Process(double delta)
    {
        UpdateMouse(delta);
        AgeShocks(delta);

        // Mood ramps (item 4/5/6).
        _boss = Mathf.MoveToward(_boss, _bossTarget, (float)delta * 3f);
        if (_hueDrift)
        {
            _hueShift += (float)delta * 0.05f;
            if (_hueShift > Mathf.Tau) _hueShift -= Mathf.Tau;
        }

        switch (_kind)
        {
            case Kind.LiveShader:
                if (_activeMat != null) FeedUniforms(_activeMat);
                break;
            case Kind.Feedback:
                if (_simMat != null) FeedUniforms(_simMat);
                break;
            case Kind.AttractorParticle:
                if (_attractor != null) _attractor.Position = _mousePx;
                break;
            case Kind.FlockParticle:
                UpdateFlock();
                break;
        }

        // Mood for the base shader (all material kinds, incl. StaticShader).
        if (_activeMat != null) FeedMood(_activeMat);

        // Secondary blend shader gets the full live feed + mood.
        if (_secMat != null) { FeedUniforms(_secMat); FeedMood(_secMat); }

        FeedOverlay();
    }

    public override void _UnhandledInput(InputEvent @event)
    {
        if (@event is InputEventMouseButton mb && mb.ButtonIndex == MouseButton.Left)
        {
            if (mb.Pressed) { _pressed = true; AddShock(mb.Position); }
            else _pressed = false;
        }
        else if (@event is InputEventScreenTouch st)
        {
            if (st.Pressed) { _pressed = true; AddShock(st.Position); }
            else _pressed = false;
        }
    }

    private void UpdateMouse(double delta)
    {
        Viewport vp = GetViewport();
        if (vp == null) return;
        Vector2 size = vp.GetVisibleRect().Size;
        if (size.X <= 0 || size.Y <= 0) return;

        Vector2 px = vp.GetMousePosition();
        Vector2 uv = new(Mathf.Clamp(px.X / size.X, 0, 1), Mathf.Clamp(px.Y / size.Y, 0, 1));
        float dt = Mathf.Max((float)delta, 0.0001f);
        Vector2 rawVel = (uv - _mouseUV) / dt;
        _mouseVel = _mouseVel.Lerp(rawVel, 1f - Mathf.Exp(-dt * 8f));
        _mouseUV = uv;
        _mousePx = px;
    }

    private void AgeShocks(double delta)
    {
        for (int i = 0; i < _shocks.Length; i++)
        {
            if (_shocks[i].W > 0.5f)
            {
                _shocks[i].Z += (float)delta;
                if (_shocks[i].Z > ShockLife) _shocks[i] = Vector4.Zero;
            }
        }
    }

    private void AddShock(Vector2 px)
    {
        Viewport vp = GetViewport();
        if (vp == null) return;
        Vector2 size = vp.GetVisibleRect().Size;
        if (size.X <= 0 || size.Y <= 0) return;
        _shocks[_shockCursor] = new Vector4(
            Mathf.Clamp(px.X / size.X, 0, 1), Mathf.Clamp(px.Y / size.Y, 0, 1), 0f, 1f);
        _shockCursor = (_shockCursor + 1) % _shocks.Length;
    }

    private void FeedUniforms(ShaderMaterial mat)
    {
        mat.SetShaderParameter("mouse", _mouseUV);
        mat.SetShaderParameter("mouse_vel", _mouseVel);
        mat.SetShaderParameter("shocks", _shocks);
        mat.SetShaderParameter("held", _pressed ? 1.0f : 0.0f);
        mat.SetShaderParameter("day_frac", DayFraction());
    }

    private void FeedMood(ShaderMaterial mat)
    {
        mat.SetShaderParameter("intensity", _intensity);
    }

    private void FeedOverlay()
    {
        if (_overlayMat == null) return;
        _overlayMat.SetShaderParameter("intensity", _intensity);
        _overlayMat.SetShaderParameter("boss", _boss);
        _overlayMat.SetShaderParameter("hue_shift", _hueShift);
        _overlayMat.SetShaderParameter("vig_strength", _vigStrength);
        _overlayMat.SetShaderParameter("vig_pow", _vigPow);
        _overlayMat.SetShaderParameter("vig_tint", _vigTint);
        _overlayMat.SetShaderParameter("vig_color", _vigColor);
        _overlayMat.SetShaderParameter("depth_strength", _depthStrength);
        _overlayMat.SetShaderParameter("depth_bias", _depthBias);
        _overlayMat.SetShaderParameter("grain", _grain);
        _overlayMat.SetShaderParameter("chroma", _chroma);
        _overlayMat.SetShaderParameter("bloom_strength", _bloomStrength);
        _overlayMat.SetShaderParameter("bloom_threshold", _bloomThreshold);
        _overlayMat.SetShaderParameter("leak_strength", _leakStrength);
        _overlayMat.SetShaderParameter("leak_color", _leakColor);
        _overlayMat.SetShaderParameter("posterize_levels", _posterizeLevels);
        _overlayMat.SetShaderParameter("dither", _dither);
        _overlayMat.SetShaderParameter("dither_levels", _ditherLevels);
        _overlayMat.SetShaderParameter("paper_strength", _paperStrength);
        _overlayMat.SetShaderParameter("paper_scale", _paperScale);
        _overlayMat.SetShaderParameter("temperature", _temperature);
        _overlayMat.SetShaderParameter("tint", _tint);
        _overlayMat.SetShaderParameter("ripple_strength", _rippleStrength);
        _overlayMat.SetShaderParameter("shocks", _shocks);
        _overlayMat.SetShaderParameter("crt", _crt);
        _overlayMat.SetShaderParameter("crt_scan", _crtScan);
    }

    private static float DayFraction()
    {
        Godot.Collections.Dictionary d = Time.GetTimeDictFromSystem();
        int h = (int)d["hour"];
        int m = (int)d["minute"];
        int s = (int)d["second"];
        return (h * 3600 + m * 60 + s) / 86400f;
    }

    private void UpdateFlock()
    {
        if (_flock == null) return;
        // Crude predator-avoidance: when the cursor nears the flock's field, push
        // every particle away via gravity; ease back to calm when it leaves.
        Vector2 center = new(640, 360);
        Vector2 away = center - _mousePx;
        float dist = away.Length();
        float near = Mathf.Clamp(1f - dist / 320f, 0f, 1f);
        away = dist > 0.001f ? away / dist : Vector2.Up;
        _flock.Gravity = away * (near * 450f);
    }

    // ---- builders ----------------------------------------------------------

    private void BuildMarble()
    {
        var scene = GD.Load<PackedScene>("res://scenes/marble_background.tscn");
        var inst = scene.Instantiate();
        AddChild(inst);
        _active = inst as CanvasLayer;
        _activeMarble = GetTree().GetFirstNodeInGroup("marble_background");
    }

    private void BuildShader(string path)
    {
        var layer = new CanvasLayer { Layer = BgLayer };
        var rect = new ColorRect();
        rect.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        rect.MouseFilter = Control.MouseFilterEnum.Ignore;
        var mat = new ShaderMaterial { Shader = GD.Load<Shader>(path) };
        rect.Material = mat;
        layer.AddChild(rect);
        AddChild(layer);
        _active = layer;
        _activeMat = mat;
    }

    private void BuildFeedback(string simPath, string dispPath)
    {
        var layer = new CanvasLayer { Layer = BgLayer };

        // Off-screen accumulating sim viewport (clears once, then never).
        var sv = new SubViewport
        {
            Size = new Vector2I(640, 360),
            RenderTargetUpdateMode = SubViewport.UpdateMode.Always,
            RenderTargetClearMode = SubViewport.ClearMode.Once,
            Disable3D = true,
        };
        var sim = new ColorRect
        {
            Position = Vector2.Zero,
            Size = new Vector2(640, 360),
            MouseFilter = Control.MouseFilterEnum.Ignore,
        };
        var simMat = new ShaderMaterial { Shader = GD.Load<Shader>(simPath) };
        simMat.SetShaderParameter("tex_size", new Vector2(640, 360));
        sim.Material = simMat;
        sv.AddChild(sim);
        layer.AddChild(sv);

        // Display rect samples the viewport texture and maps it through the palette.
        var disp = new ColorRect();
        disp.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        disp.MouseFilter = Control.MouseFilterEnum.Ignore;
        var dispMat = new ShaderMaterial { Shader = GD.Load<Shader>(dispPath) };
        disp.Material = dispMat;
        layer.AddChild(disp);

        AddChild(layer);
        _active = layer;
        _activeMat = dispMat;
        _simMat = simMat;
        _subViewport = sv;

        dispMat.SetShaderParameter("buffer", sv.GetTexture());
    }

    private void BuildBokeh()
    {
        var layer = MakeParticleLayer(new Color(0.04f, 0.05f, 0.09f));
        AddBokehLayer(layer, 16, 1.6f, 0.5f);
        AddBokehLayer(layer, 24, 1.0f, 0.8f);
        AddBokehLayer(layer, 36, 0.6f, 1.2f);
        AddChild(layer);
        _active = layer;
    }

    private void BuildComet()
    {
        var layer = MakeParticleLayer(new Color(0.03f, 0.03f, 0.06f));
        var p = MakeParticles(amount: 240, lifetime: 1.1, scale: 0.8f);
        p.Position = new Vector2(640, 360);
        p.EmissionShape = CpuParticles2D.EmissionShapeEnum.Sphere;
        p.EmissionSphereRadius = 8f;
        p.Spread = 180f;
        p.InitialVelocityMin = 30f;
        p.InitialVelocityMax = 90f;
        p.OrbitVelocityMin = 0.4f;
        p.OrbitVelocityMax = 0.8f;
        p.DampingMin = 20f;
        p.DampingMax = 40f;
        layer.AddChild(p);
        _bokehLayers.Add(p);
        _attractor = p;
        AddChild(layer);
        _active = layer;
    }

    private void BuildBoids()
    {
        var layer = MakeParticleLayer(new Color(0.03f, 0.04f, 0.07f));
        var p = MakeParticles(amount: 140, lifetime: 7.0, scale: 0.6f);
        p.Position = new Vector2(640, 360);
        p.EmissionShape = CpuParticles2D.EmissionShapeEnum.Rectangle;
        p.EmissionRectExtents = new Vector2(640, 360);
        p.Spread = 180f;
        p.InitialVelocityMin = 12f;
        p.InitialVelocityMax = 28f;
        p.OrbitVelocityMin = 0.1f;
        p.OrbitVelocityMax = 0.25f;
        p.DampingMin = 4f;
        p.DampingMax = 10f;
        layer.AddChild(p);
        _bokehLayers.Add(p);
        _flock = p;
        AddChild(layer);
        _active = layer;
    }

    private CanvasLayer MakeParticleLayer(Color bgColor)
    {
        var layer = new CanvasLayer { Layer = BgLayer };
        var bg = new ColorRect();
        bg.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        bg.MouseFilter = Control.MouseFilterEnum.Ignore;
        bg.Color = bgColor;
        layer.AddChild(bg);
        _bokehBg = bg;
        return layer;
    }

    private CpuParticles2D MakeParticles(int amount, double lifetime, float scale)
    {
        var p = new CpuParticles2D();
        p.Texture = _bokehSprite ??= MakeSoftSprite();
        p.Amount = amount;
        p.Lifetime = lifetime;
        p.Preprocess = lifetime;
        p.Gravity = Vector2.Zero;
        p.ScaleAmountMin = scale * 0.6f;
        p.ScaleAmountMax = scale * 1.4f;
        var ramp = new Gradient
        {
            Offsets = new float[] { 0.0f, 0.25f, 0.75f, 1.0f },
            Colors = new[]
            {
                new Color(1, 1, 1, 0f), new Color(1, 1, 1, 0.7f),
                new Color(1, 1, 1, 0.7f), new Color(1, 1, 1, 0f),
            },
        };
        p.ColorRamp = ramp;
        p.Material = new CanvasItemMaterial { BlendMode = CanvasItemMaterial.BlendModeEnum.Add };
        p.Emitting = true;
        return p;
    }

    private void AddBokehLayer(CanvasLayer layer, int amount, float scale, float speedScale)
    {
        var p = MakeParticles(amount, 16.0, scale);
        p.SpeedScale = speedScale;
        p.Position = new Vector2(640, 360);
        p.EmissionShape = CpuParticles2D.EmissionShapeEnum.Rectangle;
        p.EmissionRectExtents = new Vector2(720, 440);
        p.Direction = new Vector2(0, -1);
        p.Spread = 20f;
        p.Gravity = new Vector2(0, -6);
        p.InitialVelocityMin = 4f;
        p.InitialVelocityMax = 12f;
        layer.AddChild(p);
        _bokehLayers.Add(p);
    }

    private static Texture2D MakeSoftSprite()
    {
        var g = new Gradient
        {
            Offsets = new float[] { 0.0f, 0.5f, 1.0f },
            Colors = new[]
            {
                new Color(1, 1, 1, 1f), new Color(1, 1, 1, 0.35f), new Color(1, 1, 1, 0f),
            },
        };
        return new GradientTexture2D
        {
            Gradient = g,
            Width = 64,
            Height = 64,
            Fill = GradientTexture2D.FillEnum.Radial,
            FillFrom = new Vector2(0.5f, 0.5f),
            FillTo = new Vector2(1.0f, 0.5f),
        };
    }

    // ---- persistent overlay / motes / confetti (items 2,3,5..20) -----------

    private void BuildPaperTexture()
    {
        // Runtime fiber/paper noise for the cardstock pass (item 12). Generated
        // here rather than baked so the project stays runnable out-of-box.
        var noise = new FastNoiseLite
        {
            NoiseType = FastNoiseLite.NoiseTypeEnum.SimplexSmooth,
            Frequency = 0.05f,
            FractalOctaves = 3,
        };
        _paperTex = new NoiseTexture2D
        {
            Noise = noise,
            Width = 256,
            Height = 256,
            Seamless = true,
            GenerateMipmaps = false,
        };
    }

    private void BuildOverlay()
    {
        var layer = new CanvasLayer { Layer = OverlayLayer };
        var rect = new ColorRect();
        rect.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        rect.MouseFilter = Control.MouseFilterEnum.Ignore;
        var mat = new ShaderMaterial { Shader = GD.Load<Shader>("res://shaders/overlay.gdshader") };
        if (_paperTex != null) mat.SetShaderParameter("paper_tex", _paperTex);
        rect.Material = mat;
        layer.AddChild(rect);
        AddChild(layer);
        _overlay = layer;
        _overlayMat = mat;
        _overlay.Visible = _overlayEnabled;
        FeedOverlay();
    }

    private void BuildMotes(MoteTheme theme)
    {
        _motesLayer?.QueueFree();
        _motesLayer = null;
        _moteParticles.Clear();
        _moteTheme = theme;
        if (theme == MoteTheme.Off) return;

        var layer = new CanvasLayer { Layer = MotesLayer };
        switch (theme)
        {
            case MoteTheme.Motes:
                AddMote(layer, 18, 1.4f, 16, new Vector2(0, -6), 4, 12, 20, true, 0.6f);
                AddMote(layer, 28, 0.9f, 16, new Vector2(0, -6), 4, 12, 20, true, 1.0f);
                break;
            case MoteTheme.Snow:
                AddMote(layer, 70, 0.7f, 9, new Vector2(6, 40), 8, 18, 25, false, 1.0f);
                break;
            case MoteTheme.Ash:
                AddMote(layer, 60, 0.6f, 8, new Vector2(-8, 24), 6, 16, 40, true, 0.8f);
                break;
            case MoteTheme.Leaves:
                AddMote(layer, 28, 1.6f, 9, new Vector2(20, 28), 10, 24, 55, false, 0.9f);
                break;
            case MoteTheme.Sparks:
                AddMote(layer, 50, 0.7f, 4, new Vector2(0, -40), 14, 40, 30, true, 1.2f);
                break;
        }
        AddChild(layer);
        _motesLayer = layer;
        RetintMotes(Palettes[_paletteIndex][3], Palettes[_paletteIndex][0]);
    }

    private void AddMote(CanvasLayer layer, int amount, float scale, double life,
                         Vector2 grav, float vmin, float vmax, float spread, bool add, float speed)
    {
        var p = new CpuParticles2D();
        p.Texture = _bokehSprite ??= MakeSoftSprite();
        p.Amount = amount;
        p.Lifetime = life;
        p.Preprocess = life;
        p.SpeedScale = speed;
        p.Position = new Vector2(640, 360);
        p.EmissionShape = CpuParticles2D.EmissionShapeEnum.Rectangle;
        p.EmissionRectExtents = new Vector2(720, 440);
        p.Direction = grav == Vector2.Zero ? new Vector2(0, -1) : grav.Normalized();
        p.Spread = spread;
        p.Gravity = grav;
        p.InitialVelocityMin = vmin;
        p.InitialVelocityMax = vmax;
        p.ScaleAmountMin = scale * 0.6f;
        p.ScaleAmountMax = scale * 1.4f;
        p.ColorRamp = new Gradient
        {
            Offsets = new float[] { 0f, 0.25f, 0.75f, 1f },
            Colors = new[]
            {
                new Color(1, 1, 1, 0f), new Color(1, 1, 1, 0.7f),
                new Color(1, 1, 1, 0.7f), new Color(1, 1, 1, 0f),
            },
        };
        if (add) p.Material = new CanvasItemMaterial { BlendMode = CanvasItemMaterial.BlendModeEnum.Add };
        p.Emitting = true;
        layer.AddChild(p);
        _moteParticles.Add(p);
    }

    private void RetintMotes(Color bright, Color dark)
    {
        Color c = _moteTheme switch
        {
            MoteTheme.Snow => new Color(1, 1, 1),
            MoteTheme.Ash => new Color(0.6f, 0.6f, 0.62f),
            _ => bright,
        };
        foreach (var p in _moteParticles) p.Color = c;
    }

    public void BurstConfetti()
    {
        var layer = new CanvasLayer { Layer = ConfettiLayer };
        AddChild(layer);
        Color[] cols =
        {
            Palettes[_paletteIndex][1], Palettes[_paletteIndex][2], Palettes[_paletteIndex][3],
        };
        var chip = MakeChip();
        foreach (var c in cols)
        {
            var p = new CpuParticles2D();
            p.Texture = chip;
            p.Amount = 50;
            p.OneShot = true;
            p.Explosiveness = 1.0f;
            p.Lifetime = 1.8;
            p.Position = new Vector2(640, -10);
            p.EmissionShape = CpuParticles2D.EmissionShapeEnum.Rectangle;
            p.EmissionRectExtents = new Vector2(640, 8);
            p.Direction = new Vector2(0, 1);
            p.Spread = 50f;
            p.Gravity = new Vector2(0, 420);
            p.InitialVelocityMin = 120f;
            p.InitialVelocityMax = 320f;
            p.AngularVelocityMin = -360f;
            p.AngularVelocityMax = 360f;
            p.ScaleAmountMin = 0.5f;
            p.ScaleAmountMax = 1.1f;
            p.Color = c;
            p.Emitting = true;
            layer.AddChild(p);
        }
        var t = GetTree().CreateTimer(2.6);
        t.Timeout += () => { if (IsInstanceValid(layer)) layer.QueueFree(); };
    }

    private static Texture2D MakeChip()
    {
        var img = Image.CreateEmpty(8, 8, false, Image.Format.Rgba8);
        img.Fill(new Color(1, 1, 1, 1));
        return ImageTexture.CreateFromImage(img);
    }

    // ---- two-style blend (item 9) ------------------------------------------

    private void BuildSecondary(int idx, int mode)
    {
        _secLayer?.QueueFree();
        _secLayer = null;
        _secMat = null;
        _secViewport = null;
        _combineMat = null;
        if (idx < 0 || idx >= Names.Length) return;

        string path = ShaderPaths[idx];
        if (string.IsNullOrEmpty(path))
        {
            // v1: only Static/Live shader styles can be a blend secondary.
            GD.Print($"BackgroundManager: secondary style {idx} ({Names[idx]}) is not a single-pass shader; blend skipped.");
            _secondaryIndex = -1;
            return;
        }

        var layer = new CanvasLayer { Layer = SecondaryLayer };

        var sv = new SubViewport
        {
            Size = new Vector2I(640, 360),
            RenderTargetUpdateMode = SubViewport.UpdateMode.Always,
            RenderTargetClearMode = SubViewport.ClearMode.Always,
            Disable3D = true,
        };
        var src = new ColorRect
        {
            Position = Vector2.Zero,
            Size = new Vector2(640, 360),
            MouseFilter = Control.MouseFilterEnum.Ignore,
        };
        var srcMat = new ShaderMaterial { Shader = GD.Load<Shader>(path) };
        srcMat.SetShaderParameter("gradient_palette", BuildGradient(_paletteIndex));
        src.Material = srcMat;
        sv.AddChild(src);
        layer.AddChild(sv);

        var disp = new ColorRect();
        disp.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        disp.MouseFilter = Control.MouseFilterEnum.Ignore;
        var combine = new ShaderMaterial { Shader = GD.Load<Shader>("res://shaders/blend_combine.gdshader") };
        combine.SetShaderParameter("blend_mode", mode);
        combine.SetShaderParameter("mix_amount", 1.0f);
        disp.Material = combine;
        layer.AddChild(disp);

        AddChild(layer);
        _secLayer = layer;
        _secMat = srcMat;
        _secViewport = sv;
        _combineMat = combine;

        combine.SetShaderParameter("src", sv.GetTexture());
    }

    // ---- palette application ----------------------------------------------

    private void ApplyPalette()
    {
        // Base style.
        if (_activeMarble != null)
            _activeMarble.Call("set_palette_index", _paletteIndex);
        else if (_activeMat != null)
            _activeMat.SetShaderParameter("gradient_palette", BuildGradient(_paletteIndex));
        else
            ApplyParticlePalette();   // bokeh / comet / boids

        // Secondary blend shader follows the same palette.
        if (_secMat != null)
            _secMat.SetShaderParameter("gradient_palette", BuildGradient(_paletteIndex));

        // Overlay palette-derived colors (items 11,16).
        Color dark = Palettes[_paletteIndex][0];
        Color bright = Palettes[_paletteIndex][3];
        _vigColor = new Color(dark.R * 0.4f, dark.G * 0.4f, dark.B * 0.4f);
        _leakColor = bright;

        // Foreground motes follow the palette too.
        RetintMotes(bright, dark);
    }

    private void ApplyParticlePalette()
    {
        Color dark = Palettes[_paletteIndex][0];
        Color bright = Palettes[_paletteIndex][3];
        if (_bokehBg != null)
            _bokehBg.Color = new Color(dark.R * 0.22f, dark.G * 0.22f, dark.B * 0.22f);
        foreach (var p in _bokehLayers)
            p.Color = bright;
    }

    private static GradientTexture1D BuildGradient(int idx)
    {
        var g = new Gradient { Offsets = Offsets, Colors = Palettes[idx] };
        return new GradientTexture1D { Gradient = g, Width = 256 };
    }

    // ---- curated scenes (item 21) ------------------------------------------

    private struct Scene
    {
        public int Style, Palette;
        public float Intensity, Bloom, Leak, Posterize, Dither, Paper;
        public float VigStrength, VigTint, Depth, Temperature, Crt, CrtScan, BossTarget, Ripple;
        public bool HueDrift;
        public MoteTheme Mote;
        public int Secondary, BlendMode;
    }

    public static readonly string[] SceneNames =
    {
        "Calm Marble", "Neon Arcade", "Boss Night", "Paper Print", "Retro CRT", "Winter",
    };

    // Invariant: every scene's Style must be mobile-safe (NOT in MobileExcludedStyles)
    // so presets work identically on Android. Current styles used: 0 Marble, 65 Vadosa
    // Swirl, 43 Matrix, 42 Clouds — all non-feedback. Keep new scenes off 18/20/25/27/34/37.
    private static readonly Scene[] Scenes =
    {
        // 0 — Calm Marble: the familiar boot look, gently framed.
        new() { Style = 0, Palette = 0, Intensity = 0.25f, VigStrength = 0.42f, Depth = 0.30f,
                Mote = MoteTheme.Motes, Secondary = -1, BlendMode = 1 },
        // 1 — Neon Arcade: spin swirl, bold neon palette, glow + leaks + sparks.
        new() { Style = 65, Palette = 6, Intensity = 0.6f, Bloom = 0.8f, Leak = 0.45f,
                VigStrength = 0.42f, Depth = 0.35f, Mote = MoteTheme.Sparks, Secondary = -1, BlendMode = 1 },
        // 2 — Boss Night: spin swirl, ember palette, danger wash + heavy vignette.
        new() { Style = 65, Palette = 9, Intensity = 0.9f, Bloom = 0.3f, BossTarget = 1f,
                VigStrength = 0.6f, VigTint = 0.5f, Mote = MoteTheme.Ash, Secondary = -1, BlendMode = 1 },
        // 3 — Paper Print: posterize + cardstock grain over a sunset swirl.
        new() { Style = 65, Palette = 7, Intensity = 0.4f, Posterize = 6f, Paper = 0.5f,
                VigStrength = 0.42f, Depth = 0.30f, Mote = MoteTheme.Off, Secondary = -1, BlendMode = 1 },
        // 4 — Retro CRT: matrix rain through the CRT + dither pass.
        new() { Style = 43, Palette = 5, Crt = 1f, CrtScan = 0.5f, Dither = 0.8f,
                VigStrength = 0.30f, Depth = 0.20f, Mote = MoteTheme.Off, Secondary = -1, BlendMode = 1 },
        // 5 — Winter: cool-graded clouds with drifting snow.
        new() { Style = 42, Palette = 3, Temperature = -0.45f, VigStrength = 0.42f, Depth = 0.30f,
                Mote = MoteTheme.Snow, Secondary = -1, BlendMode = 1 },
    };

    public void ApplyScene(int i)
    {
        if (i < 0 || i >= Scenes.Length) return;
        Scene s = Scenes[i];
        _intensity = s.Intensity;
        _bloomStrength = s.Bloom;
        _leakStrength = s.Leak;
        _posterizeLevels = s.Posterize;
        _dither = s.Dither;
        _paperStrength = s.Paper;
        _vigStrength = s.VigStrength;
        _vigTint = s.VigTint;
        _depthStrength = s.Depth;
        _temperature = s.Temperature;
        _crt = s.Crt;
        _crtScan = s.CrtScan;
        _bossTarget = s.BossTarget;
        _boss = s.BossTarget;
        _rippleStrength = s.Ripple;
        _hueDrift = s.HueDrift;
        _secondaryIndex = s.Secondary;
        _blendMode = s.BlendMode;
        _paletteIndex = Mathf.Clamp(s.Palette, 0, Palettes.Length - 1);

        SetBackground(s.Style);   // rebuilds base + secondary, calls ApplyPalette
        BuildMotes(s.Mote);
        FeedOverlay();
    }

    // ---- effect toggles for the settings drawer ----------------------------

    public bool ToggleOverlay()
    {
        _overlayEnabled = !_overlayEnabled;
        if (_overlay != null) _overlay.Visible = _overlayEnabled;
        return _overlayEnabled;
    }

    public void SetIntensity(float v) => _intensity = Mathf.Clamp(v, 0f, 1f);

    public string CycleIntensity()
    {
        if (_intensity < 0.34f) { _intensity = 0.6f; return "Med"; }
        if (_intensity < 0.7f) { _intensity = 1.0f; return "High"; }
        _intensity = 0.3f; return "Low";
    }

    public bool ToggleBloom() { _bloomStrength = _bloomStrength > 0.001f ? 0f : 0.8f; return _bloomStrength > 0.001f; }
    public bool ToggleLeaks() { _leakStrength = _leakStrength > 0.001f ? 0f : 0.45f; return _leakStrength > 0.001f; }
    public bool ToggleDither() { _dither = _dither > 0.001f ? 0f : 0.9f; return _dither > 0.001f; }
    public bool TogglePaper() { _paperStrength = _paperStrength > 0.001f ? 0f : 0.5f; return _paperStrength > 0.001f; }
    public bool ToggleDepth() { _depthStrength = _depthStrength > 0.001f ? 0f : 0.30f; return _depthStrength > 0.001f; }
    public bool ToggleVigTint() { _vigTint = _vigTint > 0.001f ? 0f : 0.6f; return _vigTint > 0.001f; }
    public bool ToggleRipple() { _rippleStrength = _rippleStrength > 0.0001f ? 0f : 0.02f; return _rippleStrength > 0.0001f; }
    public bool ToggleBoss() { _bossTarget = _bossTarget > 0.5f ? 0f : 1f; return _bossTarget > 0.5f; }

    public bool ToggleHueDrift()
    {
        _hueDrift = !_hueDrift;
        if (!_hueDrift) _hueShift = 0f;
        return _hueDrift;
    }

    public bool ToggleCrt()
    {
        bool on = _crt < 0.5f;
        _crt = on ? 1f : 0f;
        _crtScan = on ? 0.5f : 0f;
        return on;
    }

    public string CyclePosterize()
    {
        if (_posterizeLevels < 1f) _posterizeLevels = 4f;
        else if (_posterizeLevels < 5f) _posterizeLevels = 6f;
        else if (_posterizeLevels < 7f) _posterizeLevels = 8f;
        else _posterizeLevels = 0f;
        return _posterizeLevels < 1f ? "Off" : ((int)_posterizeLevels).ToString();
    }

    public string CycleTemperature()
    {
        if (_temperature > 0.01f) { _temperature = -0.5f; return "Cool"; }
        if (_temperature < -0.01f) { _temperature = 0f; return "Neutral"; }
        _temperature = 0.5f; return "Warm";
    }

    public string CycleMoteTheme()
    {
        int n = (int)_moteTheme + 1;
        if (n > (int)MoteTheme.Sparks) n = 0;
        BuildMotes((MoteTheme)n);
        return _moteTheme.ToString();
    }

    public string CycleBlend()
    {
        // Off → Add → Screen → Multiply → Off, using Caustics (4) as the secondary.
        if (_secondaryIndex < 0) { _secondaryIndex = 4; _blendMode = 0; }
        else if (_blendMode == 0) _blendMode = 1;
        else if (_blendMode == 1) _blendMode = 2;
        else _secondaryIndex = -1;
        BuildSecondary(_secondaryIndex, _blendMode);
        if (_secondaryIndex < 0) return "Off";
        return _blendMode == 0 ? "Add" : _blendMode == 1 ? "Screen" : "Multiply";
    }

    // ---- read-only state for the corner control strip (initial button styling) ----

    public bool OverlayOn => _overlayEnabled;
    public bool BloomOn => _bloomStrength > 0.001f;
    public bool LeaksOn => _leakStrength > 0.001f;
    public bool DitherOn => _dither > 0.001f;
    public bool PaperOn => _paperStrength > 0.001f;
    public bool DepthOn => _depthStrength > 0.001f;
    public bool VigTintOn => _vigTint > 0.001f;
    public bool HueDriftOn => _hueDrift;
    public bool RippleOn => _rippleStrength > 0.0001f;
    public bool CrtOn => _crt > 0.5f;
    public bool BossOn => _bossTarget > 0.5f;

    public string IntensityName => _intensity < 0.34f ? "Low" : _intensity < 0.7f ? "Med" : "High";
    public string PosterizeName => _posterizeLevels < 1f ? "Off" : ((int)_posterizeLevels).ToString();
    public string TemperatureName => _temperature > 0.01f ? "Warm" : _temperature < -0.01f ? "Cool" : "Neutral";
    public string MoteThemeName => _moteTheme.ToString();
    public string BlendName => _secondaryIndex < 0 ? "Off"
        : _blendMode == 0 ? "Add" : _blendMode == 1 ? "Screen" : "Multiply";
}
