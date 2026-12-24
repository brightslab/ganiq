"""Reports which bank pages no longer show the dates used in lib/data/bank_rates.dart.

Run: python tool/check_bank_rates.py     Exit code 1 means some rates need a look.
"""
import gzip, html, re, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

SBI = "https://sbi.bank.in/web/interest-rates/"
SBI_LOANS = SBI + "interest-rates/loan-schemes-interest-rates/"
BOB = "https://bankofbaroda.bank.in/interest-rate-and-service-charges/"
PAGES = [
    ("SBI deposits", SBI + "deposit-rates/retail-domestic-term-deposits", "15.12.2026"),
    ("SBI home loan", SBI_LOANS + "home-loans-interest-rates-current", "15.10.2026"),
    ("SBI car loan", SBI_LOANS + "auto-loans", "From 8.65% to 9.60%"),
    ("SBI personal loan", SBI_LOANS + "personal-loans-schemes", "15.12.2025"),
    ("SBI education loan", SBI_LOANS + "education-loan-scheme", "15.12.2026"),
    ("PNB deposits", "https://pnb.bank.in/Interest-Rates-Deposit.html", "18.12.2026"),
    ("Bank of Baroda deposits", BOB + "deposits-interest-rates/fixed-deposits-callable-and-non-callable-upto-ten-crores", "14-12-2026"),
    ("Bank of Baroda loans", BOB + "retail-loans-interest-rates", "05.12.2026"),
    ("Union Bank deposits", "https://www.unionbankofindia.bank.in/en/details/rate-of-interest", "21th December 2026"),
    ("Central Bank deposits", "https://centralbank.bank.in/en/interest-rates-on-deposit", "21.12.2026"),
    ("Indian Bank deposits", "https://indianbank.bank.in/departments/deposit-rates/", "16.12.2026"),
    ("Punjab & Sind deposits", "https://punjabandsind.bank.in/content/interestdom", "17/12/2026"),
    ("UCO Bank deposits", "https://www.uco.bank.in/en/web/guest/interest-rates-on-deposit-schemes", "07.12.2026"),
]


def check(page):
    name, url, shown = page
    try:
        ask = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept-Encoding": "gzip"})
        with urllib.request.urlopen(ask, timeout=20) as reply:
            body = reply.read(5_000_000)
            if reply.headers.get("Content-Encoding") == "gzip":
                body = gzip.decompress(body)
    except Exception as error:
        return name, "could not open: " + type(error).__name__, url
    text = html.unescape(re.sub(r"<[^>]+>", " ", body.decode("utf-8", "replace")))
    if len(text) < 1000:
        return name, "could not read: blank reply", url
    squash = lambda s: re.sub(r"\s+", "", s)
    return name, "same" if squash(shown) in squash(text) else "CHANGED", url


with ThreadPoolExecutor(6) as pool:
    results = list(pool.map(check, PAGES))
for name, state, url in results:
    print(f"{state:<30}{name:<26}{url if state != 'same' else ''}")
sys.exit(any(state != "same" for _, state, _ in results))
