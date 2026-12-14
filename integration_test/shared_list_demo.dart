import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:keks/firestore_shared_list_access.dart';
import 'package:keks/main.dart';
import 'package:keks/shared_list_invites.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'emulator_config.dart';

void main() {
  if (!kDebugMode || !const ['10.0.2.2', '127.0.0.1'].contains(emulatorHost)) {
    throw StateError(
      'Sharing demo requires a debug build and local Firebase emulators.',
    );
  }
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalShoppingListStore(databaseFactory, 'keks-sharing-demo.db');
  final sharing = FirestoreSharedListAccess(store, _connect);
  runApp(KeksApp.withSharing(store: store, sharing: sharing));
}

Future<SharedListInvites> _connect() async {
  final app = await Firebase.initializeApp(options: emulatorOptions);
  final auth = FirebaseAuth.instanceFor(app: app);
  await auth.useAuthEmulator(emulatorHost, 9099, automaticHostMapping: false);
  final db = FirebaseFirestore.instanceFor(app: app);
  db.useFirestoreEmulator(emulatorHost, 8080, automaticHostMapping: false);
  final user = auth.currentUser ?? (await auth.signInAnonymously()).user!;
  return SharedListInvites(db, user.uid);
}
