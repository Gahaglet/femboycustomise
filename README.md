# femboycustomise

near-black, on-device iOS customisation for **iPhone 16 on iOS 26.3.1**.

femboycustomise is a GPLv3 fork of [Erosion](https://github.com/jailbreakdotparty/Erosion). It keeps Erosion's `worse_query` engine and adds a `.ca` importer, a `.tendies` builder, a photo editor with live particles, a PNG particle editor, a passcode-theme editor, a dialer theme library, and a device compatibility screen.

> ⚠️ **back up your iPhone first.** these tweaks write to `PosterBoard` and `Phone` containers. if something goes wrong you may need to reset the affected caches. use at your own risk.

---

## what works

| feature | status on iOS 26.3.1 |
| --- | --- |
| `.tendies` wallpapers | ✅ import, preview, select, apply |
| `.passthm` dialer themes | ✅ import, preview, apply, reset |
| CAPlayground `.ca` import | ✅ preserved CA layers, wrapped into `.tendies` |
| photo editor | ✅ photo + caption, optionally with live particles → valid `.tendies` |
| PNG particle editor | ✅ sprite + direction/speed/size/spread/count → animated CA layers |
| passcode editor | ✅ photo/circles → 12 keys × 4 languages × white + mask |
| accept screen | ✅ full-screen black/white ASCII overlay for long writes |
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

1. **tendies** tab → import a `.tendies` file, or build one in **studio**.
2. tap a pack to select it (silver heart).
3. hit **apply**. the black-and-white accept screen shows while descriptors are copied; tap **accept** when it finishes.
4. PosterBoard opens. kill it from the app switcher, then open it again.

more than 15 descriptors at once can make some disappear. the app warns you.

### dialers (`.passthm`)

1. **dialer** tab → import a `.passthm`, or open the **passcode editor** to make one.
2. tap the heart on a theme. the accept screen stays up until the key cache is written.
3. open the **Phone** app and change the keypad appearance until the custom keys show up.
4. do **not** force-kill Phone.

reset from the same tab if you want the stock keys back.

### passcode editor

- pick a photo, or leave it empty for the plain circle look.
- **single key** fills all twelve keys with one photo; **cut 3×4** slices the photo into twelve tiles.
- choose **circles** or **rounded** keys, and **full** / **digits** / **off** labels.
- zoom and offset the photo in single-key mode.
- **save + apply** writes `TelephonyUI-10` and updates the Phone cache in one go.

the output uses Phone's real cache names (for example `en-2-A B C--white.png`), plus the letterless `en-2---white.png` lookup that older TelephonyUI builds use. every key is written for `en`/`other`/`ru`/`uk` in white + mask, and a `_big` marker selects the @3x set. the mask artwork is the light-mode version.

### CA studio

- **import `.ca`**: export a project from [CAPlayground](https://caplayground.app), then import the `.ca` file. the original `Background.ca` / `Floating.ca` (or `Wallpaper.ca` for gyro) folders are copied into the matching `.tendies` template.
- **photo**: pick a photo, add a caption, choose a background, zoom/offset it, then build a flat `.tendies`. turn on **particles**, pick a transparent PNG, choose a direction, and tune speed, size, spread and count to keep it moving above the photo. the **layers** card sits in the same screen: **open photo in layers** flattens the current photo, carries the particle sprite and settings over, and opens the layered editor with the photo already on the canvas.
- **particles**: build a sprite-only moving wallpaper. choose **from top** / **down left** / **down right**, then tune the same controls. the preview and the exported `.tendies` share one planner, so they move the same way.
- **layers**: build a wallpaper from photos, gifs and rounded shapes. each layer can sit in `BACKGROUND`, `FLOATING` or `FOREGROUND`, and the state picker edits **lock**, **home** and **always-on** overrides separately (hide, opacity, offset, scale, rotation). the particles card stores a sprite in the project, shows a live preview on the canvas, and builds it into `FLOATING` together with the layers.

layered projects live in `Documents/LayerStudio` as `project.json` plus an `assets` folder. the builder writes one `main.caml` per view, copies only the assets that view uses, and emits `LKStateSetValue` entries for the states that have overrides. the template `index.xml` and `assetManifest.caml` are kept, and every archive is validated before it is zipped. gifs are capped at 24 frames and 780 x 1688 per frame to keep the archive small enough for PosterBoard. `project.json` keeps the photo/caption composition and any particle sprite reference, so a photo can start as a flat wallpaper and continue as a layered project without rebuilding it by hand.

every photo wallpaper - with or without particles - goes through the same layered project writer as the layers editor. the flattened photo is a full-canvas `CALayer` sublayer of `BACKGROUND` (never the root layer's `<contents>`), and each particle is a `CALayer` sublayer of `FLOATING` with `CAKeyframeAnimation` paths. all three views keep the template `index.xml` and asset manifest, the background script object is stripped, and only `main.caml` plus assets are replaced. the package keeps the template's `7400.*` CA folder names and nested asset id. on import, the descriptor id, the userInfo id and the top-level `Wallpaper.plist` id are rewritten together to one fresh value: those are the three identity fields PosterBoard compares, and changing only one or two of them makes it render an empty black wallpaper. old copies are aligned before apply.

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

- `.tendies` is a zipped PosterBoard descriptor. imported CAPlayground projects keep their matching `LayeredAnimation` / `ParameterizedCA` template; photo exports use the `LayeredAnimation` template with the photo in `Background` and particles in `Floating`.
- descriptor, userInfo and top-level Wallpaper.plist ids are rewritten together on import, same as Goldennugget. the nested asset id and the 7400.* CA folder names stay at the template values: they resolve through the animation file names, not through the pairing id, and rewriting only some of the three pairing ids makes PosterBoard render a black wallpaper.
- the flattened photo is normalised to a 390x844 point canvas at 3x, sRGB, opaque black base, so wide-gamut/HDR source PNGs cannot produce blank contents on device.
- `.passthm` is a zipped `TelephonyUI-10` image cache. the editor writes all four language slots and both white/mask appearances; applying keeps the dark (`white`) and light (`mask`) key sets separate instead of painting both with one image.
- the app group is read dynamically from the signature. the fallback string only exists to show a useful warning.

---

## licenses + credits

- **femboycustomise**: GPLv3. source is this repository.
- **Erosion** by lunginspector, Skadz, forcequit, 0xjohnny, rooootdev, neonmodder123 and contributors: GPLv3. [upstream](https://github.com/jailbreakdotparty/Erosion).
- **worse_query** by forcequitOS: see `Erosion/Resources/Licenses/worse_query_LICENSE.txt`.
- **PrivateKits**: see `Erosion/Resources/Licenses/PrivateKits_LICENSE.txt`.
- **CAPlayground** templates: CC BY-NC-SA 4.0. [CAPlayground](https://github.com/CAPlayground/CAPlayground).
- the bundled ASCII mascot was supplied by the project owner. no third-party avatar art is shipped in this fork.

the original Erosion app icon, preview image, and pfps were removed. femboycustomise ships only the ASCII mascot and generated monochrome assets.
