import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:keks/main.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:sqflite/sqflite.dart';

import 'shared_list_invites.dart';

void main() {
  if (!kDebugMode || !const ['10.0.2.2', '127.0.0.1'].contains(emulatorHost)) {
    throw StateError(
      'Sharing demo requires a debug build and local Firebase emulators.',
    );
  }
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalShoppingListStore(databaseFactory, 'keks-sharing-demo.db');
  Future<SharedListInvites>? connection;
  Future<SharedListInvites> connect() async {
    try {
      return await (connection ??= _connect());
    } catch (_) {
      connection = null;
      rethrow;
    }
  }

  runApp(
    KeksApp(
      store: store,
      openSharing: (context, list) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SharingPage(list: list, store: store, connect: connect),
        ),
      ),
      onGenerateRoute: (settings) {
        final link = settings.name;
        if (link == null || SharedListInvites.tokenFrom(link) == null) {
          return null;
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) =>
              SharingPage(invitation: link, store: store, connect: connect),
        );
      },
    ),
  );
}

Future<SharedListInvites> _connect() async {
  final app = await Firebase.initializeApp(options: emulatorOptions);
  final auth = FirebaseAuth.instanceFor(app: app);
  await auth.useAuthEmulator(emulatorHost, 9099, automaticHostMapping: false);
  final db = FirebaseFirestore.instanceFor(app: app);
  db.useFirestoreEmulator(emulatorHost, 8080, automaticHostMapping: false);
  final credential = await auth.signInAnonymously();
  return SharedListInvites(db, credential.user!.uid);
}

class SharingPage extends StatefulWidget {
  const SharingPage({
    super.key,
    this.list,
    this.invitation,
    required this.store,
    required this.connect,
  });

  final ShoppingList? list;
  final String? invitation;
  final ShoppingListStore store;
  final Future<SharedListInvites> Function() connect;

  @override
  State<SharingPage> createState() => _SharingPageState();
}

class _SharingPageState extends State<SharingPage> {
  late final _invitation = TextEditingController(text: widget.invitation);
  String? _link;
  String? _error;
  bool _busy = false;

  bool get _de => Localizations.localeOf(context).languageCode == 'de';

  Future<void> _run(Future<void> Function() action, String error) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() => _run(
    () async {
      final list = widget.list!;
      final items = await widget.store.loadItems(list.uuid);
      final client = await widget.connect();
      final link = await client.share(list, [
        for (final item in items)
          if (item.status != ShoppingItemStatus.hidden) item,
      ]);
      if (mounted) setState(() => _link = link);
    },
    _de
        ? 'Einladung konnte nicht erstellt werden.'
        : 'Could not create an invitation.',
  );

  Future<void> _join() => _run(
    () async {
      final input = _invitation.text;
      if (SharedListInvites.tokenFrom(input) == null) {
        throw const FormatException('Invalid invitation');
      }
      final client = await widget.connect();
      final list = await client.join(input);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            appBar: AppBar(title: Text(list.title)),
            body: ListView(
              children: [
                for (final item in list.items)
                  ListTile(
                    leading: Icon(
                      item.status == ShoppingItemStatus.confirmed
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                    ),
                    title: Text(item.name),
                    subtitle: Text(
                      [
                        if (item.quantity != null) item.quantity.toString(),
                        if (item.unit.isNotEmpty) item.unit,
                        if (item.note.isNotEmpty) item.note,
                      ].join(' '),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
    _de
        ? 'Einladung ungültig oder Beitritt fehlgeschlagen.'
        : 'Invalid invitation or could not join.',
  );

  Future<void> _scan() async {
    final code = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const _ScannerPage()));
    if (!mounted || code == null) return;
    _invitation.text = code;
    await _join();
  }

  @override
  void dispose() {
    _invitation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = _link;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _de ? 'Liste teilen oder beitreten' : 'Share or join a list',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.list case final list?)
            FilledButton(
              onPressed: _busy ? null : _share,
              child: Text(
                _de ? '„${list.title}“ teilen' : 'Share “${list.title}”',
              ),
            ),
          if (link != null) ...[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  width: 220,
                  child: PrettyQrView.data(
                    data: link,
                    decoration: const PrettyQrDecoration(
                      background: Color(0xFFFFFFFF),
                      quietZone: PrettyQrQuietZone.modules(4),
                    ),
                  ),
                ),
              ),
            ),
            SelectableText(link),
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: link)),
              child: Text(_de ? 'Einladung kopieren' : 'Copy invitation'),
            ),
          ],
          const Divider(),
          TextField(
            controller: _invitation,
            decoration: InputDecoration(
              labelText: _de ? 'Einladung' : 'Invitation',
            ),
          ),
          FilledButton(
            onPressed: _busy ? null : _join,
            child: Text(_de ? 'Beitreten' : 'Join'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(_de ? 'Code scannen' : 'Scan code'),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) Text(error),
        ],
      ),
    );
  }
}

class _ScannerPage extends StatefulWidget {
  const _ScannerPage();

  @override
  State<_ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<_ScannerPage> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _found = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final de = Localizations.localeOf(context).languageCode == 'de';
    return Scaffold(
      appBar: AppBar(title: Text(de ? 'Code scannen' : 'Scan code')),
      body: MobileScanner(
        controller: _camera,
        onDetect: (capture) {
          if (_found || !mounted) return;
          for (final barcode in capture.barcodes) {
            final code = barcode.rawValue;
            if (code == null || SharedListInvites.tokenFrom(code) == null) {
              continue;
            }
            _found = true;
            Navigator.pop(context, code);
            break;
          }
        },
        errorBuilder: (_, _) => Center(
          child: Text(
            de
                ? 'Kamera nicht verfügbar. Füge den Link ein.'
                : 'Camera unavailable. Paste the invitation.',
          ),
        ),
      ),
    );
  }
}
