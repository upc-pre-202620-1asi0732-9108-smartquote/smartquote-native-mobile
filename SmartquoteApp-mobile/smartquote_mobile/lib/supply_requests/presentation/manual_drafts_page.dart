import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../shared/domain/api_contract.dart';
import '../../shared/presentation/operation_state.dart';
import '../../shared/presentation/ui.dart';
import 'new_request_page.dart';

class ManualDraftsPage extends StatefulWidget {
  const ManualDraftsPage({super.key, required this.services});

  final Services services;

  @override
  State<ManualDraftsPage> createState() => _ManualDraftsPageState();
}

class _ManualDraftsPageState extends OperationState<ManualDraftsPage> {
  static const pageSize = 20;
  List<JsonObject> drafts = [];
  int page = 1;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await perform(() async {
      final workflows = widget.services.workflows!;
      drafts = await workflows.manualDrafts(page: page, pageSize: pageSize);
      if (drafts.isEmpty && page > 1) {
        page = 1;
        drafts = await workflows.manualDrafts(page: page, pageSize: pageSize);
      }
    });
  }

  Future<void> open(JsonObject entry) async {
    final draft = await perform(
      () => widget.services.workflows!.manualDraft(textOf(entry, 'draftId')),
    );
    if (!mounted || draft == null) return;
    final submitted = textOf(draft, 'requestId');
    if (submitted.isNotEmpty) {
      Navigator.pop(context, submitted);
      return;
    }
    final requestId = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            NewRequestPage(services: widget.services, manual: draft),
      ),
    );
    if (!mounted) return;
    if (requestId != null) {
      Navigator.pop(context, requestId);
    } else {
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mis borradores privados')),
    body: RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (busy) const LinearProgressIndicator(),
          ErrorNotice(error, onRetry: busy ? null : load),
          if (!busy && error == null && drafts.isEmpty)
            const Text('Aún no tienes borradores de solicitudes puntuales.'),
          for (final entry in drafts)
            ListTile(
              title: Text(draftTitle(entry)),
              subtitle: Text(dateLabel(textOf(entry, 'updatedAt'), time: true)),
              trailing: const Icon(Icons.chevron_right),
              onTap: busy ? null : () => open(entry),
            ),
          if (page > 1 || drafts.length == pageSize)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: busy || page <= 1
                      ? null
                      : () {
                          page--;
                          load();
                        },
                  child: const Text('Anterior'),
                ),
                Text('Página $page'),
                TextButton(
                  onPressed: busy || drafts.length < pageSize
                      ? null
                      : () {
                          page++;
                          load();
                        },
                  child: const Text('Siguiente'),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  String draftTitle(JsonObject entry) {
    final items = objectsOf(objectOf(entry['content'])['items']);
    final descriptions = items
        .map((item) => textOf(item, 'description'))
        .where((description) => description.isNotEmpty);
    return descriptions.isEmpty
        ? 'Borrador sin descripción'
        : descriptions.join(' · ');
  }
}
