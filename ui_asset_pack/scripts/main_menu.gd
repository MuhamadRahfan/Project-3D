extends Control

@export var game_title := "ETERNAL RUIN"
@export var subtitle := "THE LAST AGE"

func _ready() -> void:
    _build_menu()

func _build_menu() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#090b0e")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var shade := ColorRect.new()
    shade.color = Color(0.02, 0.025, 0.03, 0.45)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var content := VBoxContainer.new()
    content.anchor_left = 0.08
    content.anchor_top = 0.18
    content.anchor_right = 0.48
    content.anchor_bottom = 0.84
    content.add_theme_constant_override("separation", 16)
    add_child(content)

    var title := Label.new()
    title.text = game_title
    title.add_theme_font_size_override("font_size", 42)
    title.add_theme_color_override("font_color", Color("#d2b477"))
    content.add_child(title)

    var sub := Label.new()
    sub.text = subtitle
    sub.add_theme_font_size_override("font_size", 15)
    sub.add_theme_color_override("font_color", Color("#a79a80"))
    content.add_child(sub)

    var gap := Control.new()
    gap.custom_minimum_size.y = 30
    content.add_child(gap)

    for item in ["CONTINUE", "NEW GAME", "LOAD GAME", "SETTINGS", "EXIT"]:
        var b := Button.new()
        b.text = item
        b.custom_minimum_size = Vector2(300, 54)
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.add_theme_font_size_override("font_size", 18)
        b.add_theme_color_override("font_color", Color("#e5d8bd"))
        var normal := StyleBoxFlat.new()
        normal.bg_color = Color(0.08, 0.08, 0.075, 0.94)
        normal.border_color = Color("#987746")
        normal.set_border_width_all(1)
        normal.set_corner_radius_all(8)
        normal.content_margin_left = 22
        b.add_theme_stylebox_override("normal", normal)
        var hover := normal.duplicate()
        hover.bg_color = Color("#49391f")
        hover.border_color = Color("#d2b477")
        b.add_theme_stylebox_override("hover", hover)
        content.add_child(b)
        b.pressed.connect(_on_menu_pressed.bind(item))

func _on_menu_pressed(item: String) -> void:
    match item:
        "EXIT":
            get_tree().quit()
        "SETTINGS":
            print("Connect this button to your project's settings scene.")
        "NEW GAME":
            print("Connect this button to your project's new-game flow.")
        "CONTINUE":
            print("Connect this button to your project's save system.")
        "LOAD GAME":
            print("Connect this button to your project's load-game scene.")
