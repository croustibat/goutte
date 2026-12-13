<p align="center"><img src="docs/icone.png" width="128" alt=""></p>
<p align="center"><b>English</b> · <a href="README.fr.md">Français</a></p>

# Goutte

**A glass search bar for macOS whose buttons split off like water drops.**
It launches your apps, keeps your clipboard history, does quick maths and creates passwords, without touching the mouse.

**[Download for Mac](https://github.com/croustibat/goutte/releases/latest/download/Goutte.dmg)**
(macOS 27, Apple silicon, free) · [Website](https://goutte-mac.vercel.app/en/) · [Install](#install) · [Keyboard](#keyboard) · [Privacy](#privacy)

The app speaks French for now. *Goutte* means “drop”.

![The bar opens, two round buttons split off, then a typed calculation shows its result](docs/barre.gif)

## Why

Spotlight in macOS 26 was a small marvel: a glass bar whose buttons split off like water drops, and that
did everything from the keyboard. macOS 27 replaced it with a bar that works nothing like it. I missed it
every day.

So I rebuilt it: Goutte brings back the bar I loved, and keeps only what I actually use.

## What it does

- **Apps**: type a few letters or initials, Return launches the app. Your most-used apps come first.
- **Clipboard**: copied text, images and files, with a full preview. Typing searches the history,
  Return pastes into the app you were in.
- **Maths**: `12x8`, `(3,5+2)/4`, `2^10`, `100+20%`. The result shows up as you type, Return pastes it.
- **Passwords**: `mdp` (short for *mot de passe*) creates one, Return pastes it. The length (8 to 64) and
  special characters are set right below, and Goutte remembers your choice. `mdp 32` works too, and so does `pw`.

![The clipboard history: the list of copies on the left, the selected copy in full on the right](docs/presse-papier.png)

## Install

You need an Apple silicon Mac running **macOS 27**.

1. Download **[Goutte.dmg](https://github.com/croustibat/goutte/releases/latest/download/Goutte.dmg)**,
   open it and drag Goutte to Applications.
2. Launch it: a drop appears in the menu bar. The app is signed and notarized by Apple.

Goutte adds itself to the apps opened at login (System Settings > General > Login Items & Extensions to
remove it). It checks for a new version once a day and offers to install it.

To set up once:

1. **Shortcuts**: on first launch, Goutte shows its own and warns you if macOS already uses them.
   Pick a row and type another combination, or free that one in System Settings > Keyboard >
   Keyboard Shortcuts (“Input Sources” or “Spotlight”).
2. **Clipboard**: if macOS blocks reading it, Goutte says so and Return opens the right setting.
3. **Accessibility**: macOS asks for it on the first paste. Without it, the copy waits in the clipboard
   and you paste it with ⌘V.

### Build it yourself

You need Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
git clone https://github.com/croustibat/goutte && cd goutte
./script/build_and_run.sh
```

The script builds, runs the tests, installs Goutte in `/Applications` and opens it. Without an
“Apple Development” certificate in your keychain, macOS asks for permissions again after every build.

## Keyboard

| Key | Action |
|---|---|
| ⌃ Space | opens or closes the bar (configurable) |
| ⌃⇧ Space | opens the clipboard directly (configurable) |
| ⌘, | changes both shortcuts, with the bar open |
| Tab or → | moves from one round button to the next (⇧ Tab or ← to go back) |
| ⌘1, ⌘4 | all apps, clipboard |
| ↑ ↓ | moves through the list |
| ← →, Tab | on a password: changes the length, removes or adds special characters |
| Return | launches the app, pastes the copy, the result or the password |
| fn ↑, fn ↓ | scrolls a long text in the preview |
| ⌘⌫ | deletes the selected copy |
| Esc | goes back to the bar, then closes it |

## Privacy

The history stays on your Mac, in `~/Library/Application Support/Goutte`, excluded from Time Machine.
Goutte makes a single connection: once a day, it asks GitHub whether a new version is out. To turn it
off: `defaults write fr.ultraviolettes.goutte SUEnableAutomaticChecks -bool NO`.

- It keeps at most 1,000 copies, 30 days and 500 MB.
- Copies that password managers mark as confidential are ignored.
- Passwords created by Goutte never enter it and are not sent to your other devices.
  They stay in the clipboard until the next copy: save them in your password manager.
- It is **not encrypted**: a password copied from an app that doesn't flag it is stored in plain text.
  ⌘⌫ deletes it.
- A copied file is kept as a link: if it is moved or deleted, it can no longer be pasted.

## Uninstall

Quit Goutte from the menu bar, then delete `/Applications/Goutte.app` and
`~/Library/Application Support/Goutte`.

## License

[MIT](LICENSE)
