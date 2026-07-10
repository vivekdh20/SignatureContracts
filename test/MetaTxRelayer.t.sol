// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {MetaTxRelayer} from "../src/MetaTxRelayer.sol";
import {RelayTarget} from "../src/demos/RelayTarget.sol";

contract MetaTxRelayerTest is Test {
    MetaTxRelayer relayer;
    RelayTarget target;

    uint256 userKey = 0xA11CE;
    address user;

    uint256 attackerKey = 0xBAD;
    address attacker;

    address relayerOperator = address(0xC0FFEE);

    function setUp() public {
        relayer = new MetaTxRelayer();
        target = new RelayTarget(address(relayer));
        user = vm.addr(userKey);
        attacker = vm.addr(attackerKey);
    }

    function _signRequest(uint256 privateKey, MetaTxRelayer.ForwardRequest memory req)
        internal
        view
        returns (bytes memory signature)
    {
        bytes32 d = relayer.digest(req);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, d);
        signature = abi.encodePacked(r, s, v);
    }

    function _incrementRequest(address from) internal view returns (MetaTxRelayer.ForwardRequest memory) {
        return MetaTxRelayer.ForwardRequest({
            from: from,
            to: address(target),
            value: 0,
            gas: 100_000,
            nonce: relayer.nonces(from),
            data: abi.encodeWithSelector(RelayTarget.increment.selector)
        });
    }

    function test_RelayedExecution_IncrementsCorrectSigner() public {
        MetaTxRelayer.ForwardRequest memory req = _incrementRequest(user);
        bytes memory signature = _signRequest(userKey, req);

        // A different address (the relayer operator) submits the transaction and pays gas.
        vm.prank(relayerOperator);
        (bool success,) = relayer.execute(req, signature);

        assertTrue(success);
        assertEq(target.counters(user), 1);
        assertEq(target.counters(relayerOperator), 0);
    }

    function test_WrongNonceReverts() public {
        MetaTxRelayer.ForwardRequest memory req = _incrementRequest(user);
        req.nonce = 5; // current nonce is 0
        bytes memory signature = _signRequest(userKey, req);

        vm.expectRevert("MetaTxRelayer: invalid nonce");
        relayer.execute(req, signature);
    }

    function test_TamperedDataInvalidatesSignature() public {
        MetaTxRelayer.ForwardRequest memory req = _incrementRequest(user);
        bytes memory signature = _signRequest(userKey, req);

        req.data = abi.encodeWithSelector(bytes4(keccak256("drain()")));

        vm.expectRevert("MetaTxRelayer: invalid signature");
        relayer.execute(req, signature);
    }

    function test_TamperedToInvalidatesSignature() public {
        MetaTxRelayer.ForwardRequest memory req = _incrementRequest(user);
        bytes memory signature = _signRequest(userKey, req);

        req.to = address(0xDEAD);

        vm.expectRevert("MetaTxRelayer: invalid signature");
        relayer.execute(req, signature);
    }

    function test_AttackerCannotClaimVictimAsFrom() public {
        // Attacker builds a request claiming to be `user`, but signs with their own key.
        MetaTxRelayer.ForwardRequest memory req = _incrementRequest(user);
        bytes memory signature = _signRequest(attackerKey, req);

        vm.expectRevert("MetaTxRelayer: invalid signature");
        relayer.execute(req, signature);
    }
}
