import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/app_models.dart';
import '../../../core/models/vision_models.dart';
import '../../../state/app_controller.dart';
import '../../widgets/trend_chart.dart';

enum _HistoryTab { overview, diagnosis, selfRecord }

enum _HistoryPeriod {
  seven(7, '7일'),
  thirty(30, '30일'),
  ninety(90, '90일'),
  all(null, '전체');

  const _HistoryPeriod(this.days, this.label);

  final int? days;
  final String label;
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  _HistoryTab _tab = _HistoryTab.overview;
  _HistoryPeriod _period = _HistoryPeriod.thirty;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();
    final dataset = _HistoryDataset.from(
      state: state,
      period: _period,
      query: _query,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('기록 관리'),
        actions: <Widget>[
          IconButton(
            onPressed: state.recordsSyncing
                ? null
                : () async {
                    await context.read<AppController>().syncOverview();
                    if (!context.mounted) return;
                    final message =
                        context.read<AppController>().recordsMessage;
                    if (message.isNotEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(message)),
                      );
                    }
                  },
            icon: state.recordsSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            tooltip: '서버 동기화',
          ),
          PopupMenuButton<_HistoryPeriod>(
            initialValue: _period,
            tooltip: '조회 기간',
            icon: const Icon(Icons.date_range_rounded),
            onSelected: (period) {
              setState(() {
                _period = period;
              });
            },
            itemBuilder: (context) {
              return _HistoryPeriod.values.map((period) {
                return PopupMenuItem<_HistoryPeriod>(
                  value: period,
                  child: Text(period.label),
                );
              }).toList(growable: false);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 920;
            final content = wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 360,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 12, 10, 20),
                          children: <Widget>[
                            _SummaryPanel(
                              dataset: dataset,
                              period: _period,
                              lastSyncedAtMs: state.recordsLastSyncedAtMs,
                              recordsMessage: state.recordsMessage,
                            ),
                            const SizedBox(height: 12),
                            _FilterPanel(
                              tab: _tab,
                              period: _period,
                              query: _query,
                              controller: _searchController,
                              onTabChanged: (tab) => setState(() => _tab = tab),
                              onQueryChanged: (query) =>
                                  setState(() => _query = query),
                              onQueryCleared: _clearQuery,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(10, 12, 20, 20),
                          children: _buildContent(context, state, dataset),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    children: <Widget>[
                      _SummaryPanel(
                        dataset: dataset,
                        period: _period,
                        lastSyncedAtMs: state.recordsLastSyncedAtMs,
                        recordsMessage: state.recordsMessage,
                      ),
                      const SizedBox(height: 12),
                      _FilterPanel(
                        tab: _tab,
                        period: _period,
                        query: _query,
                        controller: _searchController,
                        onTabChanged: (tab) => setState(() => _tab = tab),
                        onQueryChanged: (query) =>
                            setState(() => _query = query),
                        onQueryCleared: _clearQuery,
                      ),
                      const SizedBox(height: 12),
                      ..._buildContent(context, state, dataset),
                    ],
                  );

            return ColoredBox(
              color: const Color(0xFFF6F8FA),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: content,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _clearQuery() {
    _searchController.clear();
    setState(() => _query = '');
  }

  List<Widget> _buildContent(
    BuildContext context,
    AppController state,
    _HistoryDataset dataset,
  ) {
    switch (_tab) {
      case _HistoryTab.overview:
        return _buildOverview(context, state, dataset);
      case _HistoryTab.diagnosis:
        return _buildDiagnosisList(context, state, dataset);
      case _HistoryTab.selfRecord:
        return _buildSelfList(context, state, dataset);
    }
  }

  List<Widget> _buildOverview(
    BuildContext context,
    AppController state,
    _HistoryDataset dataset,
  ) {
    return <Widget>[
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const _PanelTitle(title: '추이'),
            const SizedBox(height: 10),
            TrendChart(points: dataset.trendPoints),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _PanelTitle(
              title: '최근 활동',
              trailing: Text(
                '${dataset.events.length}건',
                style: const TextStyle(color: Color(0xFF667085)),
              ),
            ),
            const SizedBox(height: 8),
            if (dataset.events.isEmpty)
              _EmptyState(
                icon: Icons.history_rounded,
                title: '조회할 기록이 없습니다.',
                actionLabel: '진단 시작',
                onAction: () => Navigator.pushNamed(context, '/diagnosis'),
              )
            else
              ...dataset.events.take(8).map(
                    (event) => _EventRow(
                      event: event,
                      onTap: () => _openEventDetail(context, state, event),
                    ),
                  ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildDiagnosisList(
    BuildContext context,
    AppController state,
    _HistoryDataset dataset,
  ) {
    return <Widget>[
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _PanelTitle(
              title: '얼굴 진단',
              trailing: Text(
                '${dataset.diagnosisRecords.length}건',
                style: const TextStyle(color: Color(0xFF667085)),
              ),
            ),
            const SizedBox(height: 8),
            if (dataset.diagnosisRecords.isEmpty)
              _EmptyState(
                icon: Icons.face_retouching_natural,
                title: '조건에 맞는 진단 기록이 없습니다.',
                actionLabel: '진단 시작',
                onAction: () => Navigator.pushNamed(context, '/diagnosis'),
              )
            else
              ...dataset.diagnosisRecords.map(
                (record) => _DiagnosisRow(
                  record: record,
                  onTap: () => _showDiagnosisDetail(context, state, record),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildSelfList(
    BuildContext context,
    AppController state,
    _HistoryDataset dataset,
  ) {
    return <Widget>[
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _PanelTitle(
              title: '자가기록',
              trailing: Text(
                '${dataset.selfRecords.length}건',
                style: const TextStyle(color: Color(0xFF667085)),
              ),
            ),
            const SizedBox(height: 8),
            if (dataset.selfRecords.isEmpty)
              _EmptyState(
                icon: Icons.assignment_turned_in_rounded,
                title: '조건에 맞는 자가기록이 없습니다.',
                actionLabel: '자가기록 작성',
                onAction: () => Navigator.pushNamed(context, '/self-record'),
              )
            else
              ...dataset.selfRecords.map(
                (record) => _SelfRecordRow(
                  record: record,
                  onTap: () => _showSelfRecordDetail(context, state, record),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  void _openEventDetail(
    BuildContext context,
    AppController state,
    _HistoryEvent event,
  ) {
    final diagnosis = event.diagnosis;
    if (diagnosis != null) {
      _showDiagnosisDetail(context, state, diagnosis);
      return;
    }

    final selfRecord = event.selfRecord;
    if (selfRecord != null) {
      _showSelfRecordDetail(context, state, selfRecord);
    }
  }

  void _showDiagnosisDetail(
    BuildContext context,
    AppController state,
    DiagnosisRecord record,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return _DetailSheet(
          title: '진단 세션 상세',
          subtitle: _formatDateTime(record.createdAtMs),
          dangerLabel: '로컬 기록 삭제',
          onDelete: () async {
            final confirmed = await _confirmDelete(
              sheetContext,
              title: '진단 기록 삭제',
              body: '이 기기의 진단 기록에서만 삭제됩니다.',
            );
            if (!confirmed || !sheetContext.mounted) return;
            await sheetContext
                .read<AppController>()
                .deleteDiagnosisRecord(record.id);
            if (sheetContext.mounted) Navigator.pop(sheetContext);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _MetricGrid(
                items: <_MetricItem>[
                  _MetricItem('총점', _formatPercent(record.avgScore),
                      const Color(0xFF008A73)),
                  _MetricItem('대칭도', _formatPercent(record.avgSymmetry),
                      const Color(0xFF0F6AD8)),
                  _MetricItem(
                      '샘플', '${record.sampleCount}', const Color(0xFF7A5AF8)),
                  _MetricItem('단계', '${record.stageScores.length}',
                      const Color(0xFFB54708)),
                ],
              ),
              const SizedBox(height: 16),
              const _PanelTitle(title: '단계별 점수'),
              const SizedBox(height: 8),
              if (record.stageScores.isEmpty)
                const Text('단계별 집계가 없습니다.',
                    style: TextStyle(color: Color(0xFF667085)))
              else
                ...record.stageScores.map(
                  (stage) => _StageScoreRow(stage: stage),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showSelfRecordDetail(
    BuildContext context,
    AppController state,
    SelfAssessmentRecord record,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final checklistById = <String, ChecklistQuestion>{
          for (final question in state.checklist) question.id: question,
        };
        final answers = record.answers.entries.toList(growable: false)
          ..sort((left, right) => left.key.compareTo(right.key));

        return _DetailSheet(
          title: '자가기록 상세',
          subtitle: _formatDateTime(record.createdAtMs),
          dangerLabel: '로컬 기록 삭제',
          onDelete: () async {
            final confirmed = await _confirmDelete(
              sheetContext,
              title: '자가기록 삭제',
              body: '이 기기의 자가기록에서만 삭제됩니다.',
            );
            if (!confirmed || !sheetContext.mounted) return;
            await sheetContext
                .read<AppController>()
                .deleteSelfRecord(record.id);
            if (sheetContext.mounted) Navigator.pop(sheetContext);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _MetricGrid(
                items: <_MetricItem>[
                  _MetricItem(
                      '총점', '${record.totalScore}/24', const Color(0xFF0F6AD8)),
                  _MetricItem('단계', record.severityLabel,
                      _severityColor(record.severityLabel)),
                  _MetricItem('문항', '${record.answers.length}',
                      const Color(0xFF7A5AF8)),
                  _MetricItem(
                      '메모',
                      record.notes?.isNotEmpty == true ? '있음' : '없음',
                      const Color(0xFF667085)),
                ],
              ),
              const SizedBox(height: 16),
              const _PanelTitle(title: '응답'),
              const SizedBox(height: 8),
              ...answers.map((entry) {
                final question = checklistById[entry.key];
                return _AnswerRow(
                  title: question?.title ?? entry.key,
                  score: entry.value,
                );
              }),
              if (record.notes?.isNotEmpty == true) ...<Widget>[
                const SizedBox(height: 14),
                const _PanelTitle(title: '메모'),
                const SizedBox(height: 8),
                Text(record.notes!,
                    style: const TextStyle(color: Color(0xFF344054))),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HistoryDataset {
  const _HistoryDataset({
    required this.diagnosisRecords,
    required this.selfRecords,
    required this.events,
    required this.trendPoints,
    required this.totalDiagnosisCount,
    required this.totalSelfRecordCount,
    required this.avgDiagnosisScore,
    required this.avgSymmetryScore,
    required this.highRiskSelfCount,
    required this.latestTimestampMs,
  });

  final List<DiagnosisRecord> diagnosisRecords;
  final List<SelfAssessmentRecord> selfRecords;
  final List<_HistoryEvent> events;
  final List<TrendPoint> trendPoints;
  final int totalDiagnosisCount;
  final int totalSelfRecordCount;
  final double avgDiagnosisScore;
  final double avgSymmetryScore;
  final int highRiskSelfCount;
  final int? latestTimestampMs;

  int get visibleCount => diagnosisRecords.length + selfRecords.length;

  factory _HistoryDataset.from({
    required AppController state,
    required _HistoryPeriod period,
    required String query,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final diagnosis = state.diagnosisRecords.where((record) {
      return _inPeriod(record.createdAtMs, period) &&
          _matchesDiagnosis(record, normalizedQuery);
    }).toList(growable: false);

    final self = state.selfRecords.where((record) {
      return _inPeriod(record.createdAtMs, period) &&
          _matchesSelfRecord(record, normalizedQuery);
    }).toList(growable: false);

    final events = <_HistoryEvent>[
      ...diagnosis.map(_HistoryEvent.diagnosis),
      ...self.map(_HistoryEvent.selfRecord),
    ]..sort((left, right) => right.timestampMs.compareTo(left.timestampMs));

    final totalScore =
        diagnosis.fold<double>(0.0, (sum, item) => sum + item.avgScore);
    final totalSymmetry =
        diagnosis.fold<double>(0.0, (sum, item) => sum + item.avgSymmetry);
    final latestTimestamp = events.isEmpty ? null : events.first.timestampMs;

    return _HistoryDataset(
      diagnosisRecords: diagnosis,
      selfRecords: self,
      events: events,
      trendPoints: state.trendPoints.where((point) {
        final timestamp = _timestampFromDateKey(point.dateKey);
        return timestamp == null || _inPeriod(timestamp, period);
      }).toList(growable: false),
      totalDiagnosisCount: state.diagnosisRecords.length,
      totalSelfRecordCount: state.selfRecords.length,
      avgDiagnosisScore:
          diagnosis.isEmpty ? 0.0 : totalScore / diagnosis.length,
      avgSymmetryScore:
          diagnosis.isEmpty ? 0.0 : totalSymmetry / diagnosis.length,
      highRiskSelfCount:
          self.where((record) => record.severityLabel == '고위험').length,
      latestTimestampMs: latestTimestamp,
    );
  }

  static bool _inPeriod(int timestampMs, _HistoryPeriod period) {
    final days = period.days;
    if (days == null) return true;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return DateTime.fromMillisecondsSinceEpoch(timestampMs).isAfter(cutoff);
  }

  static bool _matchesDiagnosis(DiagnosisRecord record, String query) {
    if (query.isEmpty) return true;
    final fields = <String>[
      record.id,
      record.exercise.label,
      _formatDateTime(record.createdAtMs),
      ...record.stageScores.map((stage) => stage.label),
    ].join(' ').toLowerCase();
    return fields.contains(query);
  }

  static bool _matchesSelfRecord(SelfAssessmentRecord record, String query) {
    if (query.isEmpty) return true;
    final fields = <String>[
      record.id,
      record.severityLabel,
      record.notes ?? '',
      _formatDateTime(record.createdAtMs),
      ...record.answers.keys,
    ].join(' ').toLowerCase();
    return fields.contains(query);
  }

  static int? _timestampFromDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day).millisecondsSinceEpoch;
  }
}

class _HistoryEvent {
  const _HistoryEvent({
    required this.type,
    required this.timestampMs,
    this.diagnosis,
    this.selfRecord,
  });

  factory _HistoryEvent.diagnosis(DiagnosisRecord record) {
    return _HistoryEvent(
      type: _HistoryEventType.diagnosis,
      timestampMs: record.createdAtMs,
      diagnosis: record,
    );
  }

  factory _HistoryEvent.selfRecord(SelfAssessmentRecord record) {
    return _HistoryEvent(
      type: _HistoryEventType.selfRecord,
      timestampMs: record.createdAtMs,
      selfRecord: record,
    );
  }

  final _HistoryEventType type;
  final int timestampMs;
  final DiagnosisRecord? diagnosis;
  final SelfAssessmentRecord? selfRecord;
}

enum _HistoryEventType { diagnosis, selfRecord }

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({
    required this.dataset,
    required this.period,
    required this.lastSyncedAtMs,
    required this.recordsMessage,
  });

  final _HistoryDataset dataset;
  final _HistoryPeriod period;
  final int? lastSyncedAtMs;
  final String recordsMessage;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _PanelTitle(
            title: '운영 요약',
            trailing: _StatusBadge(
                text: period.label, color: const Color(0xFF344054)),
          ),
          const SizedBox(height: 12),
          _MetricGrid(
            items: <_MetricItem>[
              _MetricItem('진단', '${dataset.totalDiagnosisCount}',
                  const Color(0xFF008A73)),
              _MetricItem('자가', '${dataset.totalSelfRecordCount}',
                  const Color(0xFF0F6AD8)),
              _MetricItem('평균 총점', _formatPercent(dataset.avgDiagnosisScore),
                  const Color(0xFF7A5AF8)),
              _MetricItem('고위험', '${dataset.highRiskSelfCount}',
                  const Color(0xFFB42318)),
            ],
          ),
          const SizedBox(height: 12),
          _InfoLine(
            icon: Icons.schedule_rounded,
            text: dataset.latestTimestampMs == null
                ? '최근 기록 없음'
                : '최근 기록 ${_formatDateTime(dataset.latestTimestampMs!)}',
          ),
          const SizedBox(height: 6),
          _InfoLine(
            icon: Icons.cloud_sync_rounded,
            text: lastSyncedAtMs == null
                ? '서버 동기화 이력 없음'
                : '마지막 동기화 ${_formatDateTime(lastSyncedAtMs!)}',
          ),
          if (recordsMessage.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              recordsMessage,
              style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterPanel extends StatelessWidget {
  const _FilterPanel({
    required this.tab,
    required this.period,
    required this.query,
    required this.controller,
    required this.onTabChanged,
    required this.onQueryChanged,
    required this.onQueryCleared,
  });

  final _HistoryTab tab;
  final _HistoryPeriod period;
  final String query;
  final TextEditingController controller;
  final ValueChanged<_HistoryTab> onTabChanged;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onQueryCleared;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SegmentedButton<_HistoryTab>(
            showSelectedIcon: false,
            segments: const <ButtonSegment<_HistoryTab>>[
              ButtonSegment<_HistoryTab>(
                value: _HistoryTab.overview,
                icon: Icon(Icons.dashboard_outlined),
                label: Text('요약'),
              ),
              ButtonSegment<_HistoryTab>(
                value: _HistoryTab.diagnosis,
                icon: Icon(Icons.face_retouching_natural),
                label: Text('진단'),
              ),
              ButtonSegment<_HistoryTab>(
                value: _HistoryTab.selfRecord,
                icon: Icon(Icons.assignment_turned_in_rounded),
                label: Text('자가'),
              ),
            ],
            selected: <_HistoryTab>{tab},
            onSelectionChanged: (selection) => onTabChanged(selection.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            onChanged: onQueryChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: onQueryCleared,
                      icon: const Icon(Icons.close_rounded),
                      tooltip: '검색어 지우기',
                    ),
              hintText: '이름, 날짜, 단계, 메모 검색',
            ),
          ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.onTap});

  final _HistoryEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final diagnosis = event.diagnosis;
    final selfRecord = event.selfRecord;
    final isDiagnosis = event.type == _HistoryEventType.diagnosis;
    final color = isDiagnosis
        ? const Color(0xFF008A73)
        : _severityColor(selfRecord?.severityLabel);
    final title = isDiagnosis ? 'SFGS 진단' : 'FaCE 자가기록';
    final subtitle = diagnosis != null
        ? '총점 ${_formatPercent(diagnosis.avgScore)} · 대칭 ${_formatPercent(diagnosis.avgSymmetry)}'
        : '${selfRecord?.severityLabel ?? ''} · 총점 ${selfRecord?.totalScore ?? 0}/24';

    return _ListRow(
      icon: isDiagnosis
          ? Icons.face_retouching_natural
          : Icons.assignment_turned_in_rounded,
      color: color,
      title: title,
      subtitle: subtitle,
      meta: _formatCompactDate(event.timestampMs),
      onTap: onTap,
      trailing:
          const Icon(Icons.chevron_right_rounded, color: Color(0xFF98A2B3)),
    );
  }
}

class _DiagnosisRow extends StatelessWidget {
  const _DiagnosisRow({required this.record, required this.onTap});

  final DiagnosisRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _ListRow(
      icon: Icons.face_retouching_natural,
      color: const Color(0xFF008A73),
      title: '${record.exercise.label} 세션',
      subtitle:
          '총점 ${_formatPercent(record.avgScore)} · 대칭 ${_formatPercent(record.avgSymmetry)} · 샘플 ${record.sampleCount}',
      meta: _formatCompactDate(record.createdAtMs),
      onTap: onTap,
      trailing:
          _ScorePill(value: record.avgScore, color: const Color(0xFF008A73)),
    );
  }
}

class _SelfRecordRow extends StatelessWidget {
  const _SelfRecordRow({required this.record, required this.onTap});

  final SelfAssessmentRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _severityColor(record.severityLabel);
    return _ListRow(
      icon: Icons.assignment_turned_in_rounded,
      color: color,
      title: '자가기록 · ${record.severityLabel}',
      subtitle: '총점 ${record.totalScore}/24 · 문항 ${record.answers.length}',
      meta: _formatCompactDate(record.createdAtMs),
      onTap: onTap,
      trailing: _StatusBadge(text: record.severityLabel, color: color),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.meta,
    required this.onTap,
    required this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String meta;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE4E7EC)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF667085)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      meta,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF667085)),
                    ),
                    const SizedBox(height: 8),
                    trailing,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailSheet extends StatelessWidget {
  const _DetailSheet({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.dangerLabel,
    required this.onDelete,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final String dangerLabel;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.86,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            style: const TextStyle(color: Color(0xFF667085))),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: '닫기',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(child: child),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(dangerLabel),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB42318),
                    side: const BorderSide(color: Color(0xFFFDA29B)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.items});

  final List<_MetricItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 4 : 2;
        final spacing = 8.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: width,
              child: _MetricTile(item: item),
            );
          }).toList(growable: false),
        );
      },
    );
  }
}

class _MetricItem {
  const _MetricItem(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.item});

  final _MetricItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 78,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: item.color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
          ),
          const SizedBox(height: 6),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              item.value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: item.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      padding: padding,
      child: child,
    );
  }
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: const Color(0xFF667085)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  const _ScorePill({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _StatusBadge(text: _formatPercent(value), color: color);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 38, color: const Color(0xFF98A2B3)),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _StageScoreRow extends StatelessWidget {
  const _StageScoreRow({required this.stage});

  final DiagnosisStageScore stage;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  stage.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '샘플 ${stage.sampleCount}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _LinearMetric(
            label: '총점 ${_formatPercent(stage.avgScore)}',
            value: stage.avgScore,
            color: const Color(0xFF008A73),
          ),
          const SizedBox(height: 8),
          _LinearMetric(
            label: '대칭 ${_formatPercent(stage.avgSymmetry)}',
            value: stage.avgSymmetry,
            color: const Color(0xFF0F6AD8),
          ),
        ],
      ),
    );
  }
}

class _LinearMetric extends StatelessWidget {
  const _LinearMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF344054))),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 8,
            color: color,
            backgroundColor: color.withValues(alpha: 0.12),
          ),
        ),
      ],
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({required this.title, required this.score});

  final String title;
  final int score;

  @override
  Widget build(BuildContext context) {
    final normalized = (score / 3.0).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              _StatusBadge(text: '$score점', color: const Color(0xFF0F6AD8)),
            ],
          ),
          const SizedBox(height: 8),
          _LinearMetric(
            label: '응답 강도',
            value: normalized,
            color: const Color(0xFF0F6AD8),
          ),
        ],
      ),
    );
  }
}

Future<bool> _confirmDelete(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB42318)),
            child: const Text('삭제'),
          ),
        ],
      );
    },
  );
  return result == true;
}

String _formatPercent(double value) {
  return '${(value.clamp(0.0, 1.0) * 100).toStringAsFixed(0)}%';
}

String _formatDateTime(int timestampMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  final year = date.year.toString();
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute';
}

String _formatCompactDate(int timestampMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  final now = DateTime.now();
  final sameDay =
      date.year == now.year && date.month == now.month && date.day == now.day;
  final yesterday = now.subtract(const Duration(days: 1));
  final isYesterday = date.year == yesterday.year &&
      date.month == yesterday.month &&
      date.day == yesterday.day;
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  if (sameDay) return '오늘\n$hour:$minute';
  if (isYesterday) return '어제\n$hour:$minute';
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$month/$day\n$hour:$minute';
}

Color _severityColor(String? severity) {
  switch (severity) {
    case '고위험':
      return const Color(0xFFB42318);
    case '중등도':
      return const Color(0xFFB54708);
    case '경도':
      return const Color(0xFF0F6AD8);
    case '낮음':
      return const Color(0xFF008A73);
    default:
      return const Color(0xFF667085);
  }
}
