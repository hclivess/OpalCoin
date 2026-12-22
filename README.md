<div align="center">

# Opalcoin (OPAL)

**An X13 proof-of-work / proof-of-stake hybrid cryptocurrency — a 2014-era
Bitcoin / Peercoin / Novacoin fork, modernized to build and run on a current
toolchain.**

![Algorithm](https://img.shields.io/badge/algorithm-X13-blue.svg)
![Type](https://img.shields.io/badge/type-PoW%20%2F%20PoS-green.svg)
![Toolchain](https://img.shields.io/badge/build-CMake%20%C2%B7%20Qt5%20%C2%B7%20OpenSSL%203-lightgrey.svg)
![License](https://img.shields.io/badge/license-MIT%2FX11-blue.svg)

[Build from source](#build-from-source) · [Run](#run) · [Specifications](#specifications) · [What changed](#whats-new-in-this-modernization)

</div>

---

Opalcoin is a hybrid coin: the network is initially secured by **X13 proof-of-work**
(the `blake → bmw → groestl → jh → keccak → skein → luffa → cubehash → shavite →
simd → echo → hamsi → fugue` hash chain), which ends at block 15,000, after which the
chain is secured and minted entirely by **proof-of-stake** — hold coins in an unlocked
wallet and they stake to earn interest and confirm transactions.

This repository is a **modernization of the original 2014 client**. The consensus rules
— signatures, addresses, the X13 block hash, the proof-of-stake kernel, the reward
schedule — are **unchanged and remain network-compatible**, while everything around them
was brought up to date so the wallet builds and runs on a current system.

## What's new in this modernization

- 🛠️ **Modern toolchain & build** — builds on Ubuntu 24.04 with **GCC 13 · OpenSSL 3 ·
  Boost 1.83 · Berkeley DB 5.x · Qt 5.15**, driven by **CMake**. The old
  macOS-hardcoded `opalcoin-qt.pro` / `makefile.*` build is retired.
- 🔐 **OpenSSL 3 port** — the `BIGNUM`/`ECDSA_SIG`/`EVP_CIPHER_CTX` opaque-struct APIs
  are adopted while keeping the low-level EC signing path, so signatures and addresses
  stay **byte-identical**.
- 🖥️ **Modern Qt5 wallet** — high-DPI aware (crisp on 4K displays) with a clean,
  flat Fusion look and light/dark themes selectable via `-uitheme=light|dark|native`.
- 🧹 **Dead features removed** — the non-functional encrypted messaging, the IRC
  web-chat tab, and the SuperNET / NXT in-wallet tabs all relied on services that no
  longer exist (and were the last consumers of the removed Qt WebKit). Cryptographic
  **message sign/verify** and **stealth addresses** are kept.
- 🪙 **Sync hardening** — the orphan-block buffer is now bounded
  (`MAX_ORPHAN_BLOCKS`), so a peer can no longer exhaust memory or stall the node
  with a flood of unconnectable blocks. Node policy only — no consensus change.

## Build from source

**Linux — daemon (`opalcoind`):**

```sh
sudo apt-get install -y build-essential cmake pkg-config \
    libboost-all-dev libssl-dev libdb++-dev libminiupnpc-dev zlib1g-dev
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j"$(nproc)"
./build/opalcoind --help
```

**Linux — Qt5 GUI wallet (`opalcoin-qt`):**

```sh
sudo apt-get install -y qtbase5-dev qttools5-dev qttools5-dev-tools
cmake -S . -B build -DWITH_QT_GUI=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build -j"$(nproc)"
./build/opalcoin-qt
```

Useful CMake options: `-DENABLE_UPNP=ON` (UPnP port mapping), `-DUSE_QRCODE=ON`
(QR codes in the GUI, needs `libqrencode-dev`), `-DWITH_WALLET=OFF` (build without
Berkeley DB).

## Run

```sh
mkdir -p ~/.opalcoin
cat > ~/.opalcoin/opalcoin.conf <<'EOF'
rpcuser=opalrpc
rpcpassword=CHANGE_THIS_TO_SOMETHING_RANDOM
server=1
daemon=1
listen=1
EOF

./build/opalcoind            # start the daemon
./build/opalcoind getinfo    # query it
./build/opalcoind stop       # stop it
```

The GUI reads the same data directory and config. To stake, keep the wallet unlocked
for staking only (`walletpassphrase <pass> 9999999 true`).

## Specifications

| | |
|---|---|
| Ticker | **OPAL** |
| Algorithm | X13 (PoW) + proof-of-stake |
| Block target | 90 seconds |
| PoW phase | blocks 0–15,000 (≈15 days), then PoS only |
| Block reward (PoW) | 15 (blocks 0–50), 1,000 (blocks 50–15,000) |
| PoS interest | 5% annual |
| Min stake age | 24 hours |
| P2P port | 50990 (testnet 50991) |
| RPC port | 51990 (testnet 51991) |
| Premine | none |

## License

Opalcoin is released under the terms of the MIT/X11 software license. See
[`LICENSE`](LICENSE). It descends from Bitcoin, Peercoin (PPCoin), Novacoin and
OnyxCoin V2, which carry the same license.
