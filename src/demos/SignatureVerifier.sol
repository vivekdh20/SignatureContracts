// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Day 1 demo — compares EIP-191 personal_sign and EIP-712 typed-data
///         signature verification over the same logical payload.
contract SignatureVerifier {
    struct Greeting {
        address from;
        string message;
        uint256 nonce;
    }

    bytes32 public constant GREETING_TYPEHASH =
        keccak256("Greeting(address from,string message,uint256 nonce)");

    bytes32 private constant DOMAIN_TYPEHASH = keccak256(
        "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
    );

    // secp256k1 curve order / 2 — signatures with s above this are the malleable high-s form.
    uint256 private constant HALF_CURVE_ORDER =
        0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0;

    bytes32 public immutable DOMAIN_SEPARATOR;

    constructor() {
        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                DOMAIN_TYPEHASH,
                keccak256(bytes("SignatureVerifier")),
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );
    }

    function hashGreeting(Greeting calldata g) public pure returns (bytes32) {
        return keccak256(abi.encode(GREETING_TYPEHASH, g.from, keccak256(bytes(g.message)), g.nonce));
    }

    function digestEIP712(Greeting calldata g) public view returns (bytes32) {
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, hashGreeting(g)));
    }

    function digestEIP191(Greeting calldata g) public pure returns (bytes32) {
        bytes32 innerHash = keccak256(abi.encode(g.from, g.message, g.nonce));
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", innerHash));
    }

    function _recover(bytes32 digest, uint8 v, bytes32 r, bytes32 s) internal pure returns (address) {
        require(uint256(s) <= HALF_CURVE_ORDER, "SignatureVerifier: invalid s value");
        address signer = ecrecover(digest, v, r, s);
        require(signer != address(0), "SignatureVerifier: invalid signature");
        return signer;
    }

    /// @notice Verifies `g` was signed via EIP-712 typed data by `g.from`.
    function verifyEIP712(Greeting calldata g, uint8 v, bytes32 r, bytes32 s) external view returns (bool) {
        address signer = _recover(digestEIP712(g), v, r, s);
        return signer == g.from;
    }

    /// @notice Verifies `g` was signed via EIP-191 personal_sign by `g.from`.
    function verifyEIP191(Greeting calldata g, uint8 v, bytes32 r, bytes32 s) external pure returns (bool) {
        address signer = _recover(digestEIP191(g), v, r, s);
        return signer == g.from;
    }
}
