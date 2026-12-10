import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:uuid/uuid.dart';

const emulatorOptions = FirebaseOptions(
  apiKey: 'AIzaSy000000000000000000000000000000000',
  appId: '1:1234567890:android:0123456789abcdef012345',
  messagingSenderId: '1234567890',
  projectId: 'demo-keks',
);
const emulatorHost = String.fromEnvironment(
  'KEKS_FIREBASE_HOST',
  defaultValue: '10.0.2.2',
);

class SharedListInvites {
  const SharedListInvites(this.firestore, this.uid);

  final FirebaseFirestore firestore;
  final String uid;

  static final _tokenPattern = RegExp(r'^[0-9a-f]{32}$');
  static const _server = GetOptions(source: Source.server);

  static String? tokenFrom(String input) {
    final text = input.trim();
    if (_tokenPattern.hasMatch(text)) return text;
    final uri = Uri.tryParse(text);
    if (uri == null ||
        uri.scheme != 'keks' ||
        uri.authority != 'invite' ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.pathSegments.length != 1) {
      return null;
    }
    final token = uri.pathSegments.single;
    return _tokenPattern.hasMatch(token) ? token : null;
  }

  Future<String> share(ShoppingList list, List<ShoppingItem> items) async {
    final listRef = firestore
        .collection('testLists')
        .doc('${uid}_${list.uuid}');
    final token = const Uuid().v4().replaceAll('-', '');
    final invite = firestore.collection('testInvites').doc(token);
    await firestore.runTransaction((txn) async {
      final existing = await txn.get(listRef);
      if (!existing.exists) {
        txn.set(listRef, {'owner': uid, 'title': list.title});
        for (final item in items) {
          final id = base64Url.encode(utf8.encode(item.name));
          txn.set(listRef.collection('items').doc(id), {
            'name': item.name,
            'status': item.status.name,
            'quantity': item.quantity,
            'unit': item.unit,
            'note': item.note,
            'department': item.department,
          });
        }
      }
      txn.set(invite, {'listId': listRef.id, 'owner': uid, 'usedBy': null});
    });
    return 'keks://invite/$token';
  }

  Future<({String title, List<ShoppingItem> items})> join(String input) async {
    final token = tokenFrom(input);
    if (token == null) {
      throw const FormatException('Invalid K.E.K.S. invitation');
    }
    final inviteRef = firestore.collection('testInvites').doc(token);
    final listId = await firestore.runTransaction((txn) async {
      final invite = (await txn.get(inviteRef)).data();
      if (invite == null) throw StateError('Invitation unavailable');
      final id = invite['listId'] as String;
      final member = firestore.doc('testLists/$id/members/$uid');
      if (invite['usedBy'] == uid) {
        if (!(await txn.get(member)).exists) {
          throw StateError('Membership revoked');
        }
      } else {
        txn.set(member, {'invite': token});
        txn.update(inviteRef, {'usedBy': uid});
      }
      return id;
    });
    final list = firestore.collection('testLists').doc(listId);
    final header = await list.get(_server);
    final entries = await list.collection('items').get(_server);
    return (
      title: header.data()!['title'] as String,
      items: [
        for (final entry in entries.docs)
          (
            name: entry['name'] as String,
            status: ShoppingItemStatus.values.byName(entry['status'] as String),
            quantity: entry['quantity'] as int?,
            unit: entry['unit'] as String,
            note: entry['note'] as String,
            department: entry['department'] as String?,
          ),
      ],
    );
  }
}
