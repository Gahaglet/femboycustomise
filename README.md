# femboycustomise

pink, on-device iOS customisation for **iPhone 16 on iOS 26.3.1**.

femboycustomise is a GPLv3 fork of [Erosion](https://github.com/jailbreakdotparty/Erosion). It keeps Erosion's `worse_query` engine and adds a `.ca` importer, a `.tendies` builder, a static wallpaper editor, a dialer theme library, a bundled femboy starter pack, and a device compatibility screen.

> ⚠️ **back up your iPhone first.** these tweaks write to `PosterBoard` and `Phone` containers. if something goes wrong you may need to reset the affected caches. use at your own risk.

---

## what works

| feature | status on iOS 26.3.1 |
| --- | --- |
| `.tendies` wallpapers | ✅ import, preview, select, apply |
| `.passthm` dialer themes | ✅ import, preview, apply, reset |
| CAPlayground `.ca` import | ✅ preserved CA layers, wrapped into `.tendies` |
| static editor | ✅ photo → PNG → valid `.tendies` |
| bundled femboy pack | ✅ 2 wallpapers + 1 dialer |
| device compatibility picker | ✅ iPhone 11 → 17e, plus iPhone 18 notes |
| MobileGestalt tweaks | ❌ not supported on iOS 26 |

supported systems: **iOS 26.0–26.6.2** and **iOS 27.0–27.2.1** (Erosion's `worse_query` limits). iOS 27.3 beta 2 and newer are patched.

---

## install (SideStore / Impactor)

you only need a computer for the first sideload. after that, SideStore refreshes the app over Wi-Fi.

1. download `femboycustomise-unsigned.ipa` from the [latest release](https://github.com/Gahaglet/femboycustomise/releases/latest) or the [Actions](../../actions) tab.
2. install it with **SideStore** or **Sideloadly** using your own Apple ID.
3. trust the developer profile if iOS asks.
4. open the app once. it will fetch the `PosterBoard` and `Phone` container hashes.

**important:** the app needs its App Group entitlement (`group.com.gahaglet.femboycustomise`). if you see the “app group is missing” warning, re-sign with SideStore/Impactor using your own Apple ID and do not change the bundle identifier. LiveContainer, enterprise certs, and modified bundle IDs break this.

### русская памятка

1. возьми готовый IPA из [релиза](https://github.com/Gahaglet/femboycustomise/releases/latest) или собери в GitHub Actions.
2. установи через SideStore/Impactor со своим Apple ID.
3. открой приложение, дождись, пока оно найдёт контейнеры PosterBoard и Phone.
4. если появилось предупреждение про App Group — переподпиши приложение SideStore, не меняя bundle id.

---

## use

### wallpapers (`.tendies`)

1. **tendies** tab → import a `.tendies` file, or add a starter pack from the home screen.
2. tap a pack to select it (pink heart).
3. hit **apply**.
4. PosterBoard opens. kill it from the app switcher, then open it again.

more than 5 wallpapers at once can make some disappear. the app warns you.

### dialers (`.passthm`)

1. **dialer** tab → import a `.passthm`, or install the starter dialer.
2. tap the heart on a theme.
3. open the **Phone** app and change the keypad appearance until the custom keys show up.
4. do **not** force-kill Phone.

reset from the same tab if you want the stock keys back.

### CA studio

- **import `.ca`**: export a project from [CAPlayground](https://caplayground.app), then import the `.ca` file. the original `Background.ca` / `Floating.ca` (or `Wallpaper.ca` for gyro) folders are copied into the matching `.tendies` template.
- **editor**: pick a photo, add a caption, choose a background, zoom/offset it, then build a flat `.tendies`.

the editor flattens the design into one PNG. animations, emitters, and liquid glass from CAPlayground are preserved only when you add the original `.ca` project to the library.

---

## build

the repo includes a GitHub Actions workflow. every push to `main` builds an unsigned IPA on a `macos-26` runner with Xcode 26 and `ldid`.

local build (macOS only):

```bash
brew install ldid
chmod +x ipabuild.sh
./ipabuild.sh
```

output: `Erosion.ipa` (signed with `Erosion/Erosion.entitlements`).

---

## package format notes

- `.tendies` is a zipped PosterBoard descriptor. this app uses CAPlayground's `tendies.zip` template (`LayeredAnimation`) and `gyro-tendies.zip` (`ParameterizedCA`).
- descriptor IDs are re-randomised on import, same as Erosion.
- `.passthm` is a zipped `TelephonyUI-10` image cache. only the currently selected light/dark appearance is written when applying.
- the app group is read dynamically from the signature. the fallback string only exists to show a useful warning.

---

## licenses + credits

- **femboycustomise**: GPLv3. source is this repository.
- **Erosion** by lunginspector, Skadz, forcequit, 0xjohnny, rooootdev, neonmodder123 and contributors: GPLv3. [upstream](https://github.com/jailbreakdotparty/Erosion).
- **worse_query** by forcequitOS: see `Erosion/Resources/Licenses/worse_query_LICENSE.txt`.
- **PrivateKits**: see `Erosion/Resources/Licenses/PrivateKits_LICENSE.txt`.
- **CAPlayground** templates: CC BY-NC-SA 4.0. [CAPlayground](https://github.com/CAPlayground/CAPlayground).
- the bundled ASCII mascot was supplied by the project owner. no third-party avatar art is shipped in this fork.

the original Erosion app icon, preview image, and pfps were removed. femboycustomise ships only the ASCII mascot and generated pink assets.
