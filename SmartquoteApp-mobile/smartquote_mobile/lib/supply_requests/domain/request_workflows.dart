import '../../shared/domain/api_contract.dart';

/// US15/US16: versioned server operations; no client-side generation of occurrences.
abstract interface class RequestWorkflowRepository {
  Future<List<JsonObject>> clarifications({String? requestId, int page = 1});
  Future<JsonObject> ask(String requestId, JsonObject payload);
  Future<void> read(String id);
  Future<JsonObject> respond(String id, String answer, int version);
  Future<void> revise(String id, JsonObject payload);
  Future<void> proposeRevision(String clarificationId, JsonObject payload);
  Future<List<JsonObject>> proposals(
    String clarificationId, {
    required int page,
    required int pageSize,
  });
  Future<void> decideProposal(
    String clarificationId,
    String proposalId,
    JsonObject payload,
  );
  Future<List<JsonObject>> revisions(String requestId);
  Future<List<JsonObject>> schedules({int page = 1});
  Future<JsonObject> schedule(String id);
  Future<JsonObject> createSchedule(JsonObject payload);
  Future<JsonObject> pause(String id, int version);
  Future<void> saveDraft(String requestId, JsonObject payload);
  Future<JsonObject> occurrenceDraft(String requestId);
  Future<JsonObject> captureOccurrenceDraft(
    String requestId,
    int version,
    JsonObject content,
  );
  Future<void> submitDraft(String requestId, int version);
  Future<List<JsonObject>> manualDrafts({
    required int page,
    required int pageSize,
  });
  Future<JsonObject> manualDraft(String draftId);
  Future<JsonObject> createManualDraft(JsonObject content);
  Future<JsonObject> updateManualDraft(
    String draftId,
    int version,
    JsonObject content,
  );
  Future<JsonObject> submitManualDraft(String draftId, int version);
}
