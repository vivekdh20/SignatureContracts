// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console.sol";
import "../src/MetaTxRelayer.sol";
import "../src/demos/RelayTarget.sol";

/// @dev Deploy MetaTxRelayer + RelayTarget, then demonstrate a full gasless
///      flow: the user signs a ForwardRequest off-chain and never sends a
///      transaction or pays gas; the broadcaster (playing "the relayer")
///      submits it and pays all the gas.
///
///      Run: forge script script/DeployMetaTxRelayer.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --private-key <KEY> -vvvv
contract DeployMetaTxRelayer is Script {
    // Same fixed test key used as "user" throughout the Foundry test suite.
    uint256 constant USER_KEY = 0xA11CE;

    function run() external {
        address user = vm.addr(USER_KEY);

        // ── PHASE 1: Deploy ──────────────────────────────────────────────────────
        vm.startBroadcast();

        MetaTxRelayer relayer = new MetaTxRelayer();
        console.log("MetaTxRelayer:", address(relayer));

        RelayTarget target = new RelayTarget(address(relayer));
        console.log("RelayTarget:  ", address(target));

        vm.stopBroadcast();

        // ── PHASE 2: User signs a ForwardRequest OFF-CHAIN ──────────────────────
        MetaTxRelayer.ForwardRequest memory req = MetaTxRelayer.ForwardRequest({
            from: user,
            to: address(target),
            value: 0,
            gas: 100_000,
            nonce: relayer.nonces(user),
            data: abi.encodeWithSelector(RelayTarget.increment.selector)
        });
        bytes32 digest = relayer.digest(req);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(USER_KEY, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        console.log("User's counter before relay:", target.counters(user));

        // ── PHASE 3: Broadcaster (relayer) submits it and pays gas ──────────────
        vm.startBroadcast();
        relayer.execute(req, signature);
        vm.stopBroadcast();

        console.log("User's counter after relay: ", target.counters(user));
        console.log("The user never sent a transaction or paid gas.");
    }
}
