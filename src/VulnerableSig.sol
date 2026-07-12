// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Deliberately vulnerable: withdrawals are authorized by an EIP-712
///         signature from `owner`, but the signed struct has NO nonce. The
///         exact same signature can be replayed to drain the contract
///         repeatedly — see FixedSig.sol for the corrected version.
contract VulnerableSig {
    struct Withdrawal {
        address to;
        uint256 amount;
    }

    bytes32 public constant WITHDRAWAL_TYPEHASH = keccak256("Withdrawal(address to,uint256 amount)");

    bytes32 private constant DOMAIN_TYPEHASH = keccak256(
        "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
    );

    bytes32 public immutable DOMAIN_SEPARATOR;
    address public immutable owner;

    constructor(address _owner) payable {
        owner = _owner;
        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                DOMAIN_TYPEHASH,
                keccak256(bytes("VulnerableSig")),
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );
    }

    receive() external payable {}

    function digest(Withdrawal calldata w) public view returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(WITHDRAWAL_TYPEHASH, w.to, w.amount));
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, structHash));
    }

    /// @dev VULNERABLE: no nonce, no "already used" tracking of any kind —
    ///      any valid owner-signed withdrawal can be submitted unlimited times.
    function withdraw(Withdrawal calldata w, uint8 v, bytes32 r, bytes32 s) external {
        address signer = ecrecover(digest(w), v, r, s);
        require(signer == owner, "VulnerableSig: invalid signature");

        (bool success,) = w.to.call{value: w.amount}("");
        require(success, "VulnerableSig: transfer failed");
    }
}
