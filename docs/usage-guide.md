# Usage guide

How to do the common jobs with the Beam SDK for Godot. Install it first by following the [README](../README.md#add-it-to-your-game).

- [How the pieces fit together](#how-the-pieces-fit-together)
- [Handle results](#handle-results)
- [Log a player in](#log-a-player-in)
- [Start a session](#start-a-session)
- [Restore a returning player](#restore-a-returning-player)
- [Show items](#show-items)
- [Show balances](#show-balances)
- [Send a transaction](#send-a-transaction)
- [Transfer an item](#transfer-an-item)
- [Log out or end a session](#log-out-or-end-a-session)
- [Prepare a release](#prepare-a-release)

The examples call `show_message(text)`, which stands for your own way of showing text to the player.

## How the pieces fit together

| Term | Meaning |
| --- | --- |
| **Entity ID** | Your own ID for a player, 3 to 250 characters long. Use the same one every time. |
| **Connection** | Links a Beam wallet to that entity ID. The player logs in through the browser. |
| **Session** | The player's permission for this device to sign for your game's contracts until a set time. |
| **Operation** | Something waiting to be signed, such as a transaction. Beam keeps it for 24 hours. |
| **Sponsored** | Your game pays the gas, so the player needs no BEAM. This is the default. |

A typical order is: connect, start a session, create an operation, sign it.

## Handle results

Every call that contacts Beam must be awaited, and returns a `BeamResult`. Check `ok` before using `data`.

```gdscript
func load_player() -> void:
	var result := await Beam.get_user("player-42")
	if result.ok:
		print(result.data["wallets"])
	elif result.error.is_transient():
		show_message("Beam is not reachable right now. Please try again.")
	else:
		show_message(result.error.message)
```

`data` is usually a Dictionary with the fields Beam returns. Godot reads all JSON numbers as floats, so wrap whole numbers in `int()`. See [Errors](errors.md) for what each error means.

## Log a player in

`connect_user` opens the browser and waits for the player to finish. Show a message and a Cancel button while it waits.

```gdscript
func _ready() -> void:
	Beam.browser_opened.connect(_on_browser_opened)


func _on_browser_opened(_url: String) -> void:
	show_message("Continue in your browser, then come back here.")


func _on_cancel_pressed() -> void:
	Beam.cancel_pending()


func log_in() -> void:
	var login := await Beam.connect_user("player-42")
	if login.ok:
		show_message("Welcome!")
	elif login.error.type != BeamError.Type.CANCELLED:
		show_message(login.error.message)
```

To offer your own "Continue with Google" button, pass a provider:

```gdscript
func log_in_with_google() -> void:
	var login := await Beam.connect_user("player-42", BeamClient.AuthProvider.GOOGLE)
	print(login.ok)
```

If you have no player IDs of your own, leave the ID empty. Beam assigns one, which you must save:

```gdscript
func log_in_without_id() -> void:
	var login := await Beam.connect_user()
	if login.ok:
		var entity_id: String = login.data["entityId"]
		print("Save this for next time: ", entity_id)
```

## Start a session

With a session, players approve once and are not sent to the browser for every transaction.

```gdscript
func start_session() -> void:
	var result := await Beam.create_session("player-42", 24 * 60 * 60)
	if result.ok:
		var session: BeamSession = result.data
		var minutes := int((session.end_time - Time.get_unix_time_from_system()) / 60.0)
		show_message("Session active for %d minutes." % minutes)
	else:
		show_message(result.error.message)
```

- The duration is a suggestion. The player can change it.
- If this device already has a valid session, you get that one and no browser opens.
- Creating a session also connects the player, so you can skip `connect_user`.
- By default a session covers all of your game's contracts. To limit it, pass their addresses:

```gdscript
func start_limited_session(contract: String) -> void:
	var result := await Beam.create_session("player-42", 3600, [contract])
	print(result.ok)
```

## Restore a returning player

Check for a session when the game starts. This never opens the browser.

```gdscript
func restore_player(entity_id: String) -> void:
	var result := await Beam.get_active_session(entity_id)
	if result.ok:
		show_message("Welcome back!")
	elif result.error.type == BeamError.Type.NO_SESSION:
		show_message("Please log in.")
	else:
		show_message(result.error.message)
```

## Show items

`get_assets` returns the player's NFTs, one page at a time.

```gdscript
func load_all_items(entity_id: String) -> Array:
	var items := []
	var options := {"limit": 50}
	while true:
		var page := await Beam.get_assets(entity_id, options)
		if not page.ok:
			show_message(page.error.message)
			break
		items.append_array(page.data["data"])
		var next: Variant = page.data.get("continuation")
		if not next is String or next.is_empty():
			break
		options["continuation"] = next
	return items


func print_items(entity_id: String) -> void:
	for item: Dictionary in await load_all_items(entity_id):
		print("%s, number %s, owned: %d" % [item["name"], item["assetId"], int(item["ownedQuantity"])])
```

To list only one collection, with its traits, add `"contract"` and `"includeAttributes"` to the options:

```gdscript
func load_swords(contract: String) -> BeamResult:
	return await Beam.get_assets("player-42", {"contract": contract, "includeAttributes": true})
```

## Show balances

```gdscript
func show_balances(entity_id: String) -> void:
	var native := await Beam.get_native_balance(entity_id)
	if native.ok:
		var token: Dictionary = native.data["nativeTokenBalance"]
		print(token["symbol"], " ", token["balance"])
	var tokens := await Beam.get_currencies(entity_id)
	if tokens.ok:
		for token: Dictionary in tokens.data["data"]:
			print(token["symbol"], " ", token["balance"])
```

Balances are text, because they can be too large for a Godot number. Each one comes with `decimals`. Beam's schema does not say whether `balance` is already divided by that, so compare it with a known balance on testnet before you display it.

## Send a transaction

First add the contract to your game in the Beam dashboard. Then create the operation and sign it.

```gdscript
func mint_sword(entity_id: String, contract: String, wallet: String) -> void:
	var operation := await Beam.create_transaction(entity_id, [
		{"contractAddress": contract, "functionName": "mint", "functionArgs": [wallet, 1]},
	])
	if not operation.ok:
		show_message(operation.error.message)
		return
	var signed := await Beam.sign_operation(entity_id, operation.data["id"])
	if not signed.ok:
		show_message(signed.error.message)
	elif signed.data["status"] == "Pending":
		show_message("Almost there. Beam is still processing this.")
	else:
		show_message("You received a sword!")
```

`functionName` and `functionArgs` must match your own contract. Find the player's wallet address like this:

```gdscript
func get_wallet(entity_id: String) -> String:
	var user := await Beam.get_user(entity_id)
	if user.ok:
		for wallet: Dictionary in user.data["wallets"]:
			if int(wallet["chainId"]) == Beam.config.chain_id:
				return wallet["address"]
	return ""
```

`sign_operation` uses the session if there is one, and otherwise opens the browser. During fast gameplay, you can rule out the browser:

```gdscript
func sign_quietly(entity_id: String, operation_id: String) -> void:
	var signed := await Beam.sign_operation(entity_id, operation_id, BeamClient.SigningMode.SESSION)
	if not signed.ok and signed.error.type == BeamError.Type.NO_SESSION:
		show_message("Your session has ended. Start a new one to continue.")
```

If the status is "Pending", check again a little later:

```gdscript
func wait_until_done(operation_id: String) -> bool:
	for attempt in 10:
		await get_tree().create_timer(2.0).timeout
		var operation := await Beam.get_operation(operation_id)
		if operation.ok and operation.data["status"] != "Pending":
			return operation.data["status"] == "Executed"
	return false
```

> **Rewards:** anyone can modify a game client. If an item has real value, decide on your own server whether the player earned it.

## Transfer an item

```gdscript
func give_to_friend(entity_id: String, friend_id: String, item: Dictionary) -> void:
	var operation := await Beam.create_asset_transfer(entity_id, [{
		"assetAddress": item["assetAddress"],
		"assetId": item["assetId"],
		"amountToTransfer": 1,
		"receiverEntityId": friend_id,
	}])
	if not operation.ok:
		show_message(operation.error.message)
		return
	var signed := await Beam.sign_operation(entity_id, operation.data["id"])
	show_message("Sent!" if signed.ok else signed.error.message)
```

To send to an address instead of another player of your game, use `"receiverWalletAddress"`. Transfers cannot be undone, so ask the player to confirm first.

## Log out or end a session

| You want to | Use | Opens the browser |
| --- | --- | --- |
| Switch players on this device | `forget_session` | No |
| End the session everywhere, for example on a shared computer | `revoke_session` | Yes |

```gdscript
func log_out(entity_id: String) -> void:
	Beam.forget_session(entity_id)


func end_session(entity_id: String) -> void:
	var result := await Beam.revoke_session(entity_id)
	show_message("Session ended." if result.ok else result.error.message)
```

After `forget_session`, the session still exists on Beam until it expires, but this device can no longer use it.

## Prepare a release

`beam_config.local.cfg` is not included in exported games. Set the values in code before the first Beam call:

```gdscript
func set_up_beam() -> void:
	Beam.config.environment = BeamConfig.ApiEnvironment.PRODUCTION
	Beam.config.chain_id = BeamConfig.BEAM_MAINNET
	Beam.config.publishable_api_key = "your-publishable-key"
```

- Use the **publishable** key, never the secret key. See [API keys](../README.md#api-keys-what-is-safe-to-ship).
- Production has its own [dashboard](https://dashboard.onbeam.com) and keys. Beta keys do not work there.
- Sponsored transactions on mainnet cost your game real BEAM.
