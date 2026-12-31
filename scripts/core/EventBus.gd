extends Node

## Autoload: global, stateless event channel.
## Simulation systems publish facts; the UI publishes commands. No game state lives here.

# --- Simulation facts ---
signal resource_inventory_changed(snapshot)
signal resource_transaction_rejected(reason, source_id)
signal resource_gained(resource_id, amount, reason)
signal storage_full(group)
signal season_changed(season_id, year)
signal day_passed(day, season_id, year)
signal simulation_speed_changed(speed, paused)
signal selection_changed(villager_ids, building_id)
signal villager_spawned(villager_id)
signal villager_state_changed(villager_id)
signal command_inspect_interior(building_id)
signal building_placed(building_id, definition_id)
signal building_completed(building_id)
signal placement_invalid(reason)
signal camera_orientation_changed(orientation, radians)
signal tool_changed(tool_id)
signal notification(text, kind)
signal game_saved(path)
signal game_loaded(path)
## The settlement was won or lost: game_ended(victory, progress dictionary).
signal game_ended(victory, progress)

# --- UI commands ---
signal command_tool_selected(tool_id)
signal command_build_selected(definition_id)
signal command_build_cancelled
signal command_assign_builders
signal command_spawn_raiders
signal command_demolish(building_id)
signal command_demolish_many(building_ids)
signal command_repair(building_id)
signal command_upgrade_defense(definition_id)
signal command_convert_gate(wall_id, include_neighbour)
signal command_toggle_help
signal command_research(tech_id)
signal command_advance_age()
signal command_show_tutorial()
signal command_toggle_research
signal command_toggle_trade
## The settlement entered a new age (index): the view celebrates and shifts its light.
signal age_celebrated(index)
signal command_toggle_diplomacy
signal command_trade(resource_id, selling)
signal research_completed(tech_id)
signal command_train_villager
signal command_train_villagers(count)
signal command_train_soldier(building_id, archer)
signal command_cancel_training(building_id, index)
signal command_train_unit(building_id, kind)
signal command_queue_pause(building_id, value)
signal command_queue_repeat(building_id, value)
signal command_rally_mode(building_id)
signal deposit_selected(cell)
signal tree_selected(cell)  ## a tree was clicked ((-1,-1) clears)
signal animal_selected(animal_id)  ## a wild animal was clicked (-1 clears)
signal command_hunt_animal(animal_id)
signal command_gate_mode(building_id, mode)
signal command_rally_set(building_id, world_position)
signal command_select_idle
signal command_auto_staff
## `info` may hold "ids" (units walking there) or "enemy" (the target) so the ring lasts until they arrive.
signal destination_marked(world_position, kind, info)
signal command_ship_move(world_position)
signal command_ship_recall
signal command_cycle_formation
signal command_toggle_auto_bell
signal command_soldier_target(delta)
signal command_open_main_menu
signal command_recall_soldiers
signal command_assault_rival
signal command_show_status
signal command_camera_bookmark(slot, save)
signal command_cycle_difficulty
signal command_toggle_auto_repair
signal command_hold_festival
signal command_repair_all
signal command_toggle_alert_pause
signal command_speed_selected(speed)
signal command_new_game
signal command_save_game
signal command_open_save_dialog
signal command_open_load_dialog
signal command_set_player_color(index)
signal command_set_home_visits(enabled)
signal command_set_sleep(enabled)
signal command_load_game
signal command_center_selection
signal command_toggle_bottom_panel
## Everything selected: villager ids and building ids (the building card follows the first one).
signal selection_set_changed(villager_ids, building_ids)
signal command_remove_units(ids)
signal command_center_keep
signal command_ring_bell
signal command_garrison_release(building_id, count)
signal command_post_man(building_id)
signal command_post_release(building_id)
signal command_set_graphics(level)
signal command_set_color_grade(index)
signal command_post_man_all(definition_id)
signal command_build_ship(building_id, kind)
signal command_select_soldiers
signal command_center_world(world_position)
signal command_assign_workers(building_id)
signal command_unassign_workers(building_id)
signal command_wall_toggled(enabled)
signal command_rotate_building
signal command_rotate_camera(direction)
signal command_cancel
signal command_stop
signal command_area_click(world_position)
signal command_banner_click(world_position)
signal command_banner_place(design)
signal command_area_place(kind)
signal command_area_move(area_id)
## Select the soldiers posted in a tower.
signal command_select_garrison(villager_ids)
## A work area was selected, moved or resized directly on the map.
signal work_areas_edited
signal command_set_stance(stance)
signal command_set_formation(kind)
signal command_patrol(ids, points)
signal command_attack_move(ids, destination)
signal command_garrison_selected
signal command_ungarrison_selected
signal command_smart(world_position)


func notify(text: String, kind: int = GameEnums.NotificationKind.INFO) -> void:
	notification.emit(text, kind)
