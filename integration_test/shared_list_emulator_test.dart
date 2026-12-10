import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:uuid/uuid.dart';

const _options = FirebaseOptions(
  apiKey: 'AIzaSy000000000000000000000000000000000',
  appId: '1:1234567890:android:0123456789abcdef012345',
  messagingSenderId: '1234567890',
  projectId: 'demo-keks',
);
const _host = String.fromEnvironment(
  'KEKS_FIREBASE_HOST',
  defaultValue: '10.0.2.2',
);
const _timeout = Duration(seconds: 15);
const _server = GetOptions(source: Source.server);

Future<({String uid, FirebaseFirestore firestore})> _connect(String name) async {
  final app = await Firebase.initializeApp(name: name, options: _options);
  addTearDown(app.delete);
  final auth = FirebaseAuth.instanceFor(app: app);
  await auth.useAuthEmulator(_host, 9099, automaticHostMapping: false);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  firestore.useFirestoreEmulator(_host, 8080, automaticHostMapping: false);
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

  testWidgets('Two clients exchange independent edits and enforce revocation', (
    tester,
  ) async {
    if (_host != '10.0.2.2' && _host != '127.0.0.1') {
      throw ArgumentError.value(_host, 'KEKS_FIREBASE_HOST', 'Local host only');
    }
    // Firestore needs the default app to resolve its platform singleton.
    // Only the two named test clients are deleted during teardown.
    await Firebase.initializeApp(options: _options);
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
}
