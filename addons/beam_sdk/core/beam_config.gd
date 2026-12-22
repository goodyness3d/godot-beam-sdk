class_name BeamConfig
extends RefCounted
## SDK settings. Defaults to Beam's Beta environment, which only serves testnets.

enum ApiEnvironment { BETA, PRODUCTION }

const BEAM_TESTNET := 13337
const BEAM_MAINNET := 4337
const BASE_URLS := {
	ApiEnvironment.BETA: "https://api.beta.onbeam.com",
	ApiEnvironment.PRODUCTION: "https://api.onbeam.com",
}
## Git-ignored file for your own key. See beam_config.example.cfg.
const LOCAL_FILE := "res://beam_config.local.cfg"

var environment := ApiEnvironment.BETA
var chain_id := BEAM_TESTNET
## The *publishable* key. The secret key must never be in a game client.
var publishable_api_key := ""
## How long to wait for the player to finish in the browser.
var browser_timeout_seconds := 240.0
var poll_interval_seconds := 1.0
var request_timeout_seconds := 30.0


func get_base_url() -> String:
	return BASE_URLS[environment]


static func load_from(path: String = LOCAL_FILE) -> BeamConfig:
	var config := BeamConfig.new()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return config
	config.publishable_api_key = str(file.get_value("beam", "publishable_api_key", "")).strip_edges()
	if str(file.get_value("beam", "environment", "beta")).to_lower() == "production":
		config.environment = ApiEnvironment.PRODUCTION
	config.chain_id = int(file.get_value("beam", "chain_id", BEAM_TESTNET))
	return config


## Returns an empty string if the settings are usable, otherwise what is wrong.
func get_problem() -> String:
	if publishable_api_key.is_empty():
		return "No Beam publishable API key is set. Copy beam_config.example.cfg to beam_config.local.cfg and add yours."
	if environment == ApiEnvironment.BETA and chain_id == BEAM_MAINNET:
		return "The Beta environment only supports testnets. Use PRODUCTION for Beam mainnet."
	return ""
