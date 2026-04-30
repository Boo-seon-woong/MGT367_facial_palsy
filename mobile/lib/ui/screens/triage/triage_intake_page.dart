import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/clinical_models.dart';
import '../../../state/app_controller.dart';

class TriageIntakePage extends StatefulWidget {
  const TriageIntakePage({super.key});

  @override
  State<TriageIntakePage> createState() => _TriageIntakePageState();
}

class _TriageIntakePageState extends State<TriageIntakePage> {
  DateTime? _onsetAt;
  final Map<String, bool> _flags = <String, bool>{
    'bilateral': false,
    'recurrent': false,
    'vesicular_rash': false,
    'hearing_loss': false,
    'vertigo': false,
    'severe_headache': false,
    'arm_weakness': false,
    'speech_difficulty': false,
    'vision_change': false,
    'progressive_worsening': false,
    'no_improvement_3mo': false,
  };
  TriageEvaluation? _result;
  bool _busy = false;

  static const Map<String, String> _flagLabels = <String, String>{
    'bilateral': '양쪽 얼굴이 모두 마비되었나요?',
    'recurrent': '예전에도 같은 마비가 있었나요? (재발성)',
    'vesicular_rash': '귀나 얼굴에 수포(물집)가 동반되나요?',
    'hearing_loss': '청력 저하나 이명이 있나요?',
    'vertigo': '어지럼증이 동반되나요?',
    'severe_headache': '심한 두통이 있나요?',
    'arm_weakness': '팔/다리에 힘이 빠지나요? (FAST: A)',
    'speech_difficulty': '발음이 어눌하거나 말하기 어려운가요? (FAST: S)',
    'vision_change': '시야/시력 변화가 있나요?',
    'progressive_worsening': '증상이 72시간 이후로도 계속 악화되고 있나요?',
    'no_improvement_3mo': '발병 후 3개월 이상 회복이 없나요?',
  };

  Future<void> _pickOnsetTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _onsetAt ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_onsetAt ?? now),
    );
    if (pickedTime == null) return;
    setState(() {
      _onsetAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Map<String, dynamic> _payload() {
    return <String, dynamic>{
      if (_onsetAt != null) 'onset_at': _onsetAt!.toUtc().toIso8601String(),
      ..._flags.map((key, value) => MapEntry(key, value)),
    };
  }

  Future<void> _evaluate() async {
    setState(() {
      _busy = true;
    });
    final controller = context.read<AppController>();
    final result = await controller.previewTriage(_payload());
    if (!mounted) return;
    setState(() {
      _result = result;
      _busy = false;
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
    });
    final controller = context.read<AppController>();
    final result = await controller.submitTriage(_payload());
    if (!mounted) return;
    setState(() {
      _result = result;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('초기 트리아지(증상 자가보고)')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFFFF4F2), Color(0xFFF7F9FF)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('발병 시점',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text(
                      '안면 마비를 처음 인지한 시각을 입력하세요. 72시간 이내라면 스테로이드 골든타임에 해당합니다.',
                      style: TextStyle(color: Color(0xFF475467)),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickOnsetTime,
                            icon: const Icon(Icons.event),
                            label: Text(
                              _onsetAt == null
                                  ? '발병 시각 선택'
                                  : '${_onsetAt!.year}-${_pad2(_onsetAt!.month)}-${_pad2(_onsetAt!.day)} '
                                      '${_pad2(_onsetAt!.hour)}:${_pad2(_onsetAt!.minute)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('동반 증상 / 레드플래그',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text(
                      '하나라도 해당되면 즉시 의료기관 평가가 필요할 수 있습니다.',
                      style: TextStyle(color: Color(0xFF475467)),
                    ),
                    const SizedBox(height: 10),
                    ..._flagLabels.entries.map(
                      (entry) => SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(entry.value),
                        value: _flags[entry.key] ?? false,
                        onChanged: (v) {
                          setState(() {
                            _flags[entry.key] = v;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _evaluate,
                    icon: const Icon(Icons.troubleshoot),
                    label: const Text('미리 평가'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: const Icon(Icons.save_alt_rounded),
                    label: const Text('기록 저장'),
                  ),
                ),
              ],
            ),
            if (_result != null) ...<Widget>[
              const SizedBox(height: 16),
              _TriageResultCard(result: _result!),
            ],
          ],
        ),
      ),
    );
  }

  String _pad2(int v) => v.toString().padLeft(2, '0');
}

class _TriageResultCard extends StatelessWidget {
  const _TriageResultCard({required this.result});

  final TriageEvaluation result;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(result.recommendation);
    return Card(
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(_iconFor(result.recommendation), color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.recommendationLabel,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (result.hoursSinceOnset != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '발병 후 경과: ${result.hoursSinceOnset!.toStringAsFixed(1)}시간'
                  '${result.within72h ? ' · 72시간 이내(골든타임)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            if (result.redFlags.isEmpty)
              const Text('해당되는 레드플래그는 없습니다.')
            else ...<Widget>[
              const Text('적용된 레드플래그',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ...result.redFlags.map(
                (rf) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('• ${rf.label}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(rf.explanation,
                          style: const TextStyle(color: Color(0xFF475467))),
                    ],
                  ),
                ),
              ),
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
}
