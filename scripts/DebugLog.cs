// =============================================================================
// DebugLog
// =============================================================================
// Purpose:
//   Autoload Node that captures Godot engine log/error output through a
//   custom Logger and stores up to 500 ring-buffered entries (timestamped,
//   thread-safe). Also constructs an in-game overlay CanvasLayer with a
//   gear button that opens the SettingsModal, and embeds a DebugModal for
//   inspecting captured log entries. Includes a flash-tween effect on the
//   gear button.
//
// Interactions:
//   - DebugModal: instantiated and added as a child of the overlay; opened
//     from SettingsModal callback to display captured log entries.
//   - SettingsModal: instantiated with an Open-modal callback; shown when
//     the gear button is pressed.
//   - CapturingLogger (nested): registered with OS.AddLogger to forward
//     all engine messages and errors into Append().
// =============================================================================

#nullable enable
using Godot;
using System.Collections.Generic;

public partial class DebugLog : Node
{
    public static DebugLog? Instance { get; private set; }

    private const int MaxEntries = 500;
    private const int OverlayLayer = 128;

    private readonly LinkedList<string> _entries = new();
    private readonly object _lock = new();
    private CapturingLogger? _logger;
    private DebugModal? _modal;
    private SettingsModal? _settings;
    private Tween? _gearFlashTween;

    public override void _Ready()
    {
        Instance = this;
        _logger = new CapturingLogger(this);
        OS.AddLogger(_logger);
        GD.Print("[DebugLog] ready");
        CallDeferred(MethodName.AttachOverlay);
    }

    public override void _ExitTree()
    {
        if (_logger != null)
        {
            OS.RemoveLogger(_logger);
            _logger = null;
        }
        if (Instance == this) Instance = null;
    }

    public void Append(string kind, string message)
    {
        lock (_lock)
        {
            string ts = Time.GetTimeStringFromSystem();
            _entries.AddLast($"[{ts}] [{kind}] {message}");
            while (_entries.Count > MaxEntries) _entries.RemoveFirst();
        }
    }

    public string Snapshot()
    {
        lock (_lock) return string.Join("\n", _entries);
    }

    public int EntryCount
    {
        get { lock (_lock) return _entries.Count; }
    }

    public void Clear()
    {
        lock (_lock) _entries.Clear();
    }

    private void AttachOverlay()
    {
        var layer = new CanvasLayer { Layer = OverlayLayer };
        AddChild(layer);

        var root = new Control();
        root.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        root.MouseFilter = Control.MouseFilterEnum.Ignore;
        layer.AddChild(root);

        Texture2D? tex = ResourceLoader.Exists("res://textures/ui/gear.png")
            ? GD.Load<Texture2D>("res://textures/ui/gear.png")
            : null;

        Control button;
        if (tex != null)
        {
            var b = new TextureButton();
            b.TextureNormal = tex;
            b.IgnoreTextureSize = true;
            b.StretchMode = TextureButton.StretchModeEnum.KeepAspectCentered;
            b.Modulate = new Color(0.40f, 0.42f, 0.45f, 0.9f);
            button = b;
            ((TextureButton)button).Pressed += OpenSettings;
        }
        else
        {
            var b = new Button();
            b.Text = "⚙";
            b.AddThemeFontSizeOverride("font_size", 44);
            button = b;
            ((Button)button).Pressed += OpenSettings;
        }
        button.CustomMinimumSize = new Vector2(72, 72);
        button.AnchorLeft = 1.0f; button.AnchorRight = 1.0f;
        button.AnchorTop = 0.0f; button.AnchorBottom = 0.0f;
        button.OffsetLeft = -80; button.OffsetTop = 8;
        button.OffsetRight = -8; button.OffsetBottom = 80;
        button.TooltipText = "Settings";
        Color originalModulate = button.Modulate;
        ((BaseButton)button).ButtonDown += () => FlashGear(button, originalModulate);
        root.AddChild(button);

        _modal = new DebugModal();
        root.AddChild(_modal);

        _settings = new SettingsModal(() => _modal?.Open());
        root.AddChild(_settings);

        AttachPaletteSwatches(root);
        AttachEffectControls(root);
    }

    // Always-visible palette picker: a row of small colored squares in the
    // bottom-left corner (no labels). Each sets BackgroundManager's palette.
    private static void AttachPaletteSwatches(Control root)
    {
        // Driven by BackgroundManager.PaletteCount so added palettes (item 8)
        // get a swatch automatically.
        string[] names =
        {
            "Teal", "Violet", "Crimson", "Cobalt", "Amber", "Emerald",
            "Neon", "Sunset", "Toxic", "Ember",
        };

        const int sw = 60, gap = 6, margin = 12;
        for (int i = 0; i < BackgroundManager.PaletteCount; i++)
        {
            int idx = i;
            Color tint = BackgroundManager.PaletteSwatch(i);
            var b = new Button();
            b.CustomMinimumSize = new Vector2(sw, sw);
            b.TooltipText = i < names.Length ? names[i] : $"Palette {i + 1}";
            b.FocusMode = Control.FocusModeEnum.None;
            b.AddThemeStyleboxOverride("normal", SwatchStyle(tint, 0));
            b.AddThemeStyleboxOverride("hover", SwatchStyle(tint, 2));
            b.AddThemeStyleboxOverride("pressed", SwatchStyle(tint, 2));
            b.AddThemeStyleboxOverride("focus", SwatchStyle(tint, 0));

            // Anchor to the bottom-left corner.
            b.AnchorLeft = 0f; b.AnchorRight = 0f;
            b.AnchorTop = 1f; b.AnchorBottom = 1f;
            b.OffsetLeft = margin + i * (sw + gap);
            b.OffsetRight = b.OffsetLeft + sw;
            b.OffsetTop = -(margin + sw);
            b.OffsetBottom = -margin;

            b.Pressed += () => BackgroundManager.Instance?.SetPalette(idx);
            root.AddChild(b);
        }
    }

    // Always-visible effect controls: a top-left strip of toggle/cycle buttons
    // (mirrors the bottom-left palette swatches). Replaces the Effects / Ambient /
    // Scenes sections that used to live in the SettingsModal drawer. "Motes" cycles
    // the foreground particle layer (the "glowing dots") incl. Off.
    private static void AttachEffectControls(Control root)
    {
        var col = new VBoxContainer();
        col.MouseFilter = Control.MouseFilterEnum.Ignore;
        col.AnchorLeft = 0f; col.AnchorTop = 0f; col.AnchorRight = 0f; col.AnchorBottom = 0f;
        col.OffsetLeft = 12; col.OffsetTop = 10;
        col.AddThemeConstantOverride("separation", 6);
        root.AddChild(col);

        // Row group 1 — effect toggles / cycles + confetti.
        var fx = MakeFlow();
        col.AddChild(fx);

        AddToggle(fx, "Overlay", () => BM()?.OverlayOn ?? false, () => BM()?.ToggleOverlay() ?? false);
        AddToggle(fx, "Bloom", () => BM()?.BloomOn ?? false, () => BM()?.ToggleBloom() ?? false);
        AddToggle(fx, "Leaks", () => BM()?.LeaksOn ?? false, () => BM()?.ToggleLeaks() ?? false);
        AddToggle(fx, "Dither", () => BM()?.DitherOn ?? false, () => BM()?.ToggleDither() ?? false);
        AddToggle(fx, "Paper", () => BM()?.PaperOn ?? false, () => BM()?.TogglePaper() ?? false);
        AddToggle(fx, "Depth", () => BM()?.DepthOn ?? false, () => BM()?.ToggleDepth() ?? false);
        AddToggle(fx, "VigTint", () => BM()?.VigTintOn ?? false, () => BM()?.ToggleVigTint() ?? false);
        AddToggle(fx, "HueDrift", () => BM()?.HueDriftOn ?? false, () => BM()?.ToggleHueDrift() ?? false);
        AddToggle(fx, "Ripple", () => BM()?.RippleOn ?? false, () => BM()?.ToggleRipple() ?? false);
        AddToggle(fx, "CRT", () => BM()?.CrtOn ?? false, () => BM()?.ToggleCrt() ?? false);
        AddToggle(fx, "Boss", () => BM()?.BossOn ?? false, () => BM()?.ToggleBoss() ?? false);

        AddCycle(fx, "Intensity", () => BM()?.IntensityName ?? "", () => BM()?.CycleIntensity() ?? "");
        AddCycle(fx, "Posterize", () => BM()?.PosterizeName ?? "", () => BM()?.CyclePosterize() ?? "");
        AddCycle(fx, "Temp", () => BM()?.TemperatureName ?? "", () => BM()?.CycleTemperature() ?? "");
        AddCycle(fx, "Motes", () => BM()?.MoteThemeName ?? "", () => BM()?.CycleMoteTheme() ?? "");
        AddCycle(fx, "Blend", () => BM()?.BlendName ?? "", () => BM()?.CycleBlend() ?? "");

        var conf = MakeFxButton("Confetti", false);
        conf.Pressed += () => BM()?.BurstConfetti();
        fx.AddChild(conf);

        // Row group 2 — curated scene presets.
        var scenes = MakeFlow();
        col.AddChild(scenes);
        for (int i = 0; i < BackgroundManager.SceneNames.Length; i++)
        {
            int idx = i;
            var sb = MakeFxButton(BackgroundManager.SceneNames[i], false);
            sb.Pressed += () => BM()?.ApplyScene(idx);
            scenes.AddChild(sb);
        }
    }

    private static BackgroundManager? BM() => BackgroundManager.Instance;

    private static HFlowContainer MakeFlow()
    {
        var f = new HFlowContainer();
        f.MouseFilter = Control.MouseFilterEnum.Ignore;
        f.CustomMinimumSize = new Vector2(1150, 0);
        f.AddThemeConstantOverride("h_separation", 6);
        f.AddThemeConstantOverride("v_separation", 6);
        return f;
    }

    private static Button MakeFxButton(string text, bool on)
    {
        var b = new Button();
        b.Text = text;
        b.FocusMode = Control.FocusModeEnum.None;
        b.AddThemeFontSizeOverride("font_size", 22);
        b.AddThemeStyleboxOverride("normal", FxStyle(on));
        b.AddThemeStyleboxOverride("hover", FxStyle(on));
        b.AddThemeStyleboxOverride("pressed", FxStyle(true));
        b.AddThemeColorOverride("font_color", new Color(0.92f, 0.94f, 0.98f));
        return b;
    }

    private static void AddToggle(HFlowContainer parent, string label,
                                  System.Func<bool> get, System.Func<bool> toggle)
    {
        var b = MakeFxButton(label, get());
        b.Pressed += () =>
        {
            bool on = toggle();
            b.AddThemeStyleboxOverride("normal", FxStyle(on));
            b.AddThemeStyleboxOverride("hover", FxStyle(on));
        };
        parent.AddChild(b);
    }

    private static void AddCycle(HFlowContainer parent, string label,
                                 System.Func<string> get, System.Func<string> cycle)
    {
        var b = MakeFxButton($"{label}: {get()}", true);
        b.Pressed += () => b.Text = $"{label}: {cycle()}";
        parent.AddChild(b);
    }

    private static StyleBoxFlat FxStyle(bool on)
    {
        var s = new StyleBoxFlat();
        s.BgColor = new Color(0.10f, 0.11f, 0.14f, 0.82f);
        s.CornerRadiusTopLeft = s.CornerRadiusTopRight = 6;
        s.CornerRadiusBottomLeft = s.CornerRadiusBottomRight = 6;
        s.BorderColor = on ? new Color(0.45f, 0.85f, 1f, 0.95f) : new Color(1f, 1f, 1f, 0.18f);
        s.BorderWidthLeft = s.BorderWidthRight = on ? 2 : 1;
        s.BorderWidthTop = s.BorderWidthBottom = on ? 2 : 1;
        s.ContentMarginLeft = s.ContentMarginRight = 9;
        s.ContentMarginTop = s.ContentMarginBottom = 5;
        return s;
    }

    private static StyleBoxFlat SwatchStyle(Color fill, int border)
    {
        var s = new StyleBoxFlat();
        s.BgColor = fill;
        s.CornerRadiusTopLeft = s.CornerRadiusTopRight = 6;
        s.CornerRadiusBottomLeft = s.CornerRadiusBottomRight = 6;
        s.BorderColor = new Color(1f, 1f, 1f, 0.85f);
        s.BorderWidthLeft = s.BorderWidthRight = border;
        s.BorderWidthTop = s.BorderWidthBottom = border;
        return s;
    }

    private void OpenModal() => _modal?.Open();
    private void OpenSettings()
    {
        GD.Print("[DebugLog] gear Pressed — opening settings");
        _settings?.Open();
    }

    private void FlashGear(Control button, Color originalModulate)
    {
        GD.Print("[DebugLog] gear ButtonDown received");
        if (_gearFlashTween != null && _gearFlashTween.IsValid()) _gearFlashTween.Kill();
        button.Modulate = new Color(1.0f, 0.9f, 0.2f, 1.0f);
        _gearFlashTween = CreateTween();
        _gearFlashTween.TweenProperty(button, "modulate", originalModulate, 0.35);
    }

    private partial class CapturingLogger : Logger
    {
        private readonly DebugLog _owner;

        public CapturingLogger(DebugLog owner) { _owner = owner; }

        public override void _LogMessage(string message, bool error)
        {
            _owner.Append(error ? "stderr" : "log", message.TrimEnd());
        }

        public override void _LogError(string function, string file, int line,
                                       string code, string rationale,
                                       bool editorNotify, int errorType,
                                       Godot.Collections.Array<ScriptBacktrace> scriptBacktraces)
        {
            string kind = errorType switch
            {
                0 => "err",
                1 => "warn",
                2 => "script",
                3 => "shader",
                _ => "err"
            };
            string where = string.IsNullOrEmpty(file) ? function : $"{file}:{line} {function}";
            string body = string.IsNullOrEmpty(rationale) ? code : $"{rationale} ({code})";
            _owner.Append(kind, $"{where} — {body}");
        }
    }
}
