a1 = OpenSSL::PKey::RSA.generate(1024)
a2 = a1.public_key

b1 = OpenSSL::PKey::RSA.generate(1024)
b2 = b1.public_key

h = {a:1, b:2, c:3}

s = JSON::JWT.new(h).sign(a1, :RS256).to_s
JSON::JWT.decode s, a2


# .to_s生成各种公私钥。
# (留意最后一个\n)
pri = <<EOF
-----BEGIN RSA PRIVATE KEY-----\nMIICWwIBAAKBgQC7+RbvyteCXlWtVA1eqo4FRSL20svcyNyAJdqy3A2iY297Jljq\nZksZ5BnRgqzrxNwedYaxfFfTCXL8/Zzksq+aSmbwySql1AhWfg/p9Pt1JHJ6mwSn\ngL8cWd3uXdVg8+PlLRKlrhT9n4BecTTTyPTkPyMD4Idetx/m6bOZTfDSlwIDAQAB\nAoGAXyBpmSSf95vh4/ubYIMTqFsanKqE/NCxtjByAv4V8E4+BqabbNQjwZCL+FkX\nRaG0e72iUoPItkYb6Sg3lA1Ri/Yi+REFEOytReTlxnO3LHQ2qih31iVshut+rp35\nC8OPVkvy+EvMkKAD0CVt/JNMMXCEWOfKIeHUZgOTrVDl4zECQQD1C01GI7huxHoK\nT862g3lqQsHyJW3u/xCyk6PfbBIqwu7G9xnP1JZO+ZWsaYcuzaphKKD9zTEy5qq8\nBILkEr/rAkEAxGCRxjHQKK/Tmur7OwdtXg/uwmPj1c8UOJs+jjjSE67xN6V6fruv\nJAhB3cVfBk1pp/bDTqSNah3ZpB9vTFd5BQJAWbmqsN0RglWlDjOM0F2xzovlMkIs\nT8/LkGfpID0VJd08y1PderEv3HkdKgV1/1hFY9AZqvVAZ4/4wmGwf8yxwwJACOY/\ndPXo8w8Uzd58SC6L/ElIjrKsLpJV3kLa0OMuUgoJkHYFWRz0UPO22HALYGO9uAjs\nzPGUHwz/QfrStmj4aQJALxuepGyA1Im0sGTaOnWDI073GarVRZvZ/Pdv4ljgNkMf\nvG898DfU5HYLgz4CWWaZSmyIxy9j9dubVeFPaoTPjA==\n-----END RSA PRIVATE KEY-----
EOF

pub = <<EOF
-----BEGIN PUBLIC KEY-----\nMIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQC7+RbvyteCXlWtVA1eqo4FRSL2\n0svcyNyAJdqy3A2iY297JljqZksZ5BnRgqzrxNwedYaxfFfTCXL8/Zzksq+aSmbw\nySql1AhWfg/p9Pt1JHJ6mwSngL8cWd3uXdVg8+PlLRKlrhT9n4BecTTTyPTkPyMD\n4Idetx/m6bOZTfDSlwIDAQAB\n-----END PUBLIC KEY-----
EOF

private_key = OpenSSL::PKey::RSA.new(POOUL_PRIVATE_KEY)
public_key = OpenSSL::PKey::RSA.new(POOUL_PUBLIC_KEY)

h = {a:11, b:21, c:'ABC'}

s = JSON::JWT.new(h).sign(private_key, :RS256).to_s
JSON::JWT.decode s, public_key



def f(a = :bbb, opt ={})
  p [a, opt]
end
