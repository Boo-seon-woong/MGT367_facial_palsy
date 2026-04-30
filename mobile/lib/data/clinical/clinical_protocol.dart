// Sunnybrook Facial Grading System(SFGS) 표준 프로토콜의 모바일 측정 단계.
// 백엔드 clinicalCatalog.SFGS_PROTOCOL 과 id가 1:1 일치해야 합니다.

class ClinicalStage {
  const ClinicalStage({
    required this.id,
    required this.title,
    required this.instruction,
    required this.duration,
    required this.activeKeys,
    required this.role,
    this.clinicalSignal = '',
  });

  final String id;
  final String title;
  final String instruction;
  final Duration duration;
  final Set<String> activeKeys;
  final String role; // 'prepare' | 'resting' | 'voluntary'
  final String clinicalSignal; // 'forehead' | 'eye_closure' | 'smile' | 'snarl' | 'pucker'

  bool get isMeasured => role == 'resting' || role == 'voluntary';
}

const List<ClinicalStage> sunnybrookProtocol = <ClinicalStage>[
  ClinicalStage(
    id: 'prepare',
    title: '준비',
    instruction: '정면을 바라보고 얼굴을 화면 중앙에 맞춰주세요. 안경/마스크는 벗어주세요.',
    duration: Duration(seconds: 5),
    activeKeys: <String>{},
    role: 'prepare',
  ),
  ClinicalStage(
    id: 'resting_baseline',
    title: '휴지기(기준선)',
    instruction:
        '근육에 힘을 빼고 5초간 무표정을 유지하세요. 좌우 얼굴의 휴지기 비대칭을 측정합니다.',
    duration: Duration(seconds: 5),
    activeKeys: <String>{},
    role: 'resting',
  ),
  ClinicalStage(
    id: 'forehead_wrinkle',
    title: '이마 주름잡기',
    instruction:
        '눈썹을 위로 최대한 들어 올려 이마에 주름을 만들어 주세요. (중추성/말초성 감별 핵심)',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_brow', 'right_brow'},
    role: 'voluntary',
    clinicalSignal: 'forehead',
  ),
  ClinicalStage(
    id: 'gentle_eye_closure',
    title: '가벼운 눈감기',
    instruction: '양쪽 눈을 부드럽게 천천히 감아주세요. 강하게 감지 마세요.',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_eye', 'right_eye'},
    role: 'voluntary',
    clinicalSignal: 'eye_closure',
  ),
  ClinicalStage(
    id: 'open_mouth_smile',
    title: '입벌리고 미소',
    instruction: '치아가 보이도록 양쪽 입꼬리를 위로 당겨 환하게 미소 지어주세요.',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_mouth', 'right_mouth'},
    role: 'voluntary',
    clinicalSignal: 'smile',
  ),
  ClinicalStage(
    id: 'snarl',
    title: '코주름/윗니 보이기',
    instruction: '코를 찡그리며 윗입술을 들어 윗니를 보여주세요.',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_mouth', 'right_mouth'},
    role: 'voluntary',
    clinicalSignal: 'snarl',
  ),
  ClinicalStage(
    id: 'lip_pucker',
    title: '입술 오므리기',
    instruction: '입술을 오므려 앞으로 내밀어 주세요(뽀뽀 모양).',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_mouth', 'right_mouth'},
    role: 'voluntary',
    clinicalSignal: 'pucker',
  ),
];

int totalProtocolMs() {
  var total = 0;
  for (final stage in sunnybrookProtocol) {
    total += stage.duration.inMilliseconds;
  }
  return total;
}
