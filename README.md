# Lahza

A macOS menu bar app that puts Claude or ChatGPT one click away from anything on your screen.
Select text, or drag over an area of the screen, and a small bar of actions appears next
to it: explain it, translate it, rewrite it, reply to it, or ask your own question.

Lahza is native Swift (SwiftUI and AppKit) with no dependencies. It talks straight to the
Anthropic or OpenAI API with your own key; nothing passes through another server.

## How it works

| You do this | Lahza does this |
| --- | --- |
| Select text with the mouse | Shows the action bar next to the selection. Hover an action to see its name. |
| Press `⌥⇧Space` | Shows the bar for the selected text. |
| Press `⌥⇧S` | Lets you drag over a screen area, then shows the bar for the screenshot. |

After a shortcut, press `1`–`5` to pick an action or `Esc` to close the bar. In a result
card, `Return` runs the main button (Replace or Copy) and `Esc` closes the card.

Reply asks what you want to say first. Type it roughly, in any language, and Lahza turns
it into a polished reply in the language of the original message.

## Requirements

- macOS 14 or later
- Xcode 16 or later (to build)
- An [Anthropic API key](https://console.anthropic.com/settings/keys) or an
  [OpenAI API key](https://platform.openai.com/api-keys)

## Install

Download `Lahza-<version>.dmg` from the
[latest release](https://github.com/mohamedtayee/lahza/releases/latest), open it, and
drag Lahza to Applications. It runs on Apple silicon and Intel Macs.

Lahza isn't notarized by Apple yet, so macOS blocks it the first time you open it. Open
System Settings, go to Privacy & Security, scroll down to the message about Lahza, and
click Open Anyway. You only do this once.

## Build and run

```bash
make run
```

This builds `build/Lahza.app` and launches it. On first launch, Settings opens so you
can paste your API key and grant two permissions:

- **Accessibility**, to read the text you select and paste results back.
- **Screen Recording**, to capture the area you drag over.

Other targets: `make test`, `make release`, `make dmg` (a universal build packed into a
disk image), `make clean`.

### A note on signing

macOS ties both permissions to the app's code signature. With ad hoc signing the
signature changes on every build, so you would have to grant the permissions again after
each rebuild. To avoid that, create a local signing certificate once:

```bash
Scripts/create-dev-certificate.sh
```

It adds a self-signed certificate named "Lahza Dev" to your login keychain, and
`Scripts/bundle.sh` signs with it from then on. The first build asks to use the key;
choose Always Allow. Set `CODESIGN_IDENTITY` to sign with a different identity.

## Project layout

```
Sources/LahzaCore   Platform-independent logic, covered by tests:
                    actions, prompts, the streaming API client, bar placement.
Sources/Lahza
  App/              Entry point and the coordinator that wires everything together.
  System/           Hot keys, selection reading, screen capture, keychain, permissions.
  UI/               The action bar and the result card.
  Settings/         Preferences and the Settings window.
Tests/              Unit tests for LahzaCore.
```

## Development

Debug builds can show a piece of UI with sample content, so you can work on it without
granting permissions:

```bash
LAHZA_DEMO=bar .build/debug/Lahza         # the action bar
LAHZA_DEMO=bar-hover .build/debug/Lahza   # the action bar with an action highlighted
LAHZA_DEMO=rewrite .build/debug/Lahza     # a result card, for any action name
```

Add `LAHZA_APPEARANCE=light` or `LAHZA_APPEARANCE=dark` to force an appearance.

## Privacy

Your API key is stored in the macOS keychain. Selected text and screenshots are sent
only to the provider you chose (Anthropic or OpenAI), and only when you pick an action. Lahza never reads the
clipboard on its own; it borrows it briefly when an app doesn't expose its selection
or when you choose Replace, then restores what was there.

## License

[MIT](LICENSE)
