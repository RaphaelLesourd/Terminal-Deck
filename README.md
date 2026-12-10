<img src="docs/assets/terminal-deck-icon.png" alt="Terminal Deck app icon" width="128" height="128">

# Terminal Deck

Terminal Deck is a native macOS app for saving shell commands and notes in a searchable library. Use it for commands you run regularly, such as checking disk space, starting a development server, or running a project script. Command output appears in your usual terminal.

![Terminal Deck on macOS showing favorite commands and a color-coded command library organized by section](docs/assets/terminal-deck-screenshot.png)

## Getting started

Terminal Deck requires **macOS 26 or later**. It supports **Apple Terminal**, **iTerm2**, **Ghostty 1.3 or later**, and **T3 Code**.

1. Choose a terminal on first launch. You can change it later in **Terminal Deck → Settings**.
2. Select **New Command** or press **⌘N**. Give it a title and add shell commands, a note, or both. Choose a color and an SF Symbol to make it easy to recognize.
3. Click **Run** on a saved command. The first run may ask for macOS Automation permission. Allow Terminal Deck to control the terminal you chose.
4. Enter a **Section** name when creating or editing a command. Commands with the same section name appear together in the sidebar. Search matches titles, sections, notes, and command text. Right-click a command to edit, duplicate, or delete it.

Try the included **System Version** command to run `sw_vers`, or **Current Folder** to see the terminal session’s working directory and files. If you have multiple tabs open, select the tab where you want the command to run and leave it at a shell prompt. Terminal Deck uses the selected tab or focused pane and opens a window when none is available.

If macOS blocks a command handoff, check **System Settings → Privacy & Security → Automation**, expand **Terminal Deck**, and enable your chosen terminal.

## T3 Code

1. Open a terminal pane in a T3 Code thread. On the host running T3 Code, create a pairing link:

   ```sh
   t3 pair --scope terminal:read --scope terminal:operate
   ```

2. In **Terminal Deck → Settings**, choose **T3 Code** as the preferred terminal. Paste the pairing URL and select **Pair with T3 Code**. Use a loopback URL for T3 Code on this Mac or an HTTPS URL for a remote host.
3. Terminal Deck selects a running **Terminal Pane** automatically. You can choose a different pane in Settings. Tiles run in the selected pane from either the main window or the macOS menu bar. If the pane closes, click **Refresh Panes**. If it’s running another command, wait for the shell prompt.

Terminal Deck uses T3 Code’s terminal connection. The pairing grants terminal access and the session token is stored in macOS Keychain. [T3 Code pairing documentation](https://t3.codes/docs/remote-access)

## Codex and ChatGPT

If Codex CLI is installed on the selected terminal’s host, save a tile with `codex` to open its terminal interface. On a Mac with Codex CLI installed, a tile with `codex app "/path/to/project"` opens a workspace in the ChatGPT desktop app. [Codex CLI reference](https://learn.chatgpt.com/docs/cli/reference)

## How it works

```mermaid
flowchart LR
    UI["SwiftUI library and tile editor"]
    Library["CommandLibrary and CommandTile"]
    Storage[("Local UserDefaults")]
    Handoff["TerminalApp command handoff"]
    Permission["macOS Automation permission"]
    Terminal["Local terminal tab or pane"]
    T3["Paired T3 Code terminal pane"]

    UI -->|Save and edit| Library
    Library <-->|Read and write tile JSON| Storage
    Library -->|Run a tile| Handoff
    Handoff -->|Check access| Permission
    Handoff -->|Send command via Apple Events| Terminal
    Handoff -->|Send command via WebSocket| T3
```

| Component | Responsibility |
| --- | --- |
| [SwiftUI interface](App/ContentView.swift) and [tile editor](App/TileEditor.swift) | Browse, search, customize, and run tiles. |
| [CommandLibrary](App/CommandLibrary.swift) and [CommandTile](App/CommandTile.swift) | Manage the observable library and persist tiles as JSON in local preferences. |
| [TerminalApp](App/TerminalApp.swift) | Check Automation permission and send commands to local terminal apps through AppleScript. |
| [T3CodeClient](App/T3CodeClient.swift) | Pair with a T3 Code host, list its running panes, and write a command to the selected pane. |
| [Icon Composer source](App/TerminalDeckIcon.icon/icon.json) | Defines the editable layers and appearance of the macOS app icon. |

Terminal Deck sends the saved commands directly to the selected terminal session. They use that session’s shell and working directory. Commands such as `cd` affect the session, including later shortcuts. Use an explicit path when a tile needs a particular folder.

## Privacy and permissions

Tiles and preferences are stored locally. Terminal Deck requires no account and keeps the library on your Mac. macOS Automation permission allows it to send saved commands to your selected terminal. Those commands run with that terminal’s permissions and can access files or the network according to what the commands do. Run commands you understand and keep credentials out of saved tiles.

## AI use

OpenAI Codex assisted with development, including the terminal tab reuse change, app icon work, and this README. At runtime, Terminal Deck passes along the command text you save and performs no AI inference or prompt processing.

## Build from source

Use Xcode 27.2 or newer. The project uses Apple frameworks and has no external package dependencies. From the repository’s **Code** menu, copy the clone URL or download the ZIP.

Open `Terminal Deck.xcodeproj`, select the **Terminal Deck** scheme and **My Mac**, then build and run. If automatic signing requests a development team, select your own team for local development. To check a change to the terminal handoff, try a starter tile with two tabs open, then repeat with no terminal windows open.

## License

Terminal Deck is available under the [MIT License](LICENSE).
