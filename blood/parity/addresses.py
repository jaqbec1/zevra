"""Prints synthetic addresses that exercise the capture rules. Same output on every run."""
import random

r = random.Random(20261228)
hosts = ["example.com", "EXAMPLE.com", "blog.example.org", "gmail.com", "x.gmail.com", "notgmail.com",
         "private.example.com", "a.private.example.com", "127.0.0.1", "8.8.8.8", "[::1]", "localhost",
         "auth.example.com", "my-bank.example.com", "bankier.pl", "example.com.", "ex_ample.com", "-a.com",
         "a-.com", "xn--bcher-kva.example", "example.c", "example.c0m", "e%78ample.com", "example.com:443",
         "example.com:", "u@example.com", "u:p@example.com", "@example.com", "b\u00fccher.example", "", "a..com"]
paths = ["", "/", "/article", "/a/b/", "/login", "/Login", "/%6cogin", "/%256cogin", "/account", "/accounting",
         "/web-mail", "/mail", "/mailing", "/pay/checkout", "/payments/1", "/a%20b", "/a%2Fb", "/caf%C3%A9",
         "/%ff", "/%ZZ", "/%", "/a;b=c", "/a:b", "/authors", "/oauth2", "/oauth", "//double", "/a.b-c", "/%0A",
         "/settings", "/a,b", "/~u/(x)", "/a'b", "/a+b", "/ban%6B", "/SIGNIN.html", "/a%2Eauth%2Eb",
         "/a[1]/b%2Fc", "/[%26]"]
keys = ["a", "b", "q", "utm_source", "UTM_x", "fbclid", "ref", "Ref", "refer", "gclid", "token", "x_token",
        "api_key", "api-key", "apikey", "apiXkey", "api__key", "zipcode", "sso", "c%20d", "%74oken", "%26", "k%3D",
        "", "a?b", "a?token", "%C3%A9", "z", "A", "author", "p[]", "%5B0%5D", "a+b", "session"]
values = [None, "", "1", "2", "a b".replace(" ", "%20"), "a+b", "%2B", "x=y", "%3D", "%26", "/p/q", "?", "%C4%85",
          "token", "login", "%25", "%2541", ";", ":", "@", "%22", "'", "~", "!*()", "%ff", "%7E"]
frags = [None, None, None, "", "top", "token=1", "a=b", "/route?code=1", "code", "%23"]
schemes = ["https", "https", "https", "https", "http", "HTTPS", "ftp", "file", "about", ""]


def query():
    if r.random() < .35: return ""
    items = []
    for _ in range(r.randint(0, 4)):
        k, v = r.choice(keys), r.choice(values)
        items.append(k if v is None else f"{k}={v}")
    return "?" + "&".join(items)


for host in hosts:
    for path in paths: print(f"https://{host}{path}")
for key in keys:
    for value in values: print(f"https://example.com/p?{key}" + ("" if value is None else f"={value}"))
for _ in range(20000):
    f = r.choice(frags)
    host = r.choice(hosts) if r.random() < .3 else "example.com"
    path = r.choice(paths) if r.random() < .5 else "/article"
    print(f"{r.choice(schemes)}://{host}{path}{query()}" + ("" if f is None else "#" + f))
