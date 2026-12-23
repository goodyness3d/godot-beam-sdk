# Firefly Jar item contract

[`FireflyJar.sol`](FireflyJar.sol) is the item players claim in the demo: an ERC-721 token whose name and picture are stored on-chain. You need your own copy on Beam Testnet to try a real claim.

> **For testing only.** Anyone can create jars, and the contract has not been audited. A real game must limit who can mint and should build on an audited library such as OpenZeppelin.

## Publish it to Beam Testnet

You need a wallet such as MetaMask with about 2 test BEAM.

1. Set your wallet to **Beam Testnet**: chain ID `13337`, RPC URL `https://build.onbeam.com/rpc/testnet`.
2. Open [Remix](https://app.remix.live) and create a file named `FireflyJar.sol`. Paste in the contract.
3. In **Solidity Compiler**, choose version `0.8.28`. In its settings, set the EVM version to `cancun` and turn on the optimizer with 200 runs. Then compile.
4. In **Deploy & Run Transactions**, set the environment to **Browser Extension** to use your wallet. The chain ID shown must be `13337`.
5. Select `FireflyJar`, deploy it, and approve the transaction in your wallet.
6. Copy the address of the deployed contract.

## Verify it

Beam only accepts contracts whose source code is verified. Otherwise the dashboard says "failed to add the contract".

Verify it on [Routescan's testnet explorer](https://testnet.routescan.io), which covers Beam Testnet. Submit `FireflyJar.sol` as a single file with these settings, which must match the ones you compiled with:

| Setting | Value |
| --- | --- |
| Compiler | `v0.8.28+commit.7893614a` |
| Optimizer | On, 200 runs |
| EVM version | `cancun` |
| License | MIT |

## Connect it to your game

1. In the [Beam Beta dashboard](https://dashboard.beta.onbeam.com), open your game's settings and choose to manage its contracts.
2. Add the contract address. Beam reads the ABI from the verified contract. If it asks for one, use [`FireflyJar.abi.json`](FireflyJar.abi.json).
3. Make sure your game has test BEAM deposited. It pays the fees for sessions and claims.
4. In `beam_config.local.cfg`, set `contract_address` to your contract's address. Leave the function name and arguments as they are.
5. Restart the demo and start a new session. Sessions made before you added the contract do not cover it.
