taobao_public_str = 'MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA2iouGFucwreZj8zO5C1q8rxLlE/ra4NH4UXggx/jirmA+JQZTAU8Bv1XirKAi+bNZCFStB3DRmGEbyRnFRrtP0T0Z6+FTB1AS520CN/Rk16+D8c6V6GahABWZ9a+OzjyV3pNCmZpS7OaWlFpRtScOzkE74+uTuJCjgdrZnaszXj0fxd0A17RqlVGkw+GlV4Cx9kucsufQOyWayce+XnK9cnRsPou6lX3XsXFouXANGJaEyTYI4eQGARCEKPzdUYLJtbEa7qtimthTwShtPHglbwDAaRTsVPq8IkvdhC2MuxjLq/SYgxc36AJlHzuJ71DrKcVT51WF8dtJTtNJiyIbwIDAQAB'
taobao_private_str = 'MIIEowIBAAKCAQEA2iouGFucwreZj8zO5C1q8rxLlE/ra4NH4UXggx/jirmA+JQZTAU8Bv1XirKAi+bNZCFStB3DRmGEbyRnFRrtP0T0Z6+FTB1AS520CN/Rk16+D8c6V6GahABWZ9a+OzjyV3pNCmZpS7OaWlFpRtScOzkE74+uTuJCjgdrZnaszXj0fxd0A17RqlVGkw+GlV4Cx9kucsufQOyWayce+XnK9cnRsPou6lX3XsXFouXANGJaEyTYI4eQGARCEKPzdUYLJtbEa7qtimthTwShtPHglbwDAaRTsVPq8IkvdhC2MuxjLq/SYgxc36AJlHzuJ71DrKcVT51WF8dtJTtNJiyIbwIDAQABAoIBAHezKPNoYIxdnD3QC7waR1HDilxntS2aLDgn1NVdC8WznlXFPFP/kz3qhrus0ObxzcOgnPYCVoApRTaN7Jkh2wYZ2VeCcEqgygQzFPLBiwWmt/WERDiMjHDclowGwP1Rc3YXvml0Y1WLx6bCgFbClK3RzSl71hGmBwpSe9UOTCW3smkWhgMJueEU+EW10baAdnHwjXOve0qWPnvh8iLGJXYY/ro5Yr3roDcWvX5ZNpXviYdUSQnobTli0UybzkMBPYOCqBOpfTAkV1n/0DBfrPXzb0QyxCAHj8rE9ygXpuZ+K7pqU7DNlDsWe6gv5oMYWO59o9mjBjce6dviJtVLLXECgYEA7NWR5atxTwBkm3yBJtFlrpbEGeXuhpRsquEU+gB5+LyyTksY7kIrem56WGffp9l2BBdaTXXDjV0lwWXdeUa+rUDwnKHk4900OeV4RbnNxUXNwLydn2XVL6KgOsUz7jd+Pq9ArA4lWsouJzX69Mncokl+UMFAhTmv9AuwksXtyxMCgYEA69HW5QhZSra00BcKJGMlC9sHq++TKVGLmj+6E70Q5/bHQeBcjdJz42VuQ9Sc8u1lrtsvgbT5bTzekaTUcHq1yB1JchzksJcmCuAQZQkcPMMMgfoO+YheSFoUK9SRUpFUPZUa9GmfLhsB1WSP90Q6Kf0epD01j3tWW+eMnd+uvLUCgYEA3x+qb1Ug0AwPvMkEqDyY7m4N3FRabyIAatDZQVsXjnbACbEIkNd4PMU+sHFULb9bRyl1IwryrAj4nAbLLAmxdGp9BSQlD2QEYxNER3RwXw2Pdah9W4HF4jX1fMjzTterMYVMiYxeNvXJm5lokBxpp99TiOM4VQtvMJ2ewfiFOk8CgYBjHFZM/C1LEW785jIFCQZQ7UVUJeSbwQIDWjVChnvMghNMxJchpAnA0Kh/KaStFMlfrA9TXFRYbPS+EaCXhXtRF73+j9YtwdjjSTiavjF3+CIRnp8ckQvPLMy9fyF0qk/Vcg1aG+oi3obuwM0hBzPK4e825+LS4utwxOh8kb5G4QKBgGA63Mq9rSSYKZx1uicsW1eOo6QuWpalOibkGTW7+QJTf/kA2WpSGWQDjm66CVWF9AzV6ujvtyQKSpWhpMwif9D/via48dTg1VeVAXaF1/w7wOXM88eA2Jn7l/FvrwGeTwBN74/mXaqrXnTcJv57loWZTsC3yOYE0sfxh8Jmn1+I'
# orig_key_str = taobao_public_str
# s = orig_key_str.chars.each_slice(64).map {|e| e.join }.join "\n"
#
# private_key_tmpl = "-----BEGIN RSA PRIVATE KEY-----\n" + s + "\n-----END RSA PRIVATE KEY-----"
#
# public_key_tmpl = "-----BEGIN PUBLIC KEY-----\n" + s + "\n-----END PUBLIC KEY-----"
#
#
KEY_TEMPL ={
    public: "-----BEGIN PUBLIC KEY-----\n%s\n-----END PUBLIC KEY-----",
    private: "-----BEGIN RSA PRIVATE KEY-----\n%s\n-----END RSA PRIVATE KEY-----"
}

def build_rsa_key(content, type: 'public')
  s = content.chars.each_slice(64).map {|e| e.join }.join "\n"
  rsa_key_str = format(KEY_TEMPL[type.to_sym], s)
  OpenSSL::PKey::RSA.new rsa_key_str
end
