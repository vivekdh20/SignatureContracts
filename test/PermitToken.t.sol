// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {PermitToken} from "../src/PermitToken.sol";

contract PermitTokenTest is Test {
    PermitToken token;

    uint256 ownerKey = 0xA11CE;
    address owner;

    uint256 attackerKey = 0xBAD;
    address attacker;

    address spender = address(0xBEEF);

    function setUp() public {
        token = new PermitToken(1_000_000 ether);
        owner = vm.addr(ownerKey);
        attacker = vm.addr(attackerKey);
        // give the signing "owner" some tokens to actually move
        vm.prank(address(this));
        token.transfer(owner, 1_000 ether);
    }

    function _sign(uint256 privateKey, address permitOwner, address permitSpender, uint256 value, uint256 deadline)
        internal
        view
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        bytes32 structHash = keccak256(
            abi.encode(
                token.PERMIT_TYPEHASH(),
                permitOwner,
                permitSpender,
                value,
                token.nonces(permitOwner),
                deadline
            )
        );
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash));
        (v, r, s) = vm.sign(privateKey, digest);
    }

    function test_HappyPath_PermitThenTransferFrom() public {
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _sign(ownerKey, owner, spender, 100 ether, deadline);

        token.permit(owner, spender, 100 ether, deadline, v, r, s);
        assertEq(token.allowance(owner, spender), 100 ether);

        vm.prank(spender);
        token.transferFrom(owner, spender, 100 ether);
        assertEq(token.balanceOf(spender), 100 ether);
    }

    function test_ExpiredDeadlineReverts() public {
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _sign(ownerKey, owner, spender, 100 ether, deadline);

        vm.warp(deadline + 1);

        vm.expectRevert("PermitToken: permit expired");
        token.permit(owner, spender, 100 ether, deadline, v, r, s);
    }

    function test_WrongSignerReverts() public {
        uint256 deadline = block.timestamp + 1 hours;
        // attacker signs, but claims the permit is from `owner`
        (uint8 v, bytes32 r, bytes32 s) = _sign(attackerKey, owner, spender, 100 ether, deadline);

        vm.expectRevert("PermitToken: invalid signature");
        token.permit(owner, spender, 100 ether, deadline, v, r, s);
    }

    function test_ReplayedSignatureReverts() public {
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _sign(ownerKey, owner, spender, 100 ether, deadline);

        token.permit(owner, spender, 100 ether, deadline, v, r, s);

        vm.expectRevert("PermitToken: invalid signature");
        token.permit(owner, spender, 100 ether, deadline, v, r, s);
    }

    function test_SignatureForDifferentValueFails() public {
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _sign(ownerKey, owner, spender, 100 ether, deadline);

        vm.expectRevert("PermitToken: invalid signature");
        token.permit(owner, spender, 200 ether, deadline, v, r, s);
    }

    function test_SignatureForDifferentSpenderFails() public {
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _sign(ownerKey, owner, spender, 100 ether, deadline);

        vm.expectRevert("PermitToken: invalid signature");
        token.permit(owner, address(0xDEAD), 100 ether, deadline, v, r, s);
    }

    function test_NonceIncrementsExactlyOncePerPermit() public {
        uint256 deadline = block.timestamp + 1 hours;
        assertEq(token.nonces(owner), 0);

        (uint8 v, bytes32 r, bytes32 s) = _sign(ownerKey, owner, spender, 100 ether, deadline);
        token.permit(owner, spender, 100 ether, deadline, v, r, s);
        assertEq(token.nonces(owner), 1);

        (v, r, s) = _sign(ownerKey, owner, spender, 50 ether, deadline);
        token.permit(owner, spender, 50 ether, deadline, v, r, s);
        assertEq(token.nonces(owner), 2);
    }
}
