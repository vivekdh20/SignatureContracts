# Signature Systems — Permit, Meta-Tx, Replay Attacks

**Project 4** of a structured project-based Solidity learning series.
Closes the entire signature gap in one focused build — EIP-191, EIP-712, ecrecover, permit, meta-transactions, and signature replay attacks, all built from scratch, without OpenZeppelin, so every line is understood.

---

## What This Project Covers

| Day | Topic | Key Concepts |
|-----|-------|--------------|
| 1 | EIP-191 + EIP-712 Foundations | ecrecover, personal_sign prefix, domain separator, struct hash, signature malleability |
| 2 | PermitToken.sol (EIP-2612) | Approve by signature, PERMIT_TYPEHASH, nonce + deadline pattern |
| 3 | MetaTxRelayer.sol | Signed call intents, the msg.sender problem, ERC-2771 forwarding, EIP-150 gas griefing |
| 4 | Replay Attack — Break It, Then Fix It | SWC-121, draining a no-nonce contract, nonce-based replay protection |
| 5 | ethers.js + Deploy Scripts | Off-chain signTypedData, cross-checking Solidity typehashes against production signing tools |

---

## Project Structure

```
signatureSystem/
├── signatureProject/               # Foundry project
│   ├── src/
│   │   ├── demos/
│   │   │   ├── SignatureVerifier.sol   # Day 1 — EIP-191 vs EIP-712 comparison demo
│   │   │   └── RelayTarget.sol         # Day 3 — trusted-forwarder-aware demo target
│   │   │
│   │   ├── PermitToken.sol         # Day 2 — ERC-20 + EIP-2612 permit
│   │   ├── MetaTxRelayer.sol       # Day 3 — signed-intent relayer
│   │   ├── VulnerableSig.sol       # Day 4 — no-nonce withdrawal contract (deliberately vulnerable)
│   │   └── FixedSig.sol            # Day 4 — same contract, nonce-protected
│   │
│   ├── test/
│   │   ├── SignatureVerifier.t.sol # 7 tests — EIP-191/712 verification, tampering, malleability
│   │   ├── PermitToken.t.sol       # 7 tests — happy path, deadline, replay, tampering, nonce
│   │   ├── MetaTxRelayer.t.sol     # 5 tests — relayed execution, nonce, tampering, spoofing
│   │   └── ReplayAttack.t.sol      # 2 tests — drains VulnerableSig, proves FixedSig blocks it
│   │
│   ├── script/
│   │   ├── DeployPermitToken.s.sol     # deploy + off-chain sign + on-chain permit submission
│   │   ├── DeployMetaTxRelayer.s.sol   # deploy + gasless relayed execution demo
│   │   └── DeployFixedSig.s.sol        # deploy + withdrawal + live replay-rejection demo
│   │
│   └── offchain/
│       ├── sign-permit.js              # ethers.js signTypedData for PermitToken
│       └── sign-forward-request.js     # ethers.js signTypedData for MetaTxRelayer
│
├── project4_5day_plan.html         # blueprint + architecture diagram
├── day1_eip191_eip712_foundations.html
├── day2_permit_token.html
├── day3_meta_tx_relayer.html
├── day4_replay_attack.html
└── day5_ethersjs_integration.html
```

---

## EIP-712 Domain & Typehashes (memorise these)

```
EIP-712 digest formula:
  keccak256("\x19\x01" ‖ domainSeparator ‖ structHash)

EIP-191 personal_sign digest formula:
  keccak256("\x19Ethereum Signed Message:\n32" ‖ innerHash)

EIP712Domain typehash:
  keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)")

PermitToken — PERMIT_TYPEHASH:
  keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)")

MetaTxRelayer — FORWARD_REQUEST_TYPEHASH:
  keccak256("ForwardRequest(address from,address to,uint256 value,uint256 gas,uint256 nonce,bytes data)")

VulnerableSig / FixedSig — WITHDRAWAL_TYPEHASH:
  VulnerableSig: keccak256("Withdrawal(address to,uint256 amount)")                — no nonce, by design
  FixedSig:      keccak256("Withdrawal(address to,uint256 amount,uint256 nonce)")  — nonce closes the gap
```

---

## Running Tests

```bash
cd signatureProject

# all tests
forge test -vv

# by day
forge test --match-contract SignatureVerifierTest -vv
forge test --match-contract PermitTokenTest -vv
forge test --match-contract MetaTxRelayerTest -vv
forge test --match-contract ReplayAttackTest -vv
```

---

## Running Deploy Scripts

**Step 1** — start Anvil (local chain) in a separate terminal:
```bash
anvil
```

**Step 2** — broadcast each script (Anvil account #0 key):
```bash
cd signatureProject

forge script script/DeployPermitToken.s.sol \
  --rpc-url http://127.0.0.1:8545 \
  --broadcast \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
  -vvvv

forge script script/DeployMetaTxRelayer.s.sol \
  --rpc-url http://127.0.0.1:8545 \
  --broadcast \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
  -vvvv

forge script script/DeployFixedSig.s.sol \
  --rpc-url http://127.0.0.1:8545 \
  --broadcast \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
  -vvvv
```

Each script uses a fixed test key (`0xA11CE`, the same one used throughout the Foundry test suite) as the off-chain "user"/"signer" and the CLI-supplied key as the broadcaster — so the deploy logs show the signer never sending a transaction while the broadcaster pays all the gas.

**Step 3** — off-chain signing with ethers.js (cross-check against the Solidity typehashes):
```bash
cd offchain
npm install

# update VERIFYING_CONTRACT in each script to the address printed by the deploy scripts above
node sign-permit.js
node sign-forward-request.js
```

---

## Signature Pattern Decision Guide

| Pattern | What's signed | Replay protection | Who pays gas | Best for |
|---------|---------------|--------------------|---------------|----------|
| EIP-191 personal_sign | raw / prefixed bytes | manual (app-level) | signer | login / auth messages |
| EIP-712 typed data | structured typed data | domain separator + nonce | signer (or relayer) | permit, orders, votes |
| Meta-tx (relayed) | EIP-712 struct (intent) | nonce in forwarder | relayer | gasless UX, sponsorship |

---

## Notable Bugs Found and Fixed During Development

**Signature replay drains a no-nonce contract completely** — `VulnerableSig.withdraw()` verifies an owner's EIP-712 signature over `(to, amount)` with no nonce. `ecrecover` has no memory: the identical valid signature recovers to the correct owner on the 1st call and the 1000th call alike. `ReplayAttack.t.sol` proves a single 1 ETH-authorized signature, resubmitted five times, drains a 5 ETH balance entirely. The fix (`FixedSig.sol`) adds a `nonce` field inside the signed struct, checked and incremented *before* the external call — the identical replay attempt then reverts on the second submission.

**`vm.expectRevert()` cannot be called from a `view` test function** — Foundry's `Vm.sign(...)` and `Vm.addr(...)` are declared `pure`, so calling them from a `view` test compiles fine. `Vm.expectRevert()` is a plain `external` (non-view) function — calling it from a function declared `view` is a compile-time mutability violation, even though the "mutation" is just a cheatcode intercepted by the VM. Any test that both signs a digest and expects a revert needs the surrounding test function to drop the `view` modifier.

**Dynamic types must be hashed, not encoded directly, in a struct hash** — `abi.encode(TYPEHASH, ..., someString, ...)` does not match what wallets/ethers.js compute for a `string` or `bytes` field. Dynamic fields must be pre-hashed with `keccak256(bytes(value))` before being passed into `abi.encode` for the struct hash, or the Solidity-side digest silently diverges from the off-chain-computed one and every signature fails to verify.

**Meta-tx gas griefing is invisible without the EIP-150 check** — a relayer that supplies less gas than a signed `ForwardRequest.gas` field requested can make the inner call run out of gas while the outer `execute()` call still reports success, silently swallowing the failure. The EIP-150 63/64 rule (`if (gasleft() <= req.gas / 63) { assembly { invalid() } }`, matching OpenZeppelin's `MinimalForwarder`) turns this into a hard revert instead of a misleading success.
