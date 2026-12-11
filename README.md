# AlchemistsAnonymous

**AlchemistsAnonymous** (`v0.4.25`) is a World of Warcraft 3.3.5a (`Interface: 30300`) addon built to streamline daily Wrath of the Lich King transmute and Jewelcrafting cooldowns, track profession cooldowns across characters on the same realm and faction, and dispatch items from your bags to an alt roster via the mailbox.

---

## Features

### 1. Alt Roster, Cooldown Tracking & Cross-Account Sync
* **Same-Account Discovery & Cooldown Sync:** Automatically records character names, realm, faction, class file, Alchemy/Jewelcrafting profession status, and cooldown timers (`transmuteCDUntil`, `icyPrismCDUntil`) on login and profession/cooldown updates, with one-click **Import Acct** population filtered to your active realm and faction.
* **Alt-Account Export/Import (`AA1` Format):** Generate a self-validating `AA1:<Realm>:<Faction>:<Names>` export string on any secondary account and import it directly into your sender roster.
* **Per-Alt Item & Quantity Overrides:** Customize each roster entry's dispatch item (left-click item selector, right-click to reset to default) and stack size (`1–20` via mouse wheel), toggle individual alts active/paused or use **Select All**, reorder priority (`^` / `v`), remove entries (`x`), or clear overrides with **Reset Alts**.

### 2. Three-Step Mail Queue & Dispatch (`Batch & Transmute`)
* **Step 1 — Dispatch Item & Default Stack:** Select from transmute/Jewelcrafting catalog items or any mailable bag item (when enabled), view live bag counts, and set the default stack size (`1–20`).
* **Step 2 — Alt Roster:** Check target alts, adjust per-alt items/quantities without text truncation in the expanded item pill, and add/import/export roster entries.
* **Step 3 — Mail Queue Report & Popout:** Stage checked alts (`+ Queue` adds to the existing queue rather than replacing it), clear staged recipients (`Clear`), inspect every queued recipient and bag stock status in the **Mail Queue Details** (`Details >`) side popout (with scroll and right-click removal), and start/pause dispatching (`SEND IT!`).
* **Bundled Mail per Alt:** Multiple items queued for the same alt are attached to a single mail with a combined subject line, and the **Mail Queue Details** popout and send history reflect the bundled message.
* **Stack Assembly & Error Handling:** Splits oversized stacks or merges partial stacks into free general bag slots before attaching to the mail slot, paces sends with a configurable delay (`1.2s` default) after `MAIL_SEND_SUCCESS`, defers recipients to the back of the queue on `"Internal mail database error"`, and provides **`Retry Alt`** and **`Skip Alt`** controls when paused.

### 3. Quick Transmute Buttons & Floating Widget
* **One-Click Crafting:** Trigger Wrath of the Lich King transmutes and Jewelcrafting crafts directly with live craftable reagent counts `(n)` and cooldown indicators:
  * **Gems:** `Cardinal Ruby`, `King's Amber`, `Ametrine`, `Dreadstone`, `Majestic Zircon`, `Eye of Zul`
  * **Eternals:** `Water -> Fire`, `Life -> Fire`
  * **Jewelcrafting:** `Icy Prism`
* **Quick Transmute Window & Account Tooltips:** Open the compact `3x3` **Quick Transmute** panel once on login (configurable in **Settings**) or toggle it anytime with `/aa quick` or `/aa qt`, complete with hover tooltips showing per-alt cooldown status for tracked Alchemists and Jewelcrafters.

### 4. Send History Ledger, Themes & Settings
* **Send History Log:** Records `Timestamp`, `Sender`, `Recipient`, `Item`, and `Amount` on `MAIL_SEND_SUCCESS`, with today, 7-day, and all-time item counts, recipient filtering, and manual log clearing.
* **Settings & Themes:** Switch between **Dark Slate (Editorial)** and **Dark Glass (Translucent)** themes with ElvUI skin guards on custom frames, toggle bag item selection mode, auto-open/docking at the mailbox, auto-show on Alchemy, login Quick Transmute display, auto-disable sent alts, auto-skip on error, and send pacing delay.

---

## Installation

1. Download or extract the `AlchemistsAnonymous` release archive (`AlchemistsAnonymous-v0.4.25.zip`).
2. Copy the `AlchemistsAnonymous` folder into your World of Warcraft 3.3.5a AddOns directory:
   ```text
   <WoW_Directory>\Interface\AddOns\AlchemistsAnonymous   ```
3. Ensure `AlchemistsAnonymous.toc` is located directly inside `Interface\AddOns\AlchemistsAnonymous\`.
4. Launch World of Warcraft (`3.3.5a`) and verify **AlchemistsAnonymous** (`v0.4.25`) is enabled in the character-select AddOns menu.

---

## Slash Commands

| Command | Description |
| :--- | :--- |
| `/aa` or `/alchemistsanonymous` | Toggle the main **AlchemistsAnonymous** window |
| `/aa show` / `/aa hide` | Explicitly show or hide the main window |
| `/aa quick` or `/aa qt` | Toggle the floating **Quick Transmute** widget |
| `/aa log` | Open directly to the **History Log** tab |
| `/aa settings` / `/aa options` | Open directly to the **Settings** tab |
| `/aa export` | Open the **Export Alts** dialog with your `AA1` string ready to copy |
| `/aa import` | Open the **Import String** dialog to merge alt-account characters |
| `/aa clear` | Clear the staged Step 3 mail queue |
| `/aa reset` | Reset the main window position to the center of the screen |

---

## Folder Structure

```text
AlchemistsAnonymous/
├── AlchemistsAnonymous.toc
├── Init.lua
├── Core.lua
├── Roster.lua
├── Mailer.lua
├── Transmute.lua
├── History.lua
└── UI/
    ├── Widgets.lua
    ├── MainFrame.lua
    ├── Popups.lua
    ├── QueuePopout.lua
    ├── QuickTransmute.lua
    ├── LogTab.lua
    └── SettingsTab.lua
```
