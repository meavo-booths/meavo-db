# Data model — meavo-db

The canonical schema lives **in this repo**: `prisma/schema.prisma` (255 models, 103 enums at v0.103.0; 243 and 99 at v0.101.0; 231 and 97 at v0.100.0, whose per-table inventory with production row counts is [audit/tables-2026-11.csv](audit/tables-2026-11.csv)). This is the only repo allowed to alter the shared MEAVO Neon Postgres database; every app repo consumes it read-only via the `@meavo/db` git dependency and runs `prisma generate` only.

Pinned version: apps pin a git tag, e.g. `"@meavo/db": "git+https://github.com/meavo-booths/meavo-db.git#v0.13.0"` — current version in `package.json`.

## Domains (schema sections)

The schema is organized by owning app with `// ---- <Domain> (owner: <app>) ----` comments. Owners write their tables; other apps may read but write only through the owner app.

| Schema section | Owner app | Representative models |
|----------------|-----------|-----------------------|
| Identity & access | gateway | `User`, `Account`, `Team`, `TeamSubgroup`, `TeamMember`, `GatewayUserImportReceipt`, `ToolCard`, `ToolCardAccess`, `LoginThrottle` |
| HR & documents | gateway | `Employee`, `EmployeeSalaryHistory`, `EmployeeCommission`, `HrEarning`, `HrEarningAllocation`, `DocumentTemplate*`, `GeneratedDocument`, `SignatureRequest`, `LibraryAsset`, `LibraryVideo`, `UsefulLink`, `GatewaySheetRecord` |
| Vacation tracking | hols | `VacationRequest`, `UserAllowance`, `PublicHoliday` |
| Assembly | assembly | `Assembly`, `AssemblyPartner` (incl. `phone`), `Questionnaire*`, `QuestionnaireSubmission` (incl. `notes`), `SubmissionEdit`, `Resource*`, `SheetImportState` |
| Sales | sales | `Product`, `ProductFamilyInfo`, `Client`, `ClientLabel`, `ClientLabelAssignment`, `ClientEvent`, `ClientEventReceipt`, `ClientMergeAudit`, `Deal`, `DealLabel`, `DealLabelAssignment`, `DealLabelApprovalRequest`, `QuoteLineItem`, `BoothUnit`, `QuotePdfTemplate`, `QuotePdfMarketDefault` |
| Sales payments | sales | `SalesPayment`, `SalesPaymentWindow`, `SalesPaymentSync` |
| HubSpot integration | sales | `HubSpotMarketingSync`, `HubSpotMarketingForm`, `HubSpotMarketingSubmission`, `HubSpotLostReason`, `HubSpotDealSnapshot`, `HubSpotCampaignSyncState` |
| Sales daily priorities | sales | `SalesRepIdentity`, `SalesPrioritySettings`, `SalesPriorityRun`, `SalesPriorityWorkItem`, `SalesOpportunitySnapshot`, `SalesCrmSnapshot`, `SalesCompanyResearch`, `SalesPriorityRecommendation`, `SalesPriorityFeedback` |
| Sales forecasts | sales | `SalesForecastSettings`, `SalesForecastRun`, `SalesForecastManualRun`, `SalesOpportunityForecastRun`, `SalesOpportunityForecastItem`, `SalesOpportunityQualification`, `SalesOpportunityQualificationEvent` |
| Sales revenue targets | sales | `SalesRevenueTarget` |
| Xero integration | sales | `XeroMarketThemeMapping`, `XeroMarketTaxMapping`, `XeroMarketAccountMapping`, `XeroMarketTaxAccountMapping`, `XeroUsStateMapping`, `XeroIntegrationSettings` |
| Notifications | gateway | `NotificationOutbox`, `NotificationDelivery`, `NotificationEventSetting`, `Notification`, `UserNotificationPreference`, `AppAnnouncement` |
| Manufacturing / MRP | mrp | `MrpDocument`, `MrpLineItem`, `MrpMaterial`, `MrpManufacturingBatch`, `MrpBatchUnit*`, `MrpElementBomLine`, `MrpRecipeVersion*`, `MrpElectric*`, `MrpStock*`, `MrpSheetSyncLog`, ... |
| Factory floor + planning | factory | `FactoryStation*`, `FactoryProduction*`, `FactoryPlanning*`, `FactoryDevice`, `FactoryCnc*`, `FactoryWorker`, `FactoryPallet*`, `FactoryModelPanelEffort`, `FactoryPanelOrder*` (the last four groups were runtime DDL in the Factory app until [add-factory-floor-tables.sql](../scripts/add-factory-floor-tables.sql)) |
| RP spare parts / panels | rp | `RpRequest`, `RpLineItem`, `RpInternalProductionRow`, `RpSheetSyncOutbox`, `RpLifecycleEvent`, ... |
| Clock-In | clock | clock-in / time-tracking models (see `scripts/add-clock-tables.sql`) |
| Task management | tasks | `TaskWorkspace`, `TaskBoardColumn`, `Task`, `TaskAssignee`, `TaskExternalLink`, `TaskComment`, `TaskAttachment`, `TaskIntegration`, `TaskUserSettings` |
| Feature requests | requests | `FeatureRequest`, `FeatureRequestVote`, `FeatureRequestAttachment` (`FeatureRequestType`, `FeatureRequestImportance`) |
| Partner stock | stock | `StockPartner`, `StockPartnerVisit` (stock quantities stay in the Ops Google Sheet) |
| Physical booth inventory | inventory | `BoothFamily` and `ProductionBatch` (shared masters, see below), `InventoryUnit`, `InventoryWarehouse*`, `InventoryPallet*`, `InventoryDemand*`, `InventoryAllocation`, `InventoryExportLine`, `InventoryTransfer*`, `InventoryIntegrationEvent`; also the only writer of `BoothUnit.inventoryUnitId/serialCode/inventorySyncedAt` (full contract in [inventory-v1.md](inventory-v1.md)) |
| Zeron material checker | zeron-material-checker | `ZeronSheetState`, `ZeronImportRun`, `ZeronImportedTab`, `ZeronDeliveryRow`, `ZeronAcceptedUnitCost` (the app keeps its own local schema and never pushes it; MRP reads `ZeronDeliveryRow` with raw SQL) |
| Dev backlog | dev | `BacklogFamily`, `BacklogApp`, `BacklogItem`, `BacklogItemRelation`, `BacklogLink`, `BacklogComment`, `BacklogAttachment`, `BacklogSubscriber`, `BacklogActivity`, `BacklogOverviewPreference`, `BacklogItemOwner` (engineering backlog at dev.meavo.app) |
| Showrooms | showroom | `Showroom`, `ShowroomBooth`, `ShowroomNotifyUser`, `ShowroomCheck`, `ShowroomBooking`, `ShowroomSetting` (partner showrooms, the booths on site, who is notified, check-ups, visit bookings and app settings at showroom.meavo.app) |
| Warehouse operations | depot | `DepotWarehouse`, `DepotWarehouseAccess`, `DepotPalletAuditLog`, enums `DepotModule`, `DepotWarehouseRole` (warehouses, their modules, who sees them, and who changed which pallet at depot.meavo.app) |

The full authoritative matrix is in [README.md](../README.md) § Table ownership.

## Entity relationship (identity spine)

```
User ──< TeamMember >── Team
 │ ──< Account                      (OAuth)
 │ ──< ToolCardAccess >── ToolCard  (per-app access gating, kind APP_ACCESS)
 │ ──< VacationRequest / Deal / Task / Mrp* / Rp* ...   (domain FKs from every app)
```

All satellite domains foreign-key to the shared `User` / `Team` — never duplicate identity tables.
Historical Sales priority recipient/actor IDs are the deliberate exception:
their dated records survive account deletion and do not represent live access.
Known departures recorded by the 5 November 2026 audit ([database-audit-2026-11.md](database-audit-2026-11.md)):
`ClockWorker.userId` is optional, `AssemblyTeamMember` has no `User` link,
`AssemblyPartner` and `StockPartner` carry their own credentials, and
`Deal.createdByUserId`, `DealAuditLog.actorUserId`, `RpRequest.userId` (which
holds an e-mail address) and the Factory `crewWorkerId*` columns are scalar ids
without a relation.

### Team subgroups and user imports

`TeamSubgroup` is an optional organizational label inside one existing team.
Its name is unique within that team; another team may reuse the same name.
`TeamMember.subgroupId` is nullable and its composite foreign key with `teamId`
guarantees the subgroup belongs to the membership's team. Existing memberships
stay unassigned. Subgroups do not grant tool access, change team roles or holiday
allowances, or create a separate approval boundary. Gateway may rename a subgroup
but does not reparent it. An assigned subgroup cannot be deleted; move or clear
its memberships first. A team change must clear or replace the old subgroup.

`GatewayUserImportReceipt` records a successful Gateway import in the same
transaction as its writes. Its client-generated request ID, acting user and
request hash let Gateway return the original result after a lost response,
without repeating salary entries, resetting generated passwords or enqueueing
notifications twice. The JSON result contains only safe row statuses and counts;
never store uploaded CSV contents, payroll values or plaintext credentials.
Gateway must verify the acting user and request hash before returning a receipt.

Apply `scripts/add-team-subgroups.sql` after reviewing the schema diff and
verifying the environment. It is additive, transactional and safe to rerun.
Older consumers can keep reading teams and memberships without selecting the
new nullable column. Older code that replaces a membership drops its subgroup,
so Gateway must preserve or explicitly clear subgroup assignments when changing
teams. Roll back application code without dropping these tables or the column;
keep imported user/HR data and receipts intact. Any production SQL or package
publication requires separate approval under `RELEASE_POLICY.md`.

### Tool-scoped access roles

`ToolCardAccess.role` uses `ToolAccessRole` (`MEMBER`, `ADMIN`) and defaults to
`MEMBER`. Adding the column does not promote anyone, including existing
company-wide admins. Gateway exposes and edits this role for Sales only, from
both user access and tool access management. Other tools retain their existing
membership behavior. Removing membership removes its role; regranting without an
explicit role creates a `MEMBER`. Gateway must preserve roles on retained rows
when editing unrelated access.

`User.systemRole = ADMIN` remains the existing company-wide **Super Admin**.
A Sales tool `ADMIN` is not a Super Admin: Sales grants only won-deal line editing
and team generated-priority history review. AI configuration, usage/costs and
permission management remain Super Admin-only. The apps enforce capabilities
server-side and require current Sales membership even for Super Admins; this
enum alone does not authorize a request.

## Naming & style

- PascalCase models, camelCase fields, `cuid()` string IDs, `SCREAMING_SNAKE` enum values.
- Domains ported from legacy systems (RP, some MRP/Factory tables) keep their original snake_case table names via `@@map` / `@map` — keep that mapping intact when editing them.
- New models go inside their owner's `// ---- ... ----` section; a new app gets a new section at the end plus a row in README's ownership table.
- New satellite apps also need: a `ToolCard` seed in gateway (kind `APP_ACCESS`, stable `seed-<app>-tool` ID) and notification event types in gateway's event catalog — those live in the gateway repo, not here.

## Applying changes (migration safety)

There is **no Prisma migrations directory**. Follow [RELEASE_POLICY.md](../RELEASE_POLICY.md): test schema changes on an isolated non-production database and review them through `staging` before the release that carries it to production. The commands below are not permission to write to the shared production DB:

1. Edit `prisma/schema.prisma`; `npm run validate`.
2. `npm run diff` — **read the generated SQL**. Anything with `DROP` needs to be understood before going further; a stale or trimmed schema will drop other apps' tables.
3. Additive changes: `npm run db:push`.
4. Destructive or ordering-sensitive changes: write an **idempotent** script in `scripts/` (wrap `CREATE TYPE` etc. in `DO $$ ... EXCEPTION WHEN duplicate_object THEN NULL`), with an `-- Apply:` header, and run `npx prisma db execute --file scripts/<file>.sql --schema prisma/schema.prisma`. See `scripts/add-task-tables.sql` for the pattern, and `scripts/add-booth-identity-links.sql` for guarded foreign keys (`IF NOT EXISTS (SELECT 1 FROM pg_constraint ...)`) and NULL-only backfills.
   CI runs `scripts/verify-sql-replay.sh`: the diff from the base branch must be additive, apart from whole statements in its `REVIEWED` list (each one names the script that performs it and why it cannot lose data), and the scripts listed in it, each applied twice to a database built from the base schema, must produce `prisma/schema.prisma` exactly. Add a new script to that list in the same PR. The same run checks what Prisma cannot see against the inventory (next section).
5. Commit the version/schema changes on `feat/*` and open a PR against `staging`. The release yes (staging → `main`) covers `main` promotion, the release tag and production application (`scripts/apply-sql.sh production`). After the approved package release, prepare dependency bumps through each consumer’s feature-to-staging workflow.

Consumer apps must **never** run `db:push` themselves — their partial schemas would drop everyone else's tables.

## SQL-only objects

`prisma/schema.prisma` cannot declare everything the database holds. Prisma ignores
CHECK constraints, partial and expression indexes, triggers, functions and standalone
sequences, so `prisma migrate diff`, `npm run diff` and step 4 of the replay check stay
silent when one of them is missing or wrong.
[prisma/sql-only-objects.json](../prisma/sql-only-objects.json) is their inventory: one
line per object with its kind, table, name and the definition PostgreSQL prints
(`pg_get_constraintdef`, `pg_get_indexdef`, `pg_get_triggerdef`, `pg_get_functiondef`;
for a sequence its type, range and owning column). At 0.112.0 it lists 98 objects:
76 CHECK constraints, 7 partial unique indexes, 1 expression unique index, 8 triggers
with their 4 functions, and 2 sequences (`BacklogItem_number_seq`, owned by
`BacklogItem.number`, and the standalone `SalesQuoteNumberSeq`). It was written from
production on 14 November 2026 with `scripts/sql-only-objects.mjs`.

**Adding, changing or dropping one.** Write it in an idempotent script with an explicit
name (`ADD CONSTRAINT "Table_rule_check" CHECK (...)` in a `DO` block, `CREATE UNIQUE
INDEX IF NOT EXISTS "Table_rule_key" ... WHERE ...`), list the script in `REPLAY`, and
change the inventory in the same PR: add, replace or delete the object's line. The
failing CI step prints the line to add; `node scripts/sql-only-objects.mjs format` puts
the file back in order. With a disposable local database,
`node scripts/sql-only-objects.mjs dump` prints the whole inventory of `DATABASE_URL`.

**What CI proves** (`scripts/verify-sql-replay.sh` steps 5 and 6, on the throwaway
PostgreSQL service; it runs PostgreSQL 18 like production, because definitions are
compared as the server prints them):

- Step 5. Every SQL-only object the `REPLAY` scripts create on a database built from the
  schema is in the inventory with the same definition. That is 57 of the 98. The other
  41 are unnamed CHECK constraints written inside `CREATE TABLE IF NOT EXISTS` in five
  older Sales scripts (`sales-month-end-forecast.sql`, `sales-forecast-manual-runs.sql`,
  `sales-opportunity-forecast.sql`, `sales-payment-history.sql`, `sales-marketing.sql`).
  The check builds its database from the Prisma schema, so those tables already exist
  and the scripts skip them; the full set of scripts cannot run from an empty database
  either, because the oldest tables were created with `db push`, not by a script. For
  these 41 the step reads the scripts instead of running them and requires a file in
  `scripts/` that defines each one.
- Step 6. The database is rebuilt as it was before the change: the base branch's schema
  plus every object the base branch's inventory records, created from the recorded
  definitions. Every `REPLAY` script then runs once more and the SQL-only objects must
  equal the inventory exactly. A script that drops or alters any of the 98, a new object
  without an inventory line, an inventory line that no replayed script creates, and an
  inventory line deleted without a script that drops the object all fail here.
- A script that is new since the base branch must be listed in `REPLAY` (or in
  `NOT_REPLAYED`, with the reason), so a new script cannot stay outside these checks.

**What CI cannot prove.** It has no access to production or staging. That the 41 older
checks exist there exactly as recorded, and that nobody created or dropped an object by
hand or from an app, is shown only by the comparison below. Not covered at all: unique
constraints that Prisma models as unique indexes, enum value order, column defaults and
anything outside the `public` schema.

**Comparing with production (read-only).** From a meavo-db checkout in the workspace,
with the workspace's guarded helper (one `SELECT` in a read-only transaction; it never
prints the connection string):

```bash
node <workspace>/_shared/tools/prod-read.mjs "$(node scripts/sql-only-objects.mjs sql)" > <output folder>/production-rows.json
node scripts/sql-only-objects.mjs compare --rows <output folder>/production-rows.json
```

`compare` lists the objects production has that the inventory lacks, the inventory
entries production lacks and the definitions that differ, and exits 1 if there are any.
Run it before a release that touches SQL-only objects and again after its production
SQL. For staging, `DATABASE_URL=<staging> node scripts/sql-only-objects.mjs compare`
does the same in a read-only transaction. On 14 November 2026 production held exactly
the 98 objects of the inventory.

## Sales deal collections and labels

`DealLabel.kind` separates `STANDARD` labels from `CAMPAIGN` labels while sharing
the existing assignment table. Apply `scripts/sales-label-campaigns.sql` before
the updated Sales consumer. Existing rows and older writers default to
`STANDARD`; label IDs, assignments, normalization and global name uniqueness
remain unchanged. The reserved `OA Invoice` label is constrained to `STANDARD`.
Campaigns are internal reporting/filter metadata and do not appear on feed cards
or customer documents. New quote variations inherit editable label assignments;
subsequent edits are independent.

Validate the SQL twice against an isolated database. Package/tag publication,
production SQL, and Sales deployment require the separate release approvals in
`RELEASE_POLICY.md`. Old consumers can still read and write their known columns,
but would present campaigns as ordinary labels; create campaign data only after
the updated Sales consumer is deployed. Rollback retains the additive column,
enum and assignments; do not delete campaign data or drop the enum/column.

`Deal.amountCollected` is the cash collected so far on a won deal, in the
invoice currency and excluding VAT (the same basis as the Ops File's "Amount
Collected" column). The Sales app sets it from the Xero payment sync and from
manual payment edits; null means it has not been recorded yet.

`DealLabel` / `DealLabelAssignment` mirror the client label tables: a reusable
catalogue with a case-insensitive unique `normalizedName` (SQL check keeps it
equal to `lower(btrim(name))`) and a composite-key assignment per deal.

## Sales client profiles

`Client.notes` stores shared plain-text notes, initially empty. Custom labels use
the reusable `ClientLabel` catalogue and `ClientLabelAssignment` composite key;
the Sales app trims names and stores the lower-case value in `normalizedName`.
Its unique index prevents duplicate labels regardless of case. Notes, label
assignments, and events are per client and never inherited across the hierarchy.

`ClientEvent` records date-only activity, attribution, and an optional
`Decimal(12,2)` expense with EUR, GBP, USD, or CZK currency. SQL checks require a
nonnegative amount paired with a supported currency, or both fields absent.
Creator/editor names remain as historical attribution when a shared `User` is
deleted; nullable user links use `SET NULL`.

`ClientEventReceipt` reserves a unique server-generated `storageKey` before an
upload and tracks `PENDING`, `READY`, and `DELETE_PENDING` states. The Sales app
validates uploaded metadata before exposing a receipt, and retries failed file
cleanup without dropping its storage key. Soft-deleted events remain until every
receipt has been removed; `RESTRICT` foreign keys block premature event/client
deletion. Only non-deleted events contribute to visible timelines and expense
totals. Cleanup and app authorization are implemented by Sales.

Apply `scripts/client-profile-activity.sql` for this change, including on an
environment already updated with `db push`: Prisma does not express the expense
and normalized-name CHECK constraints. The script is additive, transactional,
and idempotent. Review the live schema diff before applying, then follow the
tagged release and consumer-bump process above.

## Sales client merges

`Client.mergedIntoClientId` is a permanent alias to the retained client. Merged
rows keep their old identity and scalar values for old links, but become
immutable. A later merge can create an alias chain; resolve it in Sales rather
than rewriting earlier aliases. Nullable `mergedByUserId` links the shared user,
and `mergedAt` records retirement. The source has no parent after retirement.

`ClientMergeAudit.id` is the server-created preview UUID and transaction
idempotency key. A unique `sourceClientId` allows one committed merge per source.
The JSON snapshots, explicit resolutions, and transferred record IDs preserve
what was approved; those JSON references intentionally have no foreign keys to
deals or events that may later be cleaned up. Audit updates/deletes and merged
client updates/deletes are rejected. Shared User deletion can only null its
attribution foreign keys. Client deletion is restricted by aliases and audits.

`Deal.xeroRoutingMode` defaults to `FOLLOW_CLIENT`, preserving existing behavior.
`FIXED` requires both the original contact ID and connection key. `UNMATCHED`
preserves the absence of an accounting match without a fallback. Both
`FOLLOW_CLIENT` and `UNMATCHED` require null routing identifiers. Sales captures
the effective routing before moving deals; the database does not call Xero or
change quote/invoice snapshots.

Apply `scripts/client-merge.sql` before the new Sales consumer. It adds columns,
an enum, audit storage, checks, and triggers without rewriting existing rows.
The source is retired last: every deal, contact, label assignment, child client,
and event (including soft-deleted events awaiting receipt cleanup) must already
be moved or removed. Receipt keys and event IDs stay unchanged. The triggers
reject insertion or reassignment to an already merged client; updates that leave
the client ID unchanged continue to work for historical deals and cleanup.

For merge transactions, Sales acquires sorted per-deal advisory locks in
namespace `1819242082`, then sorted profile-contact advisory locks in namespace
`1819242086`, then the client creation/name advisory lock in namespace
`1819242085`, then all affected Client row locks in sorted ID order, then
Deal/Event row locks. Profile-contact operations hold their advisory lock across
external work and local linking, so a merge cannot retire their client between
those steps. Attachment guards use `FOR SHARE` on the target Client
to serialize their active check with retirement. Writers that change an
attachment must follow the same order; triggers protect data integrity but do
not eliminate deadlocks from older writers with a different lock order. Treat a
deadlock or serialization failure as a failed transaction and retry/re-preview
through the application. Receipt cleanup needs only its existing Event lock.

Run `scripts/client-merge-check.sql` only on an isolated database: it creates
transactional fixtures and rolls them back. Validate the migration twice before
the checks; an in-memory PGlite database initialized with the prior Prisma schema
is sufficient for constraint/trigger checks. Real concurrent sessions are still
needed to verify blocking/lock ordering. Follow the release policy for schema,
package, and consumer rollout. Older consumers may write active clients, but
merges must remain disabled until every relevant Sales read/write path supports
aliases. Rollback keeps the additive schema and guards: never remove aliases or
audit evidence to roll an application back.

## Sales daily priorities

`SalesRepIdentity` maps a unique canonical rep name and optional unique HubSpot
owner ID to the existing shared `User`. Mappings default to active and can be
disabled; recommendation ownership must not be inferred from the quote creator.

`SalesPrioritySettings` holds the singleton AI model selection (`id = default`).
The app treats an absent row as the default `gpt-6-sol` profile and creates the
row on its first settings save. `modelProfile` is a validated app catalog key,
not a database enum; the app owns supported model/reasoning/pricing profiles.
`updatedById` retains historical editor attribution without a live User foreign
key. Settings reads and writes require Sales access and the existing company-wide
Super Admin role; the tool-scoped Sales Admin role does not grant AI administration.

`SalesPriorityRun` stores one unique business `runDate`, the input `cutoffAt`,
publication `deadlineAt`, model and prompt version, lifecycle status, and
completion time. The Sales app owns the business timezone and status transitions.
Nullable `modelConfig` freezes the selected model, reasoning and pricing profile
when a run starts. Its contents belong to that run; later settings edits must not
change an in-progress or completed run. The worker resumes using that saved
configuration. Legacy rows remain null and retain the old model/low-reasoning
interpretation; the migration does not rewrite their history. The app enforces
snapshot immutability and the overnight scheduling policy.
`SalesPriorityWorkItem` is a durable queue with a unique `(runId, kind, key)`,
attempt count, retry availability, and a lease token/expiry. `input` and `result`
are versioned JSON payloads; the result may include token usage and cost. Queue
claiming, lease fencing, retry limits, and kind/status validation belong to Sales.

`SalesOpportunitySnapshot` preserves the input evidence captured for one quote
family in a run, including its representative deal and optional recipient. Its
native `familyId`, `dealId`, and `userId` are scalar historical references, not
foreign keys. This preserves the features when a source deal or user is deleted.
Sales starts with the native capture, then saves the exact enriched model input
atomically with a lease-accepted deal assessment; snapshots are immutable after
that finalization. The same scalar policy applies to work-item attribution and
recommendation family/deal references.

`SalesCrmSnapshot` caches the latest enriched payload per HubSpot deal.
`SalesCompanyResearch` caches company facts per normalized website domain, with
fetch/expiry timestamps. Facts must retain source URLs and retrieval evidence;
Sales validates their content and only uses research fresh enough for the run.
These mutable caches do not replace the immutable opportunity snapshots.

`SalesPriorityRecommendation` stores each recipient's ranked daily suggestions
and structured, grounded content. A family occurs at most once per run/recipient;
Sales persists the ranked candidates and displays the first three that remain
eligible, so a closed or dismissed quote can be replaced by the next candidate.
`SalesPriorityFeedback` records `HELPFUL`, `DISMISSED`, or `ACTED` idempotently per
recommendation/recipient/kind; Sales enforces that the authenticated recipient
owns the recommendation. Kinds and statuses remain strings so future app changes
can introduce values without changing a shared Postgres enum.
Each feedback row may carry a nullable free-text `comment` (for example why a
suggestion was dismissed). Sales trims and caps it, and a repeated submission of
the same kind may fill or replace the comment without creating another row.
Comments are rep-authored and untrusted: quote them as data if they are ever
fed back into recommendation prompts.

Recommendations and feedback retain `userId` as a scalar historical identity,
with a nullable frozen `userName`. They have no User foreign key. New Sales
writes save the display name independently of live account relationships,
including `userName` in REP work-item input so empty/failed result groups retain
their recipient label. Existing records are backfilled from the current account
name/email, then saved matching opportunity/work inputs where available. A name
that cannot be recovered remains unknown; history already removed by an earlier
cascade cannot be reconstructed by this migration.

Deleting a run cascades to its work, feature snapshots, recommendations, and
their feedback. Deleting a User still cascades to live identity mappings and
tool access, but preserves priority recommendations, feedback, opportunity
snapshots and work-item attribution. There is no automatic deletion policy.
History shows the original generated ranks/content/feedback, independently of
dismissal, ownership/value changes or deal deletion; it does not prove the rep
viewed a suggestion. Live status belongs in a separate current-state display.

Apply `scripts/sales-daily-priorities.sql` only after reviewing the additive schema
diff and verifying the database target. It creates eight tables, their indexes,
and foreign keys transactionally and is idempotent. No existing columns or data
are changed, so older Sales releases remain compatible. Validate on an isolated
non-production database before production approval, applying the script twice to
check rerun safety. Rollback is to disable the new worker/UI and leave these
additive tables in place; do not drop history as part of an application rollback.
Schema application, a consumed package release, and consumer rollout each follow
the release-policy approval steps above.

Apply `scripts/sales-admin-priorities.sql` after the daily-priorities script and
before Gateway/Sales role and history releases. It adds the tool role and nullable
names, removes only the two destructive User-to-history foreign keys, and
backfills missing names without overwriting frozen labels on reruns. The earlier
daily-priorities script no longer recreates those foreign keys. Verify the schema
diff (one enum, three columns, two foreign-key removals), apply twice on an
isolated database, and test account deletion before staging application. Existing
row IDs, indexes, uniqueness rules and run/recommendation relationships remain.

Older consumers can omit the new fields: memberships default to `MEMBER` and
names remain nullable. Consumers may use parameterized SQL with their existing
approved package pins until the next approved release;
do not publish a production tag merely to test staging. Rollback means reverting
app behavior while retaining schema/history. An older Gateway's delete/recreate
access save may reset retained roles to `MEMBER`; avoid those saves until the
role-preserving version is restored. Never restore cascading history foreign
keys or delete historical rows as an application rollback.

Apply `scripts/sales-priority-settings.sql` before the Sales model-selector
release. It creates the settings table and adds only a nullable `modelConfig`
column to existing runs. The SQL-only `SalesPrioritySettings_singleton_check`
must be applied even if Prisma already created the table. Existing insert paths
remain compatible, and applying the script again preserves the selected profile
and all saved run configurations. Settings SQL writers must supply `updatedAt`;
Prisma manages that timestamp via `@updatedAt`. Roll back app behavior without
dropping the settings table or run history. Staging verification does not require
publishing a package tag, and production migration/tag/app releases each follow
the release-policy approval steps above.

Apply `scripts/sales-priority-feedback-comment.sql` before the Sales release that
writes feedback comments. It adds only the nullable `comment` column to
`SalesPriorityFeedback`; existing rows and older Sales releases (which name their
insert columns) are unaffected, and rerunning it is a no-op. Roll back app
behavior without dropping the column or saved comments.

Apply `scripts/sales-xero-invoice-due-dates.sql` before the Sales release that
writes them. It adds the nullable dates `Deal.xeroInvoiceDueDate` and
`Deal.xeroFinalInvoiceDueDate`: the due date of each linked Xero invoice, set by
Sales when it creates the invoice and refreshed by its Xero payment sync (Xero
is the source of truth, so a date changed there follows). Nothing is backfilled:
existing unpaid deals are filled as the sync reaches them. Sales shows them on
`/numbers/assembled-not-paid`; the Assembly app reads them (never writes) to
fill the Delivery Tracker's "Due date" column. Older app versions ignore the
columns, and rerunning the script is a no-op.

Apply `scripts/sales-payments-override.sql` before the Gateway and Sales
releases that read or write the Payments right. It adds
`ToolCardAccess.paymentsOverride` (NOT NULL, default false, so no existing grant
gains the right) and the nullable `Deal.xeroInvoiceRemovedAt` /
`Deal.xeroFinalInvoiceRemovedAt`. The Payments right is Sales-only and
independent of the Sales role: a holder may override a won deal's payment status
and collected amount even when it is synced from Xero; Super Admins have it
implicitly. Gateway grants it; Sales enforces it server-side. The removed-at
columns are written by the Sales Xero payment sync when Xero reports an invoice
DELETED or VOIDED, and cleared when Sales unlinks that invoice so a replacement
can be created. Rerunning the script is a no-op. Roll back app behavior without
dropping the columns or granted rights.

## Sync / external copies

Several domains mirror rows to Google Sheets or queue side effects; the outbox/state tables live here, the sync code lives in the owning app:

- `NotificationOutbox` / `NotificationDelivery` — satellites enqueue, gateway sends email.
- `RpSheetSyncOutbox`, `RpSheetRowMap`, `SheetImportState`, `GatewaySheetRecord` — sheet sync state for rp / assembly / gateway.
- `InventoryIntegrationEvent` — Sales/Factory transactional producer queue; Inventory consumes idempotently and owns stock/allocations. No physical booth FK points at recreatable Factory units or cascading Sales demand; the links run the other way (Factory, MRP and Sales rows point at `InventoryUnit` with `ON DELETE SET NULL`).

## Inventory V1

The Inventory domain is additive and reuses the gateway `User` and Sales family/
status/payment enums. Apply its scripts in this order through the normal
environment review process, each twice: [add-inventory-v1.sql](../scripts/add-inventory-v1.sql),
[add-inventory-unit-cost.sql](../scripts/add-inventory-unit-cost.sql),
[add-inventory-v2-allocation-rules.sql](../scripts/add-inventory-v2-allocation-rules.sql),
[add-inventory-export-lines.sql](../scripts/add-inventory-export-lines.sql),
[add-booth-unit-inventory-link.sql](../scripts/add-booth-unit-inventory-link.sql).
This is required even after `db push`: the active-allocation partial indexes,
hold expiry limits, pending-allocation rule, package receipt checks and serial
bounds are not expressible in the Prisma schema.

The [domain contract](inventory-v1.md) documents data ownership, transactions,
integration identities, source-version reconciliation, migration and rollback.

## Booth catalogue, batch master and booth identity

Release 1 of the [cross-app data review](cross-app-data-review-2026-11.md)
(section 6) joins the parallel copies of booth models, batches and physical
booths without changing any app workflow. Everything is additive; every link
column is nullable and every backfill fills NULLs only. Apply the four scripts
in this order, each twice: [add-booth-family-catalog.sql](../scripts/add-booth-family-catalog.sql),
[add-production-batch-master.sql](../scripts/add-production-batch-master.sql),
[add-booth-identity-links.sql](../scripts/add-booth-identity-links.sql),
[add-factory-floor-tables.sql](../scripts/add-factory-floor-tables.sql).

**Booth catalogue.** `BoothFamily` (owner: inventory, read by every app) has one
row per `BoothProductFamily`, keyed by the two-letter serial prefix:

| code | family | name | factoryCode | mrpName | line |
| --- | --- | --- | --- | --- | --- |
| SO | SOHO | Soho | SO | Soho | Classic |
| WS | WORKSTATION | Workstation | SW | Workstation | Classic |
| C2 | CAMDEN_2 | Camden 2 | C2 | Camden 2 | Classic |
| C4 | CAMDEN_4 | Camden 4 | C4 | Camden 4 | Classic |
| H1 | HAVEN_ONE | Haven One | H1 | Haven One | Haven |
| HF | HAVEN_FOCUS | Haven Focus | HF | Haven Focus | Haven |
| H2 | HAVEN_2 | Haven Two | H2 | Haven Two | Haven |
| H4 | HAVEN_4 | Haven Four | H4 | Haven Four | Haven |

`BoothProductFamily` stays the key in the Sales and Inventory columns that use
it; `BoothFamily.family` is unique, so those columns join the catalogue without
migrating. `FactoryBoothModel.familyCode` and `MrpBoothModel.familyCode` are
unique nullable FKs to `BoothFamily.code`, backfilled by `factoryCode` and by
`lower(name)` = `mrpName`, `name` or one of the lower-case `aliases`
("camden 7", "meavo two", "h.f", …); MRP's "Custom Batch" stays unlinked.
`nameBg` is the label the Factory floor shows today. `ResourceBoothModel.family`
copies Assembly's `boothModel` into the shared enum; the `BoothModel` enum is
removed in release 3. Seed rows are insert-only, so names edited later survive a
rerun. Versions (`BoothFamilyVersion`) follow in release 2.

**Batch master.** `ProductionBatch` (owner: inventory) has one row per batch code
(`AB193`, `KB134`, `VB202`), its `FactorySite` (the site master for
`MrpWarehouse.siteId` and `InventoryFactory.siteId` too), optional family,
month, planned quantity and dates, US flag and a `ProductionBatchStatus`
(`PROPOSED`, `PLANNED`, `IN_PRODUCTION`, `PARTIALLY_READY`, `READY`,
`CANCELLED`). `FactoryPlanningBatch`, `FactoryProductionBatch`,
`MrpManufacturingBatch` and `InventoryBatch` each gain a nullable
`productionBatchId` (`ON DELETE SET NULL`), unique except on
`FactoryProductionBatch`: since 0.139.0 a batch whose booths are of more than
one model (`ABX2`: one C2, C4, SO and SW) is scheduled by Factory as one
`FactoryProductionBatch` per model, `batchCode` `ABX2-C2`, `ABX2-SO` and so on,
each with `sheetBatchCode` `ABX2` and the same master. `sheetBatchCode` is null
when `batchCode` is the sheet code itself. The backfill creates master rows from
planning batches first, then Factory production codes, then MRP names that are
plain codes, then Inventory batch numbers; satellite MRP rows such as
`AB-VB202/VB203` get no master row. The status is the most advanced state any
copy reports; `versionCode` stays null until release 2. `sourceSystem` is
`sheet` (with `sourceId` = the sheet row key `AKS:AB193`) or `inventory`. From
release 1 the Inventory worker keeps the master in step with Factory's
`plan.upsert` and `plan.status` events; from release 2 the Inventory app
creates batches.

**Booth identity.** `InventoryUnit` is the single physical booth. Its
`serialNumber` equals the planning sheet's 5-digit booth id for every sheet-born
booth, and app-born booths continue that series. `InventoryUnit` gains
`productionBatchId` (`ON DELETE RESTRICT`) and `plannedSortOrder`. The other
copies point at it with unique nullable links (`ON DELETE SET NULL`):
`FactoryPlanningBooth.inventoryUnitId` (backfilled where
`serialNumber = boothUniqueId::int`), `FactoryProductionBoothUnit.inventoryUnitId`
(set by Factory's stable materialise step; no backfill),
`MrpBatchUnit.inventoryUnitId` (backfilled from the id in `boothIdText`, e.g.
`SO 11704 AB146`; rows that hold `TRUE` stay null) and
`BoothUnit.inventoryUnitId`, which becomes a real foreign key. Inventory never
points at the Factory, MRP or Sales copies.

**Factory floor tables.** The ten tables and nine columns that the Factory app
created at runtime are declared here as production has them, including the
SQL-only indexes `FactoryPalletLine_combo_key` and
`FactoryStationBreak_station_open_key`.

**Names and rules kept as production has them.** Two objects are declared the way
production and staging already have them (0.102.1): the unique index on
`MrpElementBomLine` (`recipeVersionId, boothElementId, colour, market, materialId`)
is mapped to its PostgreSQL-truncated name `…_colour_market_`, and
`SalesOpportunityForecastItem.runId` uses `ON UPDATE NO ACTION` (run ids are never
updated). [align-forecast-fk-and-bom-index-names.sql](../scripts/align-forecast-fk-and-bom-index-names.sql)
brings databases built from older schemas to the same state and changes nothing on
production or staging. Neither change alters the generated Prisma client's field
names: `map:` sets only the database name.

**Production drift declared (0.103.0).** The 6 November 2026 comparison of the
production catalog with the schema found objects production had and the schema
did not. They are now declared as production has them, and
[align-production-drift-2026-11.sql](../scripts/align-production-drift-2026-11.sql)
creates them in databases built from older schemas (it changes nothing on
production):

- `DEFAULT CURRENT_TIMESTAMP` on 14 `updatedAt` columns (`@default(now()) @updatedAt`)
  and empty-array defaults on `Assembly.issueCategories` and `Questionnaire.eventTypes`.
- `Deal.xeroFinalSyncedAt` and `Deal.xeroPaymentSyncedAt` are `timestamptz`
  (`@db.Timestamptz`); `mrp_one_shot_script.ran_at` has no explicit precision.
- `Assembly.issueCategory`, the legacy single category that `issueCategories`
  replaced (dropped in 0.104.0, see below).
- The Tasks tables `TaskAttachment`, `TaskIntegration` and `TaskUserSettings`, and
  the Zeron material checker's tables and enums (own section at the end of the
  schema). `TaskIntegration.userId`, `TaskUserSettings.userId` and
  `ZeronAcceptedUnitCost.deliveryRowId` have no foreign key in production and none
  is declared.

What the schema still cannot express stays in SQL only and is left as production
has it (since 0.112.0 the checks, indexes, triggers, functions and sequences among it
are listed in [prisma/sql-only-objects.json](../prisma/sql-only-objects.json), see
§ SQL-only objects): 73 CHECK constraints, 7 partial or expression unique indexes, 6 unique
constraints that Prisma models as unique indexes, `NOT NULL` on five scalar-list
columns, and the value order of three enums (`FeatureRequestType`,
`InventoryAllocationKind`, `PaymentTerms`), which is not changed because it sets
dropdown order.

**Legacy issue category dropped (0.104.0).** `Assembly.issueCategory` held one
category per assembly until the Assembly app moved to `issueCategories` in July
2026; nothing has read or written it since. On the owner's decision
[drop-assembly-issue-category.sql](../scripts/drop-assembly-issue-category.sql)
drops it, after its 483 production values were exported for the record.
[align-production-drift-2026-11.sql](../scripts/align-production-drift-2026-11.sql)
no longer re-adds it.

**Serial sequence range (0.104.0).** `InventorySerialSequence.nextNumber` may hold
10000 to 100000 (100000 = series exhausted) instead of 40000 to 100000, so the row
can record the real next booth number of the one five-digit series
([relax-inventory-serial-sequence-check.sql](../scripts/relax-inventory-serial-sequence-check.sql));
its default is 10000.

**Factory schedule task overrides.** `FactoryScheduleTaskOverride` is keyed by
`(batchId, elementId, processStep, assignedStationId)`: one panel job can sit on
several ASM stations at once, each with its own `sortOrder`, while progress stays
shared through the production events. Production has had this key since the
Factory app widened it; [widen-factory-task-override-pk.sql](../scripts/widen-factory-task-override-pk.sql)
(0.102.0) brings staging and fresh databases to the same key and changes nothing
where `assignedStationId` is already in the primary key. The Prisma compound
unique input is `batchId_elementId_processStep_assignedStationId`.

**Factory label print jobs.** `FactoryLabelPrintJob` (0.136.0,
[add-factory-label-print-jobs.sql](../scripts/add-factory-label-print-jobs.sql))
is the queue for the Zebra label printers at final assembly. The Factory app
queues one row per packed kiosk tap and label kind (`panel`, `usa`), with the
ZPL rendered at creation; `(eventId, kind)` is unique, and `eventId` is null for
reprints (`reprintOfId` names the original). A print agent on the factory LAN
moves `status` from `pending` to `printing` and then `sent` or `failed`.

**Factory CNC runs.** `FactoryCncRun` and `FactoryCncImportFile` (0.141.0,
[add-factory-cnc-runs.sql](../scripts/add-factory-cnc-runs.sql)) hold the work
logs of the CNC machines. The Factory app imports each machine's daily log file
from Google Drive: one `FactoryCncRun` per program run, unique on
`(stationId, startedAt, programName, area)` so the same run from a second file
is skipped, and one `FactoryCncImportFile` per file as the import log.
`FactoryCncDailySummary` gained nullable seconds columns for the day breakdown
(`plannedSeconds`, `runSeconds`, `cuttingSeconds`, `overrunSeconds`,
`changeoverSeconds`, `stopSeconds`, `stopCount`, `lateStartSeconds`,
`earlyFinishSeconds`, `outsideHoursSeconds`, `firstStartAt`, `lastEndAt`); the
app recomputes a machine's day from its runs after every import. Rows written by
the older pasted import keep these columns null.

**MRP recipe versions and electric kits.** The recipe-version metadata
(`MrpRecipeVersion.kind`, colours, flags, `introducedOn`, `lockedAt`), the
`MrpRecipeVersionScope`, `MrpRecipeVersionAmendment` and
`MrpRecipeVersionDocumentLink` tables, `MrpManufacturingBatch.prefix/sequence`,
`MrpBatchUnit.electricDeductionPosted`, `MrpElectricModule.boothModelId`, the
`electric_consumption` movement type and the `mrp_one_shot_script` marker table
were created by MRP's own build-time SQL; since 0.102.0 they are declared here as
production has them (`scripts/add-mrp-recipe-version-tables.sql`).
`MrpElectricAssemblyVersion` and `MrpRecipeVersionElectric.assemblyVersionId`,
declared since 0.78.0 but never applied to production, are created there by
`scripts/add-mrp-electric-assembly-versions.sql` (empty table, nullable column).

**RP booth model codes (0.125.0).** The RP app stores the `BoothFamily` codes
(SO, WS, C2, C4, H1, HF, H2, H4) in `rp_requests.model`,
`internal_production_rows.model`, `rp_panel_options.booth_model_code`,
`rp_spare_parts.booth` and the `spare_parts_kits` automation state, and accepts
the catalogue's names and aliases plus SW and its legacy codes (H.O, H.F, H.2,
H.4). [rp-booth-model-codes.sql](../scripts/rp-booth-model-codes.sql) rewrites
stored legacy values to the codes (data only, idempotent); STOCK, "Other" and
unknown values are kept.

## Queries agents should reuse

N/A — this repo contains no query code. Prisma client helpers, seeds, and repositories live in the consuming apps.

## Sales month-end forecasts

`SalesForecastSettings` is a singleton, Super Admin-only model selection and processing toggle independent from daily priorities. It defaults to paused and GPT-6 Sol.

`SalesForecastRun` retains one daily dated revenue forecast, its input snapshot, selected model/pricing and calculation/prompt versions. Expiring leases and bounded attempts allow safe cron recovery. Numerical inputs/results publish before optional AI briefing; known usage is accumulated and interrupted billing is flagged as incomplete. The model selects validated fact IDs and cannot change revenue estimates.

The run stores historical Deal and rep references inside JSON; no live User/Deal relationship can cascade-delete its history. Settings editor IDs are historical scalars, matching priority settings. No automatic retention deletion is introduced.

Apply `scripts/sales-month-end-forecast.sql` before the Sales staging deployment. The script only adds the two tables, checks and indexes. Existing generated Prisma clients remain compatible; the first Sales consumer uses parameterized SQL. Production application goes out with the approved meavo-db release. Rollback retains historical tables and disables processing. No tag is required for the backwards-compatible SQL consumer.


## Opportunity forecast pilot (Sales)

`scripts/sales-opportunity-forecast.sql` adds an independently paused opportunity-processing flag to `SalesForecastSettings`, retaining the existing model selector. `SalesOpportunityForecastRun` freezes the model/configuration, known quoted pipeline, baseline and observed outcomes. `SalesOpportunityForecastItem` provides fenced per-family leases, prepared evidence, qualitative assessments and token/cost accounting. No trained conversion probabilities are stored in this pilot.

`SalesOpportunityQualification` stores the current rep-confirmed buyer facts; immutable `SalesOpportunityQualificationEvent` revisions preserve actor names/IDs and source notes. Historical deal/actor IDs have no live-user/deal foreign keys, so account deletion, reassignment and closure cannot erase prediction evidence. Run/item references use RESTRICT and there is no automatic retention deletion. Complete-opportunity collection starts 2026-08-15; imported historical wins are never treated as a conversion denominator.

Migration is additive and compatible with the pinned Sales Prisma client through bound SQL. Validate and apply in isolated staging before the Sales staging release. Production SQL and the main release go out with one release yes; processing activation needs its own yes. Rollback pauses processing and retains all tables.

## Manual historical forecast runs (Sales)

`SalesForecastManualRun` preserves independently requested historical forecasts and their AI usage. It shares the daily run's checkpoint/lease/accounting fields, adds a two-hour deadline and scalar requester attribution, and permits multiple runs per date. It has no User/Deal foreign keys or automatic deletion. Keeping manual executions separate preserves compatibility with the existing unique-per-day `SalesForecastRun` writers. Apply the additive `scripts/sales-forecast-manual-runs.sql` before the Sales settings release; rollback retains all data. The SQL consumer requires no new package tag. Production migration and both main releases require the reviewed-staging approval.

## Sales payment history

`SalesPayment` stores individual Xero, OA and manual net customer receipts with
separate received and recorded dates. Manual opening balances may be undated
until reconciled. Unique Xero IDs prevent duplicate imports; voided rows remain
for audit. Nullable Deal links use SET NULL to retain financial history.
`SalesPaymentWindow` tracks complete imported ranges; `SalesPaymentSync` leases
imports and records availability. Apply `scripts/sales-payment-history.sql`.

## Sales Discount RRP (0.105.0)

`Product.discountRrp` is a nullable third catalog price (in the product's
`currency`) used on Retail deals only; null means the product has none.
`QuoteLineItem.discountRrpApplied` marks a line whose FIXED discount was set from
it, so Sales can recompute the discount on a currency change and clear it on a
switch to Trade. The line keeps `unitPrice` at the Retail price; totals, PDF and
Xero read the existing discount fields. Apply `scripts/sales-discount-rrp.sql`
(two additive columns; older clients ignore both).

## Sales product change log (0.106.0)

`ProductAuditLog` is the per-product counterpart of `DealAuditLog`: one row per
product write that changed something, with `action` (`CREATE` / `UPDATE`),
`source` (`FORM`, `CSV_IMPORT`, `XERO_SYNC`), the acting `actorUserId` (scalar,
no FK; null = system) and `changes` as `[{ field, before, after }]`. Sales writes
it explicitly around each product write so that markets and add-on booth
restrictions (child tables) appear as fields. Rows cascade with the product.
Apply `scripts/sales-product-audit-log.sql` (one new table; older clients ignore
it).

## Sales label approvals (0.107.0)

`DealLabel.requiresApproval` marks a label that only a Super Admin may apply
directly. When anyone else adds it to a quote or deal, Sales writes a
`DealLabelApprovalRequest` (`PENDING`) instead of a `DealLabelAssignment`, so every
existing reader of assignments (filters, feeds, reports, exports) keeps meaning
"applied". Approving writes the assignment and sets `APPROVED`; rejecting sets
`REJECTED` with the reason in `decisionNote`; deselecting sets `CANCELLED`.
Decided rows are kept as history. `requestedByUserId` / `decidedByUserId` are
scalars without a FK, as on `DealAuditLog`. Rows cascade with the deal and the
label.

Two rules exist only in SQL: a partial unique index allows one `PENDING` row per
`(dealId, labelId)`, and `DealLabel_requiresApproval_check` restricts the flag to
`STANDARD` labels that are neither `OA Invoice` nor HubSpot-managed. Apply
`scripts/sales-label-approvals.sql` before the Sales consumer (one column, one
enum, one table; older clients ignore all three).

## Assembly report edit log (0.108.0)

A partner may edit their own submitted report for 2 days after first submitting
it (`QuestionnaireSubmission.submittedAt` keeps the first submission time).
`SubmissionEdit` records each change: `kind` (`ANSWER` / `NOTES` / `MEDIA`),
the `questionId` for answers (scalar, no FK), a `label` (question text or file
name at the time) and `before` / `after` display text. Rows cascade with the
submission. Apply `scripts/assembly-submission-edits.sql` (one new table; older
clients ignore it).

## Dev backlog (0.110.0)

dev.meavo.app is the engineering backlog for every Meavo app. `BacklogApp` rows
(grouped by `BacklogFamily`) use the same keys as the Requests app's related apps
and `ToolCard.linkedAppKey`. Each `BacklogItem` belongs to exactly one app, has a
human-readable `number` (shown as `BL-<number>`, from a serial column) and a
`rank` that orders it within its app; items in `NEXT` also carry a `focusRank`
for the cross-app Focus list. Both ranks are fractional-index strings, so a move
rewrites only the moved row. `severity` applies to bugs and `impact` to
everything else. `sourceRequestId` holds the `FeatureRequest.id` an item was
promoted from, without a foreign key, because requests owns that table.
`BacklogOverviewPreference` stores one person's column order and which apps they
show on the board. Comments are threaded, can be resolved and can be marked as
decisions; attachments, subscribers and the activity history cascade with their
item. Apply `scripts/add-dev-backlog-tables.sql` (new enums and tables only;
older clients ignore them).

## Dev backlog owners (0.114.0)

`BacklogApp.ownerId` is an app's default owner: dev.meavo.app gives every new item
in that app this owner, and the person who added it as well when that is someone
else. `BacklogItemOwner` holds every owner of an item, one row per person, each
with its own `focusRank` so the same item sits at its own place on each owner's
priority list. `BacklogItem.ownerId` and `focusRank` stay and hold the primary
owner, so clients pinned before 0.114.0 keep reading a single owner. Apply
`scripts/add-dev-owners.sql`: one nullable column, one new table, and a backfill
that copies each existing `BacklogItem.ownerId` (with its `focusRank`) into
`BacklogItemOwner`. Additive and safe for older clients.

## Standard finishes and the Custom backlog (0.115.0)

`ProductFinish` is the one finish list for every app: seven standard finishes that
are normally kept in stock (`WHITE_STOCK`, `BLACK_STOCK`, `OAK`, `SAND_YELLOW`,
`INDIGO_BLUE`, `ANTIQUE_ROSE`, `STONE_GREEN`) plus `CUSTOM`, which is built to
order with the exact colour (RAL, Pantone, ...) in `finishDetails`. `TBC` stays
for undecided quote lines. `LDF_COLOUR` ("Laminated Colour") stays for old rows
and is no longer offered. "Light oak" and "dark oak" are older colours that are
no longer made; old rows keep them as detail text.

Inventory holds each standard finish as a reviewed `InventoryFinish` and knows
its Sales name through an `InventoryCatalogMapping` row (`sales` / `finish` /
the enum value), so a standard Sales line is matched to stock by its finish
alone. `InventoryDemandLine` gains the brief fields of Inventory's Custom
backlog (`briefedAt`, `briefedById`, `briefFactoryId`, `briefBatchCode`,
`briefNote`): a won deal's Custom line is listed there until it is briefed to a
factory and a booth is linked to it. Sync never writes these columns.

Three scripts, in this order:

1. `scripts/add-standard-finishes.sql`: the five enum values and the brief
   columns. Additive, but **an older Prisma client fails when it reads a row
   carrying an enum value it does not know**. Sales, Inventory and Assembly read
   `QuoteLineItem` or `BoothUnit`, so all three must be released on 0.115.0 or
   later before any row uses a new value.
2. `scripts/seed-standard-finishes.sql`: the seven Inventory finishes and their
   Sales names. Inventory tables only; safe at any time after step 1.
3. `scripts/convert-laminated-colour-finishes.sql`: moves the old
   `LDF_COLOUR` rows that name a standard finish (natural oak, sand yellow,
   indigo blue) to that finish. Run it last, after the three apps are released.

## Provisional factory colours and held colour deductions (0.116.0)

A planning colour that is not in `FactoryColor` used to be dropped by the Factory
sync, so its batch had no colour lines and no station tasks. Factory now creates
it as a `FactoryColor` with `provisional = true` (and `provisionalSince`), so the
batch is scheduled under its real name and the schedule warns until MRP has BOM
colour lines for it. Factory clears the flag itself; the colour keeps its id, so
no events or counters move.

`MrpBatchUnitElement.colourDeductionPending` marks an element whose deduction was
posted without its colour-specific BOM lines, because the unit's colour had none
yet. MRP posts the missing lines as `bom_rework_adjustment` once that colour's
lines exist, then clears the flag.

Apply `scripts/add-provisional-colours.sql`: three columns with defaults, no
backfill. Additive and safe for older clients.

## Assembly "Delivery Only" event type

`AssemblyEventType` gains `DELIVERY_ONLY` for visits where MEAVO only delivers the
booth (no install). Apply `scripts/add-assembly-delivery-only-event-type.sql`; it is
one idempotent `ALTER TYPE ... ADD VALUE IF NOT EXISTS`, so no rows, columns or other
enum values change.

Compatibility: **not** safe for older clients once a row holds the new value. Prisma
throws when it reads an enum value missing from its generated client. Consumers of
`Assembly.eventType`: Assembly (writes it) and Sales (`deals/[id]` page selects it).
Tasks selects only `id`/`dealId` and Gateway does not read assemblies. So the order is:
publish the tag, release Sales on it, apply the SQL to production, and only then release
Assembly. Sales goes first so no client that cannot read the value exists when a row can
first hold it. The SQL goes before Assembly because Assembly offers the option to staff as
soon as it is released; releasing it earlier would show an option that fails with an
invalid-enum database error until the SQL is applied. Applying the SQL before Assembly
is safe: no app offers the value yet. Anything that can save an assembly against the
shared database, including a staging deployment, counts as offering it.
Validate on an isolated non-production database first, applying the script twice.

Rollback: Postgres cannot drop an enum value, so the value stays. Stop offering it in
Assembly's dropdown and re-type any `DELIVERY_ONLY` rows (for example to `ASSEMBLY`).
Schema application, the package tag, and each consumer release follow the
release-policy approval steps above.
It adds three tables and indexes without modifying existing data. The consumer
uses parameterized SQL with its existing generated client, as forecast stores
do, so no dependency tag publication is required for this additive release.

## Assembly questionnaire section text

`QuestionnaireSection.description` and `QuestionnaireSectionTranslation.description` are
nullable text columns holding the partner-facing sentence under an image-upload step's
title (e.g. "Attach photos of the repair"). Null means Assembly shows its built-in default
copy, so existing sections are unchanged. Apply
`scripts/questionnaire-section-description.sql` (two idempotent
`ADD COLUMN IF NOT EXISTS`, no backfill).

Compatibility: apply the SQL before releasing any consumer on a client that includes these
fields. Prisma selects every scalar column of a model by default, so a client that knows
the columns fails on a database without them. Only Assembly reads these models.

## Assembly visit scope

`Assembly.visitBooths` and `Assembly.visitContacts` are nullable jsonb columns for a
follow-up visit (repair, aftercare, moving service, info). They record the booths and
site people for that job, copied from the linked sale as a starting point and then
edited on the assembly. Null means the assembly still shows the sale. The sales deal
is not updated. Apply `scripts/assembly-visit-scope.sql` (two idempotent
`ADD COLUMN IF NOT EXISTS`, no backfill) before a consumer that selects the columns.
Rollback is `DROP COLUMN` of both; existing rows lose only the visit override.

## Assembly visit booths (0.148.0)

`AssemblyVisitBooth` (owner: assembly) names the exact booths a follow-up visit is for.
`Assembly.visitBooths` keeps the totals per model ("2x Soho") and stays what every
existing reader uses; a visit without rows here simply has no exact booths chosen.
`boothUnitId` is the sold booth, whose ID follows Inventory; `inventoryUnitId` is set
only when a physical booth was chosen directly; `boothIdText` is the ID as it was when
chosen, or as read from the label. Both links are `ON DELETE SET NULL`, so the text
outlives a booth row Sales replaces. Writing a row never changes
`BoothUnit.inventoryUnitId`, which Inventory owns. The rp app reads the rows to offer the
right booths on an order. Apply `scripts/add-assembly-visit-booths.sql` (one idempotent
table, no backfill) before a consumer that reads or writes it. Rollback is `DROP TABLE`.

## Assembly resolution: previous Status (0.135.0)

`AssemblyResolution.previousStatus` is nullable text: the job's Status just before a
staff decision. From this version the assembly app's "Resolve issue" keeps Issue = Yes
and sets Status to "Fixed" (the issue existed and was fixed), so Reopen needs the earlier
Status to put back. Null on decisions recorded before the column existed. Apply
`scripts/assembly-resolution-previous-status.sql` (one idempotent
`ADD COLUMN IF NOT EXISTS`, no backfill) before a consumer that writes the column.
Rollback is `DROP COLUMN`.

## Assembly end client (0.134.0)

`Assembly.endClientName` is text, not null, default `''`. Staff fill it when a job is
booked under someone else's name, for example a repair booked under an agency whose
booths stand at another company's office; the assembly app then shows both names
("End client (via Client)") to staff and partners. Empty means there is no separate end
client. App-only: it is not written to the Delivery Tracker. Apply
`scripts/assembly-end-client.sql` (one idempotent `ADD COLUMN IF NOT EXISTS`, no
backfill) before a consumer that selects the column. Older pinned consumers keep working:
the column has a default. Rollback is `DROP COLUMN`; only the end-client names are lost.

## Sales revenue targets (0.111.0)

`SalesRevenueTarget` holds one EUR (excl. VAT) revenue target per `year`, `month` (1–12) and Sales `market`, unique on that triple. The Sales Ops Report (`/numbers/ops-report`) sums the rows for the selected markets and compares won revenue against them; Sales admins edit them in Sales settings. A missing row means no target. `market` is the label stored on `Deal.market`, with no foreign key, and `updatedById` is scalar attribution that survives account deletion. Apply the additive `scripts/sales-revenue-targets.sql` (table, unique index, and SQL-only CHECKs on `month` and `amountEur`) before the Sales release; rollback leaves the unused table in place.

## Sales quote numbers (0.112.0)

Sales numbers its quotes from the Postgres sequence `"SalesQuoteNumberSeq"`. Every new
quote takes `nextval('"SalesQuoteNumberSeq"')` (meavo-sales `src/lib/quote-number.ts`)
and stores it as `Deal.quoteNumber`: `MQ-00001`, `MQ-00002`, ... A variation adds a
letter (`MQ-00123A`) and takes no number. It is the only standalone sequence in the
database (bigint, from 1 by 1, no cycle) and Prisma cannot declare it. Until 0.112.0
only the Sales repository created it (`prisma/seed.ts` and the old
`prisma/sql/sales_tool.sql`); meavo-db owns it now, and Sales keeps using it through
`nextval` only.

`scripts/sales-quote-number-sequence.sql` does nothing where the sequence exists, which
is the case in production and staging: no `setval`, no `RESTART`, no `ALTER SEQUENCE`.
Where it is missing, the script creates it and, only then, moves the new sequence past
the highest `MQ-` number already in `Deal`, so a recreated sequence cannot repeat a
quote number (`Deal.quoteNumber` is unique). Applying it to production changes nothing
and there is nothing to roll back. Never reset or restart the sequence, in a script or
by hand. It is listed in the SQL-only inventory, so CI fails if a script drops it.

## Earned HR compensation

`EmployeeCommission` remains the annual available opportunity. It is never
backfilled into earned amounts. `HrEarning` records either one employee's
commission over up to 36 months, or one team's bonus for a month. Its immutable
`HrEarningAllocation` rows capture the employee, month, company and exact share.
The parent captures the reporting team and its name. Team membership changes
do not redistribute existing awards. Current membership only suggests recipients;
HR reviews backdated awards. Amounts are EUR costs exactly as entered, with no
additional employer charges. Zero commission is an explicit recorded zero.

Gateway validates and writes parent and allocations in one transaction, checks
that shares sum to the parent, and locks the client-generated request ID before
checking its actor/hash to make retries idempotent. A correction cancels the
original and creates a replacement atomically; cancelled records and allocations
remain in history, with the actor, reason and time. Cancellation never deletes
records. Restricting deletion of referenced employees, users and teams preserves
the history. All readers exclude cancelled earnings from costs.

Apply `scripts/add-hr-earned-compensation.sql` twice on verified staging. It is
additive and rerunnable. Older clients continue to work; roll back the Gateway
code without dropping the tables. Historical annual opportunities remain intact;
actual earnings need explicit entry/backfill, including explicit zeros. Release
0.117.0 and production SQL require the coordinated release approval.

## Showrooms and check-ups (0.121.0)

showroom.meavo.app replaces the "Showroom Check-Up" Google Sheet. `Showroom` is a
partner location where MEAVO booths are on display: name, country and city, `tier`
(1 to 3), `checkFrequencyMonths` (the showroom's own check-up interval; null follows
its tier, whose interval is the "tiers" row of `ShowroomSetting`),
the models on display, the Customer Service person `responsible` (a name, as in the
sheet, not a user link) and the Drive folder that holds the evidence. `status` is the
operating status staff set (`ALL_GOOD`, `CHECK_NOTES`, `TEMPORARILY_CLOSED`,
`PERMANENTLY_CLOSED`) with a `statusNote`; it replaces an active flag, and a
permanently closed showroom is kept for its history. The showroom's profile is
address, building type, `googleMapsUrl`, a main contact and an appointment contact
(name, job title, email and phone each), whether an appointment is needed,
`showOnWebsite` (whether meavo.com should list it), opening hours, the Calendly link
still in use, the public booking page address (`bookingSlug`, null keeps it off the
public pages) and the `language` that page opens in, review and partner website
links and the action to be taken. `description`, `bookingDescription`, `directions`
and `arrivalInstructions` are texts for visitors, each held in the showroom's
language and, in the matching `…En` column, in English.
`notifyShowroomEmails` lists the addresses at the showroom to notify about bookings,
and `ShowroomNotifyUser` (one row per showroom and user) the MEAVO people to notify;
both are recorded only until booking emails exist. `ShowroomBooth` is one booth on
site: `familyCode` (its BoothFamily code, from 0.122.0; null only when the model is unknown), the legacy free-text `model`, `boothId`, `version`, `installedOn`, `conditionRating` (1 poor to 5 as
new, null while not rated), a `note` and its `position` in the list. The agreement is held as `contractStartOn`, `contractEndOn` (null when
unknown or open-ended), `contractOpenEnded`, `boothsPassToPartner` (whether the
partner owns the booths when it ends; null while unknown) and `contractNotes` in the
team's own words. `ShowroomCheck`
is one row of the check log. `status` is `AWAITING_REPLY` while the showroom has been
contacted and has not answered, and `COMPLETED` once the result is recorded; only
completed checks count as done. `issuesFound` and `evidenceInDrive` are null while
not recorded, and `issueStatus` is set only when issues were found, and
`issueResolvedOn` is the day it was fixed: the app counts the next check-up from the
latest of the last completed check and the last fix. `checklist` holds
the answers to the app's checklist, keyed by its item keys, and is null for checks
imported from the sheet, and `format` is null for an imported check that had a
date in Main Info but no log entry. Last check date, next due date and the OK / overdue /
not-checked status are derived in the app from the latest completed check and the
frequency; they are not stored. `recordedById` is the user who entered the check and
is set null if that user is deleted. Apply `scripts/add-showroom-checkups.sql` (new
enums and tables only; older clients ignore them).

From 0.122.0 booth models use the shared BoothFamily codes, as in the other apps: `ShowroomBooth.familyCode`. A showroom's models on display are the families of its booths; there is no separate list. The free-text `ShowroomBooth.model` and `Showroom.modelsOnDisplay` are legacy and are dropped in a later release once every showroom consumer reads the codes (until then the showroom app shows where the sheet's `modelsOnDisplay` disagrees with the booths). `scripts/add-showroom-booth-family.sql` adds the column and backfills it from the free text (filling only what is empty); it does not change `BoothFamily`.

From 0.123.0 the showroom data has standard fields in place of the sheet's free text: `Showroom.countryCode` (ISO 3166-1 alpha-2, as in Sales and Inventory), `responsibleUserId` on `Showroom` and `ShowroomCheck` (the Customer Service person, a User; `SET NULL` when the user is deleted), a structured address (`venue`, `street`, `postcode`, `locality`), `openingHoursNote` beside `openingHours` (which now uses the booking-hours format), `generalEmail`, `otherContactEmails` and `boothConditionNote`; `ShowroomCheck.contactEmail`; and on `ShowroomBooth` the label's `serialNumber`, the production `batchCode` (matching `ProductionBatch.code` where the factory has the batch) and `colour`. Phone numbers are stored in international format. `country`, `responsible`, `address` and `contactPerson` are legacy until every consumer reads the new fields. `scripts/add-showroom-standard-fields.sql` adds the columns only; the showroom app fills them.

0.124.0 drops `ShowroomModel`, a separate models-on-display list that existed only on staging: the models on display are the families of the showroom's booths (`scripts/drop-showroom-model.sql`).

`ShowroomBooking` is a visit booked on the public booking page. A showroom is
bookable in the app once `bookingEnabled` is true; its slots come from `bookingHours`
(weekly hours in a strict text format) in its `timeZone`, starting `bookingLeadDays`
from today. `bookingMode` decides whether a new booking is `CONFIRMED` at once or
`REQUESTED` until staff confirm or decline it. `slotKey` is set while a booking holds
its slot and cleared when it is declined or cancelled; being unique, it stops two
bookings taking the same slot without a partial index. `token` identifies the
visitor's own confirmation page. Visitor name, email, phone and company are personal
data: only the showroom app reads them.

`ShowroomSetting` holds the showroom app's settings, one row per key with a JSON
value the app validates; a missing row means the app's default. The "tiers" row
holds, for each of the three tiers, the check-up interval in months and the criteria
for the tier. `updatedById` is the user who last changed the setting.

## Sales referral commission (0.128.0)

A deal can pay a referral commission: a fee MEAVO pays a partner (for example an
architect who brought the client) on the partner's own invoice. The client is still
invoiced the full amount, so the commission lives in its own `Deal` fields and never in
`QuoteLineItem`: nothing that reads the lines (quote PDF, Xero invoice, US sales tax,
payment status, collected amounts) can pick it up by accident.

`commissionType` is null when the deal pays no commission, else `PERCENT` or `FIXED`.
`commissionValue` is the percentage or the fixed amount in the deal currency.
`commissionBasis` says what a percentage is taken from: `DEAL_TOTAL` (the subtotal excl.
tax) or `BOOTHS_ONLY` (booth lines only, no add-ons or services); it is ignored for
`FIXED`. `commissionAmount` is the resulting amount in the deal currency, excl. VAT, and
`commissionAmountEur` the same in EUR at the deal's exchange rate; Sales recomputes both
on every save of the deal or its lines, and its revenue reports subtract
`commissionAmountEur` once per deal. `commissionClientId` is the partner, a `Client`
(`SET NULL` if that client is deleted; a client merge re-points it), and
`commissionPartnerName` is the partner's name as it read when the commission was saved.

Apply the additive `scripts/sales-referral-commission.sql` (two enums, seven columns,
one foreign key, one index) before the Sales consumer reaches an environment. Older
consumers ignore the columns. Rollback leaves them in place.

## Depot warehouses (0.137.0)

`DepotWarehouse` and `DepotWarehouseAccess`
([add-depot-warehouses.sql](../scripts/add-depot-warehouses.sql)) belong to
meavo-depot (depot.meavo.app). A warehouse holds its menu as an ordered
`DepotModule[]` and the module it opens on (`homeModule`); at most one row is
`isDefault`, enforced by the partial unique index `DepotWarehouse_one_default`.
`DepotWarehouseAccess` grants one user one warehouse and cascades with either side.
Depot admins (the Depot tool card's `ADMIN` role, or `systemRole ADMIN`) see every
warehouse without rows here. The script creates no rows: Depot seeds its own
warehouses and edits them in its admin.

## Depot pallets (0.138.0)

[add-depot-pallet-history.sql](../scripts/add-depot-pallet-history.sql) adds
`DepotWarehouseAccess.role` (enum `DepotWarehouseRole`, `MEMBER` by default, so
existing grants keep their meaning) and `DepotPalletAuditLog`. Depot's Палети page
reads Factory's `FactoryPallet` and `FactoryPalletLine`, and writes them when a
warehouse accepts a pallet (`location` = `topoli`, not ready, no destination),
sends one back, empty or loaded (`location` = `traveling`, `destination` =
`aksakovo`), or a warehouse admin edits its place or contents.

[add-factory-pallet-destination.sql](../scripts/add-factory-pallet-destination.sql)
adds `FactoryPallet.destination`: where a pallet on the road is going. Whoever puts
a pallet on the road sets it (Meavo-Factory `topoli`, Depot `aksakovo`, later
Depot's Export a customer) and any other place clears it. Null on the road means
`topoli`, the only destination before this column. `readyForTransport` only means
ready to ship from Аксаково; it says nothing about direction. This is a documented exception to "write only your own tables":
Depot keeps Factory's rules (contents only through lines, `qty` re-summed under the
pallet row lock). Every such write adds one `DepotPalletAuditLog` row with the
actor, the action and only the changed values. The log has no foreign keys, so it
outlives deleted users and warehouses; `palletCode` and `actorName` are copies.

## Factory pallet order lines (0.143.0)

[add-factory-pallet-order-lines.sql](../scripts/add-factory-pallet-order-lines.sql)
adds `FactoryPalletOrderLine`: how many panels of one `FactoryPanelOrder`
(a replacement RP or internal production IP panel) a pallet carries, one row per
pallet and order. Those panels have no element or colour id, so they are kept out
of `FactoryPalletLine`, which keeps its required element and its readers. Factory
writes the rows from the admin Палети dialog and from the kiosk's RP/IP screen, and
`FactoryPallet.qty` counts both tables. An order with panels on a pallet cannot be
deleted (`ON DELETE RESTRICT`); the rows go with their pallet.

## MRP assembly boxes (0.145.0)

[add-mrp-assembly-boxes.sql](../scripts/add-mrp-assembly-boxes.sql) adds the
assembly box (монтажна кутия / кутия за обков): the loose parts packed and shipped
with each booth (inner handle, screws, bolts, hex keys, the box itself). Zeron keeps
them on the booth item; MRP had no booth-level place for them.

- `MrpAssemblyBoxVersion`: one version sequence per `MrpBoothModel` (K1, K2, …),
  `draft` → `ready` (published, never edited again) → `archived`, reusing
  `MrpRecipeVersionStatus`. A change to a published box is a new version.
- `MrpAssemblyBoxLine`: the materials of a version, with `colour` and `market`
  following the `MrpElementBomLine` conventions (null = all).
- `MrpRecipeVersionAssemblyBox`: which box version a booth recipe version ships
  with (N recipe versions → 1 box version). A booth takes the box of the recipe
  version it was built with; without one, the model's newest published box.

MRP issues the box from stock once per booth, when the booth first leaves the
factory site, with `production_out` movements whose `referenceId` is
`assembly-box:<InventoryUnit.id>:<seq>`. It is not part of the electric kit and
not a packing panel, because both are consumed at build.
