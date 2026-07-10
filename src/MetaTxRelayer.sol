// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Off-chain signed call intents (ForwardRequest), executed on-chain by
///         any relayer. The relayer pays gas; the signer never needs ETH.
contract MetaTxRelayer {
    struct ForwardRequest {
        address from;
        address to;
        uint256 value;
        uint256 gas;
        uint256 nonce;
        bytes data;
    }

    bytes32 public constant FORWARD_REQUEST_TYPEHASH = keccak256(
        "ForwardRequest(address from,address to,uint256 value,uint256 gas,uint256 nonce,bytes data)"
    );

    bytes32 private constant DOMAIN_TYPEHASH = keccak256(
        "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
    );

    bytes32 public immutable DOMAIN_SEPARATOR;

    mapping(address => uint256) public nonces;

    constructor() {
        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                DOMAIN_TYPEHASH,
                keccak256(bytes("MetaTxRelayer")),
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );
    }

    function digest(ForwardRequest calldata req) public view returns (bytes32) {
        bytes32 structHash = keccak256(
            abi.encode(
                FORWARD_REQUEST_TYPEHASH,
                req.from,
                req.to,
                req.value,
                req.gas,
                req.nonce,
                keccak256(req.data)
            )
        );
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, structHash));
    }

    /// @notice Verifies `req` was signed by `req.from`, then forwards the call to
    ///         `req.to` with `req.from` appended to calldata for trusted-forwarder-aware targets.
    function execute(ForwardRequest calldata req, bytes calldata signature)
        external
        payable
        returns (bool success, bytes memory returndata)
    {
        require(req.nonce == nonces[req.from], "MetaTxRelayer: invalid nonce");

        (uint8 v, bytes32 r, bytes32 s) = _splitSignature(signature);
        address signer = ecrecover(digest(req), v, r, s);
        require(signer != address(0) && signer == req.from, "MetaTxRelayer: invalid signature");

        // Effects before interaction: bump the nonce before the external call.
        nonces[req.from]++;

        (success, returndata) =
            req.to.call{gas: req.gas, value: req.value}(abi.encodePacked(req.data, req.from));

        // EIP-150 63/64 rule: if the relayer starved the sub-call of gas, this
        // context's remaining gas would also be suspiciously low right after the
        // call returns. Force a hard revert instead of a misleading "success".
        if (gasleft() <= req.gas / 63) {
            assembly {
                invalid()
            }
        }
    }

    function _splitSignature(bytes calldata signature) internal pure returns (uint8 v, bytes32 r, bytes32 s) {
        require(signature.length == 65, "MetaTxRelayer: invalid signature length");
        r = bytes32(signature[0:32]);
        s = bytes32(signature[32:64]);
        v = uint8(signature[64]);
    }
}
