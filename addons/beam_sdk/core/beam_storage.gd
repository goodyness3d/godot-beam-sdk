class_name BeamStorage
extends RefCounted
## Stores session keys on this device. Extend this and assign Beam.storage to use
## a platform keychain instead.
##
## The file is encrypted with a key derived from the device ID. That stops casual
## copying, but not someone who can already run code as this user.

const DEFAULT_PATH := "user://beam_sessions.dat"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


## Returns an empty string if nothing is stored.
func read(key: String) -> String:
	return str(_load().get_value("sessions", key.sha256_text(), ""))


func write(key: String, value: String) -> Error:
	var file := _load()
	file.set_value("sessions", key.sha256_text(), value)
	return file.save_encrypted_pass(_path, _password())


func remove(key: String) -> void:
	var file := _load()
	if file.has_section_key("sessions", key.sha256_text()):
		file.set_value("sessions", key.sha256_text(), null)
		file.save_encrypted_pass(_path, _password())


func _load() -> ConfigFile:
	var file := ConfigFile.new()
	if FileAccess.file_exists(_path) and file.load_encrypted_pass(_path, _password()) != OK:
		return ConfigFile.new() # Unreadable, e.g. copied from another device: log in again.
	return file


func _password() -> String:
	var device := "" if OS.has_feature("web") else OS.get_unique_id()
	return ("beam-sdk:" + device).sha256_text()
