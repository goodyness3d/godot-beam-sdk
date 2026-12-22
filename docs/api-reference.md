# Function reference

Everything your game can use in version 0.1.0. For complete examples, see the [Usage guide](usage-guide.md).

"Opens the browser" means the player has to act. Functions marked **await** return a [`BeamResult`](#beamresult).

## Beam

The `Beam` autoload is a `BeamClient` node.

### Functions

| Function | Await | Opens the browser |
| --- | --- | --- |
| [`connect_user`](#connect_user) | Yes | Yes |
| [`get_user`](#get_user) | Yes | No |
| [`create_session`](#create_session) | Yes | Only if there is no valid session |
| [`get_active_session`](#get_active_session) | Yes | No |
| [`revoke_session`](#revoke_session) | Yes | Yes |
| [`forget_session`](#forget_session) | No | No |
| [`get_assets`](#get_assets) | Yes | No |
| [`get_currencies`](#get_currencies) | Yes | No |
| [`get_native_balance`](#get_native_balance) | Yes | No |
| [`create_transaction`](#create_transaction) | Yes | No |
| [`create_asset_transfer`](#create_asset_transfer) | Yes | No |
| [`get_operation`](#get_operation) | Yes | No |
| [`sign_operation`](#sign_operation) | Yes | Depends on the mode |
| [`cancel_pending`](#cancel_pending) | No | No |

#### connect_user

`connect_user(entity_id: String = "", provider: AuthProvider = AuthProvider.ANY)`

Logs the player in and connects their wallet to your game.

- `entity_id`: your ID for the player, 3 to 250 characters. If empty, Beam assigns one.
- `provider`: the login method. `ANY` lets the player choose.

**Returns** a Dictionary with `id`, `status` ("Connected") and `entityId`.

#### get_user

`get_user(entity_id: String)`

**Returns** a Dictionary with `userId`, `gameId`, `externalEntityId`, `entities` and `wallets`. Each wallet has an `address` and a `chainId`.

#### create_session

`create_session(entity_id: String = "", expires_in_seconds: int = 0, contracts: Array[String] = [], provider: AuthProvider = AuthProvider.ANY)`

Asks the player to approve a session, and connects them if needed. If this device already has a valid session, returns it without opening the browser.

- `entity_id`: as for `connect_user`. If empty, the browser always opens.
- `expires_in_seconds`: a suggested duration that the player can change. 0 leaves it to Beam.
- `contracts`: contract addresses the session may use. If empty, it covers all of your game's contracts.

**Returns** a [`BeamSession`](#beamsession).

#### get_active_session

`get_active_session(entity_id: String)`

Checks with Beam whether this device has a valid session.

**Returns** a [`BeamSession`](#beamsession), or a `NO_SESSION` error.

#### revoke_session

`revoke_session(entity_id: String)`

Asks the player to end this device's session on Beam, then deletes the local key.

**Returns** an [operation](#operation-fields).

#### forget_session

`forget_session(entity_id: String)`

Deletes the local session key immediately. The session stays valid on Beam until it expires. Returns nothing.

#### get_assets

`get_assets(entity_id: String, options: Dictionary = {})`

Lists the player's NFTs. All options are optional:

| Option | Type | Meaning |
| --- | --- | --- |
| `contract` | String | Only this collection |
| `limit` | int | Items per page |
| `continuation` | String | Next page: the value from the previous response |
| `includeAttributes` | bool | Include traits |
| `sortBy` | String | `"acquiredAt"` or `"lastAppraisalValue"` |
| `sortDirection` | String | `"asc"` or `"desc"` |

**Returns** a Dictionary with `data`, the list of items, and sometimes `continuation`. Each item has `name`, `imageUrl`, `assetType`, `assetAddress`, `assetId`, `supply` and `ownedQuantity`. It may also have `rarity`, `rarityScore`, `attributes`, `mintedAt`, `updatedAt` and `chainId`.

#### get_currencies

`get_currencies(entity_id: String)`

**Returns** a Dictionary with `data`, a list of ERC-20 tokens. Each has `address`, `name`, `symbol`, `decimals`, `chainId`, `balance` (text) and sometimes `logoUri`.

#### get_native_balance

`get_native_balance(entity_id: String)`

**Returns** a Dictionary with `nativeTokenBalance`, which has `name`, `symbol`, `decimals`, `chainId`, `balance` (text) and sometimes `logoUri`.

#### create_transaction

`create_transaction(entity_id: String, interactions: Array[Dictionary], sponsor: bool = true)`

Prepares 1 to 9 contract calls. Nothing happens until you call `sign_operation`.

| Interaction field | Required | Type |
| --- | --- | --- |
| `contractAddress` | Yes | String |
| `functionName` | Yes | String |
| `functionArgs` | No | Array |
| `value` | No | String |

- `sponsor`: if true, your game pays the gas.

**Returns** an [operation](#operation-fields).

#### create_asset_transfer

`create_asset_transfer(entity_id: String, transfers: Array[Dictionary], sponsor: bool = true)`

Prepares NFT transfers. Nothing happens until you call `sign_operation`.

| Transfer field | Required | Type |
| --- | --- | --- |
| `assetAddress` | Yes | String |
| `assetId` | Yes | String |
| `receiverEntityId` or `receiverWalletAddress` | One of them | String |
| `amountToTransfer` | No | int |

**Returns** an [operation](#operation-fields).

#### get_operation

`get_operation(operation_id: String)`

**Returns** the [operation](#operation-fields) in its current state. It succeeds even if the operation itself was rejected or failed, so check `status`.

#### sign_operation

`sign_operation(entity_id: String, operation_id: String, mode: SigningMode = SigningMode.AUTO)`

Signs an operation with the session or in the browser. If it was already executed, returns it unchanged.

**Returns** the [operation](#operation-fields), with the status "Executed", "Signed" or "Pending". A declined operation gives a `REJECTED` error, and a failed one gives `FAILED`.

#### cancel_pending

`cancel_pending()`

Stops waiting for the browser. Every call that is waiting returns a `CANCELLED` error. The page stays open, so the player can still finish there. Returns nothing.

### Signal

`browser_opened(url: String)`: the player has to continue in the browser.

### Enums

| Enum | Values |
| --- | --- |
| `BeamClient.AuthProvider` | `ANY`, `GOOGLE`, `DISCORD`, `APPLE` |
| `BeamClient.SigningMode` | `AUTO`: session if possible, otherwise browser. `SESSION`: never open the browser. `BROWSER`: always ask in the browser. |

### Properties

| Property | Purpose |
| --- | --- |
| `config` | The current [`BeamConfig`](#beamconfig) |
| `storage` | Where session keys are saved. Replace it with your own [`BeamStorage`](#beamstorage). |
| `transport` | Sends the HTTP requests. Replace it with your own `BeamTransport` in tests. |
| `url_opener` | A Callable that opens a URL and returns an `Error`. Replace it to use an in-app browser. |

## Operation fields

| Field | Meaning |
| --- | --- |
| `id` | Pass this to `sign_operation` and `get_operation` |
| `status` | "Pending", "Signed", "Rejected", "Executed" or "Error" |
| `url` | Page where the player can confirm it |
| `chainId` | The blockchain it runs on |
| `actions` | The parts to sign. An action's `transaction`, if present, contains the `hash` and whether it was `sponsored`. |

## BeamResult

| Property | Meaning |
| --- | --- |
| `ok` | True if the call succeeded |
| `data` | The response, or `null` if it failed |
| `error` | A [`BeamError`](#beamerror), or `null` if it succeeded |

## BeamError

| Member | Meaning |
| --- | --- |
| `type` | A `BeamError.Type`. See [Errors](errors.md). |
| `message` | What went wrong |
| `http_status` | The HTTP status, or 0 if there was no error response |
| `api_code` | Beam's own code, for example `"api-invalid-key"` |
| `trace_id` | Include this when you contact Beam |
| `is_transient()` | True if trying again may work |

## BeamSession

| Member | Meaning |
| --- | --- |
| `id` | Beam's ID for the session |
| `entity_id` | The player it belongs to |
| `address` | The session key's public address |
| `start_time`, `end_time` | Unix times in seconds |
| `is_active()` | True if it is valid now, by this device's clock |

## BeamConfig

| Property | Default | Meaning |
| --- | --- | --- |
| `environment` | `BETA` | `BeamConfig.ApiEnvironment.BETA` or `.PRODUCTION` |
| `chain_id` | 13337 | `BeamConfig.BEAM_TESTNET` (13337) or `BEAM_MAINNET` (4337) |
| `publishable_api_key` | Empty | Your publishable key |
| `browser_timeout_seconds` | 240 | How long to wait for the player |
| `poll_interval_seconds` | 1 | Time between checks while waiting |
| `request_timeout_seconds` | 30 | Limit for one request |

At startup, `Beam` reads `environment`, `chain_id` and `publishable_api_key` from `beam_config.local.cfg` if that file exists.

| Function | Purpose |
| --- | --- |
| `BeamConfig.load_from(path)` | Loads settings from a file |
| `get_base_url()` | The Beam address in use |
| `get_problem()` | What is wrong with the settings, or empty text if they are fine |

## BeamStorage

To save session keys somewhere else, such as a platform keychain, extend this class and assign it before the first Beam call. Replace all three functions:

| Function | Purpose |
| --- | --- |
| `read(key: String) -> String` | Returns the saved text, or empty text |
| `write(key: String, value: String) -> Error` | Saves the text |
| `remove(key: String) -> void` | Deletes it |

The text is a private key. Never log it or send it anywhere.
