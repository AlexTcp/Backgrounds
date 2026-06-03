// =============================================================================
// SettingsModal
// =============================================================================
// Purpose:
//   Right-side slide-in drawer Control built programmatically. Hosts the Style
//   list (every BackgroundManager style) plus Logs and Resume. Picking a style
//   swaps the active background live and leaves the drawer open; Resume closes
//   the drawer; Logs invokes the supplied callback to open DebugModal. Animates
//   panel translation + scrim fade via Tween, dismisses on click outside.
//   (The palette picker now lives as small colored swatches in the bottom-left
//   corner — built by DebugLog, not here.)
//
// Interactions:
//   - DebugLog: instantiated by DebugLog and given a callback that opens
//     DebugLog's DebugModal when "Logs" is pressed.
//   - BackgroundManager: Style buttons call SetBackground(idx).
// =============================================================================

#nullable enable
using Godot;
using System;

public partial class SettingsModal : Control
{
    private const int DrawerWidth = 720;
    private const double SlideDuration = 0.22;

    private readonly Action _onLogsRequested;

    private ColorRect? _scrim;
    private Panel? _drawer;
    private Tween? _slide;
    private bool _open;

    private VBoxContainer? _main_view;

    public SettingsModal(Action onLogsRequested)
    {
        _onLogsRequested = onLogsRequested;
    }

    public override void _Ready()
    {
        AnchorRight = 1.0f;
        AnchorBottom = 1.0f;
        MouseFilter = MouseFilterEnum.Ignore;
        Visible = false;
        Build();
    }

    private void Build()
    {
        _scrim = new ColorRect();
        _scrim.Color = new Color(0, 0, 0, 0f);
        _scrim.AnchorRight = 1.0f;
        _scrim.AnchorBottom = 1.0f;
        _scrim.MouseFilter = MouseFilterEnum.Stop;
        _scrim.GuiInput += OnScrimInput;
        AddChild(_scrim);

        _drawer = new Panel();
        var style = new StyleBoxFlat();
        style.BgColor = new Color(0.12f, 0.14f, 0.18f);
        style.BorderWidthLeft = 1;
        style.BorderColor = new Color(0.30f, 0.35f, 0.42f);
        _drawer.AddThemeStyleboxOverride("panel", style);

        _drawer.AnchorLeft = 1.0f;
        _drawer.AnchorRight = 1.0f;
        _drawer.AnchorTop = 0.0f;
        _drawer.AnchorBottom = 1.0f;
        _drawer.OffsetLeft = 0;
        _drawer.OffsetRight = DrawerWidth;
        _drawer.MouseFilter = MouseFilterEnum.Stop;
        AddChild(_drawer);

        _main_view = BuildMainView();
        _drawer.AddChild(_main_view);
    }

    private VBoxContainer BuildMainView()
    {
        // Outer column: a pinned title + a scrollable button list, so the menu
        // keeps working when its buttons are taller than the drawer.
        var content = new VBoxContainer();
        content.AnchorRight = 1.0f;
        content.AnchorBottom = 1.0f;
        content.OffsetLeft = 40;
        content.OffsetTop = 48;
        content.OffsetRight = -40;
        content.OffsetBottom = -48;
        content.AddThemeConstantOverride("separation", 20);

        var title = new Label();
        title.Text = "Background";
        title.AddThemeFontSizeOverride("font_size", 48);
        title.AddThemeColorOverride("font_color", new Color(0.96f, 0.96f, 0.98f));
        content.AddChild(title);

        content.AddChild(new HSeparator());

        var scroll = new ScrollContainer();
        scroll.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        scroll.SizeFlagsVertical = SizeFlags.ExpandFill;
        scroll.HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled;
        // Pass so a finger-drag starting on a button still reaches the scroll
        // container for touch-scroll detection.
        scroll.MouseFilter = MouseFilterEnum.Pass;
        content.AddChild(scroll);

        var list = new VBoxContainer();
        list.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        list.AddThemeConstantOverride("separation", 28);
        list.MouseFilter = MouseFilterEnum.Pass;
        scroll.AddChild(list);

        // Style section — pick which background shader/scene is active.
        list.AddChild(MakeSubheader("Style"));
        for (int i = 0; i < BackgroundManager.Names.Length; i++)
        {
            // Hide styles disabled on this platform (feedback sims on mobile).
            if (!BackgroundManager.StyleAllowedOnPlatform(i)) continue;
            int idx = i;
            var sb = MakeDrawerButton(BackgroundManager.Names[i]);
            sb.MouseFilter = MouseFilterEnum.Pass;
            sb.Pressed += () => SetStyle(idx);
            list.AddChild(sb);
        }

        // Effects / scenes / ambient now live in the always-visible top-left
        // corner strip (DebugLog.AttachEffectControls), like the palette swatches.

        list.AddChild(new HSeparator());

        var logsBtn = MakeDrawerButton("Logs");
        logsBtn.MouseFilter = MouseFilterEnum.Pass;
        logsBtn.Pressed += OnLogsPressed;
        list.AddChild(logsBtn);

        var resumeBtn = MakeDrawerButton("Resume");
        resumeBtn.MouseFilter = MouseFilterEnum.Pass;
        resumeBtn.Pressed += Close;
        list.AddChild(resumeBtn);

        return content;
    }

    private void SetStyle(int idx)
    {
        if (BackgroundManager.Instance != null) BackgroundManager.Instance.SetBackground(idx);
        else GD.PushWarning("SettingsModal: no BackgroundManager in scene");
    }

    private static Label MakeSubheader(string text)
    {
        var l = new Label();
        l.Text = text;
        l.AddThemeFontSizeOverride("font_size", 28);
        l.AddThemeColorOverride("font_color", new Color(0.70f, 0.74f, 0.80f));
        return l;
    }

    private static Button MakeDrawerButton(string text)
    {
        var b = new Button();
        b.Text = text;
        b.CustomMinimumSize = new Vector2(0, 88);
        b.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        b.AddThemeFontSizeOverride("font_size", 36);
        return b;
    }

    public void Open()
    {
        if (_open || _drawer == null || _scrim == null) return;
        _open = true;
        Visible = true;
        MouseFilter = MouseFilterEnum.Stop;

        _scrim.Color = new Color(0, 0, 0, 0f);
        _drawer.OffsetLeft = 0;
        _drawer.OffsetRight = DrawerWidth;

        if (_slide != null && _slide.IsValid()) _slide.Kill();
        _slide = CreateTween().SetParallel(true);
        _slide.TweenProperty(_drawer, "offset_left", -(double)DrawerWidth, SlideDuration)
              .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _slide.TweenProperty(_drawer, "offset_right", 0.0, SlideDuration)
              .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _slide.TweenProperty(_scrim, "color", new Color(0, 0, 0, 0.45f), SlideDuration)
              .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
    }

    private void Close()
    {
        if (!_open || _drawer == null || _scrim == null) return;
        _open = false;

        if (_slide != null && _slide.IsValid()) _slide.Kill();
        _slide = CreateTween().SetParallel(true);
        _slide.TweenProperty(_drawer, "offset_left", 0.0, SlideDuration)
              .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.In);
        _slide.TweenProperty(_drawer, "offset_right", (double)DrawerWidth, SlideDuration)
              .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.In);
        _slide.TweenProperty(_scrim, "color", new Color(0, 0, 0, 0f), SlideDuration)
              .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.In);
        _slide.Chain().TweenCallback(Callable.From(OnCloseFinished));
    }

    private void OnCloseFinished()
    {
        if (_open) return;
        Visible = false;
        MouseFilter = MouseFilterEnum.Ignore;
    }

    private void OnLogsPressed()
    {
        Close();
        _onLogsRequested?.Invoke();
    }

    private void OnScrimInput(InputEvent ev)
    {
        if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
        {
            Close();
            AcceptEvent();
        }
    }
}
