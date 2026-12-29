# Birdwatchers — Proof-of-Observation Bounties & Collectibles

A Solidity smart-contract system where wildlife observations are verified on-chain, rewarded from ERC-20 bounty pools, and minted as ERC-1155 collectibles. Built with **Foundry**.

The design centres on a simple incentive loop: an **observer** submits a sighting, an authorised **verifier** (expert or quorum) attests to it on-chain, and that single verified record then (a) unlocks a payout from any matching bounty and (b) grants the observer an allowance to mint a species collectible. One source of truth, consumed by two independent reward mechanisms.

## Architecture

| Contract | Standard / Base | Responsibility |
| --- | --- | --- |
| `VerifierRegistry` | OZ `AccessControl` | Holds `EXPERT_ROLE` and `QUORUM_ROLE`; the authority for who may verify. |
| `ObservationLog` | OZ `AccessControl`, `Pausable` | Records verified observations (`speciesId`, time, geohash, observer, verifier). Tracks reputation and per-species mint allowances. The system's single source of truth. |
| `Species1155` | OZ `ERC1155`, `Ownable`, `Pausable` | Mints species collectibles, consuming the observer's allowance from `ObservationLog`. Per-species URIs and serial numbers. |
| `BountyVault` | OZ `Ownable`, `Pausable`, `ReentrancyGuard` | Escrows ERC-20 funds and pays observer / reviewer / protocol-fee splits against verified observations. Geohash-prefix, species, time-window and expert-only filters per bounty. |

Supporting code lives in `contracts/src/utils` (`Types`, custom `Errors`), with example tokens (`Token`, `NFT`), a `MockUSDC`, and Foundry deploy/flow scripts under `contracts/script`.

## Design notes

- **Security-first vault.** Every fund-moving function in `BountyVault` is `nonReentrant` and uses OpenZeppelin `SafeERC20`. State is updated before transfers (checks-effects-interactions): the double-claim guard `paid[id][obsId]` is set and `spent` incremented *before* any token leaves the contract.
- **Gas-aware storage.** The `Bounty` struct packs `bytes6` / `uint64` / `uint16` / `uint8` fields together to minimise storage slots.
- **Custom errors in `BountyVault`** for cheaper reverts and clearer failure modes. `ObservationLog` and `Species1155` use short revert strings.
- **Geohash-prefix matching** lets a bounty target a geographic region by comparing the first *n* bytes of a 6-byte geohash prefix.
- **Compiler config:** Solidity `0.8.24`, optimizer on (1000 runs), `via_ir = true`, gas reports enabled (`foundry.toml`).

## Test coverage

Foundry tests (`test/`) exercise the full flow and the failure paths, including:

- `testCreateFundPayout` — end-to-end bounty creation → funding → payout
- `testPrefixMismatchReverts` — geohash filter rejects out-of-region claims
- `testVerifyAndMint` — verification unlocks a collectible mint
- `ReviewerPermissionsTest` — only current experts and quorum members can verify, expert-only bounties reject quorum observations, and mints cannot exceed the verified allowance
- `testPauseBlocksTransfer` / `testUnpauseAllowsTransfer` — pause guarding
- ERC-20 / ERC-1155 standard behaviour, role enforcement, burn/supply accounting

Run them:

```bash
forge test -vvv
forge coverage   # lcov.info is generated
```

## Build & deploy

```bash
# install dependencies (OpenZeppelin + forge-std as submodules)
git submodule update --init --recursive

forge build

# local deploy against an Anvil node
anvil   # in a separate terminal
ADMIN=<addr> FEE_COLLECTOR=<addr> SPECIES_BASE_URI=<uri> \
  forge script contracts/script/DeployCore.s.sol \
  --rpc-url http://localhost:8545 --private-key <key> --broadcast
```

`DeployCore` wires the full stack (registry → log → 1155 → vault) and deploys a `MockUSDC` if `USDC_ADDRESS` is unset. `HappyPath.s.sol` runs a complete verify-and-payout scenario end to end.

## Note on dependencies

This codebase targets **OpenZeppelin Contracts v4.9.x** (imports use `openzeppelin/security/...`, and `Token` uses the `_beforeTokenTransfer` hook). The submodule is already pinned to v4.9.6, so `git submodule update --init --recursive` fetches the right version.

(OZ v5 moved those paths to `utils/`, changed the `Ownable` constructor, and replaced the transfer hook with `_update`.)

## License

MIT.
