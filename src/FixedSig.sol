// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Same signature-authorized withdrawal pattern as VulnerableSig.sol,
///         but the signed struct now includes a nonce that is checked and
///         incremented before any external call, so a signature can only
///         ever be honored once.
contract FixedSig {
    struct Withdrawal {
        address to;
        uint256 amount;
        uint256 nonce;
    }

    bytes32 public constant WITHDRAWAL_TYPEHASH =
        keccak256("Withdrawal(address to,uint256 amount,uint256 nonce)");

    bytes32 private constant DOMAIN_TYPEHASH = keccak256(
        "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
    );

    bytes32 public immutable DOMAIN_SEPARATOR;
    address public immutable owner;
    uint256 public ownerNonce;

    constructor(address _owner) payable {
        owner = _owner;
        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                DOMAIN_TYPEHASH,
                keccak256(bytes("FixedSig")),
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );
    }

    receive() external payable {}

    function digest(Withdrawal calldata w) public view returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(WITHDRAWAL_TYPEHASH, w.to, w.amount, w.nonce));
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, structHash));
    }

    function withdraw(Withdrawal calldata w, uint8 v, bytes32 r, bytes32 s) external {
        require(w.nonce == ownerNonce, "FixedSig: invalid nonce");

        address signer = ecrecover(digest(w), v, r, s);
        require(signer == owner, "FixedSig: invalid signature");

        // Effects before interaction: the nonce is consumed before value ever leaves the contract.
        ownerNonce++;

        (bool success,) = w.to.call{value: w.amount}("");
        require(success, "FixedSig: transfer failed");
    }
}
