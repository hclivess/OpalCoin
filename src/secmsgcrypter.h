// Copyright (c) 2014 The Opalcoin developers
// Distributed under the MIT/X11 software license, see the accompanying
// file COPYING or http://www.opensource.org/licenses/mit-license.php.
//
// SecMsgCrypter: a small AES-256-CBC helper.
//
// This class was originally part of the (now removed) secure-messaging
// subsystem.  It is preserved here on its own because the stealth-address
// "narration" feature reuses it to encrypt/decrypt the optional memo carried
// in a stealth payment's OP_RETURN output.  The on-chain narration format must
// stay byte-identical, so the cipher (AES-256-CBC, key/IV set directly) is
// unchanged; only the OpenSSL 1.1/3.0 opaque-context API is adopted.
#ifndef OPALCOIN_SECMSGCRYPTER_H
#define OPALCOIN_SECMSGCRYPTER_H

#include <cstdint>
#include <cstring>
#include <vector>

#include "allocators.h"

class SecMsgCrypter
{
private:
    unsigned char chKey[32];
    unsigned char chIV[16];
    bool fKeySet;
public:

    SecMsgCrypter()
    {
        // Try to keep the key data out of swap.
        LockedPageManager::instance.LockRange(&chKey[0], sizeof chKey);
        LockedPageManager::instance.LockRange(&chIV[0], sizeof chIV);
        fKeySet = false;
    }

    ~SecMsgCrypter()
    {
        memset(&chKey, 0, sizeof chKey);
        memset(&chIV, 0, sizeof chIV);
        fKeySet = false;

        LockedPageManager::instance.UnlockRange(&chKey[0], sizeof chKey);
        LockedPageManager::instance.UnlockRange(&chIV[0], sizeof chIV);
    }

    bool SetKey(const std::vector<unsigned char>& vchNewKey, unsigned char* chNewIV);
    bool SetKey(const unsigned char* chNewKey, unsigned char* chNewIV);
    bool Encrypt(unsigned char* chPlaintext, uint32_t nPlain, std::vector<unsigned char>& vchCiphertext);
    bool Decrypt(unsigned char* chCiphertext, uint32_t nCipher, std::vector<unsigned char>& vchPlaintext);
};

#endif // OPALCOIN_SECMSGCRYPTER_H
