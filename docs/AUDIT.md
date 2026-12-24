# Technical and quality audit

OmniCalc 1.0.0, 25 December 2026. Test machine: Windows 11, i7-13700HX,
RTX 4050 laptop, 60 Hz.

**Verdict: the Windows app is ready to use. The Android app is built and its
package is verified, but it has not been run on a phone yet.** The installer and
the GitHub workflow are written but have not been run either.

| Check | Result |
|---|---|
| Static analysis | 0 issues |
| Automated tests | 269 of 269 pass |
| Web app | Calculation tests (189) pass as JavaScript; screens checked in a Chromium browser at iPhone size; **not tested on an iPhone** |
| Windows release app | Built, started, closed cleanly |
| Android APK | Built; signature and 16 KB alignment verified |
| Speech on Windows | Whisper tested on synthetic voices; **real voices not measured** |
| APK on a real phone | **Not tested**, including speech, compass and level |
| Inno Setup installer | **Not built here** (Inno Setup is not installed) |
| GitHub Actions workflow | **Not run** (YAML syntax checked only) |

## 1. Formulas and precision

Expected values come from a separate Python implementation at 50 digits
(`tool/benchmarks.py`), not from the app. XIRR is also checked against the
published spreadsheet example.

| Formula | Case | Expected and actual |
|---|---|---|
| EMI | 25,00,000 at 8.5%, 240 months | 21,695.58; interest 27,06,939.76 |
| EMI | 50,00,000 at 9%, 360 months | 40,231.13 |
| EMI, 0% interest | 5,00,000, 60 months | 8,333.33; interest 0 |
| EMI, one month | 1,00,000 at 12% | 1,01,000.00 |
| EMI, extreme | 10¹² at 36%, 360 months | 30,000,717,349.41 |
| Part-payment | 50,00,000 at 8.5%, 20 years; 5,00,000 paid with EMI 12 | 192 months; 16,03,690.90 saved |
| FD, quarterly compounding | 1,00,000 at 7%, 5 years | 1,41,477.82 |
| FD, monthly payout | 1,00,000 at 7% | 579.96 a month |
| RD, monthly / quarterly | 5,000 at 7%, 12 months | 62,324.38 / 62,310.66 |
| SIP | 1,000 at 12%, 10 years | 2,32,339.08 |
| SIP, 10% step-up | 10,000 at 12%, 10 years | 33,74,326.26 |
| SWP | 10,00,000 less 8,000 a month at 8%, 10 years | 7,56,071.95 left |
| SWP, runs out | 1,00,000 less 10,000 a month at 8% | Month 11 |
| Lumpsum, then 6% inflation | 1,00,000 at 12%, 10 years | 3,10,584.82; 1,73,428.94 today |
| XIRR | Spreadsheet documentation example | 37.33625335% (published 37.3362535%) |
| Gold, 24K | 2.783 g at $3,636.99 an ounce, 92.913407 INR, 15% duty | 34,771.44 |

Against the Indian bullion association's published rates, the gold estimate was
0.4% lower and silver 0.9% lower on 24 December 2026.

Also checked:

- **No drift:** 0.01 added 10,000 times is exactly 100. Every loan schedule tested
  closes at exactly 0.00, and its parts add up to the amount borrowed.
- **Units:** 39 exact conversions, and every unit pair converts there and back.
- **Dates:** 29 February birthdays, month ends, leap years and reversed dates.
- **Bad input:** every number field in every form calculator was given empty,
  negative, zero, huge, tiny and malformed values, with optional sections both on
  and off. Each gave a result or a message, never a crash.

**Found and fixed:** `cbrt(27)` returned 2.999… because one third is not an exact
decimal.

## 2. Interface and performance

Frame times from a profile build (`tool/perf_main.dart`). The budget is 16.7 ms.

| Action | Frames over budget | Build, median / 95th | Raster, median / 95th |
|---|---|---|---|
| Scroll the dashboard | 1 of 466 | 0.5 / 1.4 ms | 5.5 / 9.2 ms |
| Tilt cards | 0 of 311 | 1.2 / 1.9 ms | 8.2 / 11.7 ms |
| Open and close a loan | 3 of 370 | 0.3 / 1.9 ms | 5.7 / 8.6 ms |
| Drag a loan slider | 0 of 193 | 2.5 / 6.3 ms | 3.6 / 5.3 ms |

This is a fast PC. Expect a mid-range phone to be several times slower, so measure
there before promising 60 fps.

- **Layout:** all 34 calculators and all four tabs were opened at 320×568,
  390×844 with 160% text, and 1280×800. None overflowed.
- **Contrast:** all text is at least 4.5:1 on every surface in both themes.
- **Accessibility:** dashboard targets are labelled and at least 48 px. Buttons work
  with Tab, Enter and Space, the keypad accepts typing, copy and paste, and Reduce
  motion is respected. No one has tried it with TalkBack or Narrator.

**Found and fixed:** the dock overflowed on 320 px phones; the search box was 2 px
too short to tap comfortably; custom text styles dropped the system font; page
transitions missed 17 frames of 225; slider drags rebuilt the whole form (median
build 10.4 ms, now 2.5 ms).

### Speech

- The sentence reader passes over 100 tests, including lakh, crore, “five feet ten inches” and “pounds” as weight or money.
- **Whisper:** 29 sentences from three synthetic voices were tested
  clean, at 3% volume and with background noise. All 87 recordings gave the right
  request. Fifteen recordings of hiss, hum, knocks and beeps gave no answer. This
  was measured on a PC. Android runs the same code but was not measured.
- **Speed:** under a second on this PC. Phones take longer, probably a few seconds.
- **Not measured:** real voices and accents, which are harder than synthetic ones.
- **Fallback:** the speech recognition of Windows or the phone is used if Whisper
  cannot run. It is less accurate.
- The answer always names both units or currencies, so a mishearing is visible.

**Found and fixed:** Whisper invented sentences such as “1 kilo to square feet”
from plain noise.

## 3. Security, offline use and edge cases

- **Offline:** everything works without a connection. Currency falls back to the
  last download, then to rates built in on 24 December 2026, and always shows the
  date. Your own rates override both.
- **Network:** HTTPS requests to `open.er-api.com` for currency and
  `api.gold-api.com` for metals, when the app opens and rates are due, and to
  `portal.amfiindia.com` for fund prices from the fund screen. They can be
  turned off in Settings. They send no input or identifier; like any web request,
  they reveal the device's IP address. Replies are size-limited and
  checked, and a bad reply never replaces good rates.
- **Speech:** the microphone opens only after a tap on its button, and closes when
  you leave the app. Recognition is offline and no audio is saved. Android phones
  that cannot run Whisper use the phone's speech app, which may send audio to its
  maker, such as Google.
- **Web app:** speech goes to the browser's maker, which on an iPhone is Apple,
  unless the phone recognises it itself. Safari may clear a site's saved settings
  after seven days without a visit; adding the app to the Home Screen avoids that.
- **Input:** the keypad uses a fixed grammar with limits on length, nesting and
  number size. Nothing is ever executed as code.
- **Storage:** private app folder, written so that a crash keeps the last good
  copy. Damaged files are set aside and defaults used. History is limited to 200
  entries. Files are **not encrypted**, so anyone using your Windows account can
  read them. Android cloud backup is off.
- **Permissions:** Android asks for the microphone the first time you tap its
  button. Internet access is the only other permission. The compass and level need
  none.
- **Disclaimers:** shown with loans, deposits, funds, GST, currency and BMI, and
  included in copied or shared text for form calculators.

## 4. Assumptions, limits and room to grow

**Assumptions to know about**

- Bank rates are copies made on 25 December 2026 from the banks' own pages.
  Eight public-sector banks have deposit rates; only State Bank of India and Bank
  of Baroda have loan rates. Canara Bank, Bank of India, Bank of Maharashtra and
  Indian Overseas Bank could not be read.
- Bank of Baroda's loan rates are its current 8.65% benchmark plus the published
  spreads, because the effective rates printed on its page used the older 8.15%.
- Fund results are past results of 139 funds at least five years old. Closed funds
  are missing, which flatters the averages.
- Gold and silver are estimates: world price, exchange rate and 15% import duty.
  Enter your jeweller's rate for an exact value. If the duty changes, edit it on
  the screen until the app is updated.
- SIP uses one twelfth of the yearly return each month, invested at the start of
  the month. Some calculators use the slightly lower effective monthly rate.
- RD starts on monthly compounding, as you asked. Most Indian banks use quarterly;
  one tap switches it.
- FD part-years use fractional compounding. Some banks pay simple interest for the
  odd days, which differs slightly.
- Study-period interest on education loans is simple interest on the full amount
  from day one. Loans paid out in stages will cost less.
- Bigha, katha and similar units vary by district. The defaults are common values
  and can be edited under Edit units.
- Clothing and shoe tables are typical sizes, not a standard.
- GST presets are shortcuts. Check the current rate for your goods.

**Known limits**

- Speech covers unit and currency conversions, gold and silver, in English.
- The compass shows magnetic north. Phone sensors vary, so use a real spirit level
  for building work.
- English only. iPhones use the web app; there is no App Store version.
- One rate change and one one-time part-payment per loan, plus monthly and yearly
  extras.
- No tax rules, exit loads or expense ratios.
- The .exe is unsigned and the local APK uses a debug key. See
  [BUILD.md](BUILD.md).
- Windows has no share button; Copy does the job.

**Hooks for later requests**

| You might ask for | Where it plugs in |
|---|---|
| New calculator | `CalculatorModule` in `features/modules.dart` |
| Unusual input or chart | `CustomInput`, `CustomBlock` |
| New land unit or unit type | `catalog.dart`, or Edit units in the app |
| More spoken names, or another language | `spoken_words.dart` |
| New loan type | One `_loan(...)` call |
| Several rate changes or part-payments | `LoanPlan`, with `RowsInput` for the list |
| PPF, NPS, gratuity, income tax | `finance.dart` plus a module |
| Another rate provider, or gold prices | `FxFetcher` in `fx_repository.dart` |
| Sync or encrypted storage | Another `KeyValueStore` |

## Before you publish

1. Install the APK on a phone. Try the keypad, a loan, sharing, vibration,
   the microphone, the compass and the level.
2. Create your signing key, and choose a permanent `applicationId`.
3. Push to GitHub and confirm the first workflow run passes.
4. Run the installer that the workflow builds.
