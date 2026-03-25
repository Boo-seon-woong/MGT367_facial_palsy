const checklist = [
  {
    id: 'mouth_symmetry',
    title: '입꼬리 비대칭 체감',
    description: '거울에서 웃을 때 좌우 입꼬리 높이가 다르게 느껴지나요?',
  },
  {
    id: 'eye_close_difficulty',
    title: '눈 감기 어려움',
    description: '한쪽 눈을 완전히 감는 동작이 어렵거나 힘이 부족한가요?',
  },
  {
    id: 'speech_discomfort',
    title: '발음/말하기 불편감',
    description: '말할 때 입 주변 긴장이나 발음 불편감이 있나요?',
  },
  {
    id: 'cheek_control',
    title: '볼 근육 조절감',
    description: '볼에 공기를 넣거나 빼는 동작이 한쪽에서 약한가요?',
  },
  {
    id: 'jaw_stiffness',
    title: '턱/주변 긴장감',
    description: '운동 후 턱이나 주변 근육이 뻣뻣하게 느껴지나요?',
  },
  {
    id: 'daily_function',
    title: '일상 동작 영향',
    description: '식사/세안/표정 표현 등 일상 동작에서 불편함이 있나요?',
  },
];

function classifySeverity(totalScore) {
  if (totalScore <= 4) {
    return 'low';
  }
  if (totalScore <= 8) {
    return 'mild';
  }
  if (totalScore <= 12) {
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
  };
}

module.exports = {
  createChecklistCatalog,
};
