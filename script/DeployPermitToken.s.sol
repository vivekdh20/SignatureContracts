// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console.sol";
import "../src/PermitToken.sol";

/// @dev Deploy PermitToken, then demonstrate the full off-chain-sign /
///      on-chain-submit permit flow: the user signs a Permit off-chain and
///      never sends a transaction; the broadcaster submits it and pays gas.
///
///      Run: forge script script/DeployPermitToken.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --private-key <KEY> -vvvv
contract DeployPermitToken is Script {
    // Same fixed test key used as "owner"/"alice" throughout the Foundry test
    // suite (PermitToken.t.sol, SignatureVerifier.t.sol) — plays "the user"
    // who signs off-chain but never broadcasts a transaction.
    uint256 constant USER_KEY = 0xA11CE;

    function run() external {
        address user = vm.addr(USER_KEY);
        address spender = address(0xBEEF);

        // ── PHASE 1: Deploy + fund the user ─────────────────────────────────────
        vm.startBroadcast();

        PermitToken token = new PermitToken(1_000_000 ether);
        console.log("PermitToken:", address(token));

        token.transfer(user, 1_000 ether);
        console.log("User balance:", token.balanceOf(user));

        vm.stopBroadcast();

        // ── PHASE 2: User signs a Permit OFF-CHAIN — no transaction, no gas ──────
        uint256 value = 100 ether;
        uint256 deadline = block.timestamp + 1 hours;

        bytes32 structHash = keccak256(
            abi.encode(token.PERMIT_TYPEHASH(), user, spender, value, token.nonces(user), deadline)
        );
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(USER_KEY, digest);

        // ── PHASE 3: Broadcaster submits the permit on the user's behalf ────────
        vm.startBroadcast();
        token.permit(user, spender, value, deadline, v, r, s);
        vm.stopBroadcast();

        console.log("Allowance granted without the user sending a transaction:", token.allowance(user, spender));
    }
}
