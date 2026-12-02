import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartquote_mobile/quotation_intake/domain/quotation.dart';
import 'package:smartquote_mobile/quotation_intake/presentation/quotation_review_page.dart';
import 'package:smartquote_mobile/shared/domain/api_contract.dart';
import 'package:smartquote_mobile/supply_requests/domain/purchase_request.dart';

import 'support/fixtures.dart';

void main() {
  testWidgets(
    'US-TB06 — a pending conflict requires selecting an evidenced candidate',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = TestApi(role: 'PurchaseAnalyst');
      final services = testServices(api);
      addTearDown(services.auth.dispose);
      final quote = quoteFixture(status: 'RequiresVerification');
      final field = objectsOf(quote['fields']).single;
      const evidence = {
        'documentSha256': 'document-hash',
        'pageNumber': 2,
        'fragment': 'Precio vigente 4.25',
        'offset': 10,
      };
      final pending = {
        ...field,
        'hasPendingConflict': true,
        'candidates': [
          {'id': 'candidate-one', 'value': '4.25', 'evidence': evidence},
        ],
      };
      api.responses['/quotations/$quoteId'] = {
        ...quote,
        'fields': [pending],
      };
      expect(
        Quotation(objectOf(api.responses['/quotations/$quoteId'])).canConfirm,
        isFalse,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: QuotationReviewPage(
            services: services,
            request: PurchaseRequest(requestFixture()),
            quotationId: quoteId,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mostrar todos los campos y su evidencia'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Conflicto pendiente'), findsOneWidget);
      expect(find.text('Verificar / corregir'), findsNothing);
      await tester.tap(find.text('Elegir valor'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Motivo de la elección'),
        'La página 2 contiene el precio vigente.',
      );
      api.responses['/quotations/$quoteId'] = {
        ...quote,
        'version': 5,
        'fields': [
          {
            ...pending,
            'hasPendingConflict': false,
            'selectedCandidateId': 'candidate-one',
            'currentValue': '4.25',
          },
        ],
      };
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      final call = api.calls.singleWhere(
        (c) => c.path.endsWith('/conflict-resolution'),
      );
      expect(call.method, 'POST');
      expect(call.body, {
        'candidateId': 'candidate-one',
        'reason': 'La página 2 contiene el precio vigente.',
        'expectedVersion': 4,
      });
      expect(find.text('4.25 · Elegido'), findsOneWidget);
    },
  );

  testWidgets(
    'US-TB07 — exact page text supplies document identity and UTF-16 offset',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = TestApi(role: 'PurchaseAnalyst');
      final services = testServices(api);
      addTearDown(services.auth.dispose);
      const prefix = '🧾 Página 1. ';
      const source = 'Precio unitario 4.25';
      api.responses['/quotations/$quoteId/document/pages/1'] = {
        'documentSha256': 'stored-document-hash',
        'pageNumber': 1,
        'pageCount': 2,
        'text': '$prefix$source',
      };
      await tester.pumpWidget(
        MaterialApp(
          home: QuotationReviewPage(
            services: services,
            request: PurchaseRequest(requestFixture()),
            quotationId: quoteId,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final anchor = find.text('Corregir con fragmento del PDF');
      await tester.scrollUntilVisible(
        anchor,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(anchor);
      await tester.tap(anchor);
      await tester.pumpAndSettle();
      expect(find.textContaining('Página 1 de 2'), findsOneWidget);
      final fragment = find.widgetWithText(TextFormField, 'Fragmento exacto');
      await tester.enterText(fragment, 'Texto ajeno a la página');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Valor verificado'),
        '4.25',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Motivo de la corrección'),
        'Importe verificado en el documento.',
      );
      await tester.tap(find.text('Guardar corrección anclada'));
      await tester.pumpAndSettle();
      expect(find.textContaining('debe coincidir exactamente'), findsOneWidget);
      expect(api.calls.where((c) => c.method == 'PUT'), isEmpty);
      await tester.enterText(fragment, source);
      await tester.tap(find.text('Guardar corrección anclada'));
      await tester.pumpAndSettle();
      final update = api.calls.singleWhere((c) => c.method == 'PUT');
      expect(update.body, {
        'value': '4.25',
        'reason': 'Importe verificado en el documento.',
        'expectedVersion': 4,
        'evidence': {
          'documentSha256': 'stored-document-hash',
          'pageNumber': 1,
          'fragment': source,
          'offset': prefix.length,
        },
      });
    },
  );
}
