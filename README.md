<img src="docs/assets/terminal-deck-icon.png" alt="Terminal Deck app icon" width="128" height="128">

# Terminal Deck

Terminal Deck is a native macOS app for saving shell commands and notes as a searchable grid of tiles. Use it for commands you run regularly, such as checking disk space, starting a development server, or running a project script. Command output appears in your usual terminal.

## Getting started

Terminal Deck requires **macOS 26 or later**. It supports **Apple Terminal**, **iTerm2**, and **Ghostty 1.3 or later**.

1. Choose a terminal on first launch. You can change it later in **Terminal Deck → Settings**.
2. Select **New Tile** or press **⌘N**. Give the tile a title and add shell commands, a note, or both. Choose a color and an SF Symbol to make it easy to recognize.
3. Click **Run** on a command tile. The first run may ask for macOS Automation permission. Allow Terminal Deck to control the terminal you chose.
4. Use the sidebar to switch between all tiles, commands, and notes. Search matches titles, notes, and command text. Right-click a tile to edit, duplicate, or delete it.

Try the included **System Version** tile to run `sw_vers`, or **Current Folder** to see the terminal session’s working directory and files. If you have multiple tabs open, select the tab where you want the command to run and leave it at a shell prompt. Terminal Deck uses the selected tab or focused pane and opens a window when none is available.

If macOS blocks a command handoff, check **System Settings → Privacy & Security → Automation**, expand **Terminal Deck**, and enable your chosen terminal.

## How it works

```mermaid
flowchart LR
    UI["SwiftUI library and tile editor"]
    Library["CommandLibrary and CommandTile"]
    Storage[("Local UserDefaults")]
    Handoff["TerminalApp command handoff"]
    Permission["macOS Automation permission"]
    Terminal["Selected terminal tab or pane"]

    UI -->|Save and edit| Library
    Library <-->|Read and write tile JSON| Storage
    UI -->|Run a tile| Handoff
    Handoff -->|Check access| Permission
    Handoff -->|Send command via Apple Events| Terminal
```

| Component | Responsibility |
| --- | --- |
| [SwiftUI interface](App/ContentView.swift) and [tile editor](App/TileEditor.swift) | Browse, search, customize, and run tiles. |
| [CommandLibrary](App/CommandLibrary.swift) and [CommandTile](App/CommandTile.swift) | Manage the observable library and persist tiles as JSON in local preferences. |
| [TerminalApp](App/TerminalApp.swift) | Detect supported terminals, check Automation permission, and send commands through each terminal’s AppleScript interface. |
| [Icon Composer source](App/TerminalDeckIcon.icon/icon.json) | Defines the editable layers and appearance of the macOS app icon. |

The handoff preserves multiline command text and executes it through `/bin/zsh -lc` inside the chosen terminal session. Paths and programs resolve in that shell environment. Use an explicit `cd` in a tile when it needs a particular folder, especially when starting from a fresh terminal window.

## Privacy and permissions

Tiles and preferences are stored locally. Terminal Deck requires no account and keeps the library on your Mac. macOS Automation permission allows it to send saved commands to your selected terminal. Those commands run with that terminal’s permissions and can access files or the network according to what the commands do. Run commands you understand and keep credentials out of saved tiles.

## AI use

OpenAI Codex assisted with development, including the terminal tab reuse change, app icon work, and this README. At runtime, Terminal Deck runs the command text you save. It has no AI model, API integration, or prompt processing.

## Build from source

Use Xcode 27.2 or newer. The project uses Apple frameworks and has no external package dependencies.

```sh
git clone https://github.com/RaphaelLesourd/Terminal-Deck.git
cd Terminal-Deck
```

Open `Terminal Deck.xcodeproj`, select the **Terminal Deck** scheme and **My Mac**, then build and run. If automatic signing requests a development team, select your own team for local development. To check a change to the terminal handoff, try a starter tile with two tabs open, then repeat with no terminal windows open.

## License

Terminal Deck is available under the [MIT License](LICENSE).
