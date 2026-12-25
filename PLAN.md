# Real Estate Portfolio Manager – Plan

## Decisions so far
| Topic | Decision |
|---|---|
| Portfolio size | 1–5 properties |
| Country / region | Czech Republic only for now; Czech law is the initial ruleset, but nothing is hard-coded (see Jurisdiction rules) |
| Currency | Default CZK. Each property's currency comes from its jurisdiction ruleset; invoices and payments store their own currency |
| App type | Web app, self-hosted on your own VPS |
| Stack | Ruby on Rails + PostgreSQL (see Stack) |
| Ownership | Held personally now; model supports companies and co-ownership later (see Owner / Ownership) |
| Users | You (Admin), property manager (same permissions as Admin, can upload), accountant (read-only, exports, no uploads) |
| First priority | Construction / renovation |
| Later priorities | Contracts, rent, reminders (schema designed now, UI later) |
| Document storage | Google Drive: a single account owned by you; the app accesses it on behalf of all users (manager and accountant never need Drive accounts) |
| VAT | Budgets, quotes and invoices are entered and shown including VAT (gross). VAT is not recoverable for personally owned properties; it is recoverable for company-owned ones (see VAT handling) |
| UI languages | English and Czech, switchable per user |
| Starting data | From scratch; construction projects are just starting, so you'll enter them manually to test Phase 2 (no import needed) |
| Reminders | In-app + desktop scheduled task |

## Design principle: build the whole data model now, the UI in phases
Rewrites usually come from a schema that didn't anticipate later modules. So all core entities below are modelled up front, and only the Construction UI ships first.

## Jurisdiction rules (configurable, not hard-coded)
Czech law is the first ruleset, but the country-specific rules live in data/config and not in code:
- **Property.country** drives which ruleset applies; each Property can differ.
- **Ruleset (per country)** holds VAT rates and rules, rent indexation method, deposit limits, notice period defaults, service-charge settlement rules, tax/reporting deadlines, and default currency and locale.
- Reminders, rent calculations and contract templates read from the ruleset by property country. Adding a country means adding a ruleset, with no code changes.
- Currency, date and number formats, and UI language are settings, not constants.
- Czech rules to be encoded as the first ruleset: to be verified against current law before use, since I'm not a lawyer or tax advisor.

## VAT handling
- **Now:** all amounts (budget lines, quotes, invoices, payments) are entered and displayed **including VAT**. Since VAT isn't recoverable for personal ownership, gross is the true cost.
- **Stored so nothing needs rewriting later:** every invoice and quote line also stores the VAT rate and the VAT amount (net = gross − VAT), so net figures can be computed without re-entering data.
- **Recoverability is a property of the Owner, not hard-coded:** the Owner record has a `vat_recoverable` flag (false for you as an individual; true for VAT-registered companies). Property reporting follows its current Owner through Ownership.
- **Later (when a company owns a property):** budgets and "actual cost" for those properties switch to **net of recoverable VAT**, with VAT shown as a separate receivable. Switching is a reporting setting that reads the flag; no data migration. Ownership history is respected, so costs incurred before a transfer keep their original treatment.
- VAT rates come from the country ruleset (Czech rates first), so rate changes don't need code changes. Whether a particular company can reclaim VAT should be checked with your accountant.

## Core data model
- **Owner** – the legal owner of a property: type (individual / company), name, tax ID, country, VAT-registered / `vat_recoverable` flag. Currently just you as an individual; companies can be added later without schema changes.
- **Ownership** – links Owner to Property with share % and valid-from/valid-to dates, so co-ownership, transfers to a company, and history are supported. Contracts, loans, invoices and payments reference the Owner, so each entity's finances can be reported separately.
- **Property** – address, country, type, purchase date/price, notes (owners via Ownership)
- **Unit** – belongs to Property (a single house = one unit); size, rooms, status
- **Party** – one table for people/companies; role tags: tenant, contractor, manager, accountant, lender, insurer
- **Document** – file, type, tags, link to any entity (polymorphic: property, unit, project, contract, invoice); permits, plans, photos, inspection reports
- **Contract** – type (lease, loan, insurance, service, construction), parties, start/end, notice period, renewal terms, linked documents
- **Reminder** – due date, source entity, recurrence, status, channel
- **Money tables** (shared by all modules): Invoice, Payment, Category, with currency and VAT fields

### Construction module (Phase 1)
- **Project** – property/unit, scope, status, total budget, start/target end
- **BudgetLine** – project, category, planned amount
- **Quote** – contractor, project, amount, validity, status (requested / received / accepted / rejected)
- **Milestone** – project, phase, planned vs actual dates, depends-on, status
- **Invoice / Payment** – linked to a project, budget line and contractor; paid vs outstanding; retention/holdback; VAT
- **Warranty** – contractor, item, expiry (auto-creates a reminder)
- Key views: budget vs actual, timeline/Gantt, quote comparison, document list per project

### Rent module (Phase 3)
- **Lease** (a Contract subtype) – unit, tenant(s), rent, service charges, deposit, indexation rule
- **RentCharge** (expected, monthly generated) vs **Payment** (received) → arrears
- Indexation, deposit tracking, annual service-charge settlement

## Roles and access
- **Admin** (you) – full access; access can later be scoped per Owner entity, e.g. an accountant for one company only
- **Property manager** – same permissions as Admin, including uploading and editing documents, invoices and all other data
- **Accountant** – read-only on invoices, payments, rent; can export (CSV / PDF); cannot upload or edit anything
- All changes written to an audit log.

## Reminders
- Generated from data: contract notice deadlines, warranty expiries, milestone due dates, unpaid invoices, rent indexation dates, insurance renewals
- In-app inbox with due / overdue states
- Desktop scheduled task checks daily and summarises what needs attention

## Phases
1. **Foundation** – auth/roles, Property/Unit/Party/Document, hosting, backups
2. **Construction** – projects, budget vs actual, quotes, milestones, invoices, documents, warranties
3. **Contracts and reminders** – contract register, notice periods, reminder engine
4. **Rent** – leases, charges, payments, arrears, indexation, deposits
5. **Reporting** – portfolio dashboard, accountant exports, yearly summary

## Stack (decided: Ruby on Rails, self-hosted on your own VPS)
Rails is the simplest fit here, so I'm not suggesting an alternative. This app is mostly forms, tables, roles, files and scheduled jobs, which Rails has built in.
- **Rails 8** with server-rendered pages (Hotwire); no separate frontend app
- **Languages:** English and Czech from day one using Rails i18n. All UI text goes in locale files (`en.yml`, `cs.yml`), never hard-coded; each user picks a language; dates, numbers and CZK formatting follow the locale. User-entered content (project names, notes) is stored as typed and not translated.
- **PostgreSQL** on the same VPS (SQLite would also work for 1–5 properties, but Postgres is safer for concurrent users and future growth)
- **Auth and roles:** Rails built-in authentication plus a small roles layer (Pundit); audit log via a gem such as PaperTrail
- **Documents:** Google Drive API using a service account or OAuth for your single account; the `Document` record stores the Drive file ID
- **Background jobs and reminders:** Solid Queue and recurring jobs (no Redis needed); daily job generates reminders
- **Deployment:** Kamal or Docker Compose on the VPS, with HTTPS (Caddy/Let's Encrypt)
- **Jurisdiction rulesets:** stored as YAML/DB records loaded by the app
- **Backups:** nightly encrypted `pg_dump` copied off the VPS (e.g. to your Drive or another provider); test restores periodically
- Contracts and tenant data are personal data (GDPR): encrypted disk and backups, HTTPS only, secrets outside the repo

## Open questions
None at the moment. The plan is ready for Phase 1.
