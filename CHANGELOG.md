# Changelog

All notable changes to **AlchemistsAnonymous** will be documented in this file.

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