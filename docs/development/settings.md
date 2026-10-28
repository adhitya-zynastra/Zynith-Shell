# Settings

Zynith Settings (`Mod+T`, `zynith-ui settings [place]`) is a separate Quickshell instance of the UI
([`ui/settings.qml`](../../ui/settings.qml)), started on demand and gone when closed. It runs as the signed-in user,
never as root. This page covers its design, its structure, how it changes your account, and how it is tested.

## Design direction

Three directions were developed before building:

| Direction | Idea | Kept | Left |
|---|---|---|---|
| **Quiet Precision** | system-settings clarity: plain rows, hairlines, the data voice for values, density where a page needs it | everything a page is made of | — |
| Atmospheric Depth | layered glass planes, the wallpaper as atmosphere, parallax throughout | depth only where it orients: page headers and transitions | glass and blur under reading text; parallax in content |
| Editorial Space | large display type, generous margins, magazine-like category openers | the page title in Space Grotesk, indexed category eyebrows | wide margins (they waste the narrow window) |

**Chosen: Quiet Precision**, with depth spent only where it tells you where you are. Settings is read, scanned and
returned to; legibility and speed decide it. Zynith runs on modest machines too, so effects that cost frames while
reading were left out, and the existing Optics language (plates, hairlines, the signal edge, the mono data voice)
already is precise.

Depth, concretely:

- **Strata** ([`Strata.qml`](../../ui/Modules/Settings/Strata.qml)): each page header carries ridgelines drawn
  from a seed, one range per category, in the theme's tones. They are original, generated, local and decorative —
  never content. Three layers move at different rates as the page scrolls and as you go deeper or back (the
  parallax), and sit beside the title, never under it. Under reduced motion they hold still.
- **Transitions**: a page arrives from the side you are travelling toward (deeper from the right, back from the left)
  over the motion role `enter`; the strata settle after it over `spatialSlow`. Durations come from
  [`Motion.qml`](../../ui/Common/Motion.qml), so animation speed, style and reduced motion apply.

Type follows the UI's roles: Space Grotesk for page titles, Inter for everything read, JetBrains Mono for values,
indices and eyebrows.

## Information architecture

Ten categories ([`Routes.qml`](../../ui/Modules/Settings/Routes.qml)), each listing pages that already have real
settings behind them. Pages kept for Advanced (shown with **Advanced settings** on; search finds them regardless)
are marked *(adv.)*.

| Category | Pages |
|---|---|
| Home | at-a-glance tiles (network, sound, battery or performance, surfaces) and every category with where it stands |
| Personalization | Appearance, Wallpaper, Animations, Lock screen, Theme templates *(adv.)* |
| Desktop & Layout | Bars (the visual editor), Control Panel, Desktop widgets, Launcher, On-screen display, Window behaviour; Screen & hot corners, Dock, Native panels, Screenshots *(adv.)* |
| Notifications | Notifications |
| Sound | Output & input (the Control Panel's sound module at full size: devices, levels, apps, recording, EasyEffects), Media |
| Connectivity | Wi‑Fi, Bluetooth, Privacy & security *(adv.)* |
| Devices & Displays | Displays, Keyboard shortcuts, Location, weather & night light, Calendar & brightness *(adv.)* |
| Power & Performance | Performance, Power & idle, System monitor & battery *(adv.)* |
| Accounts | Your account: name and picture (the system's), a Zynith-only nickname |
| About & Diagnostics | About Zynith, Diagnostics; Zynith or native surfaces, Plugins, Hooks, Shell, Every native setting *(adv.)* |

Every page and category has an address: `zynith-ui settings appearance`, `zynith-ui settings sound`. A category with
one page opens that page. All earlier addresses still work.

**Navigation.** A rail lists the categories and, under the open one, its pages. Above every page: back (also
`Alt+Left`, the mouse's back button, `Escape`) and breadcrumbs (Home › Category › Page, each a way back up). The
layout follows the window: a full rail from 920 px, a strip of glyphs from 640 px, and below that a drawer behind
the menu button, with breadcrumbs cut to the last two steps and search folded to its glyph.

**Search** (`Ctrl+F`, `Ctrl+K` or `/`) finds pages and individual settings: Zynith's own from
[`SettingsCatalog.js`](../../ui/Modules/Settings/SettingsCatalog.js), generated from the pages by
[`ui/tools/gen-settings-catalog.py`](../../ui/tools/gen-settings-catalog.py) (CI checks it is current), and the
native shell's from its schema. Up and Down choose, Enter opens. A Zynith setting opens on its page, scrolled to and
outlined; a native setting opens its page filtered to that setting until the filter is cleared. A page can make its
own controls searchable with a `// search: Title | what it does | text to mark` line.

## Components

Shared pieces in [`ui/Modules/Settings/`](../../ui/Modules/Settings/):

| Component | Role |
|---|---|
| `NavRail` | the rail: account, categories, the open category's pages, the Advanced switch; full, compact or drawer |
| `PageHeader`, `Strata` | eyebrow, title, line, and the decorative strata with their parallax |
| `PageIntro` | a page's lead line under the header (what the page's own header used to say) |
| `CategoryPage`, `NavRow` | a category's pages as rows with live summaries ([`Summaries.qml`](../../ui/Modules/Settings/Summaries.qml)) |
| `SearchResults` | pages then settings, keyboard-driven |
| `ActionButton` | primary, quiet and destructive actions; focusable, Enter and Space |
| `TextEntry` | a text field with an error state |
| `StatusLine` | working, done, or what went wrong (with a way to try again) |
| `Card`, `SettingRow` and the `Setting*` controls | unchanged: every existing page keeps its controls and their undo |

Focus is always visible (an accent edge, not only a colour change). Every control is reachable by `Tab`; the rail
also moves with Up and Down. The keyboard scrolls the page (`PageUp`, `PageDown`, `Home`, `End`), and a control
that takes the keys is scrolled into view.

## Your account

The bug this fixes: changing the name or picture in Settings only changed what Zynith showed. The login screen kept
the old ones, because Zynith kept its own copy in `zynith.toml [profile]`.

Now the name and picture are the **system's**, changed where every login screen and app reads them: AccountsService.

| | |
|---|---|
| Client | `Account` in the `Zynith.Native` plugin ([`ui/native/src/account.cpp`](../../ui/native/src/account.cpp)), over the system D-Bus |
| Methods called | `org.freedesktop.Accounts.FindUserById` (this session's UID only), `org.freedesktop.Accounts.User.SetRealName`, `.SetIconFile` — nothing else; never `SetUserName`, `SetPassword`, `SetHomeDirectory` or any other field |
| Permission | polkit `org.freedesktop.accounts.change-own-user-data`. Fedora allows it for an active local session without a password; an administrator's rules can require one, and the session's polkit agent then asks (calls are sent with interactive authorization allowed) |
| Who writes | AccountsService: `usermod -c` for the full name (the GECOS field), its own copy of the picture in `/var/lib/AccountsService/icons/<user>`. Settings runs as you and writes no system file; there is no helper and no root process of Zynith's |
| Name checks | 1–255 characters, no `:` or `,` (they delimit `/etc/passwd` fields), no line breaks or control characters |
| Picture checks | a readable regular file of at most 32 MB, a PNG, JPEG, WebP, GIF, BMP, TIFF or AVIF by its contents (not its name), 32–12000 px a side |
| Picture preparation | decoded off the UI thread, cropped to its centre square, scaled to 512 px and re-encoded (PNG; JPEG when a photo would exceed the service's 1 MiB limit), so only pixels reach the system, never the original's metadata. The prepared file is private (`0600`) in `~/.cache/zynith/` and deleted once the call ends |
| Success | only after the call succeeds **and** reading the account back shows the change (the name equal; the picture's SHA-256 equal to what was sent). Otherwise the page says what happened |
| Failures | not authorized or cancelled, service missing, timeout, refused — each in words, with a way to try again. Nothing is kept in Zynith instead |
| Rapid edits | one change in flight; while it is, only the latest of each kind waits |
| Caching | the picture's URL changes with every change of the file, so no cached image survives |

The page shows a preview of a chosen picture before anything is sent (*Use this picture* or *Cancel*); removing the
picture asks twice. The username is shown, not editable. Without AccountsService the page says so and changes
nothing.

**Separate from the account:** *Name Zynith greets you by* (`zynith.toml [profile] name`) is a nickname for Settings
and the Control Panel only, and labelled so. A picture set in Zynith by an earlier version (`[profile] avatar`) is
still shown until you choose: *Make it my account picture* or *Show my account picture instead*.

Two system gaps found while testing this, fixed in the desktop package:

- **File dialogs failed** in every app: on niri the GNOME portal hands its file chooser to Nautilus, which Zynith
  does not install. [`packaging/session/niri-portals.conf`](../../packaging/session/niri-portals.conf) keeps
  niri's portal choices and sends file dialogs to the GTK portal.
- **No polkit agent** ran for new accounts (`[shell] polkit_agent` defaults off), so anything needing a password
  failed instead of asking. New accounts now get
  [`agents.toml`](../../packaging/defaults/home/.config/zynith-shell/agents.toml) turning it on.

## Testing

**Automated** ([`run-account-tests.sh`](../../ui/tools/tests/run-account-tests.sh), in CI's `ui` stage): the
`Account` client against a stand-in AccountsService ([`mock-accounts.py`](../../ui/tools/tests/mock-accounts.py)) on
a private session bus, never the system bus. The suite refuses to run, and every test that writes refuses to start,
unless it is on that bus talking to the stand-in user — do not run `tst_account.qml` directly. It covers loading,
name rules, name and picture changes read back, a new URL per picture, invalid pictures never sent, denial, a change
accepted but not kept, rapid edits (first and last sent), removal, identity untouched, and a system without the
service.

**On a real system** (2026-10-28, a VM installed from the Zynith ISO, the disposable account `tester`, Settings
started by niri so it belongs to the graphical session):

| Case | Result |
|---|---|
| Name changed in the UI | AccountsService `RealName` and `/etc/passwd` GECOS both changed; the daemon logged the request from Settings (uid 1000) |
| Picture chosen in the file dialog, previewed, applied | `/var/lib/AccountsService/icons/tester` a 512×512 PNG owned by root; the prepared copy deleted; the rail's picture updated at once |
| Preview cancelled | nothing sent |
| A text file named `.png` | refused before sending; nothing changed |
| polkit rule returning *no* | "Not allowed…" with Try again; account unchanged |
| polkit rule requiring authentication | Zynith's agent asked; **Cancel** → error, unchanged; password → saved and read back |
| AccountsService stopped and masked | the page said so and disabled the editor; nothing changed |
| Three names submitted in quick succession | sent in order; field, account and status agree |
| Identity | username, UID, GID, home, shell unchanged; `/etc/shadow` not modified |
| Hard reset, then the login screen | SDDM showed the new name and picture; the values and the picture's hash unchanged |

**Layout and input**: every category and page opened with no QML errors; 1040, 760 and 520 px widths (full rail,
glyph strip, drawer); keyboard only (Tab, arrows, Enter, Escape, `Ctrl+F` then arrows and Enter into a setting);
reduced motion (page changes instant, strata still); Solid surfaces with text at 130 %.

**Performance** (the same VM, 4 vCPU, virgl; old = the Settings installed by the ISO; two runs each):

| | Old | New |
|---|---|---|
| Start to first IPC answer | 805–831 ms | 943–945 ms |
| Memory after 5 s (RSS) | 164–166 MB | 175 MB |
| CPU over 30 s idle on Home | 0.23 % | 0.03 % |
| Memory after opening every page | — | 212 MB |
| A page transition | — | 36 frames, mean 16.2 ms, worst 24.4 ms |

The new Home polls nothing (the old one sampled CPU and memory for its readouts). Start-up is about 130 ms slower
and memory about 10 MB higher.

## Known limits

- The greeter is SDDM's: it shows the account's name and picture, which is what this fixes; the login screen's own
  look is not Settings' to change.
- Pages that were already rich (Bars, Wallpaper, Control Panel) keep their own internal layouts and headings under
  the new header; some repeat their title.
- Start-up is slower than before (above); opening every page grows memory by ~36 MB, which is released only when
  Settings closes.
