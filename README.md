# PlistInspector

A native macOS app (SwiftUI) that surfaces and edits configuration scattered across your user account in one place.

## v1 scope

- **User Plists** — every `*.plist` in `~/Library/Preferences`, viewable as a tree or editable as XML source.
- **Shell Config** — `.profile`, `.bash_profile`, `.bashrc`, `.zprofile`, `.zshrc`, `.zshenv`, `.zlogin`, `.zlogout`, `.inputrc`, `.gitconfig`, `~/.ssh/config`. Plain text editor; missing files can be created.
- **defaults Domains** — every domain returned by `defaults domains`, with `defaults read`/`write`/`delete` from the UI.

Every save creates a timestamped `*.bak.YYYYMMDD-HHMMSS` next to the original file.

## Build & run

Requires Xcode 16+ and macOS 14+.

```sh
open PlistInspector.xcodeproj
```

Press ⌘R.

### Running from VS Code

The repo ships with `.vscode/` configs. Recommended extensions (VS Code will offer to install them):

- **Swift** (`sswg.swift-lang`) — syntax, indexing, SourceKit-LSP.
- **CodeLLDB** (`vadimcn.vscode-lldb`) — debugger.

Then:

- **⌘⇧B** runs `Build (Debug)` (uses `xcodebuild`, output goes to `./build/`).
- **F5** launches `Run PlistInspector` (builds, then runs the `.app` binary under LLDB so breakpoints work).
- The Tasks menu (⌘⇧P → *Tasks: Run Task*) also exposes `Run`, `Run (foreground, logs in terminal)`, `Clean`, and `Open in Xcode`.

`./build/` is gitignored. The first launch is unsandboxed (the entitlement file ships with `com.apple.security.app-sandbox = false`) so it can read/write files in your home directory directly. macOS will still prompt for access to protected directories (e.g. `~/Library/Application Support` items inside TCC-protected folders) the first time.

## Notes & caveats

- **Binary plists** are read transparently (and re-written in their original format on save). Editing happens via a generated XML view; saves are validated by `PropertyListSerialization` before being written.
- **`defaults` writes** go through `/usr/bin/defaults`. Some apps cache preferences in memory; you may need to relaunch them (or run `killall cfprefsd`) to see effects.
- The app intentionally does **not** elevate. Files in `/Library/Preferences` show as read-only when you don't own them.
- Backups are full file copies. Clean them up periodically.

## Project layout

```
PlistInspector/
├── PlistInspectorApp.swift      # @main entry, WindowGroup
├── ContentView.swift            # NavigationSplitView host
├── Models/
│   ├── ConfigItem.swift         # ConfigKind / ConfigCategory / ConfigItem
│   └── ConfigLibrary.swift      # Async loader for the three sources
├── Services/
│   ├── BackupService.swift      # Timestamped copy-on-write
│   ├── PlistService.swift       # Read/write/parse plists
│   └── DefaultsService.swift    # Wraps /usr/bin/defaults
├── Views/
│   ├── SidebarView.swift
│   ├── PlistEditorView.swift
│   ├── TextFileEditorView.swift
│   └── DefaultsDomainView.swift
├── Assets.xcassets/
└── PlistInspector.entitlements
```

The `.xcodeproj` uses Xcode 16's *file-system synchronized groups*, so any new file you drop into `PlistInspector/` is picked up automatically — no `project.pbxproj` edits required.
