// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Day 3 demo target — trusts one specific forwarder to append the
///         real signer's address to the end of forwarded calldata (ERC-2771 style).
contract RelayTarget {
    address public immutable trustedForwarder;
    mapping(address => uint256) public counters;

    constructor(address _trustedForwarder) {
        trustedForwarder = _trustedForwarder;
    }

    function increment() external {
        counters[_msgSender()]++;
    }

    function _msgSender() internal view returns (address signer) {
        if (msg.sender == trustedForwarder && msg.data.length >= 20) {
            assembly {
                signer := shr(96, calldataload(sub(calldatasize(), 20)))
            }
        } else {
            signer = msg.sender;
        }
    }
}
