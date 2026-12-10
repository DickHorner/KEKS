import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:uuid/uuid.dart';

import 'shared_list_invites.dart';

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
    final list = (uuid: const Uuid().v4(), title: 'Weekend');
    final item = (
      name: 'Eggs',
      status: ShoppingItemStatus.visible,
      quantity: null,
      unit: 'pack',
      note: 'Free range',
      department: 'dairy',
    );
    final link = await ownerInvites.share(list, [item]).timeout(_timeout);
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

    final joined = await guestInvites.join(link).timeout(_timeout);
    expect(joined.title, list.title);
    expect(joined.items, [item]);
    expect((await guestInvites.join(token).timeout(_timeout)).items, [item]);
    await expectLater(
      outsiderInvites.join(link).timeout(_timeout),
      _permissionDenied,
    );

    await owner.firestore.doc(guestMember.path).delete().timeout(_timeout);
    await expectLater(
      guestInvites.join(link).timeout(_timeout),
      throwsStateError,
    );

    final disabled = await ownerInvites.share(list, [item]).timeout(_timeout);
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
