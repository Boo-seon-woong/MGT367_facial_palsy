import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../state/app_controller.dart';

class MainMenuPage extends StatelessWidget {
  const MainMenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Facial Palsy Recovery Studio'),
        actions: <Widget>[
          if (state.authEnabled)
            IconButton(
              tooltip: '로그아웃',
              onPressed: () => state.signOut(),
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFF0FCF8), Color(0xFFF7F5FF)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: <Widget>[
              Text(
                '안녕하세요, ${state.user?.displayName?.isNotEmpty == true ? state.user!.displayName! : state.user?.email ?? '사용자'}님',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text('Sunnybrook 표준 표정 6단계로 안면 기능을 평가하고 응급 트리아지를 제공합니다.'),
              const SizedBox(height: 14),
              _SummaryPanel(
                diagnosisCount: state.diagnosisRecords.length,
                selfRecordCount: state.selfRecords.length,
              ),
              const SizedBox(height: 14),
              _MenuCard(
                title: '초기 트리아지',
                subtitle: '발병 시점 + 응급 레드플래그 자가 평가 (FAST/72시간 골든타임)',
                icon: Icons.medical_information_outlined,
                accent: const Color(0xFFB54708),
                onTap: () {
                  Navigator.pushNamed(context, '/triage');
                },
              ),
              _MenuCard(
                title: 'SFGS 얼굴 진단',
                subtitle: '휴지기 + 5표정(이마/눈감기/미소/코주름/입술오므림) 자동 측정',
                icon: Icons.face_retouching_natural,
                accent: const Color(0xFF008A73),
                onTap: () {
                  Navigator.pushNamed(context, '/diagnosis');
                },
              ),
              _MenuCard(
                title: 'AI 선별검사',
                subtitle: '정면 사진 1장으로 안면마비 의심 여부 빠른 보조 선별(EfficientNet-B0)',
                icon: Icons.auto_awesome_rounded,
                accent: const Color(0xFF3538CD),
                onTap: () {
                  Navigator.pushNamed(context, '/screening');
                },
              ),
              if (state.latestClinicalSummary != null)
                _MenuCard(
                  title: '최근 임상 결과',
                  subtitle:
                      'Sunnybrook ${state.latestClinicalSummary!.compositeScore.toStringAsFixed(1)} / HB ${state.latestClinicalSummary!.hbGrade}',
                  icon: Icons.assignment_outlined,
                  accent: const Color(0xFF7A5AF8),
                  onTap: () {
                    Navigator.pushNamed(context, '/clinical-result');
                  },
                ),
              _MenuCard(
                title: 'FaCE Scale 자가기록',
                subtitle: '환자 자가보고로 일상 영향(눈/구강/사회) 추적',
                icon: Icons.checklist_rounded,
                accent: const Color(0xFF0F6AD8),
                onTap: () {
                  Navigator.pushNamed(context, '/self-record');
                },
              ),
              _MenuCard(
                title: '기록 조회',
                subtitle: '진단/자가기록 통합 이력과 개선 추이 확인',
                icon: Icons.insights_rounded,
                accent: const Color(0xFFE26D5A),
                onTap: () {
                  state.syncOverview();
                  Navigator.pushNamed(context, '/history');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: <Color>[accent.withValues(alpha: 0.15), Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 26,
                  backgroundColor: accent.withValues(alpha: 0.18),
                  child: Icon(icon, color: accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: const TextStyle(color: Color(0xFF475467))),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({required this.diagnosisCount, required this.selfRecordCount});

  final int diagnosisCount;
  final int selfRecordCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _StatChip(
                title: '진단 세션',
                value: '$diagnosisCount',
                color: const Color(0xFF008A73),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatChip(
                title: '자가기록',
                value: '$selfRecordCount',
                color: const Color(0xFF0F6AD8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.title, required this.value, required this.color});

  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: const TextStyle(fontSize: 12, color: Color(0xFF475467))),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
