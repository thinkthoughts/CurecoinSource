// RLT-DSC-001 harness: runs the verbatim upstream CWallet::SendRegistrationTx
// (src/wallet.cpp) against stub wallet classes that capture vecSend instead of
// creating, signing or broadcasting anything. CScript::operator<< reproduces
// src/script.h:530-555 for pushes < OP_PUSHDATA1 and opcode appends.
// No network, wallet file, key or chain state is touched.
#include <cstdio>
#include <string>
#include <vector>
#include <utility>
typedef long long int64;
enum opcodetype { OP_PUSHDATA1 = 0x4c, OP_DUP = 0x76, OP_EQUALVERIFY = 0x88, OP_HASH160 = 0xa9, OP_CHECKSIG = 0xac };
struct CScript : std::vector<unsigned char> {
    CScript& operator<<(opcodetype op) { push_back((unsigned char)op); return *this; }
    CScript& operator<<(const std::vector<unsigned char>& b) {
        if (b.size() >= OP_PUSHDATA1) { fprintf(stderr, "unexpected large push\n"); throw 1; }
        push_back((unsigned char)b.size()); insert(end(), b.begin(), b.end()); return *this; }
};
struct HexStub { std::string GetHex() const { return "stub-txid"; } };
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

// Reference decoder (RLT-DSC-001 specification, not upstream code):
// each output must be the P2PKH template with a 20-byte push; payload = 4-byte
// prefix + data; trailing NULs stripped; chunks ordered by prefix digit.
static bool decode(const std::vector<std::pair<CScript,int64> >& outs, std::string& name) {
    if (outs.empty() || outs.size() > 4) return false;
    std::vector<std::string> parts(outs.size()); std::vector<bool> seen(outs.size(), false);
    for (size_t k = 0; k < outs.size(); ++k) {
        const CScript& s = outs[k].first;
        if (s.size() != 25 || s[0]!=OP_DUP || s[1]!=OP_HASH160 || s[2]!=20 || s[23]!=OP_EQUALVERIFY || s[24]!=OP_CHECKSIG) return false;
        std::string p(s.begin()+3, s.begin()+23);
        if (p[0]!='C' || p[1]!='F' || p[3]!=':') return false;
        size_t idx;
        if (p[2]=='A') { if (outs.size()!=1) return false; idx = 0; }
        else { if (p[2]<'1' || p[2]>'4') return false; idx = p[2]-'1'; if (idx >= outs.size()) return false; }
        if (seen[idx]) return false;
        seen[idx] = true;
        std::string d = p.substr(4); while (!d.empty() && d[d.size()-1]=='\0') d.erase(d.size()-1);
        parts[idx] = d;
    }
    name.clear(); for (size_t k=0;k<parts.size();++k) name += parts[k];
    return true;
}

int main() {
    long checked = 0, fails = 0;
    const char alphabet[] = "aZ0_-.~";
    for (size_t n = 0; n <= 70; ++n) {
        for (int variant = 0; variant < 7; ++variant) {
            std::string u; for (size_t i=0;i<n;++i) u += alphabet[(i*3+variant+ i/16) % 7];
            CWallet w; std::string err; std::string txid = w.SendRegistrationTx(u, err);
            ++checked;
            if (n > 64) { if (!(txid.empty() && !w.captured.size())) { ++fails; printf("FAIL n=%zu accepted\n", n);} continue; }
            size_t expectChunks = (n <= 16) ? 1 : (n + 15) / 16;
            bool ok = !txid.empty() && w.captured.size() == expectChunks;
            for (size_t k=0; ok && k<w.captured.size(); ++k) ok = (w.captured[k].second == 10000) && (w.captured[k].first.size()==25);
            std::string back; ok = ok && decode(w.captured, back) && back == u;
            std::vector<std::pair<CScript,int64> > rev(w.captured.rbegin(), w.captured.rend()); std::string back2;
            ok = ok && decode(rev, back2) && back2 == u;   // order independence (change output is inserted at a random position, src/wallet.cpp:1400)
            if (!ok) { ++fails; printf("FAIL n=%zu variant=%d\n", n, variant); }
            if (variant == 0) printf("n=%zu outputs=%zu burned_units=%lld\n", n, w.captured.size(), (long long)(10000*w.captured.size()));
        }
    }
    // Boundary observations (reported, not pass/fail):
    { CWallet w; std::string e; std::string t = w.SendRegistrationTx(std::string("ab\0", 3), e); std::string b; decode(w.captured, b);
      printf("OBS trailing-NUL username len=3 decodes to len=%zu (information lost)\n", b.size()); }
    { CWallet w; std::string e; std::string u; for (int i=0;i<15;++i) u+='a'; u += "\xC3\xA9"; u += "bc"; // 'é' straddles byte 16
      w.SendRegistrationTx(u, e); std::string p(w.captured[0].first.begin()+3, w.captured[0].first.begin()+23);
      printf("OBS 18-byte UTF-8 name: chunk1 ends with byte 0x%02x (lead byte of split 2-byte sequence)\n", (unsigned char)p[19]); }
    { int n = 0; std::string u; for (int i=0;i<40;++i) u += "\xC3\xA9"; // 40 chars, 80 bytes
      CWallet w; std::string e; std::string t = w.SendRegistrationTx(u, e); n = (int)u.size();
      printf("OBS 40-character non-ASCII name (%d bytes): %s\n", n, t.empty()? ("rejected: " + e).c_str() : "accepted"); }
    printf("# checked=%ld fails=%ld\n", checked, fails);
    return fails ? 1 : 0;
}
