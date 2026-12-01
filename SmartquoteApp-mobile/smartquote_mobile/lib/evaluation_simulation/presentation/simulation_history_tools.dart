import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Simulation;

import '../../shared/domain/api_contract.dart';
import '../../shared/presentation/operation_state.dart';
import '../../shared/presentation/ui.dart';
import '../domain/evaluation.dart';

class ComparativeExportButton extends StatefulWidget {
  const ComparativeExportButton({
    super.key,
    required this.repository,
    required this.runId,
  });

  final EvaluationRepository repository;
  final String runId;

  @override
  State<ComparativeExportButton> createState() =>
      _ComparativeExportButtonState();
}

class _ComparativeExportButtonState
    extends OperationState<ComparativeExportButton> {
  Future<void> save() async {
    final result = await perform(() async {
      final bytes = await widget.repository.exportComparative(widget.runId);
      if (!mounted) return null;
      return FilePicker.saveFile(
        fileName: 'smartquote-simulacion-${widget.runId}.xlsx',
        bytes: bytes,
        mimeType: comparativeWorkbookMime,
        dialogTitle: 'Guardar comparativo de SmartQuote',
      );
    });
    if (result != null) notice('Comparativo de Excel guardado.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (busy) const LinearProgressIndicator(),
      ErrorNotice(error),
      OutlinedButton.icon(
        onPressed: busy ? null : save,
        icon: const Icon(Icons.download),
        label: const Text('Exportar comparativo en Excel'),
      ),
    ],
  );
}

class SimulationComparisonDialog extends StatefulWidget {
  const SimulationComparisonDialog({
    super.key,
    required this.repository,
    required this.base,
    required this.alternatives,
  });

  final EvaluationRepository repository;
  final Simulation base;
  final List<Simulation> alternatives;

  @override
  State<SimulationComparisonDialog> createState() =>
      _SimulationComparisonDialogState();
}

class _SimulationComparisonDialogState
    extends OperationState<SimulationComparisonDialog> {
  String? target;
  JsonObject? comparison;

  Future<void> compare() async {
    final id = target;
    if (id == null) return;
    await perform(() async {
      comparison = null;
      comparison = await widget.repository.compare(widget.base.id, id);
    });
  }

  String label(Simulation run) =>
      '${shortId(run.id)} · criterios v${run.data['criteriaVersion']} · '
      '${dateLabel(textOf(run.data, 'executedAt'), time: true)}';

  String pair(Object? base, Object? target, [Object? change]) =>
      '${base ?? '—'} → ${target ?? '—'}${change == null ? '' : ' (Δ $change)'}';

  String leader(JsonObject result, String field) {
    final data = objectOf(result[field]);
    final id = textOf(data, 'quotationId');
    if (id.isEmpty) return 'Sin oferta recomendada';
    final supplier = objectsOf(result['suppliers'])
        .where(
          (supplier) =>
              objectsOf(supplier['quotations'])
                  .any((quote) => quote['quotationId'] == id),
        )
        .firstOrNull;
    final name = supplier == null ? '' : textOf(supplier, 'supplierName');
    return '${name.isEmpty ? 'Cotización' : name} · ${shortId(id)}';
  }

  @override
  Widget build(BuildContext context) {
    final result = comparison;
    return AlertDialog(
      title: const Text('Comparar simulaciones guardadas'),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Base: ${label(widget.base)}'),
              DropdownButtonFormField<String>(
                initialValue: target,
                isExpanded: true,
                decoration: fieldDecoration('Simulación de destino'),
                items: [
                  for (final candidate in widget.alternatives)
                    DropdownMenuItem(
                      value: candidate.id,
                      child: Text(
                        label(candidate),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (choice) => setState(() {
                        target = choice;
                        comparison = null;
                        error = null;
                      }),
              ),
              TextButton(
                onPressed: busy || target == null ? null : compare,
                child: const Text('Consultar diferencias'),
              ),
              if (busy) const LinearProgressIndicator(),
              ErrorNotice(error),
              if (result != null) ...[
                Text(
                  result['canAttributeChangesToWeights'] == true
                      ? 'Mismas entradas. Las diferencias se atribuyen a los pesos.'
                      : result['weightsChanged'] == true
                      ? 'Las entradas también cambiaron. El efecto de los pesos no se puede aislar.'
                      : 'No se registró un cambio comparable de ponderación.',
                ),
                if (textOf(result, 'warning').isNotEmpty)
                  Text(textOf(result, 'warning')),
                for (final difference in objectsOf(result['inputDifferences']))
                  Text(friendlyExplanation(textOf(difference, 'explanation'))),
                Text(
                  'Oferta líder: ${leader(result, 'baseLeader')} → ${leader(result, 'targetLeader')}',
                ),
                if (result['leaderChanged'] == true)
                  const Text('Cambió la oferta recomendada.'),
                if (result['leadingSupplierChanged'] == true)
                  const Text('Cambió el proveedor recomendado.'),
                for (final criterion in objectsOf(result['criteria']))
                  Text(
                    'Peso · ${textOf(criterion, 'name')}: ${pair(criterion['baseWeight'], criterion['targetWeight'])}',
                  ),
                for (final supplier in objectsOf(result['suppliers']))
                  InfoCard(
                    title: textOf(supplier, 'supplierName'),
                    children: [
                      for (final quote in objectsOf(
                        supplier['quotations'],
                      )) ...[
                        Text(
                          'Cotización ${shortId(textOf(quote, 'quotationId'))} · ${pair(quote['baseStatus'], quote['targetStatus'])}',
                        ),
                        Text(
                          'Posición: ${pair(quote['baseRank'], quote['targetRank'], quote['rankChange'])}',
                        ),
                        Text(
                          'Puntaje: ${pair(quote['baseScore'], quote['targetScore'], quote['scoreChange'])}',
                        ),
                        for (final contribution in objectsOf(
                          quote['contributions'],
                        ))
                          Text(
                            'Aporte · ${textOf(contribution, 'name')}: ${pair(contribution['baseContribution'], contribution['targetContribution'], contribution['contributionChange'])}',
                          ),
                        for (final exclusion in objectsOf(
                          quote['baseExclusions'],
                        ))
                          Text(
                            'Exclusión en base: ${friendlyExplanation(textOf(exclusion, 'explanation'))}',
                          ),
                        for (final exclusion in objectsOf(
                          quote['targetExclusions'],
                        ))
                          Text(
                            'Exclusión en destino: ${friendlyExplanation(textOf(exclusion, 'explanation'))}',
                          ),
                      ],
                    ],
                  ),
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
