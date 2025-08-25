# 🎄 Secret Santa — FHEVM

Privacy‑preserving Secret Santa powered by **Zama FHEVM**. Participants register with a public display name, while **gift assignments remain encrypted on‑chain**. Each participant can privately decrypt only *their* recipient via EIP‑712 based authorization through the Zama Relayer SDK.

> Network: **Ethereum Sepolia**
> Contract (deployed): **`0xF12Fa878D7A07A83AF5654eeca3Fc2488D599BF4`**

---

## ✨ What it does

1. **Register** — Anyone can join during the registration window by submitting a display name (stored in clear for UI).
2. **Owner closes registration** — The organizer (contract owner) locks the participant list.
3. **Draw** — The contract performs an encrypted rotation using a random encrypted offset `r ∈ [1..N-1]` so that each giver receives a different recipient (no self‑matches). The resulting recipient indices are stored as **`euint16` ciphertexts**.
4. **Decrypt privately** — Each participant requests **their own** encrypted recipient handle and decrypts it locally via **`userDecrypt`** (EIP‑712 signature required). The UI maps the decrypted index → public name.

> This version does **not** include public reveal by default. If you need a reveal day, we can add an optional `makeAllAssignmentsPublic()` later.

---

## 🔧 Tech Stack

* **Solidity / FHEVM**: `@fhevm/solidity/lib/FHE.sol`, `SepoliaConfig` only (no deprecated libs).
* **Frontend**: Plain HTML + **ethers v6** + **Zama Relayer SDK** (CDN).
* **Access control**: Owner guards admin actions; FHE ACL grants per‑participant decryption rights.

---

## 🗂️ Repository Layout

```
contracts/
  SimpleSecretSanta.sol      # FHE Secret Santa contract (encrypted assignments)
deploy/
  01_deploy_SimpleSecretSanta.ts  # hardhat-deploy script
frontend/
  public/
    index.html               # the app (connect, register, draw for owner, private decrypt)
server.js                    # lightweight static server (see "Run" below)
```

---

## 🚀 Features

* 🔐 **Fully encrypted assignments** on-chain (`euint16`), no plaintext leakage.
* 🧾 **Per-user decryption** via Relayer SDK + **EIP‑712 userDecrypt**.
* 🚫 **No self‑matching** by construction (cyclic shift with `r ∈ [1..N-1]`).
* 🛡️ **Owner‑only** admin panel auto‑hidden for non‑owners in the UI.

---

## 📦 Installation

### Prerequisites

* **Node.js 18+**
* **MetaMask** (or any EIP‑1193 wallet) connected to **Sepolia**
* A small amount of Sepolia ETH for gas (owner for `closeRegistration` / `draw`)

### Clone & install

```bash
# clone your repository
git clone https://github.com/<your-org>/<your-repo>.git
cd <your-repo>

# (optional) install dev deps if you plan to recompile contracts
npm install
```

> **Download as ZIP**: [https://github.com/](https://github.com/)**<your-org>**/**<your-repo>**/archive/refs/heads/main.zip
> *(replace placeholders with your GitHub org/repo; or use the green **Code → Download ZIP** button)*

---

## ▶️ Run (Frontend)

The app is a static page located at **`frontend/public/index.html`**. A tiny Node server is provided.

```bash
# from the repo root
node server.js
# open the printed URL (e.g. http://localhost:3000)
```

> If you use another static server, just serve `frontend/public` as the web root.

---

## 🔗 Contract (Optional: Deploy / Verify)

This repository already assumes a deployed contract:

* **Sepolia**: `0xF12Fa878D7A07A83AF5654eeca3Fc2488D599BF4`

If you want to deploy yourself with **hardhat-deploy**, prepare your `.env` (RPC + private key) and run:

```bash
npx hardhat deploy --network sepolia
```

Optional post‑deploy helpers (if present in the script):

```bash
SANTA_CLOSE=1 npx hardhat deploy --network sepolia   # close registration right after deploy
SANTA_CLOSE=1 SANTA_DRAW=1 npx hardhat deploy --network sepolia   # close + draw (requires ≥2 participants)
```

---

## 🧭 Usage Flow (UI)

1. **Connect Wallet** (Sepolia).
2. **Register** with a display name (1–64 chars).
3. **Owner**: *Close Registration* → *Draw*.
4. **Participants**: click **Get My Recipient** → sign EIP‑712 → decrypt index → see name.

---

## 🛠️ Troubleshooting

* **Draw reverted**: ensure you are the **owner**, registration is **closed**, and there are **≥ 2** participants. The UI disables the button otherwise.
* **No recipient yet**: either you’re not registered, or the draw hasn’t happened.
* **Decryption fails**: confirm you signed the EIP‑712 request and are using the same account that registered.
* **Wrong network**: the app forces **Sepolia**; switch in MetaMask.

---

## 🔒 Security Notes

* Encrypted data types (`euint16`) are never decrypted on-chain. Permissions are granted via `FHE.allow(...)` so only the intended participant can decrypt off-chain.
* Avoid putting sensitive data (like real names) in the public name field—use nicknames.

---

## 📜 License


