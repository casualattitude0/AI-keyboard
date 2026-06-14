# AIKeyboard

An iOS app and custom keyboard extension that generates short, natural chat replies with Google Gemini. Open a conversation in any app, switch to the Smart Keyboard, paste the message you received, pick a reply direction (e.g. decline, agree, ask for time/place), and the AI-written reply is inserted directly at the cursor.

The shipped UI is in Traditional Chinese, and replies default to Traditional Chinese when the language of the incoming message can't be determined.

## Features

- **In-keyboard AI replies** — generate and insert a reply without leaving the app you're typing in.
- **Reply-direction presets** — tappable chips (decline, agree, ask for time/place, casual tone, etc.), fully editable and reorderable.
- **Personality controls** — tone (formal / friendly / concise), reply length (short / medium / long), and form of address (informal / formal / none).
- **Custom system instruction** — supply your own system prompt to override the built-in style composition.
- **Container app with chat simulator** — try out settings in a chat-style preview. Falls back to an offline mock when no API key is set.
- **Shared settings via App Group** — the app and keyboard read/write the same configuration, so changes apply immediately.

## Architecture

Three targets share a small amount of code:

| Target | Path | Role |
| --- | --- | --- |
| `AIKeyboard` | [AIKeyboard/](AIKeyboard/) | Container app: chat simulator + settings UI |
| `SmartKeyboard` | [SmartKeyboard/](SmartKeyboard/) | Keyboard extension (`UIInputViewController` hosting SwiftUI) |
| `AIKeyboardTests` | [AIKeyboardTests/](AIKeyboardTests/) | Unit tests for the client and shared settings |

Shared code lives in [Shared/](Shared/) and is compiled into both the app and the extension:

- [`GeminiClient.swift`](Shared/GeminiClient.swift) — builds requests to the Gemini `generateContent` endpoint, applies the default style/task prompt, and parses (or surfaces errors from) the response.
- [`GeminiSharedSettings.swift`](Shared/GeminiSharedSettings.swift) — an `@Observable` settings store backed by a shared `UserDefaults` suite (`group.com.attitudecasual.AIKeyboard`).

Key UI:

- App — [`ContentView`](AIKeyboard/ContentView.swift), [`ChatSimulationView`](AIKeyboard/ChatSimulationView.swift), [`SettingsView`](AIKeyboard/SettingsView.swift).
- Keyboard — [`KeyboardViewController`](SmartKeyboard/KeyboardViewController.swift) and the SwiftUI `SmartKeyboardView` it hosts.

## Requirements

- Xcode 16+ and Swift 5
- An iOS device or simulator
- A **Google Gemini API key** (from [Google AI Studio](https://aistudio.google.com/app/apikey))
- An Apple Developer team configured with the **App Group** `group.com.attitudecasual.AIKeyboard` for both the app and keyboard targets

Supported preset models include `gemini-2.0-flash`, `gemini-2.0-flash-lite`, `gemini-1.5-flash`, `gemini-1.5-flash-8b`, and `gemini-1.5-pro`; any valid model ID can be entered manually.

## Getting started

1. Open `AIKeyboard.xcodeproj` in Xcode.
2. Set your development team and confirm the App Group capability on both the `AIKeyboard` and `SmartKeyboard` targets (the bundle IDs are under `com.attitudecasual.AIKeyboard`).
3. Build and run the `AIKeyboard` scheme on a device or simulator.
4. In the app, open Settings (gear icon) and paste your Gemini API key, then pick a model.
5. Enable the keyboard on the device: **Settings → General → Keyboard → Keyboards → Add New Keyboard → Smart Keyboard**, then tap it and turn on **Allow Full Access** (required so the extension can reach the Gemini API over the network).

## Usage

1. In any app, switch to the Smart Keyboard.
2. Tap **Paste from clipboard** to pull in the other person's message (or type it into the field).
3. Tap a reply-direction chip, or type your own.
4. Tap **Generate reply** — the generated reply is inserted at the cursor.

The container app's chat simulator mirrors the same flow for experimenting with tone and style before using the keyboard live.

## Testing

Run the unit tests from Xcode (`AIKeyboardTests` scheme) or via the command line:

```sh
xcodebuild test -project AIKeyboard.xcodeproj -scheme AIKeyboard -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Privacy & notes

- The message text you provide is sent to Google's Generative Language API to produce a reply. Review Google's terms before using it with sensitive content.
- The API key is stored in the shared App Group `UserDefaults`. "Allow Full Access" is required for the keyboard to make network requests.
</content>
