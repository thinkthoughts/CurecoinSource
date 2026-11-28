// RLT-DSC-002 proposals: reads hex-encoded usernames, runs the verbatim
// extracted SendRegistrationTx (baseline or proposal, chosen at compile time
// by the include path) against capture stubs, prints the encoded outputs.
#include <cstdio>
#include <iostream>
#include <string>
#include <vector>
#include <utility>
typedef long long int64;
enum opcodetype { OP_PUSHDATA1 = 0x4c, OP_DUP = 0x76, OP_EQUALVERIFY = 0x88, OP_HASH160 = 0xa9, OP_CHECKSIG = 0xac };
struct CScript : std::vector<unsigned char> {
    CScript& operator<<(opcodetype op) { push_back((unsigned char)op); return *this; }
    CScript& operator<<(const std::vector<unsigned char>& b) { push_back((unsigned char)b.size()); insert(end(), b.begin(), b.end()); return *this; }
};
struct HexStub { std::string GetHex() const { return "stub"; } };
struct CWalletTx { HexStub GetHash() const { return HexStub(); } };
class CWallet;
struct CReserveKey { CReserveKey(CWallet*) {} };
class CWallet {
public:
    std::vector<std::pair<CScript, int64> > captured;
    std::string SendRegistrationTx(const std::string& username, std::string& strError);
    bool CreateTransaction(const std::vector<std::pair<CScript, int64> >& v, CWalletTx&, CReserveKey&, int64& fee, std::string&) { captured = v; fee = 0; return true; }
    bool CommitTransaction(CWalletTx&, CReserveKey&) { return true; }
};
#include "extracted_SendRegistrationTx.inc"
int main() {
    std::string hex;
    while (std::cin >> hex) {
        std::string u; if (hex != "-") for (size_t i = 0; i + 1 < hex.size(); i += 2) u += (char)std::stoi(hex.substr(i, 2), 0, 16);
        CWallet w; std::string err; std::string t = w.SendRegistrationTx(u, err);
        if (t.empty()) { printf("REJECT\n"); continue; }
        for (size_t k = 0; k < w.captured.size(); ++k) {
            printf("%lld:", (long long)w.captured[k].second);
            for (unsigned char c : w.captured[k].first) printf("%02x", c);
            printf(k + 1 < w.captured.size() ? " " : "\n");
        }
    }
    return 0;
}
