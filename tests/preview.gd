extends SceneTree
# Renders only the mod's own panel in the test project. Defilade is not needed.

class PreviewHost extends Node:
	func _over_ui(_point: Vector2) -> bool:
		return true


func _initialize() -> void:
	call_deferred("_preview")


func _preview() -> void:
	create_timer(8.0).timeout.connect(func(): quit(1))
	var host := PreviewHost.new()
	root.add_child(host)
	var script = load("res://mods/defilade_god_power/main.gd")
	var ui = load("res://mods/defilade_god_power/panel.gd").new()
	host.add_child(ui)
	ui.setup(script.POWERS, false)
	ui.open_panel()
	ui.select_power("Nuke")
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rect := Rect2i(ui.panel.get_global_rect()).grow(14)
	var panel_image := root.get_texture().get_image().get_region(rect)
	quit(panel_image.save_png("res://dist/God-Powers-Menu.png"))
