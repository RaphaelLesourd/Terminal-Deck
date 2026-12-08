#if DEBUG
@MainActor
enum ScreenshotLibrary {
  static func newCommand(in section: String?) -> CommandTile {
    CommandTile(
      title: "Project Overview",
      symbol: .folder,
      color: .iris,
      note: "Show the current project folder, its files, and Git status.",
      commands: "pwd\nls -lah\ngit status --short --branch",
      sectionName: section ?? "Development"
    )
  }

  static func make() -> CommandLibrary {
    let gitStatus = CommandTile(
      title: "Git Status",
      symbol: .code,
      color: .iris,
      note: "Check the branch and its working tree.",
      commands: "git status --short --branch",
      sectionName: "Git"
    )
    let devServer = CommandTile(
      title: "Dev Server Port",
      symbol: .server,
      color: .ocean,
      note: "See which process is listening on port 3000.",
      commands: "lsof -nP -iTCP:3000 -sTCP:LISTEN",
      sectionName: "Local Services"
    )
    let diskSpace = CommandTile(
      title: "Disk Space",
      symbol: .disk,
      color: .clay,
      note: "Check available space on the startup disk.",
      commands: "df -h /",
      sectionName: "System"
    )
    let swiftVersion = CommandTile(
      title: "Swift Version",
      symbol: .hammer,
      color: .lagoon,
      note: "Show the installed Swift toolchain version.",
      commands: "swift --version",
      sectionName: "Development"
    )

    let library = CommandLibrary(screenshotCommands: [
      gitStatus,
      CommandTile(
        title: "Recent Commits",
        symbol: .document,
        color: .ocean,
        note: "Show the last eight commits on this branch.",
        commands: "git log -8 --oneline",
        sectionName: "Git"
      ),
      CommandTile(
        title: "Local Branches",
        symbol: .folder,
        color: .berry,
        commands: "git branch --list",
        sectionName: "Git"
      ),
      swiftVersion,
      CommandTile(
        title: "Node Version",
        symbol: .package,
        color: .moss,
        commands: "node --version",
        sectionName: "Development"
      ),
      CommandTile(
        title: "Current Folder",
        symbol: .folder,
        color: .clay,
        note: "Print the current directory and list its files.",
        commands: "pwd\nls -lah",
        sectionName: "Development"
      ),
      devServer,
      CommandTile(
        title: "API Port",
        symbol: .network,
        color: .lagoon,
        commands: "lsof -nP -iTCP:8080 -sTCP:LISTEN",
        sectionName: "Local Services"
      ),
      CommandTile(
        title: "Preview Port",
        symbol: .bolt,
        color: .berry,
        commands: "lsof -nP -iTCP:5173 -sTCP:LISTEN",
        sectionName: "Local Services"
      ),
      diskSpace,
      CommandTile(
        title: "System Version",
        symbol: .settings,
        color: .iris,
        commands: "sw_vers",
        sectionName: "System"
      ),
      CommandTile(
        title: "Uptime",
        symbol: .bolt,
        color: .moss,
        commands: "uptime",
        sectionName: "System"
      )
    ])

    for command in [swiftVersion, diskSpace, devServer, gitStatus] {
      library.setFavorite(true, for: command)
    }
    return library
  }
}
#endif
