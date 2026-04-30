import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/clinical/clinical_protocol.dart';
import '../../../features/clinical/clinical_aggregator.dart';
import '../../../state/app_controller.dart';

class ClinicalResultPage extends StatelessWidget {
  const ClinicalResultPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();
    final summary = state.latestClinicalSummary;

    return Scaffold(
      appBar: AppBar(title: const Text('임상 평가 결과')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFF7FCFA), Color(0xFFFAF8FF)],
          ),
        ),
        child: summary == null
            ? const _EmptyState()
            : ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  _RecommendationCard(summary: summary),
                  const SizedBox(height: 12),
                  _CompositeCard(summary: summary),
                  const SizedBox(height: 12),
                  _BreakdownCard(summary: summary),
                  const SizedBox(height: 12),
                  _ForeheadCard(summary: summary),
                  const SizedBox(height: 12),
                  _StageDetailsCard(summary: summary),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                    icon: const Icon(Icons.home_rounded),
                    label: const Text('홈으로 돌아가기'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.info_outline, size: 48, color: Color(0xFF98A2B3)),
            const SizedBox(height: 12),
            const Text(
              '아직 임상 평가 결과가 없습니다.',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              '얼굴 진단을 끝까지 진행하면 Sunnybrook 종합 점수와 House-Brackmann 등급이 표시됩니다.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF475467)),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.summary});

  final ClinicalSummary summary;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(summary.recommendation);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      color: color.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(_iconFor(summary.recommendation), color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    summary.recommendationLabel,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            if (summary.redFlags.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              const Text('탐지된 임상 신호',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              ...summary.redFlags.map((code) => Text('• ${_redFlagLabel(code)}')),
            ],
          ],
        ),
      ),
    );
  }

  Color _colorFor(String rec) {
    switch (rec) {
      case 'er_now':
        return const Color(0xFFD92D20);
      case 'urgent_72h':
        return const Color(0xFFB54708);
      case 'urgent_specialist':
      case 'specialist_referral':
      case 'routine_specialist':
        return const Color(0xFF0F6AD8);
      case 'monitor':
      default:
        return const Color(0xFF008A73);
    }
  }

  IconData _iconFor(String rec) {
    switch (rec) {
      case 'er_now':
        return Icons.local_hospital;
      case 'urgent_72h':
        return Icons.alarm;
      case 'urgent_specialist':
      case 'specialist_referral':
      case 'routine_specialist':
        return Icons.medical_services;
      case 'monitor':
      default:
        return Icons.check_circle_outline;
    }
  }

  String _redFlagLabel(String code) {
    switch (code) {
      case 'forehead_sparing':
        return '이마 보존(중추성/뇌졸중 의심)';
      case 'within_72h_window':
        return '72시간 골든타임';
      default:
        return code;
    }
  }
}

class _CompositeCard extends StatelessWidget {
  const _CompositeCard({required this.summary});

  final ClinicalSummary summary;

  @override
  Widget build(BuildContext context) {
    final hb = summary.hbGradeInfo;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Sunnybrook 종합 점수 (0-100)',
                style: TextStyle(fontSize: 14, color: Color(0xFF475467))),
            const SizedBox(height: 4),
            Text(
              summary.compositeScore.toStringAsFixed(1),
              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                minHeight: 12,
                value: (summary.compositeScore / 100).clamp(0.0, 1.0),
                color: const Color(0xFF0F6AD8),
                backgroundColor: const Color(0xFFE0EAFF),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F4F7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('House-Brackmann ${hb.label}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(hb.description,
                      style: const TextStyle(color: Color(0xFF475467))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({required this.summary});

  final ClinicalSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Sunnybrook 세부 점수',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            _ScoreRow(
              title: '휴지기 비대칭 감점 (Resting symmetry)',
              value: summary.restingSymmetryScore,
              max: 20,
              color: const Color(0xFFD92D20),
              note: '낮을수록 정상 (정상 0)',
            ),
            _ScoreRow(
              title: '수의 운동 점수 (Voluntary movement)',
              value: summary.voluntaryMovementScore,
              max: 100,
              color: const Color(0xFF008A73),
              note: '높을수록 정상 (정상 100)',
            ),
            _ScoreRow(
              title: '동기 운동 감점 (Synkinesis)',
              value: summary.synkinesisScore,
              max: 15,
              color: const Color(0xFF7A5AF8),
              note: '낮을수록 정상 (정상 0)',
            ),
            const SizedBox(height: 8),
            Text(
              '영향 추정 측: ${_sideLabel(summary.affectedSide)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  String _sideLabel(String side) {
    switch (side) {
      case 'left':
        return '좌측';
      case 'right':
        return '우측';
      case 'bilateral':
        return '양측';
      case 'none':
      default:
        return '뚜렷한 비대칭 없음';
    }
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.title,
    required this.value,
    required this.max,
    required this.color,
    required this.note,
  });

  final String title;
  final double value;
  final double max;
  final Color color;
  final String note;

  @override
  Widget build(BuildContext context) {
    final progress = (value / max).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(title)),
              Text(
                '${value.toStringAsFixed(1)} / ${max.toStringAsFixed(0)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 4),
          Text(note, style: const TextStyle(color: Color(0xFF98A2B3), fontSize: 12)),
        ],
      ),
    );
  }
}

class _ForeheadCard extends StatelessWidget {
  const _ForeheadCard({required this.summary});

  final ClinicalSummary summary;

  @override
  Widget build(BuildContext context) {
    final spared = summary.foreheadSpared;
    final color = spared ? const Color(0xFFD92D20) : const Color(0xFF008A73);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(spared ? Icons.warning_amber : Icons.verified, color: color),
                const SizedBox(width: 8),
                Text(
                  spared ? '이마 보존 — 중추성(뇌졸중) 의심' : '이마-하부 비례적 약화',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              spared
                  ? '하부 안면은 마비되어 있으나 이마(전두근)는 정상적으로 움직이는 패턴이 감지되었습니다. '
                      '이는 상위운동신경원(중추성) 병변, 즉 뇌졸중 가능성을 시사하므로 즉시 응급실 평가가 필요합니다.'
                  : '이마와 하부 안면이 비슷한 비율로 영향을 받고 있습니다. 이는 일반적으로 말초성 안면마비(예: 벨마비)에서 관찰되는 패턴입니다. '
                      '여전히 의료진의 평가는 필요합니다.',
              style: const TextStyle(color: Color(0xFF475467)),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: summary.foreheadMovementScore.clamp(0.0, 1.0),
              minHeight: 8,
              color: const Color(0xFF7A5AF8),
              backgroundColor: const Color(0xFFEEEAFD),
            ),
            const SizedBox(height: 4),
            Text(
              '이마(전두근) 운동 정도: ${(summary.foreheadMovementScore * 100).toStringAsFixed(0)}%',
              style: const TextStyle(fontSize: 12, color: Color(0xFF475467)),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageDetailsCard extends StatelessWidget {
  const _StageDetailsCard({required this.summary});

  final ClinicalSummary summary;

  @override
  Widget build(BuildContext context) {
    final voluntary = sunnybrookProtocol.where((s) => s.role == 'voluntary').toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('표정별 점수 (1=운동 없음, 5=정상)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            for (var i = 0; i < voluntary.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    Expanded(child: Text(voluntary[i].title)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _scoreColor(_safeAt(summary.voluntaryScores, i, 1))
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '운동 ${_safeAt(summary.voluntaryScores, i, 1)} / 5',
                        style: TextStyle(
                          color: _scoreColor(_safeAt(summary.voluntaryScores, i, 1)),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _synColor(_safeAt(summary.synkinesisScores, i, 0))
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '동기 ${_safeAt(summary.synkinesisScores, i, 0)} / 3',
                        style: TextStyle(
                          color: _synColor(_safeAt(summary.synkinesisScores, i, 0)),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              '* 운동 점수: 영향 측 운동 진폭 / 비영향 측 운동 진폭의 비율을 1-5로 매핑.\n'
              '* 동기 운동: 목표 표정 시 다른 부위에서 발생하는 비자발적 활성화.',
              style: TextStyle(color: Color(0xFF98A2B3), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  int _safeAt(List<int> values, int index, int fallback) {
    if (index < 0 || index >= values.length) return fallback;
    return values[index];
  }

  Color _scoreColor(int v) {
    if (v >= 4) return const Color(0xFF008A73);
    if (v >= 3) return const Color(0xFFB54708);
    return const Color(0xFFD92D20);
  }

  Color _synColor(int v) {
    if (v <= 0) return const Color(0xFF008A73);
    if (v == 1) return const Color(0xFFB54708);
    return const Color(0xFFD92D20);
  }
}
