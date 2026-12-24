"""Brings assets/data/funds.json up to date from the Association of Mutual Funds in India.

The web app cannot ask that service itself, so run this before publishing it.
Usage: python tool/update_funds.py
Any doubt about the data leaves the file as it was and exits with an error.
"""
import calendar, collections, datetime as dt, gzip, json, os, sys, time, urllib.request

PATH = os.path.join(os.path.dirname(__file__), "..", "assets", "data", "funds.json")
HOST = "https://portal.amfiindia.com"


def get(path):
    for attempt in range(4):
        try:
            ask = urllib.request.Request(HOST + path, headers={"User-Agent": "Mozilla/5.0", "Accept-Encoding": "gzip"})
            with urllib.request.urlopen(ask, timeout=40) as reply:
                body = reply.read(8_000_000)
                if reply.headers.get("Content-Encoding") == "gzip":
                    body = gzip.decompress(body)
                return body.decode("utf-8", "replace")
        except OSError:
            if attempt == 3:
                raise
            time.sleep(5 * (attempt + 1))


def prices(text, known):
    """Prices of the funds in `known` and the commonest date, or None on a holiday."""
    column = None
    found, days = {}, collections.Counter()
    for line in text.splitlines():
        cells = [c.strip() for c in line.split(";")]
        if len(cells) < 6:
            continue
        if column is None:
            column = cells.index("Net Asset Value"), cells.index("Date")
            continue
        if not cells[0].isdigit() or int(cells[0]) not in known:
            continue
        try:
            price = float(cells[column[0]])
            day = dt.datetime.strptime(cells[column[1]], "%d-%b-%Y").date()
        except (ValueError, IndexError):
            continue
        old = known[int(cells[0])]
        if old / 4 < price < old * 4:
            found[int(cells[0])] = price, day
            days[day] += 1
    if len(found) < len(known) // 2:
        return None
    return days.most_common(1)[0][0], found


def month_end(year, month, known):
    last = dt.date(year, month, calendar.monthrange(year, month)[1])
    for back in range(6):
        day = last - dt.timedelta(days=back)
        if day.weekday() < 5:
            text = day.strftime("%d-%b-%Y")
            got = prices(get(f"/DownloadNAVHistoryReport_Po.aspx?frmdt={text}&todt={text}"), known)
            if got:
                return got
    sys.exit(f"No prices for the end of {year}-{month:02}")


with open(PATH, encoding="utf-8") as f:
    data = json.load(f)
known = {f["id"]: f["last"] for f in data["funds"]}
latest = prices(get("/spages/NAVAll.txt"), known)
if not latest:
    sys.exit("The price list is missing most funds")
day, now = latest
if day < max(dt.date.fromisoformat(f["on"]) for f in data["funds"]):
    sys.exit("The price list is older than the prices already here")

have = dt.date.fromisoformat(data["months"][-1])
year, month = have.year, have.month
ends = []
while True:
    year, month = (year + 1, 1) if month == 12 else (year, month + 1)
    if (year, month) >= (day.year, day.month):
        break
    ends.append(month_end(year, month, known))

funds = []
for f in data["funds"]:
    # A fund that closed or skipped a month end leaves the comparison.
    if f["id"] in now and all(f["id"] in got for _, got in ends):
        price, on = now[f["id"]]
        funds.append({**f, "nav": f["nav"] + [got[f["id"]][0] for _, got in ends], "last": price, "on": on.isoformat()})
if len(funds) < len(data["funds"]) * 0.8:
    sys.exit(f"Only {len(funds)} of {len(data['funds'])} funds have prices")
data = {"months": data["months"] + [d.isoformat() for d, _ in ends], "funds": funds}
with open(PATH, "w", encoding="utf-8", newline="\n") as f:
    json.dump(data, f, separators=(",", ":"), ensure_ascii=False)
print(f"{len(funds)} funds as of {day}, {len(ends)} month ends added")
