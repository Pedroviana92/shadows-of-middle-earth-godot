extends Node
## Global typed Signal Bus decoupling combat, Rivendell hub, dungeon runs, UI modals, saves, and audio.

signal input_scheme_changed(scheme: Dictionary)
signal save_loaded(slot_id: int, save_data: Dictionary)
signal save_updated(save_data: Dictionary)
signal loadout_changed(hero_id: String, weapon_id: String)
signal station_requested(station_id: String)
signal modal_closed()
signal toast_requested(message: String, accent: Color)
signal embark_requested()
signal return_to_title_requested()
signal return_to_hub_requested()
signal special_cast(hero_id: String, weapon_id: String, special_data: Dictionary)
signal dummy_struck(damage: int, is_crit: bool, source: String)
signal hitstop_requested(duration: float, shake: float, priority: bool)

# Dungeon Run Signals
signal chamber_banner_requested(title: String, subtitle: String, color: Color)
signal celebration_requested(data: Dictionary)
signal boon_draft_requested(giver: Dictionary, choices: Array)
signal cast_power_offered(new_power: Dictionary, current_power: Dictionary, source_label: String)
signal cast_power_changed(power: Dictionary)
signal hobbit_camp_requested(hobbit: Dictionary)
signal shire_shop_requested(act_index: int)
signal run_pause_toggled(paused: bool)
signal run_finished(summary: Dictionary)
