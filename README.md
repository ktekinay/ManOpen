# ManOpen

ManOpen provides a graphical interface for viewing Unix man pages, which are the standard documentation format on macOS for command line programs, programmer libraries, and other system processes.

ManOpen also supports Apropos, which performs a keyword search on the man pages installed on the computer. All Apropos searches are performed locally on your computer; ManOpen will not connect to the Internet for any reason whatsoever.

ManOpen can be useful for opening a man page without using the command line, browsing and searching through man pages, or for printing them out. Customization options for power users are provided.

ManOpen 3.x is based on ManOpen 2.x by Carl Lindberg, and ManOpen 1.x by Harald Schlangmann. This version has been greatly enhanced, with a new UI for macOS 11 ("Big Sur"), support for Dark Mode, native support for Apple Silicon Macs, plus several internal refactors and rewrites so the app will run on modern macOS releases. ManOpen requires macOS 12 ("Monterey") or later.

ManOpen is free software, licensed under the 3-clause (modified) BSD license. This program is provided "as is" and without any warranty. Source code is available on [GitHub](https://github.com/nickzman/ManOpen).

### Installation

Simply copy ManOpen.app to your computer's Applications folder, or wherever you want to put it.

ManOpen adds three services to your computer:

- **Open File in ManOpen** will attempt to open the selected file(s) in ManOpen, or fail silently if any can't be opened.
- **Open man Page in ManOpen** will take the selected text, and attempt to open a man page for each selected word.
- **Search man Page Index in ManOpen** will take the selected text, and search for man pages for each selected word.

As of macOS 11.0, like other macOS services, you can enable and disable these services in System Preferences, in the Keyboard preference pane, under the Shortcuts tab, under the Services table item. You may need to log out and log back in again after installing the app before the services will appear. Also, do note that some third party apps, particularly antivirus apps, are known to interfere with services.

### Using ManOpen from Terminal

ManOpen includes a command-line tool, `openman`, inside the app at `ManOpen.app/Contents/Helpers/openman`, with its man page at `ManOpen.app/Contents/Resources/man/man1/openman.1`. It opens man pages in ManOpen instead of in Terminal. To use it, link it into a folder on your `PATH`, for example:

```sh
sudo ln -s /Applications/ManOpen.app/Contents/Helpers/openman /usr/local/bin/openman
sudo ln -s /Applications/ManOpen.app/Contents/Resources/man/man1/openman.1 /usr/local/share/man/man1/openman.1
```

Then, for example, `openman ls` opens `ls`, `openman 3 printf` opens `printf` from section 3, `openman -k printf` searches with Apropos, and `openman -f file.1` opens a man page file. See `man openman` for details.

### Searching for man Pages

By default, ManOpen will look for man pages in the following locations:

1. `/usr/share/man` (where built-in macOS command line tool man pages are stored)
2. `/usr/local/man` (where third-party macOS command line tool man pages are stored)
3. Several additional paths used by commonly used first- and third-party developer tools and package managers, if they are installed:
   1. `/opt/X11/share/man` (XQuartz)
   2. `/sw/share/man` and `/opt/sw/share/man` (Fink)
   3. `/opt/local/share/man` (MacPorts)
   4. `/opt/homebrew/share/man` (Homebrew)
   5. `/Applications/Xcode.app/Contents/Developer/usr/share/man` (Xcode, used for its developer tools)
   6. `/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/share/man` (Xcode, used for the standard C library, and other macOS APIs)
   7. `/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/share/man` (Xcode, used for its compilers)
   8. `/Applications/CMake.app/Contents/man` (CMake GUI)

You can add additional paths as necessary in the Preferences window, under the Advanced tab. You can add a path by clicking the + button. If the path is inside a hidden folder or an application bundle, you can navigate into them by pressing Shift-Command-G to navigate to any arbitrary path.

### Building

ManOpen builds with current versions of Xcode, and requires macOS 12 or later. Open `ManOpen.xcodeproj` in Xcode and build the **ManOpen (Aggregate)** scheme, or build from the command line:

```sh
xcodebuild -project ManOpen.xcodeproj -scheme "ManOpen (Aggregate)" \
    -configuration Release -destination 'generic/platform=macOS' build
```

Building for the generic "Any Mac" destination (as above, or with Product ▸ Archive) produces a universal build for Apple silicon and Intel Macs. Building for "My Mac" builds only for your Mac's architecture.

To run the unit tests, use the **ManOpen** scheme (Product ▸ Test in Xcode), or:

```sh
xcodebuild -project ManOpen.xcodeproj -scheme ManOpen test
```

Code-signing settings are in `Config/Base.xcconfig`. To sign with your own identity, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and uncomment one of the options in it. Git ignores `Local.xcconfig`. Don't change signing in Xcode's Signing & Capabilities pane, because that edits the shared project file.

### Version History

Version 3.1:

- ManOpen now requires macOS 12 ("Monterey") or later.
- The `openman` command-line tool now uses the hardened runtime too, so every executable in a release can be notarized.
- You can now build and sign ManOpen with your own developer identity without editing the project file. See "Building" above.
- Removed obsolete build phases and settings left over from older versions of Xcode.
- Fixed man pages, searches, and File ▸ List Pages coming up empty when ManOpen was opened from Terminal (directly, with `open`, or by `openman`) and the shell's `PAGER` or `MANPAGER` was set to an interactive pager.
- Fixed windows reopened at launch (with "Close windows when quitting an app" off, or "Save windows on quit" on) coming back blank, with no title and "No manual entry". Windows that can't be restored, such as a file that has since been deleted, are no longer reopened.
- Fixed C library pages (sections 2 and 3, such as `printf(3)`) not being found, and missing from Apropos results. On current macOS these pages are installed only with Xcode or the Command Line Tools; ManOpen now searches man's default locations after the folders listed in Preferences.
- Fixed File ▸ List Pages ▸ 1–9 finding nothing, and ▸ n listing pages from every section. List Pages windows are now titled after the menu item, for example "Section 3 - Library Calls".
- Apropos and List Pages windows: the Name column always comes first; drag the divider to resize it, and Description fills the rest of the window. Click a column header to sort by it. The Name width and sort are remembered and apply to all open Apropos windows at once. Double-click anywhere on a row to open the page. Resting the pointer on text that's cut off shows all of it.
- Apropos and List Pages windows open much faster, especially File ▸ List Pages ▸ All Pages.
- Printing an Apropos or List Pages window now prints wrapped, readable columns with the column headings and page numbers on every page, and is much faster.
- The `openman` command-line tool is now included in the app, in `Contents/Helpers`. See "Using ManOpen from Terminal" above.
- `openman` now works with the right copy of ManOpen: an already running ManOpen, the app it's inside, or the newest installed copy of ManOpen 3.0 or later, never an older 2.x copy. It reports errors and exits with a non-zero status when it can't reach ManOpen.
- Fixed `openman` opening the Title panel under the requested page when ManOpen was running with no windows open and "Open title panel when no windows" was on.
- "Open title panel when no windows" now counts every ManOpen window, including Preferences and the Help and search panels: clicking the Dock icon brings an open window forward, or restores a minimized page, instead of opening the Title panel. The Title panel now waits a moment before opening, at launch and when ManOpen is brought forward, and doesn't open if a page arrives in the meantime (from Terminal, a link, Services, or Finder) or if you switch to another app.
- The text fields in the Open Man Page and Apropos panels now use the standard system font, like the rest of the panels, instead of a smaller Helvetica.
- Changes in Preferences to the man page font, colors, bold and italic settings, and the formatter for man page files now apply right away to open man pages, which keep their place on the page. Previously, open pages changed only when reopened.
- The Font and Color panels opened from Preferences now stay in front until you click OK or Cancel (Return or Escape). Open man pages show the change while you choose; Cancel puts back the previous font or color.
- A new **Restore Default Font** button in Preferences ▸ Appearance goes back to the default font: the system's fixed-width font (Menlo) at 12 points.
- Links now use the system link color by default, so they're readable in Dark Mode and with Increase Contrast. If your link color was still the old default blue, it switches to the new default automatically; colors you chose are kept. A new **Restore Default Colors** button in Preferences ▸ Appearance goes back to the system colors.
- The man page text, link and background colors in Preferences can now be set separately for Light and Dark Mode. The color wells show and change the colors for the mode ManOpen is in; switch modes to set the others. Restore Default Colors resets only the current mode. Colors set in earlier versions now apply to Light Mode only, so pages in Dark Mode use the dark system colors.
- Man pages now always print in the standard light colors, dark text and links on white paper, whether ManOpen is in Light or Dark Mode and whatever colors are set in Preferences.
- Page names and sections are now checked before ManOpen looks them up, wherever they come from (the Open panel, links, Services, `x-man-page:` URLs, `openman`, or a reopened window), and are passed to `man` exactly as given. Text that can't be a page name, such as one starting with "-", shows "No manual entry."
- Man pages now open whatever the case of their name, from the Open panel, links, Services and `openman`: "LS" or "Ls" opens `ls`, and "tcl_eval" opens `Tcl_Eval`. The window is titled with the page's own spelling.
- Fixed the **Open File in ManOpen** service never appearing. It's now offered for files selected in Finder, and for a full path selected as text, such as `/usr/share/man/man1/ls.1` or `~/man/man1/tool.1` (one path per line).
- Fixed man page files showing "No manual entry." when opened from Finder, File ▸ Open or the Open File in ManOpen service. They were formatted with `nroff`, which macOS no longer includes; ManOpen now uses `mandoc`, the formatter `man` itself uses. If your preferences still hold the old `nroff` command, it's replaced automatically; a command you changed yourself is kept. In Preferences, the setting is now called "Formatter for man page files".
- Man page files in non-Latin scripts, such as Japanese, Russian or Arabic, now open: one starting with text in such a script was refused as binary. Files that start with an empty "." line, such as `jq.1`, are now formatted instead of shown as raw source, and very short or empty files are checked safely.
- Characters above U+FFFF, such as emoji and mathematical letters, now show correctly in man pages instead of as invisible characters.
- Apropos and List Pages windows now show characters such as "™" and curly quotes correctly instead of garbled.
- Man pages with characters outside ASCII, such as Japanese text or emoji, now show those characters instead of "<?>" when ManOpen was opened from Finder or the Dock.
- On macOS 26 and later, Edit ▸ Copy URL shows a link icon, like Copy and Paste beside it.
- ManOpen no longer freezes while a page loads or an Apropos search runs. The window opens right away, showing "Loading…" or "Searching…" until the page or results are ready, and the rest of ManOpen keeps working. Closing a window that's still loading stops its work. Several pages, such as windows being restored at launch, load side by side. When an Apropos search finds nothing, the message appears on its window.
- Man pages opened by name come up faster, roughly a third sooner, because ManOpen now looks each page up once instead of twice. Large pages also take less work on the main thread, so ManOpen stays responsive while they open. Pages look exactly as before.
- A page generated again after a change in Preferences, such as bold or italics, now stays exactly where you were reading. Before, it moved up the page each time. Choosing a section from the Section menu also lands it right at the top of the window, even in a long page.
- Copy URL now copies `x-man-page://3/printf` for `printf(3)`, the form Terminal opens, instead of `x-man-page://3/printf(3)`.
- A page containing an extremely long word followed by a section number, such as "(1)", no longer makes formatting fail.
- When a man page or man page file can't be shown, the window now says why under "No manual entry.", for example when the formatter set in Preferences isn't installed. The messages also go to the system log, which you can read in Console.
- An Apropos search for text starting with "-" now searches for that text.
- A new **Restore Default Formatter** button in Preferences ▸ Advanced goes back to the default formatter for man page files, `/usr/bin/mandoc '%@'`.
- A setting typed into Preferences, such as the formatter, is now saved when the window is closed or ManOpen quits, not only after pressing Return or Tab. Before, it was lost, although the field still showed it.
- ManOpen now runs `man`, `mandoc`, `apropos` and its other tools directly instead of through the shell. A formatter command you set in Preferences still runs in the shell, so pipes and other shell syntax keep working.
- Added unit tests. See "Building" above.

Version 3.0:

- ManOpen now runs natively on Apple Silicon Macs, and requires macOS 10.9 or later. Support for older Macs has been discontinued.
- The UI has been updated to look like a modern macOS app as of macOS 11 ("Big Sur").
- The app has been internally rewritten in places to use modern memory management, auto-layout, the hardened runtime, and new APIs.
- Searching man pages is now done through a search bar instead of a find panel.
- The app now supports auto-termination, so it will disappear from the Dock when all its windows have been closed, and it'll automatically quit if it hasn't been used in a while. You don't have to manually quit the app anymore.
- The services have been renamed to make their function more clear.
- Fixed a bug where the "Copy URL" menu item used the incorrect URL scheme.