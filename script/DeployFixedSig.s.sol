// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console.sol";
import "../src/FixedSig.sol";

/// @dev Deploy FixedSig funded with ETH, demonstrate the nonce-protected
///      withdrawal flow, then prove a replayed signature is rejected —
///      the same exploit pattern from ReplayAttack.t.sol, run live against Anvil.
///
///      Run: forge script script/DeployFixedSig.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --private-key <KEY> -vvvv
contract DeployFixedSig is Script {
    // Anvil account #0 — the CLI-supplied broadcaster key also plays "owner" here.
    uint256 constant OWNER_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;

    function run() external {
        address owner = vm.addr(OWNER_KEY);
        address recipient = address(0xBEEF);

        // ── PHASE 1: Deploy + fund ───────────────────────────────────────────────
        vm.startBroadcast();
        FixedSig fixedSig = new FixedSig{value: 2 ether}(owner);
        vm.stopBroadcast();

        console.log("FixedSig:", address(fixedSig));
        console.log("Balance after funding:", address(fixedSig).balance);

        // ── PHASE 2: Owner signs one withdrawal, it's submitted successfully ────
        FixedSig.Withdrawal memory w =
            FixedSig.Withdrawal({to: recipient, amount: 1 ether, nonce: fixedSig.ownerNonce()});
        bytes32 digest = fixedSig.digest(w);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(OWNER_KEY, digest);

        vm.startBroadcast();
        fixedSig.withdraw(w, v, r, s);
        vm.stopBroadcast();

        console.log("Balance after first withdrawal:", address(fixedSig).balance);

        // ── PHASE 3: Replaying the identical signature now reverts ──────────────
        // Deliberately NOT wrapped in vm.startBroadcast()/stopBroadcast(): this
        // call is expected to revert, and forge's broadcast preflight simulates
        // every call inside a broadcast block as a real transaction it's about
        // to submit — a revert there aborts the ENTIRE broadcast batch, even
        // though our try/catch handles it gracefully at the Solidity level.
        // Running it as a plain (non-broadcast) call against live chain state
        // proves the same point without risking the whole script.
        try fixedSig.withdraw(w, v, r, s) {
            console.log("UNEXPECTED: replay succeeded");
        } catch Error(string memory reason) {
            console.log("Replay correctly rejected:", reason);
        }

        console.log("Final balance (unchanged by the replay attempt):", address(fixedSig).balance);
    }
}
