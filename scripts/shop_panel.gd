class_name ShopPanelUI
extends CanvasLayer

signal shop_closed
signal item_purchased(item_id: String, cost: int)

var _gold_label: Label = null
var _status_label: Label = null
var _items_box: HBoxContainer = null
var _gold_ref: int = 0
var _dmg_ranks: int = 0
var _armor_ranks: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.06, 0.06, 0.84)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 48
	vbox.offset_right = -48
	vbox.offset_top = 40
	vbox.offset_bottom = -40
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	add_child(vbox)

	var title := Label.new()
	title.text = "GROVE FORGE & SANCTUARY SHOP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	vbox.add_child(title)

	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_font_size_override("font_size", 24)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40))
	vbox.add_child(_gold_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
	_status_label.text = "Spend gold earned from camps, guardians, and relics"
	vbox.add_child(_status_label)

	_items_box = HBoxContainer.new()
	_items_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_items_box.add_theme_constant_override("separation", 18)
	vbox.add_child(_items_box)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(220, 56)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.text = "CLOSE FORGE"
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(_close)
	vbox.add_child(close_btn)


func open_shop(current_gold: int, dmg_ranks: int, armor_ranks: int) -> void:
	_gold_ref = current_gold
	_dmg_ranks = dmg_ranks
	_armor_ranks = armor_ranks
	_status_label.text = "Spend gold earned from camps, guardians, and relics"
	_rebuild_cards()
	visible = true
	get_tree().paused = true


func refresh_gold(current_gold: int, dmg_ranks: int, armor_ranks: int, msg: String = "") -> void:
	_gold_ref = current_gold
	_dmg_ranks = dmg_ranks
	_armor_ranks = armor_ranks
	if msg != "":
		_status_label.text = msg
	_rebuild_cards()


func _rebuild_cards() -> void:
	_gold_label.text = "Your Gold: %d G" % _gold_ref
	for ch in _items_box.get_children():
		ch.queue_free()

	var dmg_cost := 70 + _dmg_ranks * 25
	var arm_cost := 65 + _armor_ranks * 25
	var catalog: Array[Dictionary] = [
		{
			"id": "potion",
			"title": "Elixir of Life",
			"desc": "Instantly heal 65% of Max HP",
			"cost": 40,
			"color": Color(0.32, 0.92, 0.48),
		},
		{
			"id": "sharpen",
			"title": "Forge Temper",
			"desc": "+15% Attack Damage\n(Rank %d)" % _dmg_ranks,
			"cost": dmg_cost,
			"color": Color(0.98, 0.46, 0.30),
		},
		{
			"id": "plate",
			"title": "Ironbark Plate",
			"desc": "+3 Armor & +25 Max HP\n(Rank %d)" % _armor_ranks,
			"cost": arm_cost,
			"color": Color(0.42, 0.80, 0.98),
		},
		{
			"id": "epic_weapon",
			"title": "Mythic Forge",
			"desc": "Drop a guaranteed Epic or Legendary Weapon!",
			"cost": 110,
			"color": Color(0.96, 0.74, 0.24),
		},
	]

	for entry in catalog:
		var iid: String = String(entry["id"])
		var cost: int = int(entry["cost"])
		var col: Color = entry["color"]
		var can_afford := _gold_ref >= cost

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(240, 235)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.13, 0.13, 0.96)
		sb.border_color = col if can_afford else Color(0.32, 0.34, 0.36)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		card.add_theme_stylebox_override("panel", sb)
		_items_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)

		var tl := Label.new()
		tl.text = String(entry["title"])
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", 22)
		tl.add_theme_color_override("font_color", col)
		cv.add_child(tl)

		var dl := Label.new()
		dl.text = String(entry["desc"])
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dl.add_theme_font_size_override("font_size", 16)
		cv.add_child(dl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 48)
		btn.text = "BUY (%d G)" % cost
		btn.disabled = not can_afford
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(func():
			item_purchased.emit(iid, cost)
		)
		cv.add_child(btn)


func _close() -> void:
	AudioManager.play_sfx("click", -4.0, 0.04)
	visible = false
	get_tree().paused = false
	shop_closed.emit()
