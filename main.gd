extends Node

# Preload degli ostacoli e collezionabili
var rock = preload("res://rocks.tscn")
var stand = preload("res://stand.tscn")
var ceppo = preload("res://ceppo.tscn")
var enemy = preload("res://enemy.tscn")
var dagger_scene = preload("res://dagger.tscn")

var obstacles_array := [rock, stand, ceppo, enemy]
var obstacles : Array = []
var daggers : Array = []
var has_dagger : bool = false
var thrown_daggers : Array = []
const ATTACK_DURATION : float = 0.25
const DIFFICULTY_MODIFIER: int = 25000

const FELIPE_START_POS := Vector2i(150, 485)
const CAM_START_POS := Vector2i(576, 324)
const SCORE_MODIFIER: int = 10
const MAX_DIFFICULTY: int = 2
const SPEED_MODIFIER: int = 18000 # Prima era 5000: ora la velocità cresce 3.6 volte più lentamente
const START_SPEED : float = 5.0
const MAX_SPEED : int = 18

var difficulty : int = 0
var in_main_menu : bool = true
var score : int = 0
var speed : float = START_SPEED
var screen_size : Vector2i
var ground_height : int
var game_running : bool = false
var last_obs
var high_score : int = 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	$PauseMenu.process_mode = Node.PROCESS_MODE_ALWAYS
	$MainMenu.process_mode = Node.PROCESS_MODE_ALWAYS
	
	screen_size = get_window().size
	ground_height = $Ground.get_node("Sprite2D").texture.get_height()
	
	for node in $GameOver.find_children("*", "BaseButton", true, false):
		node.pressed.connect(new_game)
		break
		
	for node in $PauseMenu.find_children("*", "BaseButton", true, false):
		if "MENU" in node.name.to_upper() or ("text" in node and "MENU" in node.text.to_upper()):
			node.pressed.connect(return_to_main_menu)
		elif "QUIT" in node.name.to_upper() or ("text" in node and "QUIT" in node.text.to_upper()):
			node.pressed.connect(quit_game)
		else:
			node.pressed.connect(resume_game)
	
	for node in $MainMenu.find_children("*", "BaseButton", true, false):
		if "START" in node.name.to_upper() or ("text" in node and "START" in node.text.to_upper()):
			node.pressed.connect(start_from_menu)
		elif "QUIT" in node.name.to_upper() or "EXIT" in node.name.to_upper() or ("text" in node and "QUIT" in node.text.to_upper()):
			node.pressed.connect(quit_game)
	
	new_game()
	show_main_menu()

func show_main_menu():
	in_main_menu = true
	game_running = false
	$MainMenu.show()
	$HUD.hide()
	$GameOver.hide()
	$PauseMenu.hide()

func start_from_menu():
	in_main_menu = false
	$MainMenu.hide()
	$HUD.show()
	new_game()

func new_game():
	if not is_inside_tree():
		return
	score = 0
	show_score()
	game_running = false
	get_tree().paused = false
	difficulty = 0
	last_obs = null
	for td in thrown_daggers:
			if is_instance_valid(td):
				td.queue_free()
	thrown_daggers.clear()
	for obs in obstacles:
		if is_instance_valid(obs):
			obs.queue_free()
	obstacles.clear()
	
	has_dagger = false
	has_dagger = false
	update_dagger_visuals(false)
	
	for d in daggers:
		if is_instance_valid(d):
			d.queue_free()
	daggers.clear()
	
	$Felipe.position = FELIPE_START_POS
	$Felipe.velocity = Vector2i(0, 0)
	$Camera2D.position = CAM_START_POS
	$Ground.position = Vector2i(0, 0)
	
	$HUD.get_node("InputLabel").show()
	$GameOver.hide()
	$PauseMenu.hide()

func _input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("ui_cancel") and game_running and not in_main_menu:
		toggle_pause()
	
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and game_running and not get_tree().paused:
			throw_dagger()

func toggle_pause() -> void:
	if get_tree().paused:
		resume_game()
	else:
		get_tree().paused = true
		$PauseMenu.show()

func resume_game() -> void:
	get_tree().paused = false
	$PauseMenu.hide()

func _process(delta):
	if get_tree().paused or in_main_menu:
		return

	if game_running:
		speed = START_SPEED + score / SPEED_MODIFIER
		if speed > MAX_SPEED:
			speed = MAX_SPEED
		adjust_difficult()
		
		generate_obs()
		
		$Felipe.position.x += speed
		$Camera2D.position.x += speed
		
		score += speed 
		show_score()
		
		if $Camera2D.position.x - $Ground.position.x > screen_size.x * 1.5:
			$Ground.position.x += screen_size.x
		
		# Muove in avanti i coltelli lanciati
		for i in range(thrown_daggers.size() - 1, -1, -1):
			var td = thrown_daggers[i]
			if not is_instance_valid(td):
				thrown_daggers.remove_at(i)
			else:
				td.position.x += speed + 12
				td.rotation += 15.0 * delta
				if td.position.x > ($Camera2D.position.x + screen_size.x):
					thrown_daggers.remove_at(i)
					td.queue_free()
			
		for i in range(obstacles.size() - 1, -1, -1):
			var obs = obstacles[i]
			if not is_instance_valid(obs):
				obstacles.remove_at(i)
			elif obs.position.x < ($Camera2D.position.x - screen_size.x):
				remove_obs(obs)
				
		for i in range(daggers.size() - 1, -1, -1):
			var d = daggers[i]
			if not is_instance_valid(d):
				daggers.remove_at(i)
			elif d.position.x < ($Camera2D.position.x - screen_size.x):
				daggers.remove_at(i)
				d.queue_free()
	else:
		if Input.is_action_pressed("ui_accept"):
			game_running = true
			$HUD.get_node("InputLabel").hide()

func generate_obs():
	if obstacles.is_empty() or not is_instance_valid(last_obs) or last_obs.position.x < score + randi_range(300, 500):
		var obs_type = obstacles_array[randi() % obstacles_array.size()]
		var obs
		var max_obs = 1 if obs_type == enemy else (difficulty + 1)
		
		for i in range(randi() % max_obs + 1): 
			obs = obs_type.instantiate()
			var obs_height : float = 0.0
			var obs_scale : Vector2 = Vector2.ONE
			
			if obs.has_node("Sprite2D"):
				var sprite = obs.get_node("Sprite2D")
				obs_height = sprite.texture.get_height()
				obs_scale = sprite.scale
			elif obs.has_node("AnimatedSprite2D"):
				var anim_sprite = obs.get_node("AnimatedSprite2D")
				var tex = anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
				obs_height = tex.get_height()
				obs_scale = anim_sprite.scale
				
			var obs_x : int = screen_size.x + score + 100 + (i * 100)
			var obs_y : int = screen_size.y - ground_height - (obs_height * obs_scale.y / 2) + 5
			last_obs = obs
			add_obs(obs, obs_x, obs_y)
			
		if is_instance_valid(last_obs) and randf() < 0.3 and not has_dagger:
			spawn_dagger(last_obs.position.x + randi_range(150, 250))

func add_obs(obs, x, y):
	obs.position = Vector2i(x, y)
	if obs.has_node("AnimatedSprite2D"):
		obs.get_node("AnimatedSprite2D").play()
	obs.body_entered.connect(hit_obs.bind(obs))
	add_child(obs)
	obstacles.append(obs)

func remove_obs(obs):
	if not is_instance_valid(obs):
		return
	
	# Se per caso è stato rilevato un nodo figlio (es. un'Area2D interna), risale al nodo presente in obstacles
	var target = obs
	while target != null and not (target in obstacles):
		target = target.get_parent()
	
	if target != null:
		obstacles.erase(target)
		target.hide() # Sparisce istantaneamente dallo schermo
		if target is CollisionObject2D:
			target.set_deferred("monitoring", false)
			target.set_deferred("monitorable", false)
		target.queue_free()
	else:
		# Fallback di sicurezza se non era nell'array obstacles
		obs.hide()
		obs.queue_free()

func hit_obs(body, obs):
	if body.name == "Felipe":
		game_over()

func spawn_dagger(x_pos: int) -> void:
	var d = dagger_scene.instantiate()
	var d_sprite = d.get_node("Sprite2D")
	var d_height = d_sprite.texture.get_height() * d_sprite.scale.y
	var d_y : int = screen_size.y - ground_height - (d_height / 2) - 10
	 
	d.position = Vector2i(x_pos, d_y)
	d.body_entered.connect(_on_dagger_collected.bind(d))
	add_child(d)
	daggers.append(d)

func _on_dagger_collected(body: Node, d: Area2D) -> void:
	if body.name == "Felipe":
		has_dagger = true
		$Tooksound.play()
		update_dagger_visuals(true)
		daggers.erase(d)
		if is_instance_valid(d):
			d.set_deferred("monitoring", false)
			d.queue_free()

func throw_dagger() -> void:
	if not has_dagger:
		return
	
	has_dagger = false
	update_dagger_visuals(false)
	
	var td = dagger_scene.instantiate()
	td.position = Vector2i($Felipe.position.x + 50, $Felipe.position.y)
	td.area_entered.connect(_on_thrown_dagger_hit.bind(td))
	add_child(td)
	thrown_daggers.append(td)

func show_score():
	$HUD.get_node("ScoreLabel").text = "SCORE: " + str(score / SCORE_MODIFIER)

func check_highscore():
	if score > high_score:
		high_score = score
		$HUD.get_node("HighscoreLabel").text = "HIGH SCORE: " + str(high_score / SCORE_MODIFIER)

func adjust_difficult():
	difficulty = score / DIFFICULTY_MODIFIER
	if difficulty > MAX_DIFFICULTY: 
		difficulty = MAX_DIFFICULTY

func game_over():
	check_highscore()
	get_tree().paused = true
	game_running = false
	$GameOver.show()

func quit_game() -> void:
	get_tree().quit()

func return_to_main_menu() -> void:
	new_game()
	show_main_menu()
	
func update_dagger_visuals(visible_state: bool) -> void:
	if $HUD.has_node("DaggerIcon"):
		$HUD.get_node("DaggerIcon").visible = visible_state
	if $Felipe.has_node("DaggerSprite"):
		$Felipe.get_node("DaggerSprite").visible = visible_state

func _on_thrown_dagger_hit(area: Area2D, td: Area2D) -> void:
	if area in obstacles and area.has_node("AnimatedSprite2D"):
		if has_node("Attacksound"):
			$Attacksound.play()
		score += 100
		show_score()
		remove_obs(area)
		
		thrown_daggers.erase(td)
		if is_instance_valid(td):
			td.set_deferred("monitoring", false)
			td.queue_free()
 
