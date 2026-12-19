import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keks/firestore_configuration.dart';
import 'package:keks/firestore_shared_list_access.dart';
import 'package:keks/main.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic client metadata only; no Firebase connection is made by these tests.
Map<String, Object?> androidClient({
  String packageName = 'com.github.dickhorner.keks',
  String appId = '1:123456789:android:fixture',
  String apiKey = 'fixture-only-not-a-real-key',
}) => {
  'client_info': {
    'mobilesdk_app_id': appId,
    'android_client_info': {'package_name': packageName},
  },
  'api_key': [{'current_key': apiKey}],
};

String configuration({
  String projectId = 'keks-fixture',
  String senderId = '123456789',
  List<Map<String, Object?>>? clients,
}) => jsonEncode({
  'project_info': {'project_id': projectId, 'project_number': senderId},
  'client': clients ?? [androidClient()],
});

void main() {
  setUpAll(sqfliteFfiInit);

  test('Selects the exact Android client, without initializing Firebase', () {
    final options = cloudFirebaseOptions(configuration(clients: [
      androidClient(packageName: 'other.android.app'),
      androidClient(),
    ]))!;
    expect(options.projectId, 'keks-fixture');
    expect(options.messagingSenderId, '123456789');
    expect(options.appId, '1:123456789:android:fixture');
    expect(options.apiKey, 'fixture-only-not-a-real-key');
    expect(cloudFirebaseOptions(''), isNull);
  });

  test('Rejects malformed, emulator, mismatched and ambiguous client configs', () {
    for (final config in [
      '{',
      '{}',
      configuration(projectId: 'demo-keks'),
      configuration(projectId: ''),
      configuration(senderId: 'bad'),
      configuration(clients: [androidClient(packageName: 'other.android.app')]),
      configuration(clients: [androidClient(appId: '1:999:android:fixture')]),
      configuration(clients: [androidClient(apiKey: '')]),
      configuration(clients: [androidClient(), androidClient()]),
    ]) {
      expect(() => cloudFirebaseOptions(config), throwsFormatException);
    }
  });

  test('Configured and local-only entry points keep the same private store', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    final list = (await store.loadLists()).single;
    final item = await store.addItem(list.uuid, 'Private item');
    final local = KeksApp.configured(store, '');
    expect(local.store, same(store));
    expect(local.sharedLists, isNull);
    expect(local.openSharing, isNull);
    const buildConfig = String.fromEnvironment('KEKS_FIREBASE_CONFIG');
    final suppliedConfig = Platform.environment['KEKS_FIREBASE_CONFIG'];
    if (suppliedConfig != null && suppliedConfig.isNotEmpty) {
      expect(buildConfig, isNotEmpty);
      expect(
        jsonEncode(jsonDecode(buildConfig)) ==
            jsonEncode(jsonDecode(suppliedConfig)),
        isTrue,
        reason: 'The build-time define must match the supplied configuration',
      );
    }
    final configured = KeksApp.configured(
      store, buildConfig.isEmpty ? configuration() : buildConfig,
    );
    addTearDown(configured.sharedLists!.dispose);
    expect(configured.store, same(store));
    expect(configured.sharedLists, isA<FirestoreSharedListAccess>());
    expect(configured.openSharing, isNotNull);
    expect(await configured.sharedLists!.loadReferences(), isEmpty);
    expect(await configured.store.loadItems(list.uuid), [item]);
  });

  test('A failed lazy connection does not bind or modify a private list', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    var attempts = 0;
    final access = FirestoreSharedListAccess(store, () async {
      attempts++;
      throw StateError('Offline');
    });
    addTearDown(access.dispose);
    final list = (await store.loadLists()).single;
    final item = await store.addItem(list.uuid, 'Private item');
    expect(await access.loadReferences(), isEmpty);
    expect(attempts, 0);
    await expectLater(access.share(list), throwsStateError);
    await expectLater(access.share(list), throwsStateError);
    expect(attempts, 2);
    expect(await access.loadReferences(), isEmpty);
    expect(await store.loadItems(list.uuid), [item]);
  });
}
