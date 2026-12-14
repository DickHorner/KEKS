import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'shared_list_invites.dart';

/// The Android client configuration is public project metadata, not an
/// administrative credential. An empty build define keeps KEKS local-only.
FirebaseOptions? cloudFirebaseOptions(String config) {
  if (config.isEmpty) return null;
  final decoded = jsonDecode(config);
  if (decoded case {
    'project_info': {
      'project_id': String projectId,
      'project_number': String senderId,
    },
    'client': List clients,
  }) {
    if (projectId.isEmpty || projectId.startsWith('demo-') ||
        !RegExp(r'^[0-9]+$').hasMatch(senderId)) {
      throw const FormatException('Expected a real Firebase project');
    }
    final matching = <FirebaseOptions>[];
    for (final client in clients) {
      if (client case {
        'client_info': {
          'mobilesdk_app_id': String appId,
          'android_client_info': {
            'package_name': 'com.github.dickhorner.keks',
          },
        },
        'api_key': [{'current_key': String apiKey}],
      }) {
        if (appId.startsWith('1:$senderId:android:') &&
            appId.length > '1:$senderId:android:'.length &&
            apiKey.trim().isNotEmpty) {
          matching.add(FirebaseOptions(
            apiKey: apiKey, appId: appId, messagingSenderId: senderId,
            projectId: projectId,
          ));
        }
      }
    }
    if (matching.length == 1) return matching.single;
  }
  throw const FormatException('Expected one KEKS Android client configuration');
}

/// Only called when opening, sharing or joining a shared list. Authentication
/// restores an existing identity before requesting a new anonymous account.
Future<SharedListInvites> connectCloudFirestore(FirebaseOptions options) async {
  final app = await Firebase.initializeApp(options: options);
  final auth = FirebaseAuth.instanceFor(app: app);
  final user = auth.currentUser ?? (await auth.signInAnonymously()).user!;
  return SharedListInvites(FirebaseFirestore.instanceFor(app: app), user.uid);
}
