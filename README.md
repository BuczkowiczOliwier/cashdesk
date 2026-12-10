# CashDesk

A native macOS CRM for a freelancer who builds websites for local businesses – from finding and cold-calling leads to delivering the site and looking after it on a monthly plan.

![Swift](https://img.shields.io/badge/Swift-5-orange) ![Platform](https://img.shields.io/badge/macOS-14%2B-blue) ![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-informational) ![License](https://img.shields.io/badge/license-MIT-green)

![CashDesk on a Mac](docs/screenshots/01-cashdesk-na-macu.png)

> The user interface is in Polish – the app was built for a real workflow on the Polish market. Code, comments and documentation are in English.

## Screenshots

Promotional renders of the interface with fictional demo data (the UI is in Polish).

<table>
  <tr><td width="50%" align="center"><img src="docs/screenshots/02-wszystkie-funkcje.png" alt="Feature overview"><br><sub>Feature overview</sub></td><td width="50%" align="center"><img src="docs/screenshots/03-pulpit.png" alt="Dashboard – earnings, to-dos, revenue"><br><sub>Dashboard – earnings, to-dos, revenue</sub></td></tr>
  <tr><td width="50%" align="center"><img src="docs/screenshots/04-lejek-sprzedazy.png" alt="Sales pipeline – kanban board"><br><sub>Sales pipeline – kanban board</sub></td><td width="50%" align="center"><img src="docs/screenshots/05-tryb-dzwonienia.png" alt="Calling mode – today's queue"><br><sub>Calling mode – today's queue</sub></td></tr>
  <tr><td width="50%" align="center"><img src="docs/screenshots/06-wynik-rozmowy.png" alt="Call outcome – one click or keys 1–4"><br><sub>Call outcome – one click or keys 1–4</sub></td><td width="50%" align="center"><img src="docs/screenshots/07-dzwonienie-na-macu.png" alt="Calling mode on a MacBook"><br><sub>Calling mode on a MacBook</sub></td></tr>
  <tr><td width="50%" align="center"><img src="docs/screenshots/08-klient-z-map.png" alt="New client from Maps (⌘V)"><br><sub>New client from Maps (⌘V)</sub></td><td width="50%" align="center"><img src="docs/screenshots/09-realizacje.png" alt="Projects – work phases and deadlines"><br><sub>Projects – work phases and deadlines</sub></td></tr>
  <tr><td width="50%" align="center"><img src="docs/screenshots/10-opieka-abonamenty.png" alt="Maintenance – monthly plans and renewals"><br><sub>Maintenance – monthly plans and renewals</sub></td><td width="50%" align="center"><img src="docs/screenshots/11-statystyki.png" alt="Statistics – revenue, funnel, sources"><br><sub>Statistics – revenue, funnel, sources</sub></td></tr>
</table>

## Features

**Sales pipeline**
- Kanban board with seven stages (to contact → contacted → offer sent → negotiation → in progress → delivered / lost), drag and drop between columns, column totals, lost reason when a deal is dropped on "lost".
- Sortable clients table with filter chips and live counts; search across company, person, city, industry, phone, e-mail and notes (diacritic-insensitive).
- Client inspector: editable details, next step with quick dates, contact history timeline (⌘↩ to save an entry), payments, file attachments (drag from Finder, Quick Look) and quick actions (call, e-mail, website, template).
- Automatic rules: system history entries on every stage change and payment, a 50/50 payment plan on the first win, new leads promoted after the first contact.

**Calling mode** (⇧⌘D)
- Today's queue built automatically: callbacks due today (by time), overdue follow-ups, then new leads that were never contacted.
- One company at a time: large phone number (calls via iPhone/FaceTime with `tel:`), copy button, website, address, notes, a global call script plus client-specific arguments and the last three history entries.
- Outcome with one click or keys 1–4: no answer (next working day, attempt counter), call back (quick times + local notification), interested (offer e-mail from a template in Mail, stage "offer sent"), not interested (reason, stage "lost").
- Undo for five seconds (⌘Z), skip, finish with a session summary.

**New client from Maps** (⌘V)
- Copy a business card from Google Maps or Apple Maps and press ⌘V outside a text field – a preview sheet shows the recognised name, address, phone, website, category and map link.
- Parser for Polish phone formats, addresses (postal code, street prefixes), ratings, opening hours and categories; Apple Maps URL parameters; short Google links resolved and completed with `MKLocalSearch`.
- Duplicate warning (same phone number or a very similar company name).

**Projects and maintenance**
- Projects in progress: work phase in one click (brief → design → client approval → deployment → published), deadline highlighting (overdue / less than three days), amount and payment status, checklist. Publishing offers a move to maintenance.
- Maintenance: published URL, monthly fee and start date, domain and hosting renewal dates with reminders 14 days ahead, last update and notes; total monthly recurring revenue at the top.
- Moves between prospects, projects and maintenance from the client card, the context menu or by dragging a client onto the sidebar – each move is written to the history.

**Insight and communication**
- Dashboard: monthly earnings with month-over-month change, weighted pipeline forecast, active clients, unpaid amount, overdue / today / this week to-dos, six-month revenue chart, recent activity, overdue payments banner.
- Statistics: revenue for 6/12/24 months, conversion funnel, best lead sources, 14-day activity against the daily goal, lost reasons, packages sold.
- Message templates with variables (`{osoba}`, `{firma}`, `{strona}`, `{miasto}`, `{pakiet}`, `{cena}`, `{moje_imie}`) and a rich-text e-mail signature, sent through Mail.

**System integration**
- Local notifications: morning summary, next-step reminders, exact-time callbacks, renewal reminders.
- Dock badge with due tasks, menu bar extra with today's tasks and quick add.
- JSON export/import (with attachments), CSV export for Excel/Numbers, automatic daily backups (last 30 kept), sample data for a quick tour, light/dark theme.

## Tech Stack

| Area | Technology |
|---|---|
| Language | Swift 5 |
| UI | SwiftUI (`NavigationSplitView`, `Table`, `inspector`, `MenuBarExtra`), Swift Charts |
| Persistence | SwiftData (lightweight migration, cascade deletes, external storage for attachments) |
| State | Observation (`@Observable`) |
| macOS frameworks | AppKit interop (rich-text editor, `NSSharingService`, key event monitor), UserNotifications, MapKit, Quick Look, UniformTypeIdentifiers, `os.Logger` |
| Tests | XCTest – 100+ unit tests for the service layer |
| Dependencies | None (no third-party packages) |

## Architecture

```
CashDesk/
├── App/            entry point, scenes, menu commands, runtime flags, logging
├── ViewModels/     AppState (UI coordination across scenes), CallModeModel
├── Models/         SwiftData models and enums (persisted as raw values)
├── Persistence/    ModelContainer factory, preview data
├── Services/       business logic: pure, testable types (queue, parser, metrics, backups…)
├── Utilities/      Polish formatting, plural rules, dates, settings keys
├── DesignSystem/   Theme (single source of colours and spacing) and reusable components
├── Views/          screens split into small files, one folder per feature
└── Resources/      asset catalog (colours with light/dark variants, logo, app icon)
CashDeskTests/      unit tests for Services
Config/             entitlements and xcconfig files
Branding/           brand kit – source of the asset catalog
Scripts/            asset generator, Linux test harness, promo screenshot generator
```

- **Views hold no business rules.** They call services such as `ClientService`, `CallOutcomeService`, `EngagementService`, `MapsCardParser`, `MetricsService` or `BackupService`.
- **Services are deterministic**: they take `now` and `calendar` as parameters, so tests can pin the date and time zone.
- **Layout safety**: split-view columns use fixed minimum widths and nothing measures the window, which prevents AppKit constraint-update loops.
- **Debug-only tooling** (`#if DEBUG`): a promo-screenshot generator that runs the real windows on in-memory demo data.

## Getting Started

**Requirements:** macOS 14 Sonoma or later, Xcode 16 or later (the project uses folders synchronised with the file system). No API keys are needed.

1. Clone the repository:
   ```bash
   git clone https://github.com/BuczkowiczOliwier/cashdesk.git
   cd cashdesk
   ```
2. *(Optional)* Set your signing team. The project signs to run locally by default; to use your own team, copy the example config and fill in `DEVELOPMENT_TEAM`:
   ```bash
   cp Config/Local.example.xcconfig Config/Local.xcconfig
   ```
   `Config/Local.xcconfig` is ignored by git, so your Team ID never ends up in the repository.
3. Open `CashDesk.xcodeproj`, select the **CashDesk** scheme and **My Mac**, and press ⌘R.
4. On the empty dashboard click **"Wczytaj przykładowe dane"** (load sample data) to explore the app with about 20 fictional businesses.
5. Run the tests with ⌘U, or from the terminal:
   ```bash
   xcodebuild -scheme CashDesk -destination 'platform=macOS' test
   ```

The models and services can also be compiled and tested on Linux (Docker, `swift:6.0`) with a small SwiftData stand-in: `Scripts/linux_check.sh`.

## Roadmap

- iCloud sync with CloudKit (the new model fields are already optional; unique constraints still need to be relaxed).
- iPhone companion app for calls on the go, sharing the models and services.
- Invoice generation (PDF) from the payment plan.
- English localisation with a String Catalog.
- GitHub Actions workflow running the unit tests on every push.

## Author

**Oliwier Buczkowicz** – [LinkedIn](https://www.linkedin.com/in/oliwier-buczkowicz-08052344a/) 

## License

Released under the [MIT License](LICENSE).
