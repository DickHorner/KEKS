import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'keks_strings.dart';
import 'shopping_catalog.dart';
import 'shopping_list_store.dart';

/// Local relevance decisions, independent of list items and synchronization.
class CatalogCorrectionPage extends StatefulWidget {
  const CatalogCorrectionPage({
    super.key,
    required this.store,
    required this.catalog,
    required this.initialQuery,
    required this.onChanged,
  });

  final ShoppingListStore store;
  final ShoppingCatalog catalog;
  final String initialQuery;
  final ValueChanged<ShoppingCatalog> onChanged;

  @override
  State<CatalogCorrectionPage> createState() => _CatalogCorrectionPageState();
}

class _CatalogCorrectionPageState extends State<CatalogCorrectionPage> {
  late ShoppingCatalog _catalog = widget.catalog;
  late final _query = TextEditingController(text: widget.initialQuery);
  bool _saving = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _edit(CatalogProduct product) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final strings = KeksStrings.of(context);
    final defaults = _catalog.defaultRelevance(product.id);
    final selected = Map<String, String>.of(_catalog.corrections[product.id] ?? {});
    final edited = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.catalogName(product)),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < ShoppingCatalog.relevanceProfiles.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String>(
                  key: ValueKey('relevance:${ShoppingCatalog.relevanceProfiles[i]}'),
                  initialValue: selected[ShoppingCatalog.relevanceProfiles[i]] ?? 'default',
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: strings.relevanceProfile(ShoppingCatalog.relevanceProfiles[i]),
                  ),
                  items: [
                    DropdownMenuItem(value: 'default', child: Text(strings.relevanceDefault(defaults[i]))),
                    for (final decision in ['KEEP', 'EXCLUDE'])
                      DropdownMenuItem(value: decision, child: Text(strings.relevanceDecision(decision))),
                  ],
                  onChanged: (value) {
                    final profile = ShoppingCatalog.relevanceProfiles[i];
                    if (value == 'default') {
                      selected.remove(profile);
                    } else if (value != null) {
                      selected[profile] = value;
                    }
                  },
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(<String, String>{}),
            child: Text(strings.catalogReset),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop({
              for (final profile in ShoppingCatalog.relevanceProfiles) profile: 'EXCLUDE',
            }),
            child: Text(strings.catalogExcludeAll),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(selected),
            child: Text(strings.save),
          ),
        ],
      ),
    );
    if (!mounted || edited == null) return;
    setState(() => _saving = true);
    try {
      final corrections = Map<String, Map<String, String>>.of(_catalog.corrections);
      if (edited.isEmpty) {
        corrections.remove(product.id);
      } else {
        corrections[product.id] = edited;
      }
      final updated = _catalog.withCorrections(corrections);
      await widget.store.setCatalogCorrection(product.id, edited);
      widget.onChanged(updated);
      if (mounted) setState(() => _catalog = updated);
    } catch (error) {
      debugPrint('Could not save catalog correction: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.catalogCorrectionFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyCorrections() async {
    final strings = KeksStrings.of(context);
    final ids = _catalog.corrections.keys.toList()..sort();
    final payload = const JsonEncoder.withIndent('  ').convert({
      for (final id in ids)
        id: {
          for (final profile in ShoppingCatalog.relevanceProfiles)
            if (_catalog.corrections[id]!.containsKey(profile))
              profile: _catalog.corrections[id]![profile],
        },
    });
    try {
      await Clipboard.setData(ClipboardData(text: payload));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.catalogExported)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.catalogExportFailed)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = KeksStrings.of(context);
    final products = _catalog.reviewProducts(_query.text);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.correctCatalog),
          actions: [
            IconButton(
              tooltip: strings.catalogExport,
              icon: const Icon(Icons.copy),
              onPressed: _saving || _catalog.corrections.isEmpty ? null : _copyCorrections,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: strings.catalogSearch,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              if (_saving) const LinearProgressIndicator(),
              Expanded(
                child: products.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _query.text.trim().isEmpty
                                ? strings.catalogCorrectionsEmpty
                                : strings.catalogNoMatch,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: products.length,
                        itemBuilder: (context, index) {
                          final product = products[index];
                          final subtitle = [
                            strings.catalogAlternateName(product),
                            strings.department(product.department),
                            _catalog.isSuggested(product.id)
                                ? strings.catalogIncluded
                                : strings.catalogExcluded,
                            if (_catalog.corrections.containsKey(product.id))
                              strings.catalogChanged,
                          ].join(' · ');
                          return ListTile(
                            key: ValueKey('review:${product.id}'),
                            title: Text(strings.catalogName(product)),
                            subtitle: Text(subtitle),
                            trailing: const Icon(Icons.edit),
                            onTap: _saving ? null : () => _edit(product),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
