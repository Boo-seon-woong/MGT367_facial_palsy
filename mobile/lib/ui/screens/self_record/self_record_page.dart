import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../state/app_controller.dart';

class SelfRecordPage extends StatefulWidget {
  const SelfRecordPage({super.key});

  @override
  State<SelfRecordPage> createState() => _SelfRecordPageState();
}

class _SelfRecordPageState extends State<SelfRecordPage> {
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();

    return Scaffold(
      appBar: AppBar(title: const Text('자가기록 체크리스트')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFFFF8F1), Color(0xFFF4F7FF)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const Text(
              '오늘의 상태를 체크해 기록하세요. 문항은 추후 의료진 검수 버전으로 교체 가능합니다.',
              style: TextStyle(color: Color(0xFF475467)),
            ),
            const SizedBox(height: 12),
            ...state.checklist.map((question) {
              final selected = state.checklistAnswers[question.id];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(question.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(question.description, style: const TextStyle(color: Color(0xFF475467))),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: question.options.map((option) {
                          final isSelected = selected == option.score;
                          return ChoiceChip(
                            label: Text(option.label),
                            selected: isSelected,
                            onSelected: (_) {
                              state.updateChecklistAnswer(question.id, option.score);
                            },
                          );
                        }).toList(growable: false),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: '메모 (선택)',
                hintText: '오늘 느낀 특이사항을 입력하세요.',
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                state.submitSelfRecord(notes: _notesController.text.trim());
              },
              icon: const Icon(Icons.save_alt_rounded),
              label: const Text('자가기록 저장'),
            ),
            if (state.selfRecordMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(state.selfRecordMessage),
              ),
          ],
        ),
      ),
    );
  }
}
