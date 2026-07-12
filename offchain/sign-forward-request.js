// Signs a MetaTxRelayer ForwardRequest off-chain with ethers.js — mirrors
// MetaTxRelayer.sol's on-chain digest exactly. Run: node sign-forward-request.js
//
// After deploying MetaTxRelayer + RelayTarget (see script/DeployMetaTxRelayer.s.sol),
// paste the deployed relayer address into VERIFYING_CONTRACT and the target
// address into TO_ADDRESS, then re-run to get a signature you can submit via
// `cast send <relayer> "execute((address,address,uint256,uint256,uint256,bytes),bytes)" ...`.

const { ethers } = require("ethers");

// Same fixed test key used as "user" throughout the Foundry test suite and in
// DeployMetaTxRelayer.s.sol — "the user" who signs but never sends a
// transaction or pays gas. zeroPadValue avoids manually counting hex digits
// to 32 bytes (a mistake here throws "invalid BytesLike value").
const USER_PRIVATE_KEY = ethers.zeroPadValue("0x0a11ce", 32);

// Lowercase placeholders: mixed-case hex must match the exact EIP-55 checksum
// or ethers treats it as a possible ENS name and tries to resolve it (which
// throws without a provider attached). All-lowercase sidesteps that entirely.
const VERIFYING_CONTRACT = "0x000000000000000000000000000000000000dead"; // MetaTxRelayer address
const TO_ADDRESS = "0x000000000000000000000000000000000000dead"; // RelayTarget address

async function main() {
  const wallet = new ethers.Wallet(USER_PRIVATE_KEY);

  const domain = {
    name: "MetaTxRelayer", // must match MetaTxRelayer.sol's domain name exactly
    version: "1",
    chainId: 31337,
    verifyingContract: VERIFYING_CONTRACT,
  };

  // Field order here must match MetaTxRelayer.sol's FORWARD_REQUEST_TYPEHASH exactly:
  // "ForwardRequest(address from,address to,uint256 value,uint256 gas,uint256 nonce,bytes data)"
  const types = {
    ForwardRequest: [
      { name: "from", type: "address" },
      { name: "to", type: "address" },
      { name: "value", type: "uint256" },
      { name: "gas", type: "uint256" },
      { name: "nonce", type: "uint256" },
      { name: "data", type: "bytes" },
    ],
  };

  // Computed rather than hardcoded — a memorized/mistyped selector here would
  // produce a signature that silently fails to match on-chain, with no
  // obvious error pointing back to this being the cause.
  const incrementSelector = ethers.id("increment()").slice(0, 10);

  const value = {
    from: wallet.address,
    to: TO_ADDRESS,
    value: 0,
    gas: 100000,
    nonce: 0, // must match relayer.nonces(from) on-chain at submission time
    data: incrementSelector,
  };

  const signature = await wallet.signTypedData(domain, types, value);
  const sig = ethers.Signature.from(signature);

  console.log("Signer (from):", wallet.address);
  console.log("ForwardRequest fields:", value);
  console.log("Packed signature:", signature);
  console.log("v:", sig.v, " r:", sig.r, " s:", sig.s);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
