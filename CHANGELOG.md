# Changelog

All notable changes to **AlchemistsAnonymous** will be documented in this file.

## [0.4.55] - 2026-12-28

### Added
* **Proc Counts (`Stats.lua`, `UI/LogTab.lua`):** History Log > Procs shows how many crafts made 1, 2, 3, 4 or 5 items (x1–x5), each with its share of the crafts tracked this way. Counting starts with this version.
* **Proc Count Sync (`Sync.lua`):** x1–x5 counts sync between accounts when both run 0.4.55.

### Changed
* **Mail Queue Order (`Mailer.lua`):** While sending, the current alt is at the top, followed by waiting and requeued alts, with sent and skipped alts at the bottom. Skipped and requeued alts are labelled as such.
* **Mail Log Alignment (`UI/LogTab.lua`):** The items mailed are left-justified.

### Fixed
* **Double Send After a Stopped Batch (`Mailer.lua`):** Each alt leaves the saved queue as soon as their mail is sent, so restarting a stopped batch no longer mails them again.
* **Multi-Item Mail While Sending (`Mailer.lua`):** The queue list and item totals no longer drop all but the first item of each mail during a batch.
* **Icy Prism Heading (`UI/LogTab.lua`):** The Procs view heading shows the Icy Prism item's own icon, drawn separately from the text to avoid specks between letters.

## [0.4.54] - 2026-12-20

### Added
* **Character Picker for Import Acct (`UI/Popups.lua`, `UI/SettingsTab.lua`, `Roster.lua`):** Import Acct now opens a checklist of this account's characters that aren't in the roster yet, with **All** and **None** buttons. Only the checked characters are added.
* **Copy Button (`UI/Popups.lua`):** The export window has a **Copy** button that selects the string, ready for Ctrl+C.

### Changed
* **Alphabetical Order (`Roster.lua`, `Mailer.lua`, `UI/SettingsTab.lua`):** The alt roster on Settings and in Step 2, and the mail queue, are sorted by character name. Unchecked alts in Step 2 no longer drop to the bottom.
* **Export Alts (`Roster.lua`):** The export string holds the alt roster plus the character you're exporting from, instead of every character that has logged in on the account.

### Fixed
* **Export Window Overflow (`UI/Popups.lua`):** The export string wraps between names, so the text selection stays inside the window.
* **Silent Import Skip (`Roster.lua`):** Importing a string now says when the logged-in character was not added.

## [0.4.53] - 2026-12-19

### Added
* **Quick Panel Startup Options (`UI/QuickTransmute.lua`, `UI/SettingsTab.lua`, `Init.lua`):** Two new settings under "Show Quick Transmute panel once on login", both off by default:
  * **Only if character has Alchemy or Jewelcrafting:** the login panel only appears on characters with one of those professions.
  * **Only if relevant cooldowns are ready:** the login panel only appears when the cooldowns for the character's professions are ready (transmute for Alchemy, Icy Prism for Jewelcrafting). A character with neither profession does not get the login panel while this is on.

### Changed
* **Settings Layout (`UI/SettingsTab.lua`):** The two new options sit under the login checkbox, and the settings below them moved down.

### Changed
* **Any Bag Item (`Mailer.lua`, `UI/SettingsTab.lua`, `Init.lua`):** Removed the "Allow selecting any item from bags" setting; any mailable bag item is always selectable.

### Fixed
* **Truncated Summary Text (`UI/LogTab.lua`):** Shortened the Items Sent, Materials Used and Procs summary lines and narrowed the Mail Log filter box so they fit.

## [0.4.51] - 2026-12-17

### Changed
* **Icy Prism Contents (`UI/LogTab.lua`):** Dragon's Eye is listed under Rare Gems, so the Epic Gems column holds only the epics. Columns split by quality.

## [0.4.50] - 2026-12-17

### Changed
* **Dispatch Item Order (`Mailer.lua`):** Step 1 items are sorted by quality, epic first.

## [0.4.49] - 2026-12-17

### Changed
* **Wider Alt Roster (`UI/MainFrame.lua`):** The main window and Step 2 are 48px wider, so item names and stack sizes aren't cut off. History Log and Settings (`UI/LogTab.lua`, `UI/SettingsTab.lua`) are centered in the wider window.

## [0.4.48] - 2026-12-17

### Changed
* **Icy Prism Contents (`UI/LogTab.lua`):** Rare gems show their drop rate as a % (drops per 100 prisms opened), like epic gems and Dragon's Eye. All percentages are green. Rare rates can exceed 100% because a prism can drop the same rare gem more than once.

## [0.4.47] - 2026-12-17

### Fixed
* **Icy Prism Opening Detection (`Stats.lua`):** Prism contents are now counted from the prism's own loot window (opened via the prism item, or a window holding only prism contents), so items are credited however long you take to loot and whenever the prism was crafted or acquired. "Opened" counts once per window when the prism is consumed, so closing and reopening a prism no longer double counts. Replaces the 7-second confirm timers.

## [0.4.46] - 2026-12-16

### Fixed
* **Materials Used Eternals Column (`UI/LogTab.lua`):** Two-material gem rows anchor their second material (the Eternal) in the fixed column again, so the Eternals line up down the view. Only longer material lists (`Icy Prism`) pack with the uniform gap from 0.4.45, so its gaps stay standardized without staggering the Eternals column.

## [0.4.45] - 2026-12-16

### Fixed
* **Materials Used Spacing (`UI/LogTab.lua`):** Materials are now packed left to right with a uniform 16px gap after each count, measured from the label's actual width. The `Icy Prism` row previously used fixed 132px columns, so short names (Frozen Orb, Chalcedony) left a wider hole before the next material than long ones (Shadow Crystal).

## [0.4.44] - 2026-12-16

### Added
* **Icy Prism Contents (`Stats.lua`, `UI/LogTab.lua`, `Init.lua`, `Sync.lua`):** History Log > **Procs** now has an **Icy Prism Contents** section below All transmutes, listing every item looted from opened prisms (rare gems average per prism; epic gems and Dragon's Eye as % of prisms) under a prisms-opened / gems-looted header. Detection is anchored on the prism leaving your bags: a loot window or contents loot line within 7 seconds confirms the opening, so manually looted, autolooted, pre-existing and traded-in prisms all count, while destroying or trading away a prism does not. The opener is credited, synced alts' prism stats merge by maximum like transmute counts, and the existing Reset History clears them with the transmute counts.

## [0.4.43] - 2026-12-15

### Fixed
* **Cooldown Timers (`Transmute.lua`, `Roster.lua`):** Cooldowns longer than 8 days are ignored, so a bad client reading no longer shows alts as roughly 1200h on cooldown. Bad saved timers are cleared on the next login or craft check.

## [0.4.42] - 2026-12-14

### Fixed
* **Transmute History Counts (`Init.lua`, `Stats.lua`):** Corrected the gem transmute spell IDs, which made Cardinal Ruby count as King's Amber, King's Amber as Ametrine, and Majestic Zircon as Eye of Zul (procs on those were lost). Gem crafts are now credited by the gem created. Reset Transmute History in Settings once to clear old counts.

### Added
* **Procs View (`UI/LogTab.lua`):** History Log > **Procs** lists crafts, items made, procs (extra items) and proc rate per transmute, plus an all-transmutes total. The Transmute History tooltip shows procs as `(+N)`.

## [0.4.41] - 2026-12-13

### Added
* **Sync Recovery (`Sync.lua`):** Account sync also sends back the other account's copy of your characters' running cooldowns and Transmute History. If your game crashed before saving, the next sync restores them (newer cooldowns and higher counts win). Older versions ignore it.
* **Restored Queue Guard (`Mailer.lua`):** A mail queue loaded from your last session asks you to click **SEND IT!** a second time before sending, since a crash after sending can bring back a queue that was already mailed.

## [0.4.40] - 2026-12-13

### Fixed
* **ElvUI Font Compatibility (`UI/MainFrame.lua`):** Transmute buttons and the Transmute History box are measured from the live font and laid out again when it changes, so labels like `Majestic Zircon (6)` fit with ElvUI as well as the stock UI. A label that still doesn't fit gets a slightly smaller font before it is clipped.

## [0.4.39] - 2026-12-13

### Changed
* **Transmute History (`UI/MainFrame.lua`):** Date line no longer ends with " - N total". Title, date and counts are kept inside the box; a count too wide for its cell shows compactly (e.g. `12.3k`), with the full number in the tooltip.
* **Transmute Buttons (`UI/MainFrame.lua`):** Sized for a 3-digit count with more edge padding, so counts like `(10)` no longer touch the border; overlong labels are clipped instead of overlapping it.

## [0.4.38] - 2026-12-13

### Added
* **Quick Mail Never Show (`UI/QuickMail.lua`, `UI/SettingsTab.lua`, `Init.lua`):** **Never show** checkbox on the Quick Mail panel stops it auto-opening at the mailbox and unchecks **Auto-open Quick Mail**; checking Auto-open clears it. The **AA Queue** button still opens the panel.

## [0.4.37] - 2026-12-12

### Changed
* **Transmute Layout (`UI/MainFrame.lua`):** Transmute buttons are sized to their widest label (room for a 2-digit count), and the Transmute History box widens left into the freed space with its counts spread out.
* **Stock Warning (`UI/MainFrame.lua`):** Tooltip reads "N alts selected" instead of "N checked alts".

## [0.4.36] - 2026-12-12

### Changed
* **Button Icons (`UI/Widgets.lua`, `UI/MainFrame.lua`):** Icons on buttons always show in full colour; disabled buttons only change their fill and border.

## [0.4.35] - 2026-12-12

### Fixed
* **Transmute Button State (`UI/MainFrame.lua`):** Transmute buttons set their enabled state before restyling, so their look no longer lags one refresh behind.

## [0.4.34] - 2026-12-12

### Added
* **Transmute History (`Stats.lua`, `UI/MainFrame.lua`):** A **Transmute History** box under the cooldowns counts items made per recipe (proc extras included; `Icy Prism` counts crafts), saved per character and totalled with synced alts.
* **Materials Used (`UI/LogTab.lua`):** History Log has a **Materials Used** view listing crafts and reagents used per recipe since the history started.
* **Reset History (`UI/SettingsTab.lua`, `Sync.lua`):** Settings button (click twice to confirm) clears transmute history; the reset passes to your other accounts on their next sync.

### Changed
* **Sync Carries History (`Sync.lua`):** Account sync now also shares transmute history.
* **Mailbox Placement (`UI/Widgets.lua`, `UI/QuickMail.lua`):** The **AA Queue** button sits right of the mailbox's last tab (including tabs other addons add). The Quick Mail panel and window placement line up with the mailbox's visible edge (ElvUI backdrop or default art), and spots beside the mailbox are tried first.

## [0.4.33] - 2026-12-12

### Added
* **Auto-sync (`Sync.lua`, `Roster.lua`, `UI/SettingsTab.lua`):** On login, roster alts from your other accounts that are online are synced automatically, and new cooldowns are pushed to them after you craft. Toggle in Settings (on by default). Chat and Settings show each sync's alt, time and whether it was manual or auto.
* **Scrollbars (`UI/Widgets.lua`, `UI/MainFrame.lua`, `UI/QueuePopout.lua`, `UI/LogTab.lua`, `UI/SettingsTab.lua`):** Step 1, Step 2, Mail Queue Details, History Log and the Settings alt roster have a shared thin scrollbar. Drag the thumb, or click the track to page.

### Changed
* **Unconfirmed Ready (`Roster.lua`, `UI/*`):** An alt whose saved cooldown ran out without being logged on since shows a grey **Ready?** instead of green **Ready**.
* **Wider Main Window (`UI/MainFrame.lua`):** 24px wider so Steps 1 and 2 fit their scrollbars.
* **Mail Queue Spacing (`UI/QueuePopout.lua`):** Entries are slightly tighter, so four 4-item alts fit without scrolling. Up to 12 items per alt are listed (was 6).

### Fixed
* **Saved Cooldowns (`Transmute.lua`, `Roster.lua`, `Core.lua`):** Early-login entries are merged instead of replacing saved cooldowns.

## [0.4.32] - 2026-12-12

### Fixed
* **Blocked Transmute with Skillet (`Transmute.lua`):** If the profession window loads after the click has finished (e.g. Skillet's recipe scan), the recipe is now selected with a "Click again to craft" message instead of a blocked `DoTradeSkill` call. A queued recipe now expires after 5 seconds.

## [0.4.31] - 2026-12-12

### Fixed
* **Saved Cooldowns (`Transmute.lua`, `Roster.lua`):** Transmute and `Icy Prism` cooldowns are read from the open tradeskill window when available and saved per character, so they survive relogs. Roster updates no longer wipe saved cooldown fields.

## [0.4.30] - 2026-12-12

### Fixed
* **Batch Tab Layout (`UI/MainFrame.lua`):** Gem, Eternal and JC transmute buttons share one column grid, so they line up. Shorter step subtitles no longer run into **+ Queue**, **Details** or the panel edge.

## [0.4.29] - 2026-12-12

### Added
* **Batch Mail Subject (`UI/SettingsTab.lua`, `Mailer.lua`):** Settings has a subject box for batch mails using `{item}` and `{amount}` (default `{item} x{amount}`). Leave it empty to use just the item name.

### Fixed
* **Wrong Item in Subject (`Core.lua`):** Mail subjects said "Scarlet Ruby" whatever was sent, because a subject saved by 0.1.0 had the name built in. That old value is now reset once to `{item} x{amount}`.
* **Multi-item Subjects (`Mailer.lua`):** Bundled mails no longer repeat the total after the per-item counts (e.g. `Scarlet Ruby x5, Autumn's Glow x3`, not `... x3 x8`).

## [0.4.28] - 2026-12-12

### Added
* **Quick Mail Panel (`UI/QuickMail.lua`, `UI/QueueReport.lua`):** **AA Queue** button above the mailbox's top-right corner (Inbox) opens a small panel mirroring Step 3. It auto-opens at the mailbox only when the main window is closed (Settings toggle). Step 3 and the panel share one component (`NS.CreateQueueReport()`).
* **Account Sync (`Sync.lua`, `UI/SettingsTab.lua`, `Roster.lua`):** Each alt in the Settings roster has a **Sync** button that swaps class and cooldown info with that character while it's online on your other account (also `/aa sync <name>`). Syncs are accepted only from roster alts; can be turned off in Settings, which also shows the last sync time and partner. Synced characters get class colors and appear in cooldown tooltips (`node.syncedChars`, `NS.GetCharInfo()`).

### Changed
* **History Log (`UI/LogTab.lua`):** Recipient names use class colors (including synced characters), and the log shows 15 rows instead of 12.
* **Narrower Main Window (`UI/MainFrame.lua`, `UI/SettingsTab.lua`, `UI/LogTab.lua`):** 880 → 792px. Transmute buttons shrink to fit with centered icon and text; Eternal buttons show the source eternal's icon on the left and the created one on the right. Step 1 and Step 2 are narrower (shorter Step 2 item badge).
* **Removed Settings (`UI/SettingsTab.lua`, `Core.lua`, `UI/MainFrame.lua`):** **Auto-open window at Mailbox**, **Dock beside Mailbox frame** and **Auto-show window when opening Alchemy** are gone; the main window now only opens when you open it (the Quick Mail panel covers the mailbox).
* **Alt Roster in Settings (`UI/SettingsTab.lua`, `UI/MainFrame.lua`):** Settings lists every alt (class-colored) with an **x** to remove it; the Step 2 **x** buttons are gone. Step 2 names are wider, the name box and **Add Alt** button (was **+ Add**) are centered under the list, and **Reset Alts** moved beside **+ Queue**.
* **+ Queue Moved to Step 2 (`UI/MainFrame.lua`, `Mailer.lua`):** Now under the Short badge and disabled while it shows a Short count (uncheck alts or lower stacks to clear it); Step 3 keeps **Clear** and **Details**.
* **Step 3 Report (`UI/MainFrame.lua`):** **Total Items** shows the total beside the label and one line per item (name left, count right; up to 4, then "+N more"). Removed the separate LOW STOCK line; hovering **Status** lists the short items.
* **Queue Popout Shortages (`Mailer.lua`, `UI/QueuePopout.lua`):** Stock is now counted in send order, so each alt shows **Ready** or **Short N** for what's actually left after the alts above it, with `(N short)` on each affected item.

### Fixed
* **Window Overlap (`UI/Widgets.lua`, `UI/MainFrame.lua`, `UI/QuickTransmute.lua`, `UI/QueuePopout.lua`):** The main window, Quick Transmute and Mail Queue Details now come to the front when opened or clicked, and a window that would open on top of another (or the mailbox / tradeskill window) moves beside it when there's room (`NS.PlaceWindowClear()`). The queue popout flips to the main window's left side instead of being clamped over it.

## [0.4.27] - 2026-12-11

### Fixed
* **Alt Name Validation (`Roster.lua`):** Roster adds now require a valid WoW character name (2-12 letters, accented letters allowed, no digits/spaces/symbols, no letter three times in a row) via `NS.ValidateCharacterName()`; rejected **+ Add** entries print the reason in chat.

## [0.4.26] - 2026-12-11

### Added
* **Step 2 Stock Warning (`UI/MainFrame.lua`, `Mailer.lua`):** Top-right **Short N** badge when checked alts need more of the Step 1 item than is in bags; tooltip shows needed, in-bags, and short counts (`NS.GetRosterStockShortage()`).
* **Drag-and-Drop Dispatch Item (`UI/MainFrame.lua`, `Mailer.lua`):** Dropping a mailable bag item on Step 1 sets it as the dispatch item (`NS.SelectDispatchItemFromCursor()`); unmailable items are rejected.
* **Reagent Cache (`Transmute.lua`):** Saves full reagent lists from the tradeskill window (`reagentCache`) for counts while it's closed.

### Changed
* **Step 2 Mirrors Step 1 Item (`Init.lua`, `Roster.lua`, `UI/MainFrame.lua`):** Per-alt item picker disabled behind `NS.ALLOW_ALT_ITEM_OVERRIDE = false` (code kept); per-alt stack sizes still work.
* **Step 2 Rows (`UI/MainFrame.lua`):** Removed `^` / `v` reorder buttons (kept `x`); item/stack button widened.
* **Step 1 (`UI/MainFrame.lua`):** Removed the selected-item header; list shows 7 rows.
* **Low Stock Status (`Mailer.lua`, `UI/MainFrame.lua`):** Step 3 shows **Stock OK** / **LOW STOCK** (hover for short items), and the stock check runs before the mailbox check.
* **Cooldown Tooltips (`UI/MainFrame.lua`, `UI/QuickTransmute.lua`, `Roster.lua`):** Two-column name/time layout, sorted ready-first then by time remaining.
* **Transmute Recipes (`Init.lua`):** Added Eternal reagents to the epic gem transmutes, Forest Emerald ×3, and updated the `Icy Prism` gem list.

## [0.4.25] - 2026-12-11

### Changed
* **Step 2 Roster Layout & Scroll Indicator (`UI/MainFrame.lua`):**
  * Increased `ROSTER_VISIBLE_ROWS` from `6` to `7` and tightened rows from `22px` to `20px` (start `-83` → `-58`, row step `24px` → `22px`) so the extra row fits while the bottom roster row still clears the `+ Add` input box, `+ Add` button, and `Reset Alts` button.
  * Repositioned `rosterBoxScrollLabel` from the top-right header into the open space above the bottom controls (`BOTTOM`, `0, 35`) with centered alignment.
* **Enabled-First Roster Ordering (`Roster.lua`, `UI/MainFrame.lua`):** Added `NS.GetOrderedRosterView()` so Step 2 lists enabled alts first and paused alts after them, while keeping each entry's original roster index for edits, reordering, and removal.
* **Persistent Staged Mail Queue (`Core.lua`, `Mailer.lua`):** Saved the staged Step 3 queue per realm and faction in `AlchemistsAnonymousDB` (`mailQueue`) and restored it on `ADDON_LOADED` and `PLAYER_LOGIN` via `NS.SyncStagedQueueFromSaved()`, so queued recipients survive `/reload` and relogging.
* **Settings Roster Import / Export (`UI/SettingsTab.lua`):** Added a **Roster Import / Export** section to the Settings tab with an **Import Acct** button for same-account alt import.
* **History Log Scrolling & Tooltips (`History.lua`, `UI/LogTab.lua`):** Added mouse-wheel scrolling, a `Showing x-y of n (Scroll)` hint, and per-row hover tooltips, and stored bundled multi-item sends as one history entry with per-item details (`NS.GetHistoryEntryItems()`, `NS.GetHistoryEntryTotalAmount()`) used by filtering and item counts.
* **Addon Metadata (`AlchemistsAnonymous.toc`, `Init.lua`):**
  * Updated the TOC `Title`, `Notes`, and `Author` (`nak0r`) and reordered the load order so `History.lua` loads before `Mailer.lua` and `UI/LogTab.lua` / `UI/SettingsTab.lua` load before `UI/Popups.lua`.
  * Synced the internal `NS.version` string, which had stayed at `0.4.0`, to `0.4.25`.
* **Additive Queue Appending (`Mailer.lua`):** Updated `NS.AddSelectedAltsToQueue()` and `EnsureStagedQueueInitialized()` so clicking `+ Queue` appends new selections onto the existing staged queue instead of overwriting prior queued entries for the same recipient.
* **Bundled Same-Recipient Mail Dispatch (`Mailer.lua`, `UI/QueuePopout.lua`):**
  * Grouped multiple different items queued for the same recipient into a single mail message rather than sending separate mails per item, attaching all bundled items and formatting a combined subject line.
  * Updated batch stock calculations, send history recording, and the **Mail Queue Details** popout row/tooltip display to reflect bundled multi-item messages per recipient.

### Fixed
* **Mail Queue Popout Overflow (`UI/QueuePopout.lua`):** Rows now fit to the list panel height instead of always drawing 8, so multi-item recipients no longer spill past the window; the subtitle is shortened and no longer overlaps the scroll hint.
* **Stable Queue Order on Item Removal (`Mailer.lua`):** Removing one item from a recipient keeps their remaining items at the recipient's original position, so the list no longer reorders.

## [0.4.24] - 2026-12-11

### Changed
* **Step 2 Alt Roster Pill Layout (`UI/MainFrame.lua`):**
  * Widened the per-alt item/stack button (`itemBtn`) inside each `336px` Step 2 roster row by anchoring it dynamically between the character name (`nameFS`, `68px`) and the reorder/delete action buttons (`^ v x`) while collapsing/hiding the unused `cdFS` column, preventing long item and stack labels such as `Frozen Orb x20` from truncating with `...` without widening Step 2 or the `880px` main window.
  * Enabled `SetWordWrap(false)` on roster row `FontString` elements (`nameFS`, `itemBtn.text`, and `cdFS`) for crisp single-line rendering.

## [0.4.0] - 2026-12

### Added
* **Quick Transmute Floating Widget (`UI/QuickTransmute.lua`):**
  * Added a draggable `3x3` Quick Transmute panel (`AlchemistsAnonymousQuickTransmuteFrame`) with optional one-time display on login (`showQuickTransmuteOnLogin`) and `/aa quick` or `/aa qt` toggle support.
  * Added account-wide cooldown summary and hover tooltips for tracked Alchemists (transmutes) and Jewelcrafters (`Icy Prism`).
* **Jewelcrafting & Account Cooldown Tracking (`Transmute.lua`, `Roster.lua`):**
  * Added support for `Icy Prism` (`spellID: 62242`, item `44943`) alongside the 6 Wrath Epic Gem transmutes and 2 Eternal conversions.
  * Tracked Alchemy and Jewelcrafting profession status, cooldown timestamps (`transmuteCDUntil`, `icyPrismCDUntil`), class colors, and `lastSeen` data per character in `AlchemistsAnonymousDB.realms[realm][faction].knownChars`.
* **Staged Mail Queue & Popout Details (`Mailer.lua`, `UI/QueuePopout.lua`, `UI/MainFrame.lua`):**
  * Added a three-column **Batch & Transmute** workflow (**Step 1: Dispatch Item**, **Step 2: Alt Roster**, **Step 3: Mail Queue Report**) with staged queue management (`+ Queue`, `Clear`, `Details >`) and a draggable **Mail Queue Details** popout (`AlchemistsAnonymousQueuePopout`) supporting scroll and right-click removal.
  * Added per-alt item and stack overrides (left-click item picker, mouse-wheel stack adjustment `1–20`, right-click reset, and `Reset Alts`), batch item requirement calculation, and multi-item bag stock checks.
  * Added `"Internal mail database error"` queue deferral (moving the affected recipient to the back of the queue) and duplicate `MAIL_SEND_SUCCESS` guards (`sentThisAlt`).
* **Themes, ElvUI Skin Guarding & History Log (`Init.lua`, `Core.lua`, `UI/Widgets.lua`, `UI/LogTab.lua`, `UI/SettingsTab.lua`):**
  * Added **Dark Slate (Editorial)** and **Dark Glass (Translucent)** UI themes with runtime theme switching and `_NoElvUISkin` / `skipElvUISkin` guards on custom frames.
  * Added `/aa clear` and `/aa qt` slash commands, `Allow selecting any item from bags (testing mode)` toggle, and persistent send history logging.

## [0.1.0] - 2026-12-10

### Added
* **Addon Core & SavedVariables (`Init.lua`, `Core.lua`):**
  * Initial WoW 3.3.5a (`Interface: 30300`) modular addon scaffold with realm- and faction-scoped `AlchemistsAnonymousDB` persistence.
  * Slash command handler (`/aa` and `/alchemistsanonymous`) supporting `show`, `hide`, `log`, `export`, `import`, `reset`, and `help`.
  * Automatic window open/close lifecycle hooks for `MAIL_SHOW`, `MAIL_CLOSED`, and `TRADE_SKILL_SHOW`.
* **Alt Roster & Cross-Account Import (`Roster.lua`):**
  * Automatic `PLAYER_LOGIN` character profiling tracking known Alchemy profession status per realm and faction.
  * Same-account import (`Import Acct`) with optional **Alchemists only** filter and automatic exclusion of the active sender character.
  * Cross-account export/import string codec (`AA1:<Realm>:<Faction>:<Names>`) with realm/faction validation and case-insensitive deduplication.
  * Manual roster management supporting quick-add names, active/paused toggles, priority reordering, and entry removal.
* **Scarlet Ruby Mail Dispatcher (`Mailer.lua`):**
  * Pre-flight bag count validation (`Active Alts × Stack Size (1–20)`) and general bag free-slot verification before starting any batch.
  * Just-in-time stack splitting and partial-stack top-up with `ITEM_UNLOCKED` bag-lock safety.
  * Configurable send pacing delay (`1.2s` default) and `"Internal mail database error"` recovery with progressive backoff (`3s → 5s → 8s`, up to `3` retries) plus **`[Retry Alt]`** and **`[Skip Alt]`** controls.
* **Quick Transmutes (`Transmute.lua`):**
  * One-click Alchemy buttons for the 6 Wrath Epic Gem transmutes (`Cardinal Ruby`, `King's Amber`, `Ametrine`, `Dreadstone`, `Majestic Zircon`, `Eye of Zul`) and 2 Eternal conversions (`Eternal Water to Fire`, `Eternal Life to Fire`).
  * Live bag reagent craftability counts and shared daily transmute cooldown indicator.
* **Send History Ledger & Dark 3.3.5a UI (`History.lua`, `UI/*.lua`):**
  * Confirmed delivery logging on `MAIL_SEND_SUCCESS` with daily, 7-day, and all-time totals, recipient search filtering, and configurable retention pruning.
  * Custom WoW 3.3.5a solid-black, gold-trimmed, and crimson-button UI across **Batch & Transmute**, **History Log**, and **Settings** tabs.
