import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/app_models.dart';
import '../../../core/models/vision_models.dart';
import '../../../state/app_controller.dart';
import '../../widgets/trend_chart.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('기록 조회'),
        actions: <Widget>[
          IconButton(
            onPressed: state.syncOverview,
            icon: const Icon(Icons.sync_rounded),
            tooltip: '서버 동기화',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('개선 추이', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TrendChart(points: state.trendPoints),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('얼굴 진단 기록', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (state.diagnosisRecords.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('저장된 얼굴 진단 기록이 없습니다.'),
              ),
            )
          else
            ...state.diagnosisRecords.map(_buildDiagnosisTile),
          const SizedBox(height: 12),
          const Text('자가기록 이력', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (state.selfRecords.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('저장된 자가기록이 없습니다.'),
              ),
            )
          else
            ...state.selfRecords.map(_buildSelfTile),
        ],
      ),
    );
  }

  Widget _buildDiagnosisTile(DiagnosisRecord record) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const CircleAvatar(child: Icon(Icons.face_retouching_natural)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${record.exercise.label} · 샘플 ${record.sampleCount}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '총점 ${(record.avgScore * 100).toStringAsFixed(1)} / 대칭 ${(record.avgSymmetry * 100).toStringAsFixed(1)}',
                    style: const TextStyle(color: Color(0xFF475467)),
                  ),
                  if (record.stageScores.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    ...record.stageScores.map(
                      (stage) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _StageScoreRow(stage: stage),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(_formatDate(record.createdAtMs)),
          ],
        ),
      ),
    );
  }

  Widget _buildSelfTile(SelfAssessmentRecord record) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.assignment_turned_in_rounded)),
        title: Text('자가기록 · ${record.severityLabel}'),
        subtitle: Text('총점 ${record.totalScore} / 문항 ${record.answers.length}개'),
        trailing: Text(_formatDate(record.createdAtMs)),
      ),
    );
  }

  String _formatDate(int timestampMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$month/$day\n$hour:$minute';
  }
}

class _StageScoreRow extends StatelessWidget {
  const _StageScoreRow({required this.stage});

  final DiagnosisStageScore stage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${stage.label} ${(stage.avgScore * 100).toStringAsFixed(1)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '대칭 ${(stage.avgSymmetry * 100).toStringAsFixed(1)}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: stage.avgScore.clamp(0.0, 1.0),
            minHeight: 8,
            color: const Color(0xFFF04438),
            backgroundColor: const Color(0xFFFEE4E2),
          ),
        ),
      ],
    );
  }
}
