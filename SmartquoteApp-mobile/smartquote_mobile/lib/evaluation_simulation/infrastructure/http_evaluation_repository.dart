import 'dart:typed_data';

import '../../shared/domain/api_contract.dart';
import '../domain/evaluation.dart';

class HttpEvaluationRepository implements EvaluationRepository {
  HttpEvaluationRepository(this.api);
  final ApiGateway api;
  @override
  Future<EvaluationScenario?> current(String requestId) async {
    try {
      return EvaluationScenario(
        objectOf(
          await api.request(
            '/purchase-requests/$requestId/evaluation-scenario',
          ),
        ),
      );
    } on ApiFailure catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<EvaluationScenario> get(String id) async => EvaluationScenario(
    objectOf(await api.request('/evaluation-scenarios/$id')),
  );
  @override
  Future<EvaluationScenario> save(
    String requestId,
    List<JsonObject> criteria,
    EvaluationScenario? current,
  ) async => EvaluationScenario(
    objectOf(
      await api.request(
        current == null
            ? '/evaluation-scenarios'
            : '/evaluation-scenarios/${current.id}/versions',
        method: 'POST',
        body: {
          if (current == null) 'requestId': requestId,
          'criteria': criteria,
        },
      ),
    ),
  );
  @override
  Future<Simulation> simulate(String scenarioId) async => Simulation(
    objectOf(
      await api.request(
        '/evaluation-scenarios/$scenarioId/simulations',
        method: 'POST',
        timeout: const Duration(minutes: 3),
      ),
    ),
  );
  @override
  Future<Simulation> simulateDistributed(String scenarioId) async => Simulation(
    objectOf(
      await api.request(
        '/evaluation-scenarios/$scenarioId/distributed-simulations',
        method: 'POST',
        timeout: const Duration(minutes: 3),
      ),
    ),
  );
  @override
  Future<JsonObject> previewDistributed(
    String scenarioId,
    String itemId,
    String quotationId,
  ) async => objectOf(
    await api.request(
      '/evaluation-scenarios/$scenarioId/distributed-simulations/preview',
      method: 'POST',
      body: {'requestedItemId': itemId, 'quotationId': quotationId},
    ),
  );
  @override
  Future<Simulation> getSimulation(String id) async =>
      Simulation(objectOf(await api.request('/simulations/$id')));
  @override
  Future<List<Simulation>> history(String requestId) async =>
      objectsOf(await api.request('/purchase-requests/$requestId/simulations'))
          .map(Simulation.new)
          .toList();

  @override
  Future<JsonObject> compare(String baseRunId, String targetRunId) async =>
      objectOf(
        await api.request(
          '/simulations/$baseRunId/comparison',
          query: {'targetRunId': targetRunId},
        ),
      );

  @override
  Future<Uint8List> exportComparative(String runId) async {
    final result = await api.request(
      '/simulations/$runId/comparative-export',
      binary: true,
    );
    if (result is! List<int> ||
        result.length < 4 ||
        result[0] != 0x50 ||
        result[1] != 0x4b ||
        result[2] != 0x03 ||
        result[3] != 0x04) {
      throw const ApiFailure('La API no devolvió un archivo Excel válido.');
    }
    return result is Uint8List ? result : Uint8List.fromList(result);
  }
}
