import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/vision_models.dart';
import '../state/rehab_state.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Facial Rehab AI Prototype')),
      body: Consumer<RehabState>(
        builder: (context, state, _) {
          final output = state.latestOutput;
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Status: ${state.status}'),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    ElevatedButton(
                      onPressed: state.running
                          ? null
                          : () {
                              state.startSession();
                            },
                      child: const Text('Start Session'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: state.running
                          ? () {
                              state.stopSession();
                            }
                          : null,
                      child: const Text('Stop Session'),
                    ),
                    const SizedBox(width: 16),
                    Row(
                      children: <Widget>[
                        Checkbox(
                          value: state.syncEnabled,
                          onChanged: (value) => state.toggleSync(value ?? false),
                        ),
                        const Text('Backend Sync'),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 24),
                if (output == null)
                  const Text('No movement detected yet.')
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Exercise: ${output.classification.exercise.label}'),
                      Text('Confidence: ${(output.classification.confidence * 100).toStringAsFixed(1)}%'),
                      Text('Symmetry: ${(output.feedback.symmetry * 100).toStringAsFixed(1)}%'),
                      Text('Left activation: ${(output.feedback.leftActivation * 100).toStringAsFixed(1)}%'),
                      Text('Right activation: ${(output.feedback.rightActivation * 100).toStringAsFixed(1)}%'),
                      const SizedBox(height: 6),
                      Text(output.feedback.message),
                    ],
                  ),
                const SizedBox(height: 16),
                Text('Session samples: ${state.sessionResults.length}'),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: state.sessionResults.length.clamp(0, 30).toInt(),
                    itemBuilder: (context, index) {
                      final reversedIndex = state.sessionResults.length - 1 - index;
                      final result = state.sessionResults[reversedIndex];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(result.exercise.label),
                        subtitle: Text(
                          'score ${(result.score * 100).toStringAsFixed(0)} | symmetry ${(result.symmetry * 100).toStringAsFixed(0)}',
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
