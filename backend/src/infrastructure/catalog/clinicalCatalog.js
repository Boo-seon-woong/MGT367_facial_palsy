// Sunnybrook Facial Grading System (SFGS) 기반 표준 평가 프로토콜.
// 안면마비 평가에서 임상적으로 검증된 5개 표준 표정 + 휴지기 측정.
// 출처: Ross BG, Fradet G, Nedzelski JM (1996), Banks CA et al (eFACE).

const SFGS_RESTING_ITEMS = [
  {
    id: 'resting_eye',
    region: 'eye',
    title: '휴지기 - 눈',
    description: '편안하게 눈을 뜬 상태에서 좌우 안검열(눈 크기) 비대칭을 평가합니다.',
    scoreRange: [0, 2], // 0=정상, 1=경미한 비대칭, 2=뚜렷한 비대칭/안검수술흔
  },
  {
    id: 'resting_cheek',
    region: 'cheek',
    title: '휴지기 - 볼/비순구',
    description: '편안한 상태에서 비순구(코입주름)의 좌우 깊이 차이를 평가합니다.',
    scoreRange: [0, 2],
  },
  {
    id: 'resting_mouth',
    region: 'mouth',
    title: '휴지기 - 입',
    description: '편안한 상태에서 좌우 입꼬리 높이의 차이를 평가합니다.',
    scoreRange: [0, 2],
  },
];

const SFGS_VOLUNTARY_EXPRESSIONS = [
  {
    id: 'forehead_wrinkle',
    region: 'forehead',
    title: '이마 주름잡기',
    description: '눈썹을 위로 최대한 올려 이마에 주름을 만들어 주세요.',
    instruction: '이마 주름을 5초간 유지합니다. (말초성/중추성 감별의 핵심 단계)',
    duration: 5,
    activeKeys: ['left_brow', 'right_brow'],
    targetSide: 'both',
    clinicalSignal: 'forehead', // 중추성(뇌졸중)에서는 보존되는 경향
  },
  {
    id: 'gentle_eye_closure',
    region: 'eye',
    title: '가벼운 눈감기',
    description: '양쪽 눈을 부드럽게 천천히 감아주세요.',
    instruction: '강하게 감지 말고 자연스럽게 감습니다.',
    duration: 5,
    activeKeys: ['left_eye', 'right_eye'],
    targetSide: 'both',
    clinicalSignal: 'eye_closure',
  },
  {
    id: 'open_mouth_smile',
    region: 'mouth',
    title: '입벌리고 미소',
    description: '입을 살짝 벌리고 양쪽 입꼬리를 위로 당겨 미소 지어주세요.',
    instruction: '치아가 보이도록 환하게 미소 짓습니다.',
    duration: 5,
    activeKeys: ['left_mouth', 'right_mouth'],
    targetSide: 'both',
    clinicalSignal: 'smile',
  },
  {
    id: 'snarl',
    region: 'nose_mouth',
    title: '코주름/윗니 보이기',
    description: '코를 찡그리며 윗니를 보이도록 윗입술을 들어올려주세요.',
    instruction: '비순구 깊이 변화를 관찰합니다.',
    duration: 5,
    activeKeys: ['left_mouth', 'right_mouth'],
    targetSide: 'both',
    clinicalSignal: 'snarl',
  },
  {
    id: 'lip_pucker',
    region: 'mouth',
    title: '입술 오므리기',
    description: '입술을 오므려 앞으로 내밀어주세요.',
    instruction: '뽀뽀 모양으로 입술을 모읍니다.',
    duration: 5,
    activeKeys: ['left_mouth', 'right_mouth'],
    targetSide: 'both',
    clinicalSignal: 'pucker',
  },
];

const SFGS_PROTOCOL = [
  {
    id: 'prepare',
    region: 'face',
    title: '준비',
    description: '정면을 바라보고 얼굴을 가이드 박스 중앙에 맞춰주세요.',
    instruction: '편안한 상태로 카메라 정면을 바라봅니다.',
    duration: 5,
    activeKeys: [],
    measure: false,
  },
  {
    id: 'resting_baseline',
    region: 'face',
    title: '휴지기(기준선)',
    description: '표정 없이 편안한 상태를 5초간 유지합니다.',
    instruction: '근육에 힘을 빼고 자연스러운 표정을 유지합니다.',
    duration: 5,
    activeKeys: [],
    measure: true,
    role: 'resting',
  },
  ...SFGS_VOLUNTARY_EXPRESSIONS.map((expr) => ({
    ...expr,
    description: expr.description,
    measure: true,
    role: 'voluntary',
  })),
];

// House-Brackmann 등급 정의(I~VI). 환자/설명용 한국어 라벨 포함.
const HOUSE_BRACKMANN_GRADES = [
  { grade: 1, label: 'Grade I (정상)', description: '정상 안면 기능. 좌우 대칭, 모든 운동이 자연스럽고 동기운동 없음.' },
  {
    grade: 2,
    label: 'Grade II (경도)',
    description: '주의 깊게 봐야 알 수 있는 경미한 약화. 휴지기 정상 대칭. 모든 표정 가능. 약간의 동기운동 가능.',
  },
  {
    grade: 3,
    label: 'Grade III (중등도)',
    description: '명백하지만 흉한 정도는 아닌 약화. 노력하면 눈을 완전히 감을 수 있음. 동기운동/연합운동이 관찰됨.',
  },
  {
    grade: 4,
    label: 'Grade IV (중증)',
    description: '명백하고 비대칭적인 약화. 눈을 완전히 감지 못함. 이마 운동 거의 없음.',
  },
  {
    grade: 5,
    label: 'Grade V (고도)',
    description: '거의 인지하기 어려운 미세한 운동만 관찰됨. 휴지기 비대칭이 뚜렷함.',
  },
  {
    grade: 6,
    label: 'Grade VI (완전마비)',
    description: '운동이 전혀 관찰되지 않는 완전 마비.',
  },
];

// 합성 점수(0-100) → HB 등급 매핑.
// 일반화된 컨버전: composite ≥ 95 → I, 75-94 → II, 50-74 → III, 30-49 → IV, 10-29 → V, <10 → VI
function compositeToHouseBrackmann(composite) {
  const c = Number(composite);
  if (!Number.isFinite(c)) {
    return 6;
  }
  if (c >= 95) return 1;
  if (c >= 75) return 2;
  if (c >= 50) return 3;
  if (c >= 30) return 4;
  if (c >= 10) return 5;
  return 6;
}

// 레드플래그 코드 사전 + 인간 가독 설명.
const RED_FLAG_CATALOG = {
  forehead_sparing: {
    severity: 'critical',
    label: '이마 보존 (중추성/뇌졸중 의심)',
    explanation:
      '하부 안면은 마비되었으나 이마(전두근)는 정상적으로 움직이는 패턴은 상위운동신경원(중추성) 병변, 즉 뇌졸중 가능성을 시사합니다. 응급실 즉시 방문이 필요합니다.',
    action: 'er_now',
  },
  bilateral: {
    severity: 'high',
    label: '양측성 안면마비',
    explanation:
      '양쪽 얼굴이 동시에 마비되는 경우는 길랭-바레 증후군, 라임병, 사르코이드증 등 전신 원인 가능성이 있어 정밀검사가 필요합니다.',
    action: 'urgent_specialist',
  },
  vesicular_rash: {
    severity: 'high',
    label: '귀/얼굴 수포(라엠지헌트 증후군 의심)',
    explanation:
      '귀나 얼굴에 수포가 동반된 안면마비는 람세이 헌트 증후군(대상포진 바이러스) 가능성이 있어 항바이러스제 조기 투여가 필요합니다.',
    action: 'urgent_specialist',
  },
  hearing_loss: {
    severity: 'high',
    label: '청력 저하 동반',
    explanation:
      '청신경(8번 뇌신경) 침범 가능성. 청신경초종, 람세이 헌트, 측두골 병변 등 정밀검사 필요.',
    action: 'urgent_specialist',
  },
  vertigo: {
    severity: 'high',
    label: '어지럼증 동반',
    explanation:
      '뇌간/소뇌 병변 가능성을 배제해야 합니다.',
    action: 'er_now',
  },
  severe_headache: {
    severity: 'high',
    label: '심한 두통 동반',
    explanation: '뇌출혈/뇌막염 등 응급질환 배제가 필요합니다.',
    action: 'er_now',
  },
  arm_weakness: {
    severity: 'critical',
    label: 'FAST 양성 - 팔의 위약감',
    explanation: '뇌졸중 신호(FAST: Face/Arm/Speech/Time)에 해당합니다. 즉시 119/응급실.',
    action: 'er_now',
  },
  speech_difficulty: {
    severity: 'critical',
    label: 'FAST 양성 - 발음 장애',
    explanation: '뇌졸중 신호(FAST)에 해당합니다. 즉시 119/응급실.',
    action: 'er_now',
  },
  vision_change: {
    severity: 'high',
    label: '시야/시력 변화 동반',
    explanation: '뇌간/시신경 병변 가능성 배제 필요.',
    action: 'er_now',
  },
  progressive_worsening: {
    severity: 'high',
    label: '진행성 악화',
    explanation:
      '벨마비는 보통 72시간 내 정점에 달합니다. 그 이후로 계속 진행되면 종양 등 다른 원인 가능성이 있어 정밀검사가 필요합니다.',
    action: 'urgent_specialist',
  },
  recurrent: {
    severity: 'medium',
    label: '재발성 안면마비',
    explanation: '재발성 마비는 정밀검사로 원인 규명이 권고됩니다.',
    action: 'specialist_referral',
  },
  no_improvement_3mo: {
    severity: 'medium',
    label: '3개월 이상 미회복',
    explanation:
      '벨마비는 일반적으로 3-6개월 내 호전됩니다. 3개월 이상 회복이 없으면 안면신경 전문의 진료가 권고됩니다.',
    action: 'specialist_referral',
  },
  within_72h_window: {
    severity: 'time_sensitive',
    label: '72시간 골든타임 내',
    explanation:
      '안면마비 발병 72시간 이내 경구 스테로이드 투여가 회복률을 향상시킨다는 근거가 있습니다(AAO-HNS 가이드라인). 의료기관에 신속히 방문하세요.',
    action: 'urgent_72h',
  },
};

const RECOMMENDATION_PRIORITY = {
  er_now: 4,
  urgent_72h: 3,
  urgent_specialist: 2,
  specialist_referral: 1,
  routine_specialist: 1,
  monitor: 0,
};

const RECOMMENDATION_LABEL = {
  er_now: '즉시 응급실(119) 방문 권고',
  urgent_72h: '72시간 골든타임 - 신속히 의료기관 방문 권고',
  urgent_specialist: '신속히 안면신경/이비인후과/신경과 진료 권고',
  specialist_referral: '안면신경 전문의 외래 진료 권고',
  routine_specialist: '외래 진료 및 경과 관찰 권고',
  monitor: '경과 관찰 - 증상 변화 시 즉시 의료기관 방문',
};

function escalateRecommendation(currentRec, candidateRec) {
  const cur = RECOMMENDATION_PRIORITY[currentRec] ?? 0;
  const cand = RECOMMENDATION_PRIORITY[candidateRec] ?? 0;
  return cand > cur ? candidateRec : currentRec;
}

function createClinicalCatalog() {
  return {
    listProtocol() {
      return SFGS_PROTOCOL;
    },
    listVoluntaryExpressions() {
      return SFGS_VOLUNTARY_EXPRESSIONS;
    },
    listRestingItems() {
      return SFGS_RESTING_ITEMS;
    },
    listHouseBrackmannGrades() {
      return HOUSE_BRACKMANN_GRADES;
    },
    getRedFlag(code) {
      return RED_FLAG_CATALOG[code] || null;
    },
    listRedFlags() {
      return Object.entries(RED_FLAG_CATALOG).map(([code, value]) => ({
        code,
        ...value,
      }));
    },
    compositeToHouseBrackmann,
    escalateRecommendation,
    recommendationLabel(code) {
      return RECOMMENDATION_LABEL[code] || code;
    },
  };
}

module.exports = {
  createClinicalCatalog,
  SFGS_PROTOCOL,
  SFGS_VOLUNTARY_EXPRESSIONS,
  SFGS_RESTING_ITEMS,
  HOUSE_BRACKMANN_GRADES,
  RED_FLAG_CATALOG,
  RECOMMENDATION_LABEL,
  compositeToHouseBrackmann,
  escalateRecommendation,
};
