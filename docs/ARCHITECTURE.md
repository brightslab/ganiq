# Architecture

**Stack:** Flutter 3.50.4 / Dart 3.14. Flutter compiles to native code on both
targets and draws its own pixels, so the 3D interface is identical on Windows
and Android. Tauri was the alternative; its Android support still runs the UI in
a system WebView whose version varies by phone.

**Dependencies:** `material_ui` only, Flutter's own widget package. Storage,
sharing, HTTP, decimals and charts are in this repository. That removes plugin
upgrades and Windows Developer Mode from the build, at the cost of owning about
600 lines of decimal maths, which the tests cover heavily.

## Layers

```
lib/
  main.dart                    Opens storage, builds services, starts the app
  app/
    services.dart              AppServices container and AppScope (dependency access)
    navigation.dart            openModule() and the spring page transition
    omni_app.dart              Themes and the navigation shell
  core/                        No storage, no screens
    math_engine/
      dec.dart                 Exact decimal type, 40 significant digits
      dec_math.dart            Roots, logs, powers, trigonometry
      expression.dart          Keypad expression parser
      finance.dart             EMI, FD, RD, SIP, SWP, CAGR, XIRR
      everyday.dart            Tax, tips, dates, BMI
    converters/
      unit.dart                Unit, UnitDimension, UnitRegistry, overrides
      catalog.dart             Built-in units and their exact factors
      spoken_words.dart        Everyday names for units and currencies
      spoken_conversion.dart   Reads "two and a half lakh rupees to dollars"
      speech_grammar.dart      The sentences Windows listens for
    registry/
      calculator_module.dart   What a calculator is
      calculator_registry.dart Central catalogue and search
      input_spec.dart          Input kinds, validation, typed access
      calc_result.dart         Result values, charts and tables
    format/number_formatter.dart
  data/
    storage/                   KeyValueStore: atomic JSON files
    platform/                  Data folder, share sheet and speech input
    net/                       One small HTTPS download helper
    repositories/              Settings, history, favourites, units, FX, metals
  design/
    tokens.dart                Colour, depth, spacing and motion tokens
    widgets/                   Slab, TactileButton, Tilt, ExtrudedIcon, charts…
  features/
    modules.dart               The list of registered calculators
    shared/                    The form screen, input renderer, result renderer
    dashboard/ standard/ everyday/ converters/ investments/ loans/
    history/ settings/
```

`core/math_engine` and `core/converters` import nothing from Flutter and never
read the clock or disk, so every formula is a pure function.

## How a calculation flows

1. `FormScreen` reads a module's `inputs` and draws an editor for each.
2. Every edit makes a new immutable `InputValues`.
3. `CalculatorModule.run` validates, calls `compute`, and turns any
   `CalcException` into a message on screen.
4. `ResultHeadline` and `ResultDetails` draw the returned `CalcResult`.

Validation, history, favourites, copy, share, search and keyboard support come
from the shared code, so a module contains only its schema and formula.

## How speech works

1. The microphone button calls `NativeBridge.listen`, which returns text.
2. That text goes into the Home search box, so it can be corrected by typing.
3. `SpokenConversionParser` reads it, and `ConversionCard` shows the answer.

Both apps run [Whisper](https://github.com/ggml-org/whisper.cpp) offline, with
shared code in `native/speech/`:

- `speech_gate.cpp` finds the sentence in the live sound.
- `whisper_api.cpp` reads it twice, with and without a hint of likely words. If
  the plain reading is only a scrap, nobody spoke. Without this check, Whisper
  turns noise into a confident sentence taken from the hint. The second reading
  reuses the first one's sound analysis, and runs in full only if they disagree.

Each platform records and loads the library itself:

- Windows: `windows/runner/whisper_listener.cpp`.
- Android: `Whisper.kt` and `native/android/speech_jni.cpp`. The library exists in
  four versions, and the fastest one the processor supports is loaded.

An Android phone with a 32-bit processor or under about 3 GB of memory, or a
build without the model, opens the phone's own speech app instead.

A PC without AVX2, or a build without the model, uses the recogniser that comes
with Windows, limited to the sentences in `speech_grammar.dart`.

## In a browser

The web app is the same code. Only `lib/data/platform/platform_web.dart`,
`lib/data/net/http_text_web.dart` and `web/bridge.js` are its own:

- Settings and history are in the site's own storage, on that device.
- Speech uses the browser's recogniser, which on an iPhone is Apple's.
- iPhones ask before a site may use the compass and tilt sensors.
- `sw.js` keeps the whole app on the device. A new version downloads in the
  background and is used the next time the app opens.
- Fonts and the drawing engine come from the site itself.

## Phone sensors

`MotionSensors.kt` streams readings to `NativeBridge.motion` while the compass or
level is open. `core/math_engine/motion.dart` turns them into headings and slopes.
`buildRegistry` adds both tools on Android only.

## How rates stay current

`AppServices.updateRates` runs when the app opens or returns to the front. It
asks a service only when its rates are due (currency daily, metals after six
hours), and at most every 30 minutes if one cannot be reached. A failed or
implausible reply never replaces the saved rates.

| Value | Source | Updated |
|---|---|---|
| Currency | open.er-api.com | Daily, when the app opens |
| Gold, silver | gold-api.com | Every 6 hours, when the app opens |
| Fund prices | Association of Mutual Funds in India | When the fund screen opens and prices are over 40 hours old. Web app: when it is published |
| Bank rates | The banks' websites, `lib/data/bank_rates.dart` | With each app release |

Fund history up to the build date is in `assets/data/funds.json`. Later month
ends are downloaded once each and kept with the saved prices.

Banks offer no rate service. Before a release, run
`python tool/check_bank_rates.py`; it lists every bank page whose date no longer
matches. Correct the figures by hand, then change `bankRatesChecked`.

## Precision rules

- Money and factors are `Dec`, never `double`. `double` appears only to draw
  charts and position sliders, and slider values are rebuilt from a step index.
- Ledgers round each posting to two places, half up. The last instalment absorbs
  the residue, so a loan always closes at exactly 0.00.
- Intermediate values keep 40 significant digits.

## Design tokens

Defined in `lib/design/tokens.dart`. The idea is candy-coloured slabs lit from
the top left: every raised surface shows a darker side wall and sinks when
pressed; inputs sit in recessed wells.

| Token | Values |
|---|---|
| Category paint (top, bottom, side) | Everyday tangerine `FFB066 FF7A33 B9430A`; Converters aqua `6CF0DA 14C2AA 05796A`; Investments lime `DDF56B A2DB2C 5E8A06`; Loans azure `9CC7FF 5B93FF 2553BE` |
| Action paint | Rose `FF9DC6 FF5C9B B01C58`; Sun `FFE27A FFBE1A B07A00` |
| Grounds | Vibrant light `D9EFFA`; Neon dark `07141A`, each with two soft colour lights |
| Depth | chip 4, key 6, card 10 px |
| Radius | field 14, key 18, card 24, panel 28 px |
| Space | 4, 8, 12, 16, 24, 36 px |
| Motion | press 70 ms, release 260 ms, settle 550 ms, spring (mass 1, stiffness 260, damping 18), tilt up to 9° |
| Type | The platform's own face with tabular numerals; 42, 30, 21, 17, 16, 15, 13.5 px |

Coloured faces always carry dark ink, not white. A test enforces 4.5:1 contrast
for every text and surface pair in both themes.
