import '../../api/backend_client.dart';
import '../../core/models/clinical_models.dart';
import '../../core/models/vision_models.dart';
import 'clinical_aggregator.dart';

class ClinicalCoordinator {
  ClinicalCoordinator({
    required BackendClient backendClient,
    required void Function() onChanged,
  })  : _backendClient = backendClient,
        _onChanged = onChanged;

  final BackendClient _backendClient;
  final void Function() _onChanged;
  final ClinicalAggregator _aggregator = ClinicalAggregator();

  ClinicalSummary? latestSummary;
  ClinicalAssessment? remoteAssessment;
  String message = '';

  Future<ClinicalSummary?> processDiagnosis(
    List<DiagnosisStageCapture> stages, {
    required bool canSyncRemote,
  }) async {
    if (stages.isEmpty) {
      return null;
    }

    final summary = _aggregator.aggregate(stages);
    latestSummary = summary;
    message = summary.recommendationLabel;
    _onChanged();

    if (canSyncRemote) {
      final payload = summary.toAssessmentPayload();
      final response = await _backendClient.submitClinicalAssessment(payload);
      if (response != null) {
        final assessment = response['assessment'];
        if (assessment is Map) {
          remoteAssessment = ClinicalAssessment.fromJson(
            Map<String, dynamic>.from(assessment),
          );
          _onChanged();
        }
      }
    }

    return summary;
  }

  Future<TriageEvaluation?> previewTriage(Map<String, dynamic> payload) async {
    final response = await _backendClient.previewTriage(payload);
    if (response == null) return null;
    return TriageEvaluation.fromJson(response);
  }

  Future<TriageEvaluation?> submitTriage(
    Map<String, dynamic> payload, {
    required bool canSyncRemote,
  }) async {
    if (canSyncRemote) {
      final response = await _backendClient.submitTriageIntake(payload);
      if (response != null) {
        final intake = response['intake'];
        if (intake is Map) {
          return TriageEvaluation.fromJson(Map<String, dynamic>.from(intake));
        }
      }
    }
    return previewTriage(payload);
  }

  void clear() {
    latestSummary = null;
    remoteAssessment = null;
    message = '';
    _onChanged();
  }
}
