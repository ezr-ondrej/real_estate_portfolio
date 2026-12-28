# Real Estate Portfolio

Rails 8 + PostgreSQL app for managing a small property portfolio. See `PLAN.md` for the full plan and decisions.

**Status: Phase 1 (foundation) is written but has NOT been run yet.** It was written in an environment without
internet access, so expect to fix small things on first boot. Run `bin/rails test` first.

## What Phase 1 contains

- Login, three roles: **admin** and **manager** (full access, incl. uploads) and **accountant** (read-only)
- Properties, units, owners (individual or company, with a `vat_recoverable` flag), ownership history with % shares, contacts (tenants, contractors, ...)
- Documents on properties, units, contacts and owners; stored in your Google Drive and proxied through the app
- Country rulesets stored as data (Czech first), currency taken from the property's country
- English and Czech UI (per-user), all text in `config/locales/{en,cs}.yml`
- Change history (audit log) for every create/update/delete

**Phase 2 (construction)**: projects per property/unit, budget lines (all amounts incl. VAT, with the VAT part stored),
quotes with side-by-side comparison, milestones with a timeline, invoices with retention/holdback and payments
(derived status: unpaid / partly paid / overdue / retention held / paid), warranties, and documents on projects,
quotes and invoices. After pulling this update run `bin/rails db:migrate`.

Not yet built (later phases): contracts, reminders, rent, reporting, backups job, password self-service.

## First-time setup

Requirements: Ruby 3.4 (see mise.toml), PostgreSQL running locally.

```bash
cp .env.example .env     # then edit ADMIN_EMAIL / ADMIN_PASSWORD
export $(grep -v '^#' .env | xargs)
./bootstrap.sh           # generates the Rails skeleton around these files, bundles, migrates, seeds
bin/rails test
bin/rails server
```

`bootstrap.sh` runs `rails new` in a temp folder and copies the stock files in **without overwriting** anything already
here, so this folder's `Gemfile`, routes, models, views and locales win.

## Google Drive

Leave the `GOOGLE_*` variables empty in development and files are kept on local disk. For production you need:

1. A Google Cloud project with the Drive API enabled and an OAuth client (type: Desktop or Web).
2. A refresh token for the Drive account that owns the documents (scope `https://www.googleapis.com/auth/drive`).
3. A root folder in that Drive; put its ID in `GOOGLE_DRIVE_ROOT_FOLDER_ID`. The app creates subfolders per property / unit / contact / owner.

The app uploads and downloads on behalf of users, so the manager and accountant never need Drive access.

## Properties and units

Units no longer have their own pages. A property page shows its units (status, area, rooms, current tenant, edit/delete) and
their documents. A property of type **apartment** is a flat: it automatically gets exactly one unit, the property page shows that
unit's details in place of a unit list, and leases, projects, income, expenses and utility contracts for the flat pick the unit up
automatically. After pulling this update run `bin/rails db:migrate`; it creates the unit for existing flats and attaches it to existing records.

## Leases, rent and bank matching

Rent is **not typed in**. Set up a *lease* (tenant, unit, start/end, monthly rent, service charges, due day, deposit,
variable symbol, indexation) and the app generates one rent charge per month, pro-rating partial months. Charges are
refreshed whenever a lease is saved and whenever the dashboard, leases or finance pages load; you can also run
`bin/rails runner 'RentChargeGenerator.sync_all'` from cron.

- **Indexation:** fixed yearly percentage is applied automatically (never earlier than 12 months after the start);
  inflation-based leases show a reminder and you add the new rent as a *rent change*. Changes apply from a month onward;
  months that already have payments are never rewritten.
- **Payments:** bank transactions (table `bank_transactions`) are matched to a lease by variable symbol, then by the
  tenant's account number, and applied to the oldest unpaid charge first. Unmatched payments appear on the *Bank* page
  where you can assign or ignore them. You can also add a payment by hand on a charge.
- **ROI:** rent income comes from the lease charges (counted when due, so unpaid rent is still shown but flagged as overdue).
  Service-charge advances are not counted as income. Manual *Income* is only for other income.
- **Pairing by hand:** open a payment on the *Bank* page to pair it with rent charges yourself: pick the lease, split the amount
  over the months it paid (one payment over several months), or open a charge on the lease page and apply several payments to it
  (several payments for one month). Use it when the payer used a wrong or missing variable symbol; tick "remember account" and the
  next payments from that account pair automatically (a lease can hold several payer accounts). Payments can be released
  (unpaired), re-paired or ignored. A payment you touched by hand is never re-allocated automatically.
- **Automatic matching order:** variable symbol, then payer account, then payer name (each only if it identifies exactly one lease);
  the money goes to the oldest unpaid month first.
- **Bank import:** Air Bank has no personal API (its API is limited to licensed PSD2 providers), so you export your account
  movements as CSV from internet banking and upload them on *Bank → Import bank statement*. Only incoming payments are stored;
  re-uploading the same or an overlapping period is safe. Column names are recognised by alias (Czech/English); the layout was
  written without a real Air Bank sample, so if an import says a column is missing, send the header line (no data) to extend the aliases.
- **Not built yet:** deposit return, lease renewal and end-of-notice reminders.
- After pulling this update run `bin/rails db:migrate`.

## Utilities (contracts in your name, resold to tenants)

Under **Utilities** you keep the supply contracts in your name (electricity, gas, water, heating, waste, building fund, ...):
supplier, contract number, start/end, the **monthly advance** you pay, and whether the cost is passed on to the tenant.

- **Advances:** calculated from the contract (no need to enter 12 payments a year). When the supplier changes the advance,
  add an *advance change* from that month on.
- **Yearly bills:** enter the supplier's bill with its period and the real cost. *Advances paid* is calculated from the monthly
  advances if you leave it empty; the **balance** (refund or amount you owe) is advances minus real cost. Mark when the difference was settled.
  You can store consumption (kWh, m³) and attach the PDF. Bills of one contract must not overlap.
- **Estimates:** until a bill arrives, the cost of unbilled months is estimated from the monthly advance (marked with *).
  A warning appears when no bill has been entered for 13 months.
- **Utilities page:** per property and year: advances paid, real cost, difference per contract, the part passed on to tenants,
  the tenants' service-charge advances (from the leases) and your net cost so far.
- **ROI:** utilities count as your cost *after* the tenants' advances, only for properties that have utility contracts. Do not also enter
  them as expenses. The tenants' yearly settlement (extra payment or refund between you and the tenant) is not modelled yet.
- After pulling this update run `bin/rails db:migrate`.

## AI agent interface (MCP)

The app has an MCP server at `POST /mcp` (Streamable HTTP, stateless) so an AI assistant such as Claude can help manage the portfolio.
Create a token as admin under **AI agents** (shown once, only a digest is stored; revoke any time). Two access levels:

- **Read-only:** look at and calculate everything.
- **Read and create drafts:** additionally create reminders, settlement drafts and project plans (status *planned*).

Neither level can issue or settle statements, edit or delete records, change rent, contracts or payments. Everything an agent creates carries
its token name in the audit log. Tokens can expire, requests are throttled (300/min) and a foreign browser `Origin` is refused
(set `MCP_ALLOWED_ORIGINS=https://host1,https://host2` to allow specific ones).

Connect it (the app must be served over HTTPS): in Claude add a custom connector / remote MCP server with the URL `https://<your-host>/mcp` and the header
`Authorization: Bearer rep_...`. Claude Code: `claude mcp add --transport http portfolio https://<your-host>/mcp --header "Authorization: Bearer rep_..."`.

Tools: `attention_list` (overdue rent, leases ending, rent indexation, loan fixations, missing utility contracts and bills, unprepared yearly settlements,
warranties, late milestones, unpaid invoices, unmatched bank payments, due reminders), `portfolio_overview`, `list_properties`, `get_property`,
`property_finance`, `list_leases`, `get_lease`, `rent_status`, `list_bank_transactions`, `utility_coverage`, `list_utility_contracts`, `utility_costs`,
`calculate_settlement` (preview, saves nothing), `list_settlements`, `list_projects`, `get_project`, `list_reminders`; with a draft token also
`create_reminder`, `complete_reminder`, `create_settlement_draft`, `create_project_plan`, `create_utility_contract`, `create_utility_bill`
(create-only and idempotent: they never edit or delete existing records; new contracts and bills carry the token name in the audit log). Prompts: monthly review, yearly utility settlement, renovation plan.
Reminders are a new list (nav *Reminders*); due ones show on the dashboard. Run `bin/rails db:migrate`.

Safety notes: text from your data (notes, bank messages) reaches the agent, so keep draft tokens for agents you trust and review what they create;
the agent cannot spend money or send anything. Bank account numbers and payer accounts are not exposed.

## Utilities per property and unit

Utilities are managed on the **property page** (section *Utilities*): a grid with one row per service and one column per unit
(a flat has a single column; multi-unit properties also get a *Whole property* column).
Required services: electricity, waste, water and sewage, gas. Optional (only when supplied centrally): heating, hot water.
Each cell is one of: an active **contract** in your name (click to open it), **handled by tenant**, **not applicable**, or a red
**Missing contract** with one-click buttons *Add contract*, *Tenant handles it* and *Not applicable*.
A contract or marker without a unit covers all units. A service handled by the tenant needs no details: it has no advances and no
settlement, because only your contracts take part in the cost allocation. An ended contract counts as missing again.
The main *Utilities* page is the overview: missing services per property at the top, then yearly costs and net cost per property.
Run `bin/rails db:migrate` (adds `utility_arrangements`).

## Passing utility costs on to tenants (yearly settlement)

**What the tenant pays:** on the lease, list the monthly advance per service (heating 1,500, water 400, ...) and from which month.
The monthly service charge is their sum. Services a tenant pays straight to the supplier are simply not listed. Without a list the
lease's single service-charge amount is used and the settlement has one line for everything.

**How a property-wide bill is divided** (set on each utility contract; a contract in the name of one unit, or a property with a single unit, goes 100% to that unit):
floor area, number of persons (set on the lease), equally per unit, fixed percentages per unit, or sub-meter consumption entered on the bill.
The cost is divided day by day: bill amount / bill days, split between the units, charged to the lease running there that day.
**Vacant days stay with you.** Days without a supplier bill yet are estimated from the monthly advance and flagged.

**The settlement:** on a lease choose *Prepare yearly settlement* (default: last calendar year). The app builds a draft per service:
the tenant's share of the real cost, the advances charged, the advances paid (payments count towards rent first, the rest as advance)
and what the tenant still owes (or what you refund). Check it, correct lines if needed, *Recalculate* after adding bills, then *Issue*.
The statement page is print-ready (Print button) and includes how each contract was divided plus suggested new monthly advances.
When the difference has been paid or refunded, mark it settled.

Issued settlements correct your own utility cost on the Utilities page and in the ROI (real cost share minus advances charged), so
a year with under- or over-charged advances is no longer misleading. Not built yet: paying the difference through bank matching
(mark it settled by hand), and settlements for tenants who left mid-year are covered by the period but not by a special workflow.
After pulling this update run `bin/rails db:migrate`.

## Property value and return to date

Add the property's **value** (own estimate, bank or expert appraisal, ...) with a date from the property page or its finance page; keep
adding new values over time. The latest value up to today is the *current value*. It feeds the ROI:

- **Growth since purchase** (amount, %, and per year after the first year) and a reminder when the latest value is over a year old.
- **ROI to date** = (net operating income earned so far + current value - invested) / invested. With a loan also the return on your own
  money to date, your equity now (value minus loan balance) and the cash left if sold today (after the selling costs from the ROI assumptions and the loan).
- The yearly projection of the value now starts from the current value (otherwise from the amount invested).
- The Finance page and dashboard show the portfolio value and equity (properties without a value are left out and counted).
- The old *current market value* field of the ROI assumptions is gone: `bin/rails db:migrate` moves existing values here as valuations.

## Loans and cashflow

Add a **mortgage / loan** to a property: lender, amount borrowed, drawdown date, final maturity, interest rate, monthly payment,
payment day and the end of the rate fixation. Monthly payments are *calculated*, not typed in: the first instalment is the month
after drawdown, interest each month is balance x rate / 12, and the rest of the payment reduces the balance. When the rate or payment
changes (e.g. after the fixation ends) add a *rate change* from that month on. If the estimated balance drifts from reality, enter the
confirmed balance from a bank statement (with its date) on the loan and the schedule restarts from it. A warning appears
six months before a fixation ends. Attach the loan contract to the loan.

- **Cashflow** = net operating income (rent minus operating costs and net utilities) minus loan payments, over the last 12 months,
  before income tax and capital expenses. Shown per property, in the Finance page totals and on the dashboard (monthly cashflow,
  monthly loan payments, loan balance per currency), together with debt-service coverage (NOI / payments) and cash-on-cash return
  (cashflow / your own money = invested minus loans).
- **Projection:** for properties with loans the yearly projection adds loan payments, cashflow and remaining balance, and
  shows the return on your own money (cumulative cashflow + sale value after costs - remaining loan - own money).
- Interest/principal split and balance are estimates. Early repayments: enter the confirmed balance after the repayment.
- After pulling this update run `bin/rails db:migrate`.

## Finance and projected ROI

The **Finance** page lists every property with money invested, income and operating expenses for the last 12 months,
net operating income, gross and net yield, and projected annual ROI. Open a property for the detail: breakdown of what
was invested, a year-by-year projection, total ROI, payback year and estimated sale value.

- **Invested** = purchase price + construction invoices + expenses categorised "capital improvement". Everything else is an operating expense.
- **Projection** uses the property's *ROI assumptions* (expected rent, occupancy, expenses, yearly growth, value growth, selling costs, horizon). Defaults are neutral (no growth). Without assumptions it extends the last 12 months.
- **VAT:** amounts include VAT, except for properties whose current owners can all reclaim VAT (then amounts exclude VAT).
- Not included: loan financing, income tax, inflation. Rent will later be generated from leases (rent module); until then enter income by hand.
- After pulling this update run `bin/rails db:migrate`.

## Browsing existing Drive files

Admins and managers get a **Google Drive** page that browses the connected root folder (subfolders included). Any file
there can be linked to a property, unit, project, quote, invoice, owner or contact. Linking only stores a reference:
the file is never moved, changed or deleted in Drive, even if you later delete the document in the app. Google Docs/Sheets
files are shown to users as PDF exports. Only files inside the root folder can be linked. After pulling this update run `bin/rails db:migrate`.

## Notes and known gaps

- The manager role has the same rights as admin, including managing users (as requested in the plan).
- The Czech ruleset values in `db/seeds.rb` (VAT 21%/12%, deposit limit 3 months' rent) are flagged `verified: false`; check them against current law.
- Rulesets can be edited in the UI only for name/currency/language; the JSON `data` is changed via seeds or the console for now.
- Downloads load the whole file into memory (fine up to the 50 MB upload limit).
