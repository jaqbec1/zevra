# Zevra in Blood

An experimental port of the macOS app in `../macos` (0.4.0, commit `2436671`) to
[Blood](https://github.com/anomalyco/blood) 0.0.26, a pre-alpha language. It does not replace the Swift app.

## Run

Install the Blood 0.0.26 toolchain, then run these commands in this folder:

```sh
blood build zevra.main -o /tmp/zevra-blood
/tmp/zevra-blood --demo   # fictional visits in memory, no capture
/tmp/zevra-blood          # normal mode, capture is off until you turn it on
blood test
parity/compare.sh         # address rules against the Swift code
parity/engines.sh         # browser detection against the Swift code, on installed apps
```

Normal mode keeps its data in `~/Library/Application Support/com.jamatyka.ZevraBlood`.
`ZEVRA_BLOOD_HOME` selects another folder. The port never opens the Swift app's data.

There is no app bundle. macOS therefore ties Accessibility access to the app that started the
program, such as the terminal.

## Scope

| Ported | Not ported |
| --- | --- |
| Address rules and site rules | iCloud sync |
| Browser and private window detection | AI suggestions (Jev, OpenAI) |
| Reading the active page through Accessibility | Imports and personal profile |
| Idle, sleep, session and app switch handling | Menu bar item and launch at login |
| Active time, SQLite storage, settings | Light appearance and translucency |
| Browsing history, Capture & privacy, General | App bundle, signing and updates |

## Design

The window follows `design/motion.html`, an interactive mock with sample data. `ink.blood` holds the
colors and shapes, `view.blood` the layout. Motion uses the toolkit's own springs and stops when
"Reduce motion" is on in System Settings.

Blood apps share a black and red look. This one is the green of a healing bruise, a trace that fades:

- Olive marks the app itself and time. Lime marks links, search matches and a visit that is happening now.
- A bar changes with the age of its visit, from lime through olive and mustard to brown after 30 days. The
  date stays next to it, so color is never the only sign. Ages are read again whenever the list is.
- Red means only that recording is happening now. Pale tape covers what is never recorded.

Different from the mock:

- No library and suggestions tabs, because those features are not ported.
- Row actions are always visible, so they can be found without a pointer.
- Tabs fade in without sliding, and pointing at the wordmark does nothing.

"never record" excludes the site at once, without `www.`. Its visits stay listed for 0.65 s while they are
struck out, then leave the list. Nothing is deleted, and undo is offered for 6 s.

"today" sums the full time of visits last seen on the current day, under the current rules. A visit
that started before midnight counts in full.

## Differences from the Swift app

- Closing the window quits the app.
- Site rules are added and removed one by one and apply immediately. Swift edits them as text and saves on demand.
- A host name with percent escapes (`e%78ample.com`) is refused. Swift decodes it.
- If the database cannot be opened, the program prints an error and exits. Swift opens a window that explains it.

## Evidence

Checked on 29 December 2026, macOS 27:

- `blood test`: 29 of 29 pass, on synthetic data. The tests cover the rules, active time, storage,
  a fake Mac driving the whole capture loop, clicks in the window, "never record" with undo, and
  scrolling a long list.
- In the real window, on sample and synthetic data: entrance, search with `/` and Escape, "never record" and
  undo, tabs, an invalid rule, 100 listed visits, and the smallest and a very large window size. At rest it used
  0.1% of one CPU core.
- Recording from Google Chrome with a temporary profile, only `example.com` allowed, separate data folder:
  - Nothing was saved before "resume" was pressed, on `example.org`, or in an incognito window.
  - An allowed page in front for 9 s was saved as 8 s, because time is counted between samples 2 s apart.
    `utm_source` and the fragment were removed from its address.
  - With Zevra in front no time was added, and returning to Chrome started a new visit.
  - One visit was split in two when another program came to the front for a moment. Swift also ends a visit then.
- The green palette was looked at in the real window on sample data only: bars of every age, the strike,
  a rule, and the light in a scratch build that pretends to record. The recording above used the red palette.
- The "copied" mark was seen only in a scratch build that pretends to record.
- `parity/compare.sh`: 16,688 synthetic addresses, 2,140 accepted by Swift, no unexplained difference.
  The port refuses 54 of them because of the host name difference above.
- `parity/engines.sh`: 147 installed apps, 7 of them browsers, same result for each.
- Normal mode with only `example.com` allowed: the app read the active page of a running browser,
  reported "Page excluded by your rules" and stored nothing.
- Damaged settings and a damaged database were left unchanged.

Not checked: recording and private windows in browsers other than Chrome, real sleep and session
notifications, opening and copying links, Reduce motion switched on in macOS, and long runs.
