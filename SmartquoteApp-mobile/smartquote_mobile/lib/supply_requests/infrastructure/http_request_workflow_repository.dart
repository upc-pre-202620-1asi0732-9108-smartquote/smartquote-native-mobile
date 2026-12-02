import '../../shared/domain/api_contract.dart';
import '../domain/request_workflows.dart';

class HttpRequestWorkflowRepository implements RequestWorkflowRepository {
  HttpRequestWorkflowRepository(this.api);
  final ApiGateway api;
  @override
  Future<List<JsonObject>> clarifications({
    String? requestId,
    int page = 1,
  }) async => objectsOf(
    await api.request(
      requestId == null
          ? '/technical-clarifications'
          : '/purchase-requests/$requestId/clarifications',
      query: {
        'page': page,
        'pageSize': 20,
        if (requestId == null) 'assignedToMe': true,
      },
    ),
  );
  @override
  Future<JsonObject> ask(String requestId, JsonObject payload) async =>
      objectOf(
        await api.request(
          '/purchase-requests/$requestId/clarifications',
          method: 'POST',
          body: payload,
        ),
      );
  @override
  Future<void> read(String id) async {
    await api.request('/technical-clarifications/$id/read', method: 'PUT');
  }

  @override
  Future<JsonObject> respond(String id, String answer, int version) async =>
      objectOf(
        await api.request(
          '/technical-clarifications/$id/response',
          method: 'POST',
          body: {'answer': answer.trim(), 'expectedVersion': version},
        ),
      );
  @override
  Future<void> revise(String id, JsonObject payload) async {
    await api.request(
      '/technical-clarifications/$id/requirement-revisions',
      method: 'POST',
      body: payload,
    );
  }

  @override
  Future<void> proposeRevision(
    String clarificationId,
    JsonObject payload,
  ) async {
    await api.request(
      '/technical-clarifications/$clarificationId/requirement-proposals',
      method: 'POST',
      body: payload,
    );
  }

  @override
  Future<List<JsonObject>> proposals(
    String clarificationId, {
    required int page,
    required int pageSize,
  }) async => objectsOf(
    await api.request(
      '/technical-clarifications/$clarificationId/requirement-proposals',
      query: {'page': page, 'pageSize': pageSize},
    ),
  );

  @override
  Future<void> decideProposal(
    String clarificationId,
    String proposalId,
    JsonObject payload,
  ) async {
    await api.request(
      '/technical-clarifications/$clarificationId/requirement-proposals/$proposalId/decision',
      method: 'POST',
      body: payload,
    );
  }

  @override
  Future<List<JsonObject>> revisions(String requestId) async => objectsOf(
    await api.request('/purchase-requests/$requestId/requirement-revisions'),
  );
  @override
  Future<List<JsonObject>> schedules({int page = 1}) async => objectsOf(
    await api.request(
      '/recurring-request-schedules',
      query: {'page': page, 'pageSize': 20},
    ),
  );
  @override
  Future<JsonObject> schedule(String id) async =>
      objectOf(await api.request('/recurring-request-schedules/$id'));
  @override
  Future<JsonObject> createSchedule(JsonObject payload) async => objectOf(
    await api.request(
      '/recurring-request-schedules',
      method: 'POST',
      body: payload,
    ),
  );
  @override
  Future<JsonObject> pause(String id, int version) async => objectOf(
    await api.request(
      '/recurring-request-schedules/$id/pause',
      method: 'POST',
      body: {'expectedVersion': version},
    ),
  );
  @override
  Future<void> saveDraft(String requestId, JsonObject payload) async {
    await api.request(
      '/purchase-requests/$requestId/draft',
      method: 'PUT',
      body: payload,
    );
  }

  @override
  Future<JsonObject> occurrenceDraft(String requestId) async =>
      objectOf(await api.request('/purchase-requests/$requestId/draft'));

  @override
  Future<JsonObject> captureOccurrenceDraft(
    String requestId,
    int version,
    JsonObject content,
  ) async => objectOf(
    await api.request(
      '/purchase-requests/$requestId/draft/capture',
      method: 'PUT',
      body: {'expectedVersion': version, 'content': content},
    ),
  );

  @override
  Future<void> submitDraft(String requestId, int version) async {
    await api.request(
      '/purchase-requests/$requestId/submit',
      method: 'POST',
      body: {'expectedVersion': version},
    );
  }

  static const _drafts = '/purchase-request-drafts';

  @override
  Future<List<JsonObject>> manualDrafts({
    required int page,
    required int pageSize,
  }) async => objectsOf(
    await api.request(_drafts, query: {'page': page, 'pageSize': pageSize}),
  );

  @override
  Future<JsonObject> manualDraft(String draftId) async =>
      objectOf(await api.request('$_drafts/$draftId'));

  @override
  Future<JsonObject> createManualDraft(JsonObject content) async =>
      objectOf(await api.request(_drafts, method: 'POST', body: content));

  @override
  Future<JsonObject> updateManualDraft(
    String draftId,
    int version,
    JsonObject content,
  ) async => objectOf(
    await api.request(
      '$_drafts/$draftId',
      method: 'PUT',
      body: {'expectedVersion': version, 'content': content},
    ),
  );

  @override
  Future<JsonObject> submitManualDraft(String draftId, int version) async =>
      objectOf(
        await api.request(
          '$_drafts/$draftId/submit',
          method: 'POST',
          body: {'expectedVersion': version},
        ),
      );
}
