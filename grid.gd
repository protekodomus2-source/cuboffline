extends Node2D

# --- КОНСТАНТЫ МИРА ---
const COLS = 7
const ROWS = 13
const SIZE = 96
const LEVELS = [    
	{"Dirt": 100},
	{"Dirt": 75, "Stone": 25},
	{"Stone": 70, "Coal": 30},
	{"Stone": 70, "Coal": 30},
	{"Stone": 60, "Coal": 10, "Copper": 30},
	{"Stone": 50, "Iron": 50},
	{"Stone": 75, "Gold": 25},
	{"Stone": 50, "Copper": 50},
	{"Stone": 70, "Lapis": 20, "Redstone": 5, "Emerald": 5},
	{"Stone": 40, "Diamond": 25, "Iron": 25, "Redstone": 5, "Emerald": 5},
	{"Stone": 40, "Lapis": 40, "Diamond": 10, "Redstone": 5, "Emerald": 5},
	{"Stone": 40, "Diamond": 25, "Emerald": 10, "Redstone": 10, "Iron": 15},
	{"Bedrock": 100},
]

const SCENE_NAMES = {
	"Diamond": "diamond",
	"Bedrock": "Bedrock"
}

# --- ПЕРЕМЕННЫЕ ---
var blocks = {}
var is_breaking = false
var regen_btn
var input_field: LineEdit 

# --- ОСНОВНЫЕ ФУНКЦИИ ---

func _ready():
	# 1. Генерация мира
	_generate()
	
	# 2. Кнопка регенерации
	var btn_scene = preload("res://Button.tscn")
	regen_btn = btn_scene.instantiate()
	regen_btn.position = Vector2(COLS * SIZE / 2.0 - 150, ROWS * SIZE + 20)
	regen_btn.get_node("Button").pressed.connect(regenerate)
	add_child(regen_btn)
	
	# 3. Настройка системы Save/Give
	setup_save_system_buttons()

func _generate():
	for row in ROWS:
		var level = LEVELS[row] if row < LEVELS.size() else {"Bedrock": 100}
		for col in COLS:
			var type = _pick(level)
			_spawn_block(col, row, type)

func _pick(weights: Dictionary) -> String:
	var total = 0
	for w in weights.values(): total += w
	var r = randi() % total
	for type in weights:
		r -= weights[type]
		if r < 0: return type
	return weights.keys()[0]

func _get_anim(instance: Node) -> AnimatedSprite2D:
	var anim = instance.get_node_or_null("Area2D/AnimatedSprite2D")
	if not anim:
		anim = instance.get_node_or_null("AnimatedSprite2D")
	return anim

func _spawn_block(col: int, row: int, type: String):
	var scene_name = SCENE_NAMES.get(type, type)
	var scene = load("res://" + scene_name + ".tscn")
	var instance = scene.instantiate()
	add_child(instance)
	instance.position = Vector2(col * SIZE + SIZE / 2.0, row * SIZE + SIZE / 2.0)
	var anim = _get_anim(instance)
	if anim:
		anim.play("Idle")
	var btn = Button.new()
	btn.flat = true
	btn.size = Vector2(SIZE, SIZE)
	btn.position = Vector2(col * SIZE, row * SIZE)
	btn.pressed.connect(_on_block_clicked.bind(Vector2i(col, row)))
	add_child(btn)
	blocks[Vector2i(col, row)] = {"type": type, "node": instance, "btn": btn}

func _on_block_clicked(pos: Vector2i):
	if is_breaking: return
	var block = blocks.get(pos)
	if not block: return
	if block.type == "Bedrock": return
	is_breaking = true
	get_parent().get_node("Hand").play_swing()
	var anim = _get_anim(block.node)
	if anim:
		anim.play("Run")
	await get_tree().create_timer(1.0).timeout
	_destroy_block(pos)

func _destroy_block(pos: Vector2i):
	var block = blocks.get(pos)
	if not block: return
	block.node.queue_free()
	block.btn.queue_free()
	get_parent().get_node("LootTable").add_loot(block.type)
	blocks.erase(pos)
	is_breaking = false

func clear_grid():
	for pos in blocks:
		blocks[pos].node.queue_free()
		blocks[pos].btn.queue_free()
	blocks.clear()

func regenerate():
	clear_grid()
	is_breaking = false
	get_parent().get_node("LootTable").clear_cells()
	_generate()

# --- СИСТЕМА SAVE / GIVE ---

func setup_save_system_buttons():
	# Поле ввода (оставлено внизу)
	input_field = LineEdit.new()
	input_field.placeholder_text = "Вставь шифр..."
	input_field.alignment = HorizontalAlignment.HORIZONTAL_ALIGNMENT_CENTER
	input_field.custom_minimum_size = Vector2(400, 60)
	input_field.position = Vector2(50, 1400) 
	add_child(input_field)

	# Кнопка SAVE (Справа, на 500 пикселей ниже изначального)
	var save_scene = preload("res://ButtonSave.tscn")
	var btn_save_obj = save_scene.instantiate()
	btn_save_obj.position = Vector2(850, 540) # Было 40, стало 540
	btn_save_obj.scale = Vector2(0.7, 0.7)
	btn_save_obj.get_node("Button").pressed.connect(_on_save_pressed)
	add_child(btn_save_obj)

	# Кнопка GIVE (Еще ниже и с большим отрывом)
	var give_scene = preload("res://ButtonGive.tscn")
	var btn_give_obj = give_scene.instantiate()
	# Разница между кнопками теперь 250 пикселей (540 + 250 = 790)
	btn_give_obj.position = Vector2(850, 790) 
	btn_give_obj.scale = Vector2(0.7, 0.7)
	btn_give_obj.get_node("Button").pressed.connect(_on_give_pressed)
	add_child(btn_give_obj)

func _on_save_pressed():
	var loot_table = get_parent().get_node("LootTable")
	var inv_panel = loot_table.inventory_panel
	
	var save_data = {
		"hotbar": loot_table.inventory,
		"main_inv": inv_panel.inventory
	}
	
	var json_string = JSON.stringify(save_data)
	var encoded = Marshalls.raw_to_base64(json_string.to_utf8_buffer())
	
	input_field.text = encoded
	DisplayServer.clipboard_set(encoded)

func _on_give_pressed():
	var code = input_field.text.strip_edges()
	if code == "": return
		
	var decoded_bytes = Marshalls.base64_to_raw(code)
	if decoded_bytes.is_empty(): return
		
	var json_string = decoded_bytes.get_string_from_utf8()
	var data = JSON.parse_string(json_string)
	
	if data and data.has("hotbar") and data.has("main_inv"):
		var loot_table = get_parent().get_node("LootTable")
		var inv_panel = loot_table.inventory_panel
		
		loot_table.inventory = data["hotbar"]
		loot_table.clear_cells()
		
		inv_panel.inventory = data["main_inv"]
		inv_panel._update_grid()
		
		input_field.text = ""
