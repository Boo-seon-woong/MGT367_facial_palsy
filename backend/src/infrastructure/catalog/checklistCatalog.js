// FaCE Scale (Facial Clinimetric Evaluation Scale, Kahn et al 2001)을 참고한
// 환자 자가보고 도메인. 항목별 0~3점, 점수가 낮을수록 양호.
// 출처: Kahn JB et al. The Facial Clinimetric Evaluation (FaCE) scale: a patient-graded
//       instrument for facial paralysis. (PubMed 11385368)
//
// 본 척도는 임상에서 환자의 안면마비 영향을 6개 도메인(안면 안락감/눈/구강 기능/
// 사회적 상호작용/얼굴 동작/구강 영향)에서 측정합니다.

const checklist = [
  {
    id: 'facial_movement',
    domain: 'facial_movement',
    title: '얼굴 움직임 자각',
    description: '거울에서 표정을 지을 때 좌우 얼굴 움직임이 다르게 느껴지는 정도는 어느 정도인가요?',
  },
  {
    id: 'facial_comfort',
    domain: 'facial_comfort',
    title: '얼굴 불편/뻣뻣함',
    description: '얼굴 한쪽이 뻣뻣하거나 무거운 느낌, 또는 통증이 있나요?',
  },
  {
    id: 'eye_function',
    domain: 'eye',
    title: '눈 기능',
    description:
      '눈을 완전히 감기 어렵거나, 눈물이 마르거나 흘러나오는 등 눈 관련 불편이 있나요?',
  },
  {
    id: 'oral_function',
    domain: 'oral',
    title: '구강 기능',
    description: '식사 중 음식이 한쪽으로 새거나, 액체를 흘리거나, 양치 시 어려움이 있나요?',
  },
  {
    id: 'speech_function',
    domain: 'oral',
    title: '발음/말하기',
    description: '발음이 어눌해지거나, "ㅂ/ㅍ/ㅁ" 등 입술 발음이 잘 안 되나요?',
  },
  {
    id: 'social_function',
    domain: 'social',
    title: '사회적 상호작용',
    description: '얼굴 비대칭으로 사람들 앞에서 위축되거나 표정 표현을 피하게 되나요?',
  },
  {
    id: 'tearing',
    domain: 'eye',
    title: '눈물 흘림(epiphora)',
    description: '식사나 감정 변화 시 눈에서 눈물이 비정상적으로 흘러나오나요?',
  },
  {
    id: 'synkinesis',
    domain: 'synkinesis',
    title: '연합운동(동기운동)',
    description:
      '미소를 지을 때 눈이 같이 감기거나, 눈을 감을 때 입꼬리가 같이 당겨지는 등의 비자발적 연합 움직임이 있나요?',
  },
];

const SEVERITY_THRESHOLDS = {
  // 8문항 × 0..3 = 0..24
  // FaCE Scale 변환에 준하여 보수적으로 분류
  low: 4,
  mild: 9,
  moderate: 16,
};

function classifySeverity(totalScore) {
  if (totalScore <= SEVERITY_THRESHOLDS.low) {
    return 'low';
  }
  if (totalScore <= SEVERITY_THRESHOLDS.mild) {
    return 'mild';
  }
  if (totalScore <= SEVERITY_THRESHOLDS.moderate) {
    return 'moderate';
  }
  return 'high';
}

function createChecklistCatalog() {
  return {
    list() {
      return checklist;
    },
    classifySeverity,
    maxScore: checklist.length * 3,
  };
}

module.exports = {
  createChecklistCatalog,
};
