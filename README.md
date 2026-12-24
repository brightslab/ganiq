# OmniCalc

An offline-first, all-in-one calculator for Windows and Android, built from one
Flutter codebase: 34 calculators, a 3D slab interface, exact decimal maths, and
no third-party runtime plugins.

![Dashboard](docs/screenshots/desktop-home-light.png)

| Area | What is included |
|---|---|
| Everyday | Calculator with memory, scientific, gold and silver, percentage, discount, GST/VAT, tip and split, unit price, age, dates, BMI |
| Converters | Currency, area and land, length, volume, weight, speed and pace, data size, temperature, clothes and shoes |
| Investments | FD, RD, SIP with step-up, lumpsum, SWP, CAGR, XIRR |
| Loans | Home, car, personal and education EMI, with schedules, part-payments and rate changes |

**Speak a conversion:** tap the microphone on Home and say “5 kilometres to
miles” or “100 dollars in rupees”. Typing the same words works too. On
Windows this runs offline with Whisper, a speech recognition model.

## Run it

```powershell
flutter pub get
flutter run -d windows
```

## Documentation

- [Architecture and design tokens](docs/ARCHITECTURE.md)
- [How to add a calculator, unit or input](docs/ADDING_A_CALCULATOR.md)
- [Building the .exe and .apk, signing, and CI](docs/BUILD.md)
- [Technical and quality audit](docs/AUDIT.md)

Results are estimates for information, not financial, tax or medical advice.
