import 'package:flutter/material.dart' hide Simulation;
import 'package:flutter_test/flutter_test.dart';
import 'package:smartquote_mobile/evaluation_simulation/domain/evaluation.dart';
import 'package:smartquote_mobile/evaluation_simulation/presentation/distribution_preview_dialog.dart';
import 'package:smartquote_mobile/evaluation_simulation/presentation/simulation_history_tools.dart';
import 'package:smartquote_mobile/purchase_ordering/presentation/approval_recovery_dialog.dart';
import 'package:smartquote_mobile/quotation_intake/domain/quotation.dart';

import 'support/fixtures.dart';

void main() {
  testWidgets(
    'US-TB04 — selects a verified offer and compares without approval',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = TestApi(role: 'PurchaseAnalyst');
      final services = testServices(api);
      addTearDown(services.auth.dispose);
      const path =
          '/evaluation-scenarios/$scenarioId/distributed-simulations/preview';
      final base = {'isComplete': true, 'totalPen': 500};
      api.responses[path] = {
        'baseline': base,
        'variant': {...base, 'totalPen': 700},
        'canUseVariant': true,
        'differencePen': 200,
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DistributionPreviewDialog(
              repository: services.evaluations,
              scenarioId: scenarioId,
              items: [
                {'itemId': itemId, 'description': 'Alimento'},
              ],
              quotations: [Quotation(quoteFixture())],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ítem solicitado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alimento').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oferta verificada'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Proveedor de prueba').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comparar distribuciones'));
      await tester.pumpAndSettle();
      expect(api.calls.single.path, path);
      expect(api.calls.single.body, {
        'requestedItemId': itemId,
        'quotationId': quoteId,
      });
      expect(find.text('Combinación automática'), findsOneWidget);
      expect(find.text('Combinación con la oferta fijada'), findsOneWidget);
      expect(find.textContaining('Diferencia:'), findsOneWidget);

      api.responses[path] = {
        'baseline': base,
        'canUseVariant': false,
        'issues': [
          {
            'requestedItemId': itemId,
            'message': 'La cantidad ofertada es insuficiente.',
          },
        ],
      };
      await tester.tap(find.text('Comparar distribuciones'));
      await tester.pumpAndSettle();
      expect(find.text('Combinación con la oferta fijada'), findsNothing);
      expect(
        find.text('Alimento: La cantidad ofertada es insuficiente.'),
        findsOneWidget,
      );
      expect(api.calls.every((c) => c.path == path), isTrue);
    },
  );

  testWidgets(
    'US-TB10 — reads a saved outcome without submitting approval again',
    (tester) async {
      final api = TestApi(role: 'PurchaseManager');
      final services = testServices(api);
      addTearDown(services.auth.dispose);
      const path = '/simulations/$runId/approval-outcome';
      api.responses[path] = {'status': 'NotConfirmed', 'orders': []};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ApprovalRecoveryDialog(
              repository: services.orders,
              runs: [Simulation(runFixture(current: false))],
              initialRunId: runId,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Consultar emisión'));
      await tester.pumpAndSettle();
      expect(
        find.text('Emisión sin confirmar para esta simulación.'),
        findsOneWidget,
      );
      api.responses[path] = {
        'status': 'Issued',
        'mode': 'SingleSupplier',
        'award': {'totalPen': 4500, 'approvedAt': '2026-12-01T15:00:00Z'},
        'orders': [orderFixture()],
      };
      await tester.tap(find.text('Consultar emisión'));
      await tester.pumpAndSettle();
      expect(find.text('Órdenes emitidas'), findsOneWidget);
      expect(find.text('OC-2026-TEST'), findsOneWidget);
      expect(api.calls.map((call) => (call.method, call.path)), [
        ('GET', path),
        ('GET', path),
      ]);
      expect(
        api.calls.every(
          (call) => call.body == null && call.idempotencyKey == null,
        ),
        isTrue,
      );
    },
  );

  testWidgets('US-TB03 — compare saved runs and explain ranking changes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = TestApi(role: 'PurchaseManager');
    final services = testServices(api);
    addTearDown(services.auth.dispose);
    final base = Simulation(runFixture());
    final other = Simulation({
      ...runFixture(current: false),
      'simulationRunId': 'other-run',
      'criteriaVersion': 2,
    });
    api.responses['/simulations/$runId/comparison'] = {
      'canAttributeChangesToWeights': true,
      'weightsChanged': true,
      'baseLeader': {'quotationId': quoteId},
      'targetLeader': {'quotationId': 'target-quotation'},
      'leaderChanged': true,
      'leadingSupplierChanged': true,
      'criteria': [
        {'name': 'Precio', 'baseWeight': 30, 'targetWeight': 70},
      ],
      'suppliers': [
        {
          'supplierName': 'Proveedor de prueba',
          'quotations': [
            {
              'quotationId': quoteId,
              'baseStatus': 'Ranked',
              'targetStatus': 'Ranked',
              'baseRank': 1,
              'targetRank': 2,
              'rankChange': -1,
              'contributions': [
                {
                  'name': 'Precio',
                  'baseContribution': .2,
                  'targetContribution': .45,
                },
              ],
            },
          ],
        },
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SimulationComparisonDialog(
            repository: services.evaluations,
            base: base,
            alternatives: [other],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Simulación de destino'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('criterios v2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consultar diferencias'));
    await tester.pumpAndSettle();
    final call = api.calls.single;
    expect(call.path, '/simulations/$runId/comparison');
    expect(call.query, {'targetRunId': 'other-run'});
    expect(
      find.text('Mismas entradas. Las diferencias se atribuyen a los pesos.'),
      findsOneWidget,
    );
    expect(find.text('Cambió la oferta recomendada.'), findsOneWidget);
    expect(find.textContaining('Posición: 1 → 2'), findsOneWidget);
    expect(find.textContaining('Aporte · Precio: 0.2 → 0.45'), findsOneWidget);
  });
}
