import 'package:flutter/material.dart';

import '../../quotation_intake/domain/quotation.dart';
import '../../shared/domain/api_contract.dart';
import '../../shared/presentation/operation_state.dart';
import '../../shared/presentation/ui.dart';
import '../domain/evaluation.dart';

class DistributionPreviewDialog extends StatefulWidget {
  const DistributionPreviewDialog({
    super.key,
    required this.repository,
    required this.scenarioId,
    required this.items,
    required this.quotations,
  });

  final EvaluationRepository repository;
  final String scenarioId;
  final List<JsonObject> items;
  final List<Quotation> quotations;

  @override
  State<DistributionPreviewDialog> createState() =>
      _DistributionPreviewDialogState();
}

class _DistributionPreviewDialogState
    extends OperationState<DistributionPreviewDialog> {
  String? itemId, quotationId;
  JsonObject? result;

  Future<void> preview() async {
    await perform(() async {
      result = null;
      result = await widget.repository.previewDistributed(
        widget.scenarioId,
        itemId!,
        quotationId!,
      );
    });
  }

  String itemName(String id) {
    final item = widget.items.where((item) => item['itemId'] == id).firstOrNull;
    return item == null ? id : textOf(item, 'description');
  }

  Widget issueLabel(JsonObject issue) {
    final id = textOf(issue, 'requestedItemId');
    final reason = friendlyExplanation(textOf(issue, 'message'));
    return Text(id.isEmpty ? reason : '${itemName(id)}: $reason');
  }

  Widget combination(String title, JsonObject data) => InfoCard(
    title: title,
    children: [
      Text('Total: ${money(data['totalPen'] as num?, 'PEN')}'),
      Text(
        data['isComplete'] == true
            ? 'Cobertura completa'
            : 'Cobertura incompleta',
      ),
      for (final allocation in objectsOf(data['allocations']))
        Text(
          '${itemName(textOf(allocation, 'requestedItemId'))} · '
          '${textOf(allocation, 'supplierBusinessName')} · '
          '${money(allocation['amountPen'] as num?, 'PEN')}',
        ),
      for (final id in data['uncoveredItemIds'] as List? ?? [])
        Text('Sin cobertura: ${itemName(id.toString())}'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final data = result;
    return AlertDialog(
      title: const Text('Probar una oferta fijada'),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'La vista previa compara dos combinaciones. Para aprobar una compra, usa una simulación oficial guardada.',
              ),
              if (widget.quotations.isEmpty)
                const Text('Se requiere al menos una cotización verificada.'),
              DropdownButtonFormField<String>(
                initialValue: itemId,
                isExpanded: true,
                decoration: fieldDecoration('Ítem solicitado'),
                items: [
                  for (final item in widget.items)
                    DropdownMenuItem(
                      value: textOf(item, 'itemId'),
                      child: Text(
                        textOf(item, 'description'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (id) => setState(() {
                        itemId = id;
                        result = null;
                        error = null;
                      }),
              ),
              DropdownButtonFormField<String>(
                initialValue: quotationId,
                isExpanded: true,
                decoration: fieldDecoration('Oferta verificada'),
                items: [
                  for (final q in widget.quotations)
                    DropdownMenuItem(
                      value: q.id,
                      child: Text(
                        '${textOf(q.data, 'supplierBusinessName')} · ${shortId(q.id)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy || widget.quotations.isEmpty
                    ? null
                    : (id) => setState(() {
                        quotationId = id;
                        result = null;
                        error = null;
                      }),
              ),
              TextButton(
                onPressed: busy || itemId == null || quotationId == null
                    ? null
                    : preview,
                child: const Text('Comparar distribuciones'),
              ),
              if (busy) const LinearProgressIndicator(),
              ErrorNotice(error),
              if (data != null) ...[
                combination(
                  'Combinación automática',
                  objectOf(data['baseline']),
                ),
                if (data['canUseVariant'] == true && data['variant'] != null)
                  combination(
                    'Combinación con la oferta fijada',
                    objectOf(data['variant']),
                  )
                else
                  const Text('La oferta fijada no es elegible para este ítem.'),
                if (data['differencePen'] != null)
                  Text(
                    'Diferencia: ${money(data['differencePen'] as num?, 'PEN')}',
                  ),
                for (final issue in objectsOf(data['issues']))
                  issueLabel(issue),
              ],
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
