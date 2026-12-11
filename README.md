# AlchemistsAnonymous

**AlchemistsAnonymous** is a World of Warcraft 3.3.5a (`Interface: 30300`) addon built to streamline daily Wrath of the Lich King transmute cooldowns and **Scarlet Ruby** (`36919`) distribution across alt characters on the same account or across multiple accounts.

---

## Features

### 1. Alt Roster & Cross-Account Sync
* **Same-Account Discovery:** Automatically logs character names, realm, faction, and Alchemy profession status on login, allowing one-click **Import Acct** population filtered to your active realm and faction.
* **Alchemists-Only Filter:** Optional toggle to include only characters with Alchemy learned so bank mules stay out of your transmute rotation.
* **Alt-Account Export/Import (`AA1` Format):** Generate a self-validating `AA1:<Realm>:<Faction>:<Names>` export string on any secondary account and import it directly into your master dispatcher's roster.
* **Manual List Management:** Quick-add single or comma-separated character names, toggle individual alts active/paused without deleting them, reorder send priority (`▲` / `▼`), or remove entries (`×`).

### 2. Semi-Automated Scarlet Ruby Dispatch (`Send It!`)
* **Pre-Flight Supply & Bag Check:** Blocks batch start unless your bags contain at least `Active Alts × Selected Stack Size (1–20)` **Scarlet Rubies** and sufficient free general bag space to split stacks cleanly.
* **Just-In-Time Stack Normalization:** Reuses existing matching stacks, splits oversized stacks, or tops up partial stacks one mail at a time before attaching to the mail slot.
* **Server Throttle & Error Recovery:**
  * Paces successful sends with a configurable baseline delay (`1.2s` default) after `MAIL_SEND_SUCCESS`.
  * Automatically catches transient `"Internal mail database error"` messages and retries the stalled recipient with progressive backoff (`3s → 5s → 8s`, up to `3` attempts) while keeping the attachment intact.
  * Pauses on fatal errors or retry exhaustion with explicit **`[Retry Alt]`** and **`[Skip Alt]`** controls, and aborts cleanly if `MAIL_CLOSED` fires.

### 3. Quick Transmute Buttons
* **One-Click Crafting:** Trigger Wrath of the Lich King transmutes directly when your Alchemy profession window is open, complete with live craftable reagent counts `(n)` and shared transmute cooldown status:
  * **Gems:** `Cardinal Ruby`, `King's Amber`, `Ametrine`, `Dreadstone`, `Majestic Zircon`, `Eye of Zul`
  * **Eternals:** `Eternal Water to Fire`, `Eternal Life to Fire`

### 4. Send History Ledger & Configurable Options
* **Persistent Audit Log:** Records `Timestamp`, `Sender`, `Recipient`, `Item`, and `Amount` on `MAIL_SEND_SUCCESS`, with daily/7-day/all-time totals, recipient filtering, and automatic retention pruning.
* **Settings Tab:** Configure send pacing delay, retry backoff caps, auto-open/docking at Mailbox and Alchemy windows, auto-disable served alts, custom mail subject lines, and history retention windows.

---

## Installation

1. Download or clone this repository.
2. Copy the `AlchemistsAnonymous` folder into your World of Warcraft 3.3.5a AddOns directory:
   ```text
   <WoW_Directory>\Interface\AddOns\AlchemistsAnonymous\
   ```
3. Ensure `AlchemistsAnonymous.toc` is located directly inside `Interface\AddOns\AlchemistsAnonymous\`.
4. Launch World of Warcraft (`3.3.5a`) and verify **AlchemistsAnonymous** (`v0.1.0`) is enabled in the character-select AddOns menu.

---

## Slash Commands

| Command | Description |
| :--- | :--- |
| `/aa` or `/alchemistsanonymous` | Toggle the main **AlchemistsAnonymous** window |
| `/aa show` / `/aa hide` | Explicitly show or hide the main window |
| `/aa log` | Open directly to the **History Log** tab |
| `/aa export` | Open the **Export Alts** dialog with your `AA1` string ready to copy |
| `/aa import` | Open the **Import String** dialog to merge alt-account characters |
| `/aa reset` | Reset the window position to the center of the screen |
| `/aa help` | Print available slash commands to chat |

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
    ├── LogTab.lua
    └── SettingsTab.lua
```