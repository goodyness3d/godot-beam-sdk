# Errors

When a call fails, `result.ok` is false and `result.error` is a `BeamError`. Decide what to do from `error.type`, not from the text of `error.message`, which can change.

```gdscript
func explain(error: BeamError) -> void:
	match error.type:
		BeamError.Type.CANCELLED:
			pass # The player chose this.
		BeamError.Type.REJECTED:
			show_message("No problem, nothing was sent.")
		BeamError.Type.TIMED_OUT:
			show_message("The login took too long. Please try again.")
		BeamError.Type.NO_SESSION:
			show_message("Please start a new session.")
		_:
			if error.is_transient():
				show_message("Beam is not reachable right now. Please try again.")
			else:
				push_error("%s (trace %s)" % [error, error.trace_id])
				show_message("Something went wrong.")
```

## Things the player can resolve

| Type | What happened | What to do |
| --- | --- | --- |
| `CANCELLED` | Your game called `cancel_pending()` | Return to the previous screen |
| `REJECTED` | The player declined in the browser | Let them continue without it |
| `TIMED_OUT` | The player did not finish in the browser in time | Offer to try again |
| `NO_SESSION` | No valid session on this device: it was never created, expired, was revoked, or your game's contracts changed | Call `create_session` |

## Temporary problems

`error.is_transient()` is true for these three.

| Type | What happened | What to do |
| --- | --- | --- |
| `NETWORK` | Beam could not be reached, or did not answer in time | Check the connection and try again |
| `RATE_LIMITED` | Too many requests (HTTP 429) | Wait before trying again |
| `SERVER` | A problem on Beam's side (HTTP 5xx) | Try again later |

While waiting for the browser, the SDK already retries these by itself.

> **Before you repeat a transaction:** a `NETWORK` error does not prove that nothing happened, because the answer may have been lost. If you were signing, call `get_operation` first. If its status is "Executed", it already went through.

## Problems to fix in your game

| Type | What happened | What to do |
| --- | --- | --- |
| `CONFIG` | The API key is missing, or mainnet is selected in the Beta environment | Follow the message. Nothing was sent. |
| `INVALID_INPUT` | An argument is wrong, such as an ID under 3 characters | Follow the message |
| `UNAUTHORIZED` | Beam refused the API key (HTTP 401 or 403) | Check that the key belongs to the environment you use |
| `NOT_FOUND` | The player, request or operation does not exist (HTTP 404) | Check the ID. Operations are removed after 24 hours. |
| `API` | Beam refused the request for another reason | Read `message` and `api_code` |

## Unexpected problems

| Type | What happened | What to do |
| --- | --- | --- |
| `FAILED` | Beam could not complete the login, session or operation, or the browser could not be opened | Read `message`. For transactions, check the contract and its arguments. |
| `BAD_RESPONSE` | Beam's answer was not in the documented format | Check for a newer SDK version, then report it |
| `STORAGE` | The session key could not be created or saved | Check disk space and write permission for `user://` |

## Report a problem

Include `error.type`, `message`, `http_status`, `api_code` and `trace_id`. Beam can use the trace ID to find your request.

Never include API keys or session keys.
