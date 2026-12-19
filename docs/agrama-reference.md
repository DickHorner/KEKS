# Agrama reference and KEKS data model

## Evidence

Static inspection of the user-supplied Android APK set, 3 December 2026
(Berlin). No original Dart source or running backend was available.

- base.apk SHA-256: d1984e4418204506aa5bc121e16046e72a2dae9d1efc6639b847ba40a8468e9d
- split_config.arm64_v8a.apk SHA-256: 04deb137f6ee78814570712198552b62b326cc0e0c539b51152669fa22d7c47f

The following SQL assets in base.apk under assets/flutter_assets/assets/sql/
were read directly:

| Asset | Table | Observed fields |
| --- | --- | --- |
| setup.sql | lists | uuid TEXT primary key, title TEXT, timestamp INTEGER default 0 |
| createListTable.sql | per-list table (tableName placeholder) | name TEXT primary key, status INTEGER, quantity INTEGER, locale TEXT, lastConfirmed INTEGER, timestamp INTEGER default 0 |

The SQL permits null values for non-key fields unless otherwise constrained
by application logic. It does not establish the units of timestamps,
the meaning of quantity, or the integer encoding of status.

Printable symbols extracted from lib/arm64-v8a/libapp.so in the ARM64 split
include ShoppingItemStatus.visible, ShoppingItemStatus.confirmed and
ShoppingItemStatus.hidden; CleanupShoppingItems, UpdateShoppingItem and
LoadShoppingItems; ShoppingListEntity, ShoppingItemEntity; and:

- LocalShoppingListsRepository / LocalShoppingItemsRepository
- FirebaseShoppingListsRepository / FirebaseShoppingItemsRepository
- CombinedShoppingListsRepository / CombinedShoppingItemsRepository

Additional strings include shoppingLists, shoppingItems, shared,
signInAnonymously, AcceptSharedList, ListOperation.share,
ListOperation.stopSharing, /share/ and https://agrama.com.pl/links/.
These establish the presence of identifiers, not their execution order,
Firestore document hierarchy, authorization rules or sync semantics.

The APK's compressed assets/flutter_assets/NOTICES.Z lists MIT notices
for sqflite, sqflite_common and uuid. Library import strings confirm their
presence. KEKS uses maintained upstream packages rather than extracted
binaries. No license permitting redistribution of Agrama's own application
implementation has been established. Do not copy its application code,
artwork, backend configuration or credentials into KEKS.

## KEKS decisions (not claims about Agrama)

Use Agrama's observed logical data model rather than a new incompatible
boolean-only item model.

- Stable, independently generated UUID v4 per list; use upstream uuid.
- Item identity is the trimmed, case-sensitive name within a list.
- Local storage uses two normalized SQLite tables, with a foreign key and
  composite (list_uuid, name) primary key for items. This preserves logical
  list separation without dynamic SQL table identifiers.
- Persist named statuses visible, confirmed, hidden as TEXT, not inferred
  integer ordinals. SQLite constrains the valid values.
- visible means pending; confirmed means checked; hidden means retained
  history excluded from the active list. Adding a confirmed or hidden
  item makes it visible again; adding an already visible name is idempotent.
  These transitions are KEKS decisions, not verified original behavior.
- Store a positive integer quantity (initially 1), optional locale and
  last_confirmed, and timestamps in Unix milliseconds. Schema v2 adds a
  separate TEXT unit with an empty default using ALTER TABLE; the previous
  quantity, locale, item identity and history are retained. The item amount
  is editable by tapping its quantity, with an optional free-text unit
  (e.g. 500 g, 750 ml, 2 packs). No decimal amounts or unit conversion in
  this slice. Locale is not repurposed as a unit. Confirmation, cleanup and
  reactivation preserve both quantity and unit. Editing updates the item
  timestamp, not its name, status or last confirmation. List timestamps
  describe list metadata, not every item mutation. The unit field and
  editor are KEKS decisions, not verified original Agrama semantics.
- Cleanup changes confirmed items of the selected list to hidden in one
  SQLite update, retaining quantity, locale and last_confirmed. Loading items
  now includes hidden rows; the screen derives the active list and history
  from that single snapshot. Nonempty input suggests up to five hidden names
  from the selected list, using case-insensitive prefix matching and
  alphabetical ordering. Selecting a suggestion uses the existing add
  operation to reactivate that item. No new history table or database query
  per keystroke. These are KEKS choices, not verified Agrama transitions
  or ranking rules.
- The initial app creates one default local list on database creation.
  Lists are loaded in creation order, with the first selected on startup.
  A user can create another list and switch between lists. All item operations
  take an explicit list UUID. Titles are
  trimmed and must be nonempty; list identity is independent of the title.
  These UI choices are KEKS decisions, not verified original behavior.
  Rename, deletion and synchronization remain separate slices.
  Do not implement speculative combined repositories before the second
  storage backend exists.

Schema v3 adds a nullable department ID to each existing list/name row.
Null means catalog inference; a selected department (including Other) is
explicit and persists through status changes, cleanup and reactivation.
The ordinary item editor can correct it without renaming or merging a row.
This is a KEKS decision, not a claim about Agrama. No extra table or change
to the existing quantity/unit contract or list identity is required.

Schema v4 distinguishes an unspecified quantity from a user-entered integer.
A single quantity_set column preserves the existing positive integer schema:
0 means no quantity (the internal placeholder 1 is not exposed), 1 means
an actual quantity. Existing v1-v3 rows keep their stored amounts, including
1 without a unit: their original intent cannot be reconstructed reliably.
New items have no quantity until explicitly entered; choosing a unit or
category alone does not invent one. Blank quantity clears the amount, and
user-selected or free-text units remain independent. This is a KEKS decision.

Schema v5 adds optional free-text item notes with an empty default. A
note describes a variant or preference for the existing list entry. It
does not participate in the list/name identity, category inference or unit
selection. Editing other fields, checking off, cleanup and reactivation
preserve the note. Separate catalog products can still coexist as distinct
rows. This is a KEKS decision.

The current local store exposes only the operations needed by the first
screen and the item status model. The same small repository contract
lets widget tests run without native SQLite scheduling; persistence tests
use real SQLite, including reopen and state transitions.

The shared emulator prototype retains the local name identity and status
semantics. A name-only merge changes status to visible without resetting
quantity or details. Editing sends only fields changed from the editor's
original snapshot; the last server-accepted write wins for the same field.
Removing an item uses hidden; a concurrent detail edit does not unhide it.
The Firestore cache is the shared item store, not a second SQLite copy.
These are KEKS decisions, not observed Agrama sync semantics.

Schema v7 adds a separate `shopping_shared_lists` mapping from the existing
local list UUID to the unique Firestore list ID and the authorizing account UID.
It adds no shared item replica. An owner keeps the local list and all historical
rows; a guest registers a list header once, without local item rows. The
existing selection slot can point to either. The registration operation
rejects an active local shopping trip and different-account reuse. This is
metadata for the regular list screen in both sharing-enabled entry points. Local active-item reads, writes and new shopping trips reject
registered IDs; completed local trip history remains readable.
The screen uses one Firestore listener for the selected shared list and
never replaces its snapshot with a stale editor record. Shared writes
do not block the screen while awaiting server acknowledgement. Private
lists do not need a connection. Initial export is confirmed and the local
reference persisted before exposing an invitation. A mismatching remote
snapshot after interrupted import is rejected rather than overwritten.
Restart and recovery of differing interrupted imports remain open.
The regular Android entry point uses local SQLite by default. An
explicit Android client configuration selects the cloud-enabled entry
point with the same database and shared adapter. Anonymous identity is
opened lazily for sharing, joining or accessing a linked list; no
network registration is needed for private lists. The emulator retains
a separate project and database. Do not switch a configured app with
existing shared references to another cloud project or a local-only
build. Project changes and account recovery are not implemented.

The planner now treats item entry as an unpersisted draft until the
details form is saved. Tapping the text opens that form; only the
checkbox changes status. Save of a new or reactivated item updates the
active row and confirmed details in one transaction. New drafts suggest
a unit from the catalog or piece without inventing a quantity. This
changes the earlier quick-add interaction by user request, not the
stored item identity or history semantics.

Schema v8 adds a separate local `shopping_catalog_corrections` table,
keyed by stable catalog concept ID and assortment profile. Explicit KEEP
or EXCLUDE choices change standard suggestions, not list rows, quantities,
manual departments, history, or shared-list identity. Deleting the local
decision restores the bundled default. The user can explicitly copy only
these decisions as JSON for maintainer review; nothing is sent to a service.
This is a KEKS decision, not a claim about Agrama.

Schema v9 adds a constrained profile to the local list header. The
default `general` preserves the old department order, labels and union
of standard suggestions for all migrated lists; `supermarket`,
`drugstore` and `hardware` opt into the compiled shopping areas.
The list name and UUID are independent of this preference. Changing it
updates only the local header, never shopping_items, trip history or
catalog corrections. Explicit stored departments (including Other) win
over inferred areas; unrecognized or ambiguous names stay in Other unless
the user has chosen a department. Legacy categories absent from the area
order remain available before Other. This is a KEKS decision.

The preference is device-local for shared lists too: the owner keeps
their preference when sharing, a guest starts with general, and changing
either preference does not touch Firestore or its authorization model.
The SQLite reference/selection and archived item boundaries remain
unchanged; shared items still come exclusively from the remote cache.
Shared shopping trips remain outside this slice.

Schema v10 introduces sparse device-local item placement metadata
(`shopping_item_placements`), keyed by the existing list UUID and literal
item name, with optional selected stable catalog concept ID and a map of
area choices by assortment profile. This is a KEKS decision (#51), not an
observed Agrama behavior. The list/item identity and legacy department
column are unchanged. A valid local area choice wins in its own profile;
otherwise the legacy department wins, unless the user explicitly selects
Automatic for that profile. Inference uses the chosen concept independently
of area choice, or the unique literal alias; unresolved names are Other.
Absent or stale area IDs fall back without hiding an item. A missing selected
concept is not silently replaced by a different concept. The dialog offers
the old saved department and Automatic separately; selecting Automatic does
not reinterpret old values in other profiles. Unit hints follow the chosen
concept; saved units and quantities are not recalculated.

Private detail/reactivation saves and their placement changes share one
SQLite transaction. Empty placement rows are removed. Cleanup and trips do
not alter the placement; historical trip snapshots remain unchanged. The
metadata is loaded once per selected list or trip, not per search or row.
The table has a foreign key only to the list header: a shared list's
local metadata does not require or create archived item rows. Owner choices
are not exported to guests. A shared item edit saves the device-local
preference before queuing any changed remote details; a placement-only
edit sends no remote write. A rejected or delayed shared-item write can
leave a local name preference but does not synthesize a shared row. Only
the existing authorized Firestore snapshot controls shared item visibility,
and Firestore payloads, security rules and identity mapping are unchanged.
A snapshot error clears the displayed items, invalidates the view
generation and stops watching without waiting for asynchronous subscription
cleanup. Private list selection remains available during that cleanup.
The regression deliberately blocks cancellation to prove this ordering;
no local archive or delayed snapshot may replace the failed shared view.
If the catalog is unavailable the legacy grouping remains usable; saved
local preferences are retained for the next successful catalog load.

Schema v11 adds a nullable local `shopping_lists.trashed_at` (#56, a KEKS
decision). Active selection and the trash derive from the same header;
soft removal retains the UUID, item rows, trip history, preferences and
shared identity. The selection is cleared or moved to an active list in
the same transaction. An unfinished local shopping trip blocks removal.
Restoring retains the original identity; explicitly accepting a valid
invitation to an existing trashed shared reference also restores it.
Emptying the trash deletes only trashed headers and their existing local
foreign-key cascades. It sends no Firestore writes, removes no server-side
memberships and does not transfer ownership. A user who purges a shared
reference needs a valid invitation to add that list again. There is no
claim of cloud deletion, selective Firestore SDK cache erasure or automatic
account/owner recovery.

## Open questions

Verify the original state transitions, name normalization, quantity and
locale rules, list creation/deletion, lastConfirmed and timestamp semantics
and the actual cloud paths/conflict behavior before claiming equivalence.
A compiled symbol is not evidence of an implementation or runtime behavior.
Use separate KEKS decisions where the reference is inconclusive.

Do not infer authorization from a UUID or a share URL. Validate rules,
revocation, offline writes and concurrent updates before shared lists
are released. Local use must not initialize a hosted service.
