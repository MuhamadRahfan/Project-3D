extends Control

@export var player_level := 1
@export var hp_value := 100.0
@export var stamina_value := 100.0
@export var active_weapon_name := "ACTIVE WEAPON"

func _ready() -> void:
    _build_hud()

func _build_hud() -> void:
    var stats := VBoxContainer.new()
    stats.position = Vector2(28, 24)
    stats.custom_minimum_size = Vector2(270, 110)
    stats.add_theme_constant_override("separation", 8)
    add_child(stats)

    var level := Label.new()
    level.text = "LEVEL %02d" % player_level
    level.add_theme_color_override("font_color", Color("#d2b477"))
    level.add_theme_font_size_override("font_size", 17)
    stats.add_child(level)

    _add_bar(stats, "HP", hp_value, Color("#9d4543"))
    _add_bar(stats, "STAMINA", stamina_value, Color("#b59a57"))

    var weapon := Label.new()
    weapon.text = "⚔  " + active_weapon_name
    weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    weapon.anchor_left = 0.35
    weapon.anchor_right = 0.65
    weapon.anchor_top = 0.88
    weapon.anchor_bottom = 0.96
    weapon.add_theme_color_override("font_color", Color("#d2b477"))
    weapon.add_theme_font_size_override("font_size", 17)
    add_child(weapon)

    var location := Label.new()
    location.text = "SANCTUARY"
    location.anchor_left = 0.4
    location.anchor_right = 0.6
    location.anchor_top = 0.035
    location.anchor_bottom = 0.08
    location.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    location.add_theme_color_override("font_color", Color("#c7b58f"))
    location.add_theme_font_size_override("font_size", 16)
    add_child(location)

func _add_bar(parent: Control, label_text: String, value: float, fill: Color) -> void:
    var label := Label.new()
    label.text = label_text
    label.add_theme_color_override("font_color", Color("#c8bda8"))
    label.add_theme_font_size_override("font_size", 12)
    parent.add_child(label)

    var bar := ProgressBar.new()
    bar.custom_minimum_size = Vector2(250, 13)
    bar.min_value = 0
    bar.max_value = 100
    bar.value = clampf(value, 0.0, 100.0)
    bar.show_percentage = false
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color("#252525")
    bg.set_corner_radius_all(4)
    var fg := StyleBoxFlat.new()
    fg.bg_color = fill
    fg.set_corner_radius_all(4)
    bar.add_theme_stylebox_override("background", bg)
    bar.add_theme_stylebox_override("fill", fg)
    parent.add_child(bar)

# Call these from your existing player/stats systems.
func set_hp(value: float) -> void:
    hp_value = clampf(value, 0.0, 100.0)
    _refresh()

func set_stamina(value: float) -> void:
    stamina_value = clampf(value, 0.0, 100.0)
    _refresh()

func _refresh() -> void:
    for child in get_children():
        child.queue_free()
    _build_hud()
