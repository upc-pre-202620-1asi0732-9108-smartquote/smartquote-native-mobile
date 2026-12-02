import 'package:flutter/material.dart' hide Simulation;

import '../../evaluation_simulation/domain/evaluation.dart';
import '../../shared/domain/api_contract.dart';
import '../../shared/presentation/operation_state.dart';
import '../../shared/presentation/ui.dart';
import '../domain/purchase_order.dart';

class ApprovalRecoveryDialog extends StatefulWidget {
  const ApprovalRecoveryDialog({
    super.key,
    required this.repository,
    required this.runs,
    required this.initialRunId,
  });

  final OrderRepository repository;
  final List<Simulation> runs;
  final String? initialRunId;

  @override
  State<ApprovalRecoveryDialog> createState() => _ApprovalRecoveryDialogState();
}

class _ApprovalRecoveryDialogState
    extends OperationState<ApprovalRecoveryDialog> {
  late String? selected =
      widget.runs
          .where((run) => run.id == widget.initialRunId)
          .firstOrNull
          ?.id ??
      widget.runs.firstOrNull?.id;
  ApprovalOutcome? outcome;

  Future<void> recover() async {
    final id = selected;
    if (id == null) return;
    await perform(() async {
      outcome = null;
      outcome = await widget.repository.approvalOutcome(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = outcome;
    final award = result?.award;
    return AlertDialog(
      title: const Text('Consultar el resultado de una aprobación'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.runs.isEmpty)
                const Text(
                  'Todavía no hay simulaciones guardadas para esta solicitud.',
                )
              else ...[
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: fieldDecoration('Ejecución de la decisión'),
                  items: [
                    for (final run in widget.runs)
                      DropdownMenuItem(
                        value: run.id,
                        child: Text(
                          '${shortId(run.id)} · ${run.distributed ? 'Distribuida' : 'Proveedor único'} · ${dateLabel(textOf(run.data, 'executedAt'), time: true)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (id) => setState(() {
                          selected = id;
                          outcome = null;
                          error = null;
                        }),
                ),
                TextButton(
                  onPressed: busy || selected == null ? null : recover,
                  child: const Text('Consultar emisión'),
                ),
              ],
              if (busy) const LinearProgressIndicator(),
              ErrorNotice(error),
              if (result != null && award == null)
                const Text('Emisión sin confirmar para esta simulación.'),
              if (award != null)
                InfoCard(
                  title: 'Órdenes emitidas',
                  children: [
                    Text(
                      'Aprobación: ${dateLabel(textOf(award.summary, 'approvedAt'), time: true)}',
                    ),
                    Text(
                      'Total adjudicado: ${money(award.summary['totalPen'] as num?, 'PEN')}',
                    ),
                    for (final order in award.orders)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(textOf(order.data, 'orderNumber')),
                        subtitle: Text(
                          '${textOf(order.data, 'supplierBusinessName')} · ${money(order.data['total'] as num?, textOf(order.data, 'currency'))}',
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
