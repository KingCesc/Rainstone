<img src="Resources/Rainstone.png" width="104" alt="Rainstone icon">

# Rainstone · 雨石

[简体中文](README.md) · **English**

Rainstone is an unofficial Hearthstone deck tracker for macOS 13 and later. It reads local game logs to power in-game overlays, deck management, card search and replays.

**[Stable release v3.0.0 (build 48)](https://github.com/KingCesc/Rainstone/releases/tag/v3.0.0)** · [Download and install](#getting-started)

> **Disclaimer.** The author shares Rainstone solely for learning and technical discussion. This statement of purpose does not limit the rights granted under [GPL-3.0-only](LICENSE) or imply approval by the game operator.
>
> If you cannot confirm that the game terms for your region and any applicable tournament rules allow log reading and real-time assistance, do not use Rainstone during matches. See [game and asset risks](docs/legal.md) (in Chinese).

## Changing the language

On first launch, Rainstone chooses English or Simplified Chinese based on your preferred languages in macOS. Open **Settings / 设置** (⌘,), find **Language / 语言** and select **English** or **简体中文**. Quit Rainstone with ⌘Q and reopen it. The setting applies to all accounts.

The interface, card names, rules text, search and card images use the selected language. Account and deck names stay as written. English requires the full bilingual card catalog. If you have only an older Chinese catalog or no catalog yet, connect to the internet for the initial download.

The language setting is available starting with v2.13.0. If you have an earlier version, [download the latest release](#getting-started) or [build from source](#building-from-source).

## Features

Version 3.0.0 extends live tracking and replays from Ranked to Friendly, Casual and Arena games, including Underground Arena. You can filter **Match History** by game mode.

- **Constructed games.** Rainstone uses the deck selected for this match. If a Friendly or Casual game has no selection on record and only one deck fits, the overlay marks it as **Likely**. You can also choose a deck from the menu on the **Live Match** page.
- **Arena.** To see your remaining deck and draw odds, enable [`Arena.log`](docs/installation.md#核对游戏日志) before drafting. Rainstone checks the active 30-card draft recorded before the game against your class, known starting cards and remaining deck size. If the list is missing, incomplete or inconsistent with the match, you’ll see only cards that have left your deck. Arena ignores pinned decks and is excluded from Constructed stats. Rainstone shows public information and your actual choices without predicting Discover options or possible Secrets.

The linked installation and user guides are in Chinese.

| Feature | What you can do |
| --- | --- |
| [In-game overlays](docs/usage.md#对局提示) | Track your remaining deck, draw odds, attack on board and turn timer. See where your opponent’s cards came from based on public actions, which Secrets are possible and why others were ruled out. |
| [Decks](docs/usage.md#套牌管理) | Sync decks from the game or paste a deck code. Compare versions and check win rates by opposing class and whether you went first or second. |
| [Match history and replays](docs/usage.md#对战历史与回放) | Filter games by opponent, deck, date or result. Click **Replay** to step through each play and see the board at that point. |
| [Card library and pools](docs/usage.md#卡牌库) | Search by name, rules text, set and other filters. Inspect card details and browse possible outcomes for supported Discover and random effects. |
| [Accounts and settings](docs/usage.md#账号与设置) | View decks and results separately for each account. Preview overlays, move them, adjust opacity and choose what to display. |

### Screenshots

**In-game overlays** (Chinese interface). The left panel lists the opponent’s cards on the board and in the graveyard. The right panel tracks your deck, hand and active effects. Numbers below the opponent’s cards show when each entered their hand. The timers on the right track both players’ turns. Both player names are hidden.

![Druid against Rogue with Rainstone panels on either side of the board and turn markers below the opponent’s hand](docs/images/live-match.png)

Match history opens as a list. Green rows indicate wins and red rows indicate losses. The screenshot uses simulated games.

![Match history with a Replay button on the right of each row](docs/images/history-en.png)

<details>
<summary>Show language and overlay settings</summary>

![Language selector, overlay components, opacity and preview](docs/images/settings-en.png)

</details>

## Why I built Rainstone

I wanted to use [Firestone](https://www.firestoneapp.com/) to track decks and review games on my Mac, but I couldn’t find a macOS version at the time. I built Rainstone with SwiftUI and AppKit, drawing inspiration from Firestone’s overlays and hand markers. Thanks to the Firestone team for publishing their [feature guide](https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features).

Rainstone is an independent project with no affiliation or partnership with Firestone, Blizzard or NetEase.

[GPL-3.0-only](LICENSE) permits commercial use, modification and redistribution. When distributing derivative works covered by the GPL, use the same license and provide the corresponding source code as required.

## Getting started

> **Read before downloading.** Rainstone automatically imports past matches from local game logs and saves replays in plain text on your Mac. Replays may contain player names and account identifiers. Anyone sharing your macOS user account can switch profiles and view these replays. Uninstalling the app leaves them on disk.
>
> Rainstone contacts third-party services to download card data and images. Using unauthorized tools may result in account restrictions. Check the game terms for your region and any applicable tournament rules before use.
>
> This software is provided as is, with no guarantee of accurate statistics, complete data or account safety. Unless required by law or agreed to in writing, the authors and copyright holders are not liable for losses arising from the use of this software or the inability to use it. The open-source license does not cover third-party game content or trademarks. See [sections 15–17 of the license](LICENSE), the [privacy notice](PRIVACY.md) and [risks related to the game and its assets](docs/legal.md).

**[Download the latest Rainstone release](https://github.com/KingCesc/Rainstone/releases/latest/download/Rainstone-macOS.zip)** · [SHA-256 checksum](https://github.com/KingCesc/Rainstone/releases/latest/download/Rainstone-macOS.zip.sha256) · [All releases](https://github.com/KingCesc/Rainstone/releases)

The same download works on Apple silicon and Intel Macs running macOS 13 or later. Unzip the archive and drag `Rainstone.app` into `~/Applications/`. The app uses an ad hoc signature and has not been notarized by Apple. Read the [installation and permissions guide](docs/installation.md#下载安装包) before opening it.

Rainstone downloads card data on first launch. In Chinese, Standard cards become available first. In English, the app waits for the full catalog. Rainstone checks for new card data at startup and every six hours while running. Balance changes and new cards typically appear without an app update. Open **About** in the sidebar to check the current catalog version.

- The [installation guide](docs/installation.md) covers prerequisites, building from source, game log settings, installation checks, upgrades and removal.
- The [user guide](docs/usage.md) covers the first preview, overlays, decks, the card library, replays, accounts and troubleshooting.

## Project resources

The following project documents are in Chinese.

[Risk assessment](docs/legal.md) · [Feedback and contributions](CONTRIBUTING.md) · [Reporting security issues](SECURITY.md) · [Privacy](PRIVACY.md) · [Third-party notices](THIRD_PARTY_NOTICES.md)

[Feature list and regression checks](docs/features.md) · [Firestone comparison and roadmap](docs/firestone-roadmap.md) · [ADR-0001 on local log tracking](docs/adr/0001-local-log-tracking.md) · [ADR-0002 on replays and statistics](docs/adr/0002-replay-statistics.md)

Design references for the in-game panels include [Firestone’s official screenshots](https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features#in-game-deck-tracker-and-overlays), a [Bilibili demo](https://www.bilibili.com/video/BV1Nm421E74Q/?t=12) and the [opponent hand layout](https://github.com/Zero-to-Heroes/firestone/tree/master/libs/legacy/feature-shell/src/lib/js/components/overlays/opponenthand).

## Building from source

With Apple’s Command Line Tools installed, run the following command from the project directory on macOS. The build works offline.

```sh
make app APP="$(mktemp -d)/Rainstone.app"
```

This creates the app in a temporary directory. To install it in `~/Applications/` and launch it, quit any running copy of Rainstone and run `make run`. See the [source installation guide](docs/installation.md#从源码安装) for details.

Neither the source archive nor the app includes a card catalog, raw game data or standalone card image files. On first launch, Rainstone downloads data from [HearthstoneJSON](https://hearthstonejson.com/docs/cards.html). The full catalog contains English and Chinese card details, Standard and Wild cards, links to related cards and card pools. Once cached, the catalog works offline. Card images load on demand.

To customize overlays, start with the [board attack example](docs/components.md) (in Chinese). Run `make check-components` to render a preview at `.build/attack-preview.png` without launching the game.

Run `make test` to run the test suite. The first run downloads a pinned version of the raw data into `.build/data/`, separate from the app’s cache.

Deck decoding follows the [HearthSim deckstring specification](https://hearthsim.info/docs/deckstrings/). Sideboards are excluded from the main deck list. When introducing new mechanics or updating formats, check the [current Standard sets](https://hearthstone.blizzard.com/en-us/expansions-adventures). Update the [catalog builder](Sources/CatalogBuilder.swift), [Discover and random generation rules](Sources/DiscoveryRules.swift) and the Assemble and game-specific rules in `Sources/CardPools.swift` as needed.

## Packaging and releases

Run `make package` locally to create the universal archive `.build/Rainstone-macOS.zip` and its `.sha256` checksum file. Maintainers can also run **macOS 安装包** manually in GitHub Actions to test a build.

For a release, update the version and build number in `Resources/Info.plist`, merge the change into `main` through a pull request, then tag the verified commit with the matching version, such as `v3.0.0`. The [release workflow](.github/workflows/release.yml) runs tests, packages the app, verifies both architectures and the signature, and attaches the archive and checksum to a GitHub Release. It uses the built-in Actions token, so no personal access token is needed. Publishing a release leaves repository visibility unchanged.

## License and contact

Copyright © 2026 KingCesc and contributors. Original work is licensed under the [GNU General Public License, version 3 only](LICENSE). Open **About** (⌘5) in the sidebar to view the version, full license and disclaimer.

[GitHub repository](https://github.com/KingCesc/Rainstone) · [zhouwei3339@gmail.com](mailto:zhouwei3339@gmail.com). Please leave out real game logs, account identifiers and unredacted replays.
