// Signs an EIP-2612 Permit off-chain with ethers.js — mirrors PermitToken.sol's
// on-chain digest exactly. Run: node sign-permit.js
//
// After deploying PermitToken (see script/DeployPermitToken.s.sol), paste the
// deployed address into VERIFYING_CONTRACT below and re-run to get a signature
// you can submit on-chain via `cast send <token> "permit(...)" ...`.

const { ethers } = require("ethers");

// Same fixed test key used as "owner"/"alice" throughout the Foundry test suite
// (PermitToken.t.sol, SignatureVerifier.t.sol) and in DeployPermitToken.s.sol —
// reusing it here means the "Signer" address this script prints matches the
// "user" address the deploy script logs. zeroPadValue avoids manually counting
// hex digits to 32 bytes (a mistake here throws "invalid BytesLike value").
const USER_PRIVATE_KEY = ethers.zeroPadValue("0x0a11ce", 32);

// Replace with the address printed by DeployPermitToken.s.sol.
const VERIFYING_CONTRACT = "0x0165878A594ca255338adfa4d48449f69242Eb8F";

async function main() {
  const wallet = new ethers.Wallet(USER_PRIVATE_KEY);

  const domain = {
    name: "Permit Token", // must match PermitToken.sol's `name` constant exactly
    version: "1",
    chainId: 31337, // Anvil's default chain id
    verifyingContract: VERIFYING_CONTRACT,
  };

  // Field order here must match PermitToken.sol's PERMIT_TYPEHASH exactly:
  // "Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"
  const types = {
    Permit: [
      { name: "owner", type: "address" },
      { name: "spender", type: "address" },
      { name: "value", type: "uint256" },
      { name: "nonce", type: "uint256" },
      { name: "deadline", type: "uint256" },
    ],
  };

  const value = {
    owner: wallet.address,
    spender: "0x000000000000000000000000000000000000BEEF",
    value: ethers.parseEther("100"),
    nonce: 0, // must match token.nonces(owner) on-chain at submission time
    deadline: Math.floor(Date.now() / 1000) + 3600,
  };

  const signature = await wallet.signTypedData(domain, types, value);
  const sig = ethers.Signature.from(signature);

  console.log("Signer (owner):", wallet.address);
  console.log("Permit fields: ", value);
  console.log("Packed signature:", signature);
  console.log("v:", sig.v, " r:", sig.r, " s:", sig.s);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
