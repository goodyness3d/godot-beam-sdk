# Troubleshooting

Find the problem that matches what you see. For error types, see [Errors](errors.md).

## Setup

**"Identifier "Beam" not declared in the current scope"**
The plugin is not enabled. Go to **Project > Project Settings > Plugins** and enable **Beam SDK (unofficial)**.

**"Could not find type "BeamResult" in the current scope"**
Godot has not scanned the new files yet. Select **Project > Reload Current Project**. On a build server, run `godot --headless --path . --import` first.

**"No Beam publishable API key is set"**
- Check that the file is named exactly `beam_config.local.cfg` and is in the same folder as `project.godot`. Windows can hide a `.txt` ending.
- The key goes under `[beam]`, inside quotation marks.
- If this only happens in an exported game, that is expected: the file is not exported. [Set the key in code](usage-guide.md#prepare-a-release).

**"API key is invalid"**
- Beta and production have separate keys. The default is Beta, whose dashboard is [dashboard.beta.onbeam.com](https://dashboard.beta.onbeam.com).
- Check for missing characters.
- If the keys were regenerated, use the new one.

**"The Beta environment only supports testnets"**
The chain is set to mainnet (4337), but the environment is Beta. For testing, use chain 13337. For a release, set both the environment and the chain to production values.

## Login and sessions

**The browser does not open**
- Check that the computer has a default browser.
- In a web export, browsers often block pop-ups that do not come directly from a click. Web exports are untested in this version.

**The player finished logging in, but the game is still waiting**
- The game checks about once a second, so allow a moment.
- The game must keep running. On a phone, the player has to switch back to it.
- After four minutes the call ends with `TIMED_OUT`. To allow more time, raise `Beam.config.browser_timeout_seconds`.

**"Beam could not create the session"**
Your game pays the fee for starting a session. Check that it has BEAM deposited under **manage network funds** in the Beam dashboard. With an empty balance the session fails, even if Beam's browser page shows every step as done.

**The player has to approve a new session unexpectedly**
A session stops working when:
- it expires, or the player revokes it
- you add a contract to your game in the dashboard
- the game's `user://` data is deleted, or copied to another device
- you use a different entity ID, or switch between Beta and production

A device clock that is badly wrong can also make a valid session look expired.

**Every transaction still opens the browser**
- Call `get_active_session` to see whether there is a session.
- Use the same entity ID for the session and the transaction.
- Some operations, such as ending a session, always need the browser.
- Do not pass `SigningMode.BROWSER`.

## Transactions and items

**A transaction fails**
- Add the contract to your game in the Beam dashboard.
- Check that `functionName` and the order of `functionArgs` match the contract.
- Check that the contract is on the chain you are using.
- For sponsored transactions, check that your game has enough BEAM in the dashboard.
- Check whether the contract lets the player's wallet call that function. Many `mint` functions only accept their owner.

**The status is "Pending" after signing**
Beam accepted the signature and is still working. [Check again shortly](usage-guide.md#send-a-transaction).

**A new item does not show up**
Wait a few seconds and load the items again, as Beam's item list may take a moment to update. Then check that the item is on the chain you are using.

**The game stutters when signing**
Signing takes roughly 0.1 seconds for each action on a desktop PC, and longer on slower devices. Sign during a pause, or behind a short animation.

## Demo and tests

**The demo says "SIMULATED"**
No API key was found, so nothing is sent to Beam. Add your key and restart the demo. If it still says "SIMULATED", open **Wallet and items** and turn off **Simulate Beam**.

**There is no Claim button in the demo**
Finish a round with 10 or more points first. Then log in and start a session.

**"Set [demo] contract_address in beam_config.local.cfg"**
The demo needs one of your own contracts to claim a jar on testnet. [contracts/README.md](../contracts/README.md) has a ready-made one and shows how to publish it.

**The tests print `ERR_FILE_UNRECOGNIZED`**
This is expected. One test damages a file on purpose. What counts is the last line, which should say "0 checks failed".

## Still stuck?

Collect the [error details](errors.md#report-a-problem), your Godot version and your platform. For problems with the SDK, open an issue in its repository. For your Beam account, dashboard or keys, contact Beam at build@onbeam.com.
