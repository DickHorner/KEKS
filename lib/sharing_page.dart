import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'firestore_shared_list_access.dart';
import 'shared_list_invites.dart';
import 'shopping_list_store.dart';

class SharingPage extends StatefulWidget {
  const SharingPage({
    super.key,
    this.list,
    this.invitation,
    required this.sharing,
  });

  final ShoppingList? list;
  final String? invitation;
  final FirestoreSharedListAccess sharing;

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
      final link = await widget.sharing.share(widget.list!);
      if (mounted) setState(() => _link = link);
    },
    _de
        ? 'Einladung konnte nicht erstellt werden. Prüfe den Zugriff und beende ggf. den lokalen Einkauf.'
        : 'Could not create an invitation. Check access and finish any local trip.',
  );

  Future<void> _join() async {
    var joined = false;
    await _run(
      () async {
        await widget.sharing.join(_invitation.text);
        joined = true;
      },
      _de
          ? 'Einladung ungültig oder Beitritt fehlgeschlagen.'
          : 'Invalid invitation or could not join.',
    );
    if (mounted && joined) Navigator.of(context).pop();
  }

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
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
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
