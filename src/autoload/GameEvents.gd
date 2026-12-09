extends Node
## Global typed Signal Bus decoupling combat, Rivendell hub, UI modals, saves, and audio.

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
