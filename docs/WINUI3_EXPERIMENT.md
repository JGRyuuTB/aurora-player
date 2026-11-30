# WinUI 3 experiment — XLC M3 Player

## Current state

The desktop interface in the current application is Flutter-rendered. The Windows host/runner is a native Win32 window, but that does **not** make the Flutter widgets WinUI 3 controls.

This branch does not claim to have converted the player to WinUI 3. A real conversion requires a separate Windows App SDK/XAML host and a deliberate decision about how the existing media engine (libmpv through media_kit) is embedded and controlled.

## Experiment plan

1. Keep the Flutter player as the known-good baseline.
2. Generate and check in the standard Windows runner before attempting native hosting.
3. Build a minimal WinUI 3 shell in a separate experimental project, without replacing the working Flutter app.
4. Verify window lifecycle, resize, fullscreen, keyboard input, drag-and-drop, and media surface presentation.
5. Compare startup time, idle memory, resize responsiveness, and fullscreen transition latency on the same machine.
6. Only consider migration after the native prototype can play, pause, seek, switch tracks, and close cleanly.

A WinUI 3 window hosting a Flutter surface is not automatically a native WinUI 3 UI. For a full native interface, controls must be implemented in XAML and connected to the playback engine through a maintained native bridge. This needs a separate build-and-test cycle on Windows.
