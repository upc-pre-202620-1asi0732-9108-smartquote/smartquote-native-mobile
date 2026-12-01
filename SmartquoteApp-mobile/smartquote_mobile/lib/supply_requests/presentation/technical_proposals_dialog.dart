import 'package:flutter/material.dart';

import '../../shared/domain/api_contract.dart';
import '../../shared/presentation/form_dialog.dart';
import '../../shared/presentation/operation_state.dart';
import '../../shared/presentation/ui.dart';
import '../domain/request_workflows.dart';

class TechnicalProposalsDialog extends StatefulWidget {
  const TechnicalProposalsDialog({
    super.key,
    required this.workflows,
    required this.clarificationId,
    required this.currentUserId,
    required this.manager,
  });

  final RequestWorkflowRepository workflows;
  final String clarificationId;
  final String currentUserId;
  final bool manager;

  @override
  State<TechnicalProposalsDialog> createState() =>
      _TechnicalProposalsDialogState();
}

class _TechnicalProposalsDialogState
    extends OperationState<TechnicalProposalsDialog> {
  static const pageSize = 20;
  List<JsonObject> proposals = [];
  int page = 1;

  @override
  void initState() {
    super.initState();
    load(page);
  }

  Future<void> load(int targetPage) async {
    await perform(() async {
      proposals = await widget.workflows.proposals(
        widget.clarificationId,
        page: targetPage,
        pageSize: pageSize,
      );
      page = targetPage;
    });
  }

  Future<void> decide(JsonObject proposal, bool accept) async {
    final values = await dataDialog(
      context,
      accept ? 'Aceptar propuesta y aplicar revisión' : 'Rechazar propuesta',
      [('reason', 'Motivo de la decisión', '')],
    );
    if (values == null || !mounted) return;
    final done = await perform(() async {
      await widget.workflows.decideProposal(
        widget.clarificationId,
        textOf(proposal, 'id'),
        {
          'decision': accept ? 'Accept' : 'Reject',
          'reason': values['reason']!,
          'expectedVersion': integerOf(proposal, 'version'),
        },
      );
      return true;
    });
    if (done == true && mounted) Navigator.pop(context, true);
  }

  String valueOf(JsonObject proposal, String key) {
    final spec = objectOf(proposal[key]);
    final operator = textOf(spec, 'operator');
    final unit = textOf(spec, 'unitOfMeasure');
    return '${operatorLabels[operator] ?? operator} ${textOf(spec, 'expectedValue')} $unit'
        .trimRight();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('Propuestas técnicas'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (busy) const LinearProgressIndicator(),
              ErrorNotice(error, onRetry: busy ? null : () => load(page)),
              if (!busy && error == null && proposals.isEmpty)
                const Text('No hay propuestas en esta página.'),
              for (final proposal in proposals) ...[
                InfoCard(
                  title: switch (proposal['status']) {
                    'Pending' => 'Pendiente de decisión',
                    'Accepted' => 'Aceptada',
                    'Rejected' => 'Rechazada',
                    _ => textOf(proposal, 'status'),
                  },
                  children: [
                    Text('Valor base: ${valueOf(proposal, 'previous')}'),
                    Text('Valor propuesto: ${valueOf(proposal, 'proposed')}'),
                    Text(textOf(proposal, 'reason')),
                    Text(
                      '${actorLabel(textOf(proposal, 'proposedBy'), widget.currentUserId, 'Especialista')} · ${dateLabel(textOf(proposal, 'proposedAt'), time: true)}',
                    ),
                    if (proposal['decisionReason'] != null)
                      Text(
                        '${textOf(proposal, 'decisionReason')} · ${actorLabel(textOf(proposal, 'decidedBy'), widget.currentUserId, 'Jefe de adquisiciones')} · ${dateLabel(textOf(proposal, 'decidedAt'), time: true)}',
                      ),
                    if (widget.manager && proposal['status'] == 'Pending')
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton(
                            onPressed: busy
                                ? null
                                : () => decide(proposal, true),
                            child: const Text('Aceptar'),
                          ),
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => decide(proposal, false),
                            child: const Text('Rechazar'),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
              if (page > 1 || proposals.length == pageSize)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: busy || page == 1
                          ? null
                          : () => load(page - 1),
                      child: const Text('Anterior'),
                    ),
                    Text('Página $page'),
                    TextButton(
                      onPressed: busy || proposals.length < pageSize
                          ? null
                          : () => load(page + 1),
                      child: const Text('Siguiente'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}
