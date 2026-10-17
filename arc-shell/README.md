# Arc Shell

Wayland shell built with GPUI.


TODO. Work in progress. Low priority.

## Components

- Email client: replaces the interim Hylki (GTK4 + WebKitGTK for HTML mail, ~135 MB of
  WebKit in the image).
- Bar, launcher, notifications: replace the interim Caelestia shell.
- File explorer: Finder-like, with Miller-column navigation as the main view. Replaces yazi
  (the interim default) and Nautilus. Possible base: yazi's UI-free crates (`yazi-fs`,
  `yazi-vfs`, `yazi-scheduler`; MIT), pinned to a git revision since their APIs aren't stable.
  `yazi-core` is tied to the terminal UI (ratatui), so app state and UI are written natively.
