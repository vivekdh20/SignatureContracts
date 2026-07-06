// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {SignatureVerifier} from "../src/demos/SignatureVerifier.sol";

contract SignatureVerifierTest is Test {
    // secp256k1 curve order — used to construct the malleable (n - s) signature.
    uint256 constant CURVE_ORDER =
        0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;

    SignatureVerifier verifier;

    uint256 aliceKey = 0xA11CE;
    address alice;

    uint256 bobKey = 0xB0B;
    address bob;

    function setUp() public {
        verifier = new SignatureVerifier();
        alice = vm.addr(aliceKey);
        bob = vm.addr(bobKey);
    }

    function _greeting() internal view returns (SignatureVerifier.Greeting memory) {
        return SignatureVerifier.Greeting({from: alice, message: "hello project 4", nonce: 1});
    }

    function test_EIP712SignatureVerifies() public view {
        SignatureVerifier.Greeting memory g = _greeting();
        bytes32 digest = verifier.digestEIP712(g);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(aliceKey, digest);

        assertTrue(verifier.verifyEIP712(g, v, r, s));
    }

    function test_EIP191SignatureVerifies() public view {
        SignatureVerifier.Greeting memory g = _greeting();
        bytes32 digest = verifier.digestEIP191(g);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(aliceKey, digest);

        assertTrue(verifier.verifyEIP191(g, v, r, s));
    }

    function test_EIP712AndEIP191DigestsDiffer() public view {
        SignatureVerifier.Greeting memory g = _greeting();
        assertTrue(verifier.digestEIP712(g) != verifier.digestEIP191(g));
    }

    function test_TamperedMessageFailsVerification() public view {
        SignatureVerifier.Greeting memory g = _greeting();
        bytes32 digest = verifier.digestEIP712(g);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(aliceKey, digest);

        SignatureVerifier.Greeting memory tampered =
            SignatureVerifier.Greeting({from: alice, message: "give me all your funds", nonce: 1});

        assertFalse(verifier.verifyEIP712(tampered, v, r, s));
    }

    function test_TamperedNonceFailsVerification() public view {
        SignatureVerifier.Greeting memory g = _greeting();
        bytes32 digest = verifier.digestEIP712(g);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(aliceKey, digest);

        SignatureVerifier.Greeting memory tampered =
            SignatureVerifier.Greeting({from: alice, message: g.message, nonce: 2});

        assertFalse(verifier.verifyEIP712(tampered, v, r, s));
    }

    function test_WrongSignerFailsVerification() public view {
        SignatureVerifier.Greeting memory g = _greeting();
        bytes32 digest = verifier.digestEIP712(g); 
        // Bob signs a greeting that claims to be from Alice.
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(bobKey, digest);

        assertFalse(verifier.verifyEIP712(g, v, r, s));
    }

    function test_MalleableSignature_RecoversSameSignerButIsRejected() public {
        SignatureVerifier.Greeting memory g = _greeting();
        bytes32 digest = verifier.digestEIP712(g);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(aliceKey, digest);

        // Flip to the malleable counterpart: (r, n - s) with v flipped 27<->28.
        bytes32 flippedS = bytes32(CURVE_ORDER - uint256(s));
        uint8 flippedV = v == 27 ? 28 : 27;

        // Prove malleability exists at the raw ecrecover level: same signer recovers.
        address recoveredOriginal = ecrecover(digest, v, r, s);
        address recoveredFlipped = ecrecover(digest, flippedV, r, flippedS);
        assertEq(recoveredOriginal, recoveredFlipped);
        assertEq(recoveredOriginal, alice);

        // The contract's low-s guard must reject the flipped (high-s) form.
        vm.expectRevert("SignatureVerifier: invalid s value");
        verifier.verifyEIP712(g, flippedV, r, flippedS);
    }
}
