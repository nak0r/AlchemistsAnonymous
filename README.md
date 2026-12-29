# AlchemistsAnonymous v0.4.55

World of Warcraft 3.3.5a addon (`Interface: 30300`) for tracking account-wide profession cooldowns (Alchemy transmutes and Jewelcrafting `Icy Prism`), Quick Transmute access, and batch alt mail dispatching.

## Key Features
* **Quick Transmutes & Cooldowns:** One-click crafting for Wrath Epic Gem transmutes, Eternal conversions, and `Icy Prism`, paired with account-wide cooldown tracking and hover tooltips.
* **Staged Batch Mailer:** Three-column **Mail & Transmute** workflow (**Step 1: Dispatch Item**, **Step 2: Alt Roster**, **Step 3: Mail Queue Report**) with bag drag-and-drop item selection, per-alt stack overrides, a Step 2 stock-shortage warning, additive `+ Queue` appending, same-recipient multi-item mail bundling, and a **Mail Queue Details** popout that keeps the alt being mailed at the top while sending. Alts leave the queue as their mail is sent, so a stopped batch resumes without repeats. Mail subjects use a template set in Settings (`{item}`, `{amount}`).
* **Quick Mail Panel:** **AA Queue** button on the mailbox opens a compact copy of Step 3; auto-opens at the mailbox when the main window is closed (**Never show** on the panel turns this off).
* **Account Sync:** Swap class and cooldown info with your other online accounts automatically on login and after crafting, or with **Sync** per alt in Settings (roster alts only, can be turned off). Also restores cooldowns lost when the game crashes before saving.
* **Roster, History & Themes:** Same-account and cross-account roster import/export, delivery history log, account-wide transmute history with proc rates and x1–x5 proc counts, Icy Prism contents looted as drop rates per prism opened, a materials-used view, and selectable **Dark Slate** / **Dark Glass** themes.

## Commands
`/aa` or `/alchemistsanonymous`, followed by:

| Command | Action |
|---|---|
| *(none)* | Toggle the main window |
| `show` / `hide` | Show or hide the main window |
| `quick` (`qt`) | Toggle the Quick Transmute panel |
| `log` | Open the History Log |
| `settings` (`options`) | Open Settings |
| `import` / `export` | Open roster import / export |
| `clear` | Clear the mail queue |
| `sync <name>` | Sync with an alt (no name = last alt synced) |
| `reset` | Move the main window back to the center |

## Screenshots
![Quick Transmute bar, compact Mail Queue, and main window](screenshots/aa1.png)
![Batch & Transmute with Mail Queue Details popout](screenshots/aa2.png)
![History Log: Mail Log](screenshots/aa3.png)
![History Log: Materials Used](screenshots/aa4.png)

## Installation
1. Extract `AlchemistsAnonymous` into `Interface\AddOns\`.
2. Restart World of Warcraft or reload UI (`/reload`).
