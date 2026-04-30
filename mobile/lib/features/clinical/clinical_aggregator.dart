import 'dart:math';

import '../../core/models/clinical_models.dart';
import '../../core/models/vision_models.dart';
import '../../data/clinical/clinical_protocol.dart';

// 진단 세션의 스테이지별 PipelineOutput 시퀀스를 받아 Sunnybrook(SFGS) 점수와
// House-Brackmann 등급, 이마 보존 여부, 권고를 계산.
//
// 백엔드 clinicalScoringService와 동일 채점 규칙을 사용 (오프라인에서도 동일 결과).

class StageMetrics {
  StageMetrics({
    required this.stageId,
    required this.role,
    required this.affectedAmplitude,
    required this.unaffectedAmplitude,
    required this.leftAmplitude,
    required this.rightAmplitude,
    required this.crossActivation,
    required this.sampleCount,
  });

  final String stageId;
  final String role; // resting | voluntary
  final double affectedAmplitude; // 영향 측 운동량 (resting에서는 좌우 비대칭값)
  final double unaffectedAmplitude; // 비영향 측 운동량
  final double leftAmplitude;
  final double rightAmplitude;
  final double crossActivation; // 동기운동(synkinesis) 추정
  final int sampleCount;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': stageId,
      'affected_amplitude': affectedAmplitude,
      'unaffected_amplitude': unaffectedAmplitude,
      'left_amplitude': leftAmplitude,
      'right_amplitude': rightAmplitude,
      'cross_activation': crossActivation,
      'sample_count': sampleCount,
    };
  }
}

class ClinicalSummary {
  ClinicalSummary({
    required this.restingItems,
    required this.restingSymmetryScore,
    required this.voluntaryScores,
    required this.voluntaryMovementScore,
    required this.synkinesisScores,
    required this.synkinesisScore,
    required this.compositeScore,
    required this.hbGrade,
    required this.foreheadMovementScore,
    required this.foreheadSpared,
    required this.affectedSide,
    required this.redFlags,
    required this.recommendation,
    required this.recommendationLabel,
    required this.stageMetrics,
    required this.restingMetrics,
  });

  final List<int> restingItems; // 길이 3, 각 0..2
  final double restingSymmetryScore; // 0..20
  final List<int> voluntaryScores; // 길이 5, 각 1..5
  final double voluntaryMovementScore; // 20..100
  final List<int> synkinesisScores; // 길이 5, 각 0..3
  final double synkinesisScore; // 0..15
  final double compositeScore; // 0..100
  final int hbGrade; // 1..6
  final double foreheadMovementScore;
  final bool foreheadSpared;
  final String affectedSide; // left | right | bilateral | none
  final List<String> redFlags;
  final String recommendation;
  final String recommendationLabel;
  final List<StageMetrics> stageMetrics;
  final Map<String, double> restingMetrics; // eye/cheek/mouth asymmetry

  HouseBrackmannGrade get hbGradeInfo => hbGradeFor(hbGrade);

  Map<String, dynamic> toAssessmentPayload() {
    return <String, dynamic>{
      'resting': <String, dynamic>{
        'eye_asymmetry': restingMetrics['eye'] ?? 0,
        'cheek_asymmetry': restingMetrics['cheek'] ?? 0,
        'mouth_asymmetry': restingMetrics['mouth'] ?? 0,
      },
      'voluntary': stageMetrics
          .where((s) => s.role == 'voluntary')
          .map((s) => s.toJson())
          .toList(growable: false),
    };
  }
}

class ClinicalAggregator {
  ClinicalSummary aggregate(List<DiagnosisStageCapture> stages) {
    final stageMap = <String, DiagnosisStageCapture>{
      for (final s in stages) s.id: s,
    };

    final restingCapture = stageMap['resting_baseline'];
    final restingMetrics = _computeRestingMetrics(restingCapture);

    final restingItems = <int>[
      _mapRestingScore(restingMetrics['eye'] ?? 0),
      _mapRestingScore(restingMetrics['cheek'] ?? 0),
      _mapRestingScore(restingMetrics['mouth'] ?? 0),
    ];
    final restingTotal = restingItems.fold<int>(0, (sum, v) => sum + v); // 0..6
    final restingSymmetryScore = restingTotal * 5.0; // 0..20

    final voluntaryStages = sunnybrookProtocol.where((s) => s.role == 'voluntary').toList();
    final voluntaryScores = <int>[];
    final synkinesisScores = <int>[];
    final stageMetrics = <StageMetrics>[];

    double leftAmpAvg = 0;
    double rightAmpAvg = 0;
    int countAmp = 0;
    double foreheadAmp = 0;
    bool foreheadDetected = false;
    int foreheadV = 5;

    for (final stage in voluntaryStages) {
      final capture = stageMap[stage.id];
      final metric = _computeVoluntaryMetric(stage, capture, restingCapture);
      stageMetrics.add(metric);

      final v = _mapVoluntaryScore(
        affected: metric.affectedAmplitude,
        unaffected: metric.unaffectedAmplitude,
      );
      final s = _mapSynkinesisScore(metric.crossActivation);
      voluntaryScores.add(v);
      synkinesisScores.add(s);

      leftAmpAvg += metric.leftAmplitude;
      rightAmpAvg += metric.rightAmplitude;
      countAmp += 1;

      if (stage.id == 'forehead_wrinkle') {
        foreheadDetected = true;
        foreheadAmp = (metric.leftAmplitude + metric.rightAmplitude) / 2;
        foreheadV = v;
      }
    }

    if (countAmp > 0) {
      leftAmpAvg /= countAmp;
      rightAmpAvg /= countAmp;
    }

    final voluntaryTotal = voluntaryScores.fold<int>(0, (sum, v) => sum + v); // 5..25
    final voluntaryMovementScore = voluntaryTotal * 4.0; // 20..100

    final synkinesisTotal =
        synkinesisScores.fold<int>(0, (sum, v) => sum + v).toDouble(); // 0..15

    final compositeRaw = voluntaryMovementScore - restingSymmetryScore - synkinesisTotal;
    final compositeScore = compositeRaw.clamp(0.0, 100.0).toDouble();

    final hbGrade = _compositeToHbGrade(compositeScore);

    final affectedSide = _detectAffectedSide(left: leftAmpAvg, right: rightAmpAvg);

    final lowerVoluntaryAvg = voluntaryScores.length > 1
        ? voluntaryScores.skip(1).fold<int>(0, (sum, v) => sum + v) /
            (voluntaryScores.length - 1)
        : 5.0;
    final foreheadSpared = foreheadDetected &&
        foreheadV >= 4 &&
        lowerVoluntaryAvg < 3.0 &&
        affectedSide != 'none' &&
        affectedSide != 'bilateral';

    final redFlags = <String>[];
    if (foreheadSpared) redFlags.add('forehead_sparing');

    final recommendation = _pickRecommendation(hbGrade: hbGrade, redFlags: redFlags);

    return ClinicalSummary(
      restingItems: restingItems,
      restingSymmetryScore: restingSymmetryScore,
      voluntaryScores: voluntaryScores,
      voluntaryMovementScore: voluntaryMovementScore,
      synkinesisScores: synkinesisScores,
      synkinesisScore: synkinesisTotal,
      compositeScore: compositeScore,
      hbGrade: hbGrade,
      foreheadMovementScore: foreheadAmp.clamp(0.0, 1.0).toDouble(),
      foreheadSpared: foreheadSpared,
      affectedSide: affectedSide,
      redFlags: redFlags,
      recommendation: recommendation,
      recommendationLabel: _recommendationLabel(recommendation),
      stageMetrics: stageMetrics,
      restingMetrics: restingMetrics,
    );
  }

  Map<String, double> _computeRestingMetrics(DiagnosisStageCapture? capture) {
    if (capture == null || capture.outputs.isEmpty) {
      return <String, double>{'eye': 0, 'cheek': 0, 'mouth': 0};
    }
    final outputs = capture.outputs;
    double eyeSum = 0, cheekSum = 0, mouthSum = 0;
    int n = 0;
    for (final out in outputs) {
      eyeSum += out.features.getValue('resting_eye_asymmetry');
      cheekSum += out.features.getValue('resting_cheek_asymmetry');
      mouthSum += out.features.getValue('resting_mouth_asymmetry');
      n += 1;
    }
    if (n == 0) return <String, double>{'eye': 0, 'cheek': 0, 'mouth': 0};
    return <String, double>{
      'eye': eyeSum / n,
      'cheek': cheekSum / n,
      'mouth': mouthSum / n,
    };
  }

  StageMetrics _computeVoluntaryMetric(
    ClinicalStage stage,
    DiagnosisStageCapture? capture,
    DiagnosisStageCapture? resting,
  ) {
    if (capture == null || capture.outputs.isEmpty) {
      return StageMetrics(
        stageId: stage.id,
        role: stage.role,
        affectedAmplitude: 0,
        unaffectedAmplitude: 0,
        leftAmplitude: 0,
        rightAmplitude: 0,
        crossActivation: 0,
        sampleCount: 0,
      );
    }

    final restingBaselines = _restingBaselines(resting);

    double leftAmp = 0, rightAmp = 0, crossAmp = 0;
    int n = 0;

    for (final out in capture.outputs) {
      final features = out.features;
      double l = 0, r = 0, cross = 0;

      switch (stage.clinicalSignal) {
        case 'forehead':
          l = (features.getValue('brow_height_left') -
                  (restingBaselines['brow_height_left'] ?? 0))
              .clamp(0.0, 1.0)
              .toDouble();
          r = (features.getValue('brow_height_right') -
                  (restingBaselines['brow_height_right'] ?? 0))
              .clamp(0.0, 1.0)
              .toDouble();
          // 이마 운동 시 입꼬리 움직임이 동시 발생하면 동기운동(드물지만 가능).
          cross = (features.getValue('mouth_curve') -
                  (restingBaselines['mouth_curve'] ?? 0))
              .abs()
              .clamp(0.0, 1.0)
              .toDouble();
          break;
        case 'eye_closure':
          // 눈감기는 palpebral 감소량 = 1 - palpebral.
          l = (1.0 -
                  features.getValue('palpebral_left') /
                      max(restingBaselines['palpebral_left'] ?? 1.0, 1e-3))
              .clamp(0.0, 1.0)
              .toDouble();
          r = (1.0 -
                  features.getValue('palpebral_right') /
                      max(restingBaselines['palpebral_right'] ?? 1.0, 1e-3))
              .clamp(0.0, 1.0)
              .toDouble();
          // 눈감기 시 입꼬리 움직임 = ocular-oral 동기운동.
          cross = ((features.getValue('mouth_curve') -
                      (restingBaselines['mouth_curve'] ?? 0))
                  .abs())
              .clamp(0.0, 1.0)
              .toDouble();
          break;
        case 'smile':
          // 입꼬리 위로(y가 작아짐) 이동량.
          final restL = restingBaselines['mouth_corner_y_left'] ?? 0;
          final restR = restingBaselines['mouth_corner_y_right'] ?? 0;
          l = ((restL - features.getValue('mouth_corner_y_left')))
              .clamp(0.0, 1.0)
              .toDouble();
          r = ((restR - features.getValue('mouth_corner_y_right')))
              .clamp(0.0, 1.0)
              .toDouble();
          // 미소 시 눈감김 = oral-ocular 동기운동.
          cross = (1.0 -
                  ((features.getValue('palpebral_left') +
                          features.getValue('palpebral_right')) /
                      2))
              .clamp(0.0, 1.0)
              .toDouble();
          break;
        case 'snarl':
          // 윗입술 들림 + 입꼬리 위로.
          l = (features.getValue('upper_lip_lift') -
                  (restingBaselines['upper_lip_lift'] ?? 0))
              .clamp(0.0, 1.0)
              .toDouble();
          r = l; // 좌우 비순구를 분리 추출하기 어려운 점, 대칭 추정.
          cross = (1.0 -
                  ((features.getValue('palpebral_left') +
                          features.getValue('palpebral_right')) /
                      2))
              .clamp(0.0, 1.0)
              .toDouble();
          break;
        case 'pucker':
          l = (features.getValue('pucker_intensity') -
                  (restingBaselines['pucker_intensity'] ?? 0))
              .clamp(0.0, 1.0)
              .toDouble();
          r = l;
          cross = 0;
          break;
        default:
          l = 0;
          r = 0;
          cross = 0;
      }

      leftAmp += l;
      rightAmp += r;
      crossAmp += cross;
      n += 1;
    }

    if (n == 0) {
      return StageMetrics(
        stageId: stage.id,
        role: stage.role,
        affectedAmplitude: 0,
        unaffectedAmplitude: 0,
        leftAmplitude: 0,
        rightAmplitude: 0,
        crossActivation: 0,
        sampleCount: 0,
      );
    }

    leftAmp /= n;
    rightAmp /= n;
    crossAmp /= n;

    final affected = min(leftAmp, rightAmp);
    final unaffected = max(leftAmp, rightAmp);

    return StageMetrics(
      stageId: stage.id,
      role: stage.role,
      affectedAmplitude: affected,
      unaffectedAmplitude: unaffected,
      leftAmplitude: leftAmp,
      rightAmplitude: rightAmp,
      crossActivation: crossAmp,
      sampleCount: n,
    );
  }

  Map<String, double> _restingBaselines(DiagnosisStageCapture? capture) {
    if (capture == null || capture.outputs.isEmpty) {
      return const <String, double>{};
    }
    final keys = <String>[
      'brow_height_left',
      'brow_height_right',
      'palpebral_left',
      'palpebral_right',
      'mouth_corner_y_left',
      'mouth_corner_y_right',
      'mouth_corner_x_left',
      'mouth_corner_x_right',
      'mouth_curve',
      'pucker_intensity',
      'upper_lip_lift',
    ];
    final sums = <String, double>{};
    for (final key in keys) {
      sums[key] = 0;
    }
    int n = 0;
    for (final out in capture.outputs) {
      for (final key in keys) {
        sums[key] = (sums[key] ?? 0) + out.features.getValue(key);
      }
      n += 1;
    }
    if (n == 0) return const <String, double>{};
    return sums.map((k, v) => MapEntry(k, v / n));
  }

  int _mapRestingScore(double a) {
    final v = a.abs();
    if (v < 0.02) return 0;
    if (v < 0.05) return 1;
    return 2;
  }

  int _mapVoluntaryScore({required double affected, required double unaffected}) {
    final u = max(unaffected, 1e-4);
    final a = max(affected, 0.0);
    final ratio = min(a / u, 1.5);
    if (ratio < 0.05) return 1;
    if (ratio < 0.30) return 2;
    if (ratio < 0.60) return 3;
    if (ratio < 0.90) return 4;
    return 5;
  }

  int _mapSynkinesisScore(double cross) {
    final v = max(cross, 0.0);
    if (v < 0.05) return 0;
    if (v < 0.15) return 1;
    if (v < 0.30) return 2;
    return 3;
  }

  int _compositeToHbGrade(double composite) {
    if (composite >= 95) return 1;
    if (composite >= 75) return 2;
    if (composite >= 50) return 3;
    if (composite >= 30) return 4;
    if (composite >= 10) return 5;
    return 6;
  }

  String _detectAffectedSide({required double left, required double right}) {
    final total = left + right;
    if (total < 1e-4) return 'none';
    final ratio = (left - right).abs() / total;
    if (ratio < 0.10) return total < 0.05 ? 'bilateral' : 'none';
    return left < right ? 'left' : 'right';
  }

  String _pickRecommendation({required int hbGrade, required List<String> redFlags}) {
    var rec = 'monitor';
    if (hbGrade >= 5) {
      rec = _escalate(rec, 'urgent_specialist');
    } else if (hbGrade >= 3) {
      rec = _escalate(rec, 'specialist_referral');
    }
    for (final code in redFlags) {
      final action = _redFlagAction(code);
      if (action != null) {
        rec = _escalate(rec, action);
      }
    }
    return rec;
  }

  static const Map<String, int> _priority = <String, int>{
    'er_now': 4,
    'urgent_72h': 3,
    'urgent_specialist': 2,
    'specialist_referral': 1,
    'routine_specialist': 1,
    'monitor': 0,
  };

  String _escalate(String a, String b) {
    final pa = _priority[a] ?? 0;
    final pb = _priority[b] ?? 0;
    return pb > pa ? b : a;
  }

  String? _redFlagAction(String code) {
    switch (code) {
      case 'forehead_sparing':
      case 'arm_weakness':
      case 'speech_difficulty':
      case 'severe_headache':
      case 'vertigo':
      case 'vision_change':
        return 'er_now';
      case 'within_72h_window':
        return 'urgent_72h';
      case 'bilateral':
      case 'vesicular_rash':
      case 'hearing_loss':
      case 'progressive_worsening':
        return 'urgent_specialist';
      case 'recurrent':
      case 'no_improvement_3mo':
        return 'specialist_referral';
      default:
        return null;
    }
  }

  String _recommendationLabel(String code) {
    switch (code) {
      case 'er_now':
        return '즉시 응급실(119) 방문 권고';
      case 'urgent_72h':
        return '72시간 골든타임 - 신속히 의료기관 방문 권고';
      case 'urgent_specialist':
        return '신속히 안면신경/이비인후과/신경과 진료 권고';
      case 'specialist_referral':
      case 'routine_specialist':
        return '안면신경 전문의 외래 진료 권고';
      case 'monitor':
      default:
        return '경과 관찰 - 증상 변화 시 즉시 의료기관 방문';
    }
  }
}
