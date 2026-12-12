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
metadata for the regular list screen in the debug-only sharing entry
point. Local active-item reads, writes and new shopping trips reject
registered IDs; completed local trip history remains readable.
The screen uses one Firestore listener for the selected shared list and
never replaces its snapshot with a stale editor record. Shared writes
do not block the screen while awaiting server acknowledgement. Private
lists do not need a connection. Initial export is confirmed and the local
reference persisted before exposing an invitation. A mismatching remote
snapshot after interrupted import is rejected rather than overwritten.
Restart and recovery of differing interrupted imports remain open.
The release entry point still uses local SQLite only.

## Planner entry and unit defaults

The planner opens the existing detail editor for all new, catalog and
history additions before any write. Cancel does not add or reactivate an
item. The label opens details; only the separate checkbox toggles status.
Entries without a stored unit select the catalog's first suggested unit
or piece when the name has no suggestion. The six common choices are
always available; other catalog units and legacy/custom text remain
supported. Existing details are prefilled, and unspecified quantities
remain null. Opening and cancelling an existing editor changes no data. Saving
the confirmed details and visible status is one SQLite transaction or
one Firestore merge. On re-add, Firestore only writes details changed
from the original snapshot; a concurrent edit to another field survives.
A failed add retains the entered name and details for retry in the
current screen session. No new schema or service is introduced.

Convenience / prepared foods is a separate category for fresh pasta,
prepared dough and ready-to-heat meals/soups. Explicit existing manual
departments are preserved; inferred categories use the updated catalog.
Dry pasta, frozen food, instant dry soup and canned soup remain separate.

## Open questions

Verify the original state transitions, name normalization, quantity and
locale rules, list creation/deletion, lastConfirmed and timestamp semantics
and the actual cloud paths/conflict behavior before claiming equivalence.
A compiled symbol is not evidence of an implementation or runtime behavior.
Use separate KEKS decisions where the reference is inconclusive.

Do not infer authorization from a UUID or a share URL. Validate rules,
revocation, offline writes and concurrent updates before shared lists
are released. Local use must not initialize a hosted service.
