import 'package:flutter/material.dart';

import '../../shared/domain/api_contract.dart';
import '../../shared/presentation/operation_state.dart';
import '../../shared/presentation/ui.dart';
import '../domain/quotation.dart';

class QuotationEvidenceDialog extends StatefulWidget {
  const QuotationEvidenceDialog({
    super.key,
    required this.repository,
    required this.quoteId,
    required this.fieldTitle,
    required this.initialValue,
    required this.initialPage,
  });

  final QuotationRepository repository;
  final String quoteId;
  final String fieldTitle;
  final String initialValue;
  final int initialPage;

  @override
  State<QuotationEvidenceDialog> createState() =>
      _QuotationEvidenceDialogState();
}

class _QuotationEvidenceDialogState
    extends OperationState<QuotationEvidenceDialog> {
  final form = GlobalKey<FormState>();
  late final page = TextEditingController(text: widget.initialPage.toString());
  late final value = TextEditingController(text: widget.initialValue);
  final reason = TextEditingController();
  final fragment = TextEditingController();
  JsonObject? documentPage;
  int? selectionOffset;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final controller in [page, value, reason, fragment]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    final number = int.tryParse(page.text.trim());
    documentPage = null;
    selectionOffset = null;
    fragment.clear();
    if (number == null || number < 1) {
      setState(
        () => error = const ApiFailure(
          'Ingresa un número de página mayor a cero.',
        ),
      );
      return;
    }
    await perform(() async {
      documentPage = await widget.repository.documentPage(
        widget.quoteId,
        number,
      );
    });
  }

  void save() {
    if (!form.currentState!.validate()) return;
    final loaded = documentPage!;
    final content = textOf(loaded, 'text');
    final selected = fragment.text;
    final first = content.indexOf(selected);
    final offset = selectionOffset ?? first;
    if (first == -1 ||
        (selectionOffset == null && first != content.lastIndexOf(selected))) {
      setState(
        () => error = ApiFailure(
          first == -1
              ? 'El fragmento debe coincidir exactamente con el texto de la página.'
              : 'El fragmento aparece varias veces. Selecciona directamente el pasaje correcto.',
        ),
      );
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'value': value.text.trim(),
      'reason': reason.text.trim(),
      'evidence': {
        'documentSha256': textOf(loaded, 'documentSha256'),
        'pageNumber': integerOf(loaded, 'pageNumber'),
        'fragment': selected,
        'offset': offset,
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    final loaded = documentPage;
    final content = loaded == null ? '' : textOf(loaded, 'text');
    final pageCount = loaded == null ? 0 : integerOf(loaded, 'pageCount');
    return AlertDialog(
      title: Text('Anclar corrección: ${widget.fieldTitle}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy) const LinearProgressIndicator(),
                ErrorNotice(error),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: page,
                        enabled: !busy,
                        decoration: fieldDecoration('Página del PDF'),
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : load,
                      child: const Text('Leer página'),
                    ),
                  ],
                ),
                if (loaded != null) ...[
                  Text(
                    'Página ${loaded['pageNumber']}${pageCount > 0 ? ' de $pageCount' : ''} · Texto del documento',
                  ),
                  if (content.isEmpty)
                    const Text('Esta página no tiene texto verificable.'),
                  if (content.isNotEmpty)
                    Card(
                      child: SizedBox(
                        height: 160,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: SelectableText(
                            content,
                            onSelectionChanged: (selection, _) {
                              if (!selection.isValid || selection.isCollapsed) {
                                return;
                              }
                              selectionOffset = selection.start;
                              fragment.text = selection.textInside(content);
                            },
                          ),
                        ),
                      ),
                    ),
                  TextFormField(
                    controller: fragment,
                    decoration: fieldDecoration('Fragmento exacto'),
                    validator: requiredValue,
                    onChanged: (_) => selectionOffset = null,
                    maxLines: 2,
                  ),
                ],
                TextFormField(
                  controller: value,
                  decoration: fieldDecoration('Valor verificado'),
                  validator: requiredValue,
                ),
                TextFormField(
                  controller: reason,
                  decoration: fieldDecoration('Motivo de la corrección'),
                  validator: requiredValue,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed:
              busy ||
                  content.isEmpty ||
                  int.tryParse(page.text.trim()) != loaded?['pageNumber']
              ? null
              : save,
          child: const Text('Guardar corrección anclada'),
        ),
      ],
    );
  }
}
