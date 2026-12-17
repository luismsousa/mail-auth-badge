import Foundation

func parse(_ s: String) -> AuthResults { AuthResults(rawMessage: Data(s.utf8)) }

// All pass, folded header, display-name From.
var r = parse("""
From: Alice <alice@example.com>
Authentication-Results: mx.example.net;
 spf=pass smtp.mailfrom=example.com;
 dkim=pass header.d=example.com;
 dmarc=pass header.from=example.com
Subject: hi

Authentication-Results: spf=fail
""")
assert(r.spf == "pass" && r.dkim == "pass" && r.dmarc == "pass" && r.allPass)
assert(r.from == "alice@example.com")
assert(r.summary == "SPF ✓ · DKIM ✓ · DMARC ✓")

// Failing DMARC, two DKIM sigs (one fails, one passes) -> dkim pass; topmost header wins.
r = parse("Authentication-Results: mx; spf=softfail; dkim=fail; dkim=pass; dmarc=fail\r\nAuthentication-Results: mx; dmarc=pass\r\n\r\nbody")
assert(r.spf == "softfail" && r.dkim == "pass" && r.dmarc == "fail" && !r.allPass)

// No header at all.
r = parse("From: bob@example.com\n\nbody")
assert(!r.hasData && r.summary == "SPF ? · DKIM ? · DMARC ?")

print("ok")
