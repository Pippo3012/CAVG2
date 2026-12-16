extends CanvasLayer

func _ready() -> void:
	$Button_manager.show()
	$OptionsMenu.hide()

func _on_start_game_pressed() -> void:
	pass 

func _on_options_pressed() -> void:
	$Button_manager.hide()
	$OptionsMenu.show()

func _on_back_pressed() -> void:
	$OptionsMenu.hide()
	$Button_manager.show()

func _on_quit_pressed() -> void:
	get_tree().quit()
