# Moge

Moge is a Mac menu bar app for emoji shortcodes and GIFs. It works in Messages and most other apps.

![The Moge list for :heart](docs/popup.png)

## Use

- Type `:` and two or more letters, for example `:ta`. A list opens near the text.
- Press Return or Tab to put in the selected emoji.
- Press the up and down arrow keys to change the selection.
- Press Escape to close the list.
- Type the full name and a second colon, for example `:tada:`, to put in the emoji immediately.

### GIFs

- Type `/gif` and some words, for example `/gif facepalm`. A grid of GIFs opens.
- Press the arrow keys to select a GIF, then press Return to put it in.

Moge sends the words after `/gif` to Klipy. It does not send other text.
Moge is an independent app. Klipy did not make it and does not endorse it.

Moge is off in Slack, Discord, terminals and code editors. Use the menu to change this for the app in front.

## Install

You must have macOS 14 or later.

1. [Download Moge.zip](../../releases/latest/download/Moge.zip), open it, and move Moge to Applications.
2. Open Moge. macOS blocks it the first time, because Apple did not notarize it.
3. Open System Settings, then Privacy & Security. Scroll down and select Open Anyway.
4. In Privacy & Security, select Accessibility and turn on Moge.

Moge must have the Accessibility permission, because it reads the keys that you type. It does not store them.
It keeps a count of the emoji that you pick, to put them higher in the list.

You can try the emoji list in a browser on [the Moge page](https://stimul8d.github.io/moge/).

## Build

You must have Xcode. Run `./scripts/build.sh --install`. This command copies Moge to `~/Applications` and opens it.

To keep the permission after a rebuild, set `MOGE_SIGN_IDENTITY` to the name of your signing certificate.

The download contains a Klipy key, but this repo does not. For GIFs in your own build, do one of these:

- Set `MOGE_KLIPY_KEY` to your [Klipy](https://partner.klipy.com) key before you run the build script.
- Select "Add Klipy Key" in the Moge menu and paste the key. Moge keeps it in your keychain.

Run `swift test` to test the search and the shortcode rules.

## Known limits

- Some apps do not give the position of the text cursor. In these apps, the list opens low in the middle of the window.
- Moge uses the clipboard to paste a GIF. It puts your old clipboard back after 1.5 seconds.

## Emoji data

The names come from [emoji-data](https://github.com/iamcal/emoji-data) (MIT). To update them, run `scripts/make_emoji.py` with its `emoji.json` file.

## License

Moge has the MIT license.
