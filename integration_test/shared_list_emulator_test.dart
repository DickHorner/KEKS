import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keks/main.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:material_ui/material_ui.dart' show Checkbox, ListTile, Locale, SizedBox, ValueKey;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'package:keks/firestore_shared_list_access.dart';
import 'package:keks/shared_list_invites.dart';
import 'package:keks/shared_list_items.dart';

import 'emulator_config.dart';

const _timeout = Duration(seconds: 15);
const _server = GetOptions(source: Source.server);
final _clients = <FirebaseApp>[];

Future<({String uid, FirebaseFirestore firestore})> _connect(
  String name,
) async {
  if (emulatorHost != '10.0.2.2' && emulatorHost != '127.0.0.1') {
    throw ArgumentError.value(
      emulatorHost,
      'KEKS_FIREBASE_HOST',
      'Local host only',
    );
  }
  final app = await Firebase.initializeApp(
    name: name,
    options: emulatorOptions,
  );
  _clients.add(app);
  final auth = FirebaseAuth.instanceFor(app: app);
  await auth.useAuthEmulator(emulatorHost, 9099, automaticHostMapping: false);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  firestore.useFirestoreEmulator(
    emulatorHost,
    8080,
    automaticHostMapping: false,
  );
  final credentials = await auth.signInAnonymously().timeout(_timeout);
  return (uid: credentials.user!.uid, firestore: firestore);
}

Matcher get _permissionDenied => throwsA(
  isA<FirebaseException>().having(
    (error) => error.code,
    'code',
    'permission-denied',
  ),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Named clients share the native Auth emulator configuration. Keep them
  // alive until the suite finishes; deleting one between cases can leave
  // the Android SDK referring to a deleted FirebaseApp.
  tearDownAll(() async {
    for (final app in _clients.reversed) {
      await app.delete();
    }
  });

  testWidgets('Two clients exchange independent edits and enforce revocation', (
    tester,
  ) async {
    // Firestore needs the default app to resolve its platform singleton.
    // Named test clients are deleted after all cases have finished.
    await Firebase.initializeApp(options: emulatorOptions);
    final owner = await _connect('owner');
    final participant = await _connect('participant');
    expect(participant.uid, isNot(owner.uid));
    final listPath = 'testLists/${const Uuid().v4()}';
    final list = owner.firestore.doc(listPath);
    final ownerItem = list.collection('items').doc('eggs');
    final participantItem = participant.firestore.doc(ownerItem.path);
    final membership = list.collection('members').doc(participant.uid);

    await list.set({'owner': owner.uid}).timeout(_timeout);
    await ownerItem
        .set({'quantity': null, 'status': ShoppingItemStatus.visible.name})
        .timeout(_timeout);
    await expectLater(
      participantItem.get(_server).timeout(_timeout),
      _permissionDenied,
    );
    await expectLater(
      participant.firestore.doc(membership.path).set({}).timeout(_timeout),
      _permissionDenied,
    );

    await membership.set({}).timeout(_timeout);
    final liveQuantity = participantItem
        .snapshots(includeMetadataChanges: true)
        .firstWhere(
          (snapshot) =>
              snapshot.data()?['quantity'] == 2 &&
              !snapshot.metadata.isFromCache,
        )
        .timeout(_timeout);
    await ownerItem.update({'quantity': 2}).timeout(_timeout);
    await liveQuantity;

    await participant.firestore.disableNetwork();
    final pendingStatus = participantItem
        .snapshots(includeMetadataChanges: true)
        .firstWhere(
          (snapshot) =>
              snapshot.metadata.hasPendingWrites &&
              snapshot.data()?['status'] == ShoppingItemStatus.confirmed.name,
        )
        .timeout(_timeout);
    final statusWrite = participantItem.update({
      'status': ShoppingItemStatus.confirmed.name,
    });
    final accepted = expectLater(statusWrite, completes);
    await pendingStatus;
    await ownerItem.update({'quantity': 3}).timeout(_timeout);
    await participant.firestore.enableNetwork();
    await accepted.timeout(_timeout);
    expect((await ownerItem.get(_server).timeout(_timeout)).data(), {
      'quantity': 3,
      'status': ShoppingItemStatus.confirmed.name,
    });

    await participant.firestore.disableNetwork();
    final rejected = expectLater(
      participantItem.update({'quantity': 4}),
      _permissionDenied,
    );
    await membership.delete().timeout(_timeout);
    await participant.firestore.enableNetwork();
    await rejected.timeout(_timeout);
    expect(
      (await ownerItem.get(_server).timeout(_timeout)).data()?['quantity'],
      3,
    );
    await expectLater(
      participantItem.get(_server).timeout(_timeout),
      _permissionDenied,
    );
  });

  testWidgets('Shares one list and consumes its invitation once', (
    tester,
  ) async {
    await Firebase.initializeApp(options: emulatorOptions);
    final owner = await _connect('sharing-owner');
    final guest = await _connect('sharing-guest');
    final outsider = await _connect('sharing-outsider');
    final ownerInvites = SharedListInvites(owner.firestore, owner.uid);
    final guestInvites = SharedListInvites(guest.firestore, guest.uid);
    final outsiderInvites = SharedListInvites(outsider.firestore, outsider.uid);
    final suffix = const Uuid().v4();
    final ownerStore = LocalShoppingListStore(databaseFactory, 'owner-$suffix.db');
    final guestStore = LocalShoppingListStore(databaseFactory, 'guest-$suffix.db');
    addTearDown(() async {
      await ownerStore.close();
      await guestStore.close();
      await databaseFactory.deleteDatabase('owner-$suffix.db');
      await databaseFactory.deleteDatabase('guest-$suffix.db');
    });
    final ownerAccess = FirestoreSharedListAccess(ownerStore, () async => ownerInvites);
    final guestAccess = FirestoreSharedListAccess(guestStore, () async => guestInvites);
    addTearDown(ownerAccess.dispose);
    addTearDown(guestAccess.dispose);
    final privateList = (await ownerStore.loadLists()).single;
    final privateItem = await ownerStore.addItem(privateList.uuid, 'Private');
    final list = await ownerStore.createList('Weekend', profile: 'supermarket');
    await ownerStore.addItem(list.uuid, 'Eggs', department: 'dairy');
    await ownerStore.setQuantity(list.uuid, 'Eggs', null, 'pack', note: 'Free range');
    final item = (
      name: 'Eggs',
      status: ShoppingItemStatus.visible,
      quantity: null,
      unit: 'pack',
      note: 'Free range',
      department: 'dairy',
    );
    // An interrupted export must not silently discard subsequent local edits.
    expect(await ownerInvites.prepareList(list, [item]).timeout(_timeout),
        '${owner.uid}_${list.uuid}');
    await expectLater(ownerInvites.prepareList(list, []).timeout(_timeout),
        throwsStateError);
    final link = await ownerAccess.share(list).timeout(_timeout);
    final ownerRef = (await ownerAccess.loadReferences()).single;
    expect(ownerRef.localId, list.uuid);
    expect(ownerRef.accountUid, owner.uid);
    expect(await ownerStore.selectedListId(), list.uuid);
    await expectLater(ownerStore.loadItems(list.uuid), throwsStateError);
    expect(await ownerStore.loadItems(privateList.uuid), [privateItem]);
    final token = SharedListInvites.tokenFrom(link)!;
    expect(SharedListInvites.tokenFrom(token), token);
    expect(SharedListInvites.tokenFrom('https://example.com/$token'), isNull);
    final path = 'testLists/${owner.uid}_${list.uuid}';
    final guestMember = guest.firestore.doc('$path/members/${guest.uid}');
    await expectLater(
      guest.firestore.doc(path).get(_server),
      _permissionDenied,
    );
    await expectLater(guestMember.set({'invite': token}), _permissionDenied);
    await expectLater(
      guest.firestore.doc('testInvites/$token').update({'usedBy': guest.uid}),
      _permissionDenied,
    );

    final guestList = await guestAccess.join(link).timeout(_timeout);
    expect(guestList.title, list.title);
    expect(guestList.profile, 'general');
    expect((await ownerStore.loadLists()).last.profile, 'supermarket');
    final guestRef = (await guestAccess.loadReferences()).single;
    expect(guestRef.localId, guestList.uuid);
    expect(guestRef.remoteId, ownerRef.remoteId);
    expect(guestRef.accountUid, guest.uid);
    expect(await guestStore.selectedListId(), guestList.uuid);
    expect(await guestAccess.join(token).timeout(_timeout), guestList);
    expect((await guestStore.loadLists()).length, 2);
    await expectLater(guestStore.addItem(guestList.uuid, 'Private copy'), throwsStateError);
    await expectLater(guestAccess.share(guestList).timeout(_timeout), throwsStateError);
    await expectLater(
      guestAccess.watch(ownerRef).first.timeout(_timeout), throwsStateError,
    );

    final joined = await guestInvites.join(link).timeout(_timeout);
    expect(joined.title, list.title);
    expect(joined.items, [item]);
    expect((await guestInvites.join(token).timeout(_timeout)).items, [item]);

    final ownerItems = SharedListItems(owner.firestore, joined.listId);
    final guestItems = SharedListItems(guest.firestore, joined.listId);
    await guest.firestore.disableNetwork();
    try {
      await guestStore.setListProfile(guestList.uuid, 'drugstore');
      await guestStore.setSharedItemPlacement(guestList.uuid, 'Eggs',
        (conceptId: 'atlas:egg', areas: const {'drugstore': 'food'}));
      expect((await guestStore.loadItemPlacements(guestList.uuid))['Eggs']?.areas,
        {'drugstore': 'food'});
      expect(await ownerStore.loadItemPlacements(list.uuid), isEmpty);
      expect((await guestStore.loadLists()).last.profile, 'drugstore');
      expect((await ownerStore.loadLists()).last.profile, 'supermarket');
      await expectLater(guestStore.loadItems(guestList.uuid), throwsStateError);
    } finally {
      await guest.firestore.enableNetwork();
    }
    expect(await guestItems.loadItems(options: _server).timeout(_timeout), [item]);
    final outsiderItems = SharedListItems(outsider.firestore, joined.listId);
    expect(joined.listId, '${owner.uid}_${list.uuid}');
    await expectLater(
      outsiderItems.addItem('Unauthorized').timeout(_timeout),
      _permissionDenied,
    );

    // The usual list screen, not a separate read-only demo, consumes the
    // real Firestore stream. Wait for actual item widgets, not just SDK data.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(KeksApp(store: ownerStore, sharedLists: ownerAccess));
    Future<void> waitForRow(String name) async {
      final row = find.byKey(ValueKey('item:$name'));
      final deadline = DateTime.now().add(_timeout);
      while (row.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(row, findsOneWidget);
      expect(tester.widget<ListTile>(row).leading, isA<Checkbox>());
    }
    await waitForRow('Eggs');

    final added = ownerAccess.watch(ownerRef).firstWhere(
      (view) => !view.fromCache && view.items.any((entry) => entry.name == 'Flour'),
    ).timeout(_timeout);
    await guestAccess.addItem(guestRef, '  Flour  ').timeout(_timeout);
    await waitForRow('Flour');
    expect(find.byKey(const ValueKey('item:Private')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    final initial = (await added).items.singleWhere((entry) => entry.name == 'Flour');
    expect(initial, (
      name: 'Flour', status: ShoppingItemStatus.visible, quantity: null,
      unit: '', department: null, note: '',
    ));
    final edited = (
      name: initial.name, status: initial.status, quantity: 2,
      unit: 'kg', department: 'baking', note: 'Wholemeal',
    );
    await guestAccess.updateItem(guestRef, initial, edited).timeout(_timeout);
    // The owner still has the old snapshot. Checking it must not overwrite
    // any detail the guest has just changed.
    final checked = (
      name: initial.name, status: ShoppingItemStatus.confirmed,
      quantity: initial.quantity, unit: initial.unit,
      department: initial.department, note: initial.note,
    );
    await ownerAccess.updateItem(ownerRef, initial, checked).timeout(_timeout);
    expect(
      (await guestItems.loadItems(options: _server).timeout(_timeout))
          .singleWhere((entry) => entry.name == 'Flour'),
      (
        name: edited.name, status: ShoppingItemStatus.confirmed,
        quantity: edited.quantity, unit: edited.unit,
        department: edited.department, note: edited.note,
      ),
    );
    await guestItems.addItem('Flour').timeout(_timeout);
    final reopened = await ownerItems.loadItems(options: _server).timeout(_timeout);
    expect(reopened, [item, edited]);

    final hidden = (
      name: edited.name, status: ShoppingItemStatus.hidden,
      quantity: edited.quantity, unit: edited.unit,
      department: edited.department, note: edited.note,
    );
    await ownerItems.updateItem(edited, hidden).timeout(_timeout);
    await ownerItems.updateItem(edited, (
      name: edited.name, status: edited.status, quantity: edited.quantity,
      unit: edited.unit, department: edited.department, note: 'First edit',
    )).timeout(_timeout);
    final changedNote = (
      name: edited.name, status: edited.status, quantity: edited.quantity,
      unit: edited.unit, department: edited.department, note: 'Organic',
    );
    await guestItems.updateItem(edited, changedNote).timeout(_timeout);
    expect(
      (await ownerItems.loadItems(options: _server).timeout(_timeout))
          .singleWhere((entry) => entry.name == 'Flour'),
      (
        name: hidden.name, status: hidden.status, quantity: hidden.quantity,
        unit: hidden.unit, department: hidden.department, note: changedNote.note,
      ),
    );
    // Exercise the new adapter's offline merge and pending metadata, not
    // just direct Firestore document updates from the first test.
    await guest.firestore.disableNetwork();
    final pending = guestAccess.watch(guestRef).firstWhere(
      (view) => view.pendingWrites && view.items.any((entry) => entry.name == 'Rice'),
    ).timeout(_timeout);
    final queued = expectLater(guestAccess.addItem(guestRef, 'Rice', department: 'grains'), completes);
    try {
      final rice = (await pending).items.singleWhere((entry) => entry.name == 'Rice');
      expect(rice.quantity, isNull);
      expect(rice.department, 'grains');
    } finally {
      await guest.firestore.enableNetwork();
    }
    await queued.timeout(_timeout);
    expect(
      (await ownerItems.loadItems(options: _server).timeout(_timeout))
          .singleWhere((entry) => entry.name == 'Rice').quantity,
      isNull,
    );
    await expectLater(
      outsiderInvites.join(link).timeout(_timeout),
      _permissionDenied,
    );

    await guestAccess.addItem(
      guestRef, 'Yogurt', department: 'dairy',
      details: (quantity: 2, unit: 'pack', note: 'Plain'),
    ).timeout(_timeout);
    final yogurt = (await ownerItems.loadItems(options: _server).timeout(_timeout))
        .singleWhere((entry) => entry.name == 'Yogurt');
    expect(yogurt, (
      name: 'Yogurt', status: ShoppingItemStatus.visible, quantity: 2,
      unit: 'pack', department: 'dairy', note: 'Plain',
    ));
    final newer = (
      name: yogurt.name, status: yogurt.status, quantity: yogurt.quantity,
      unit: yogurt.unit, department: yogurt.department, note: 'Remote note',
    );
    await ownerAccess.updateItem(ownerRef, yogurt, newer).timeout(_timeout);
    await guestAccess.addItem(
      guestRef, yogurt.name, department: yogurt.department, before: yogurt,
      details: (quantity: 3, unit: yogurt.unit, note: yogurt.note),
    ).timeout(_timeout);
    expect(
      (await ownerItems.loadItems(options: _server).timeout(_timeout))
          .singleWhere((entry) => entry.name == yogurt.name),
      (name: yogurt.name, status: yogurt.status, quantity: 3,
        unit: yogurt.unit, department: yogurt.department, note: 'Remote note'),
    );

    await owner.firestore.doc(guestMember.path).delete().timeout(_timeout);
    await expectLater(
      guestItems.addItem('Revoked').timeout(_timeout),
      _permissionDenied,
    );
    await expectLater(
      guestItems.updateItem(edited, (
        name: edited.name, status: edited.status, quantity: edited.quantity,
        unit: edited.unit, department: edited.department, note: 'Revoked edit',
      )).timeout(_timeout),
      _permissionDenied,
    );
    await expectLater(
      guestInvites.join(link).timeout(_timeout),
      throwsStateError,
    );

    final disabled = await ownerAccess.share(list).timeout(_timeout);
    final disabledToken = SharedListInvites.tokenFrom(disabled)!;
    await owner.firestore
        .doc('testInvites/$disabledToken')
        .delete()
        .timeout(_timeout);
    await expectLater(
      outsiderInvites.join(disabled).timeout(_timeout),
      _permissionDenied,
    );
  });
}
