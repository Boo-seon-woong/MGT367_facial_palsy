// 안면마비 임상 평가에 검증된 Sunnybrook 5표정 + 휴지기 기준선.
// 모바일 진단 흐름과 동일한 id 사용. (clinicalCatalog와 일치)
const exerciseCatalog = [
  {
    id: 'resting_baseline',
    display_name: '휴지기(기준선)',
    description: '편안한 무표정 상태에서 좌우 안면 비대칭을 평가하기 위한 기준선 측정.',
    role: 'resting',
  },
  {
    id: 'forehead_wrinkle',
    display_name: '이마 주름잡기',
    description: '눈썹을 위로 들어 이마에 주름을 만들기 — 이마(전두근) 운동. 중추성/말초성 감별의 핵심.',
    role: 'voluntary',
  },
  {
    id: 'gentle_eye_closure',
    display_name: '가벼운 눈감기',
    description: '양쪽 눈을 부드럽게 천천히 감기. 안륜근(눈둘레근) 평가.',
    role: 'voluntary',
  },
  {
    id: 'open_mouth_smile',
    display_name: '입벌리고 미소',
    description: '치아가 보이도록 입꼬리를 위로 당겨 미소짓기. 광대근/구각거상근 평가.',
    role: 'voluntary',
  },
  {
    id: 'snarl',
    display_name: '코주름/윗니 보이기',
    description: '코를 찡그리며 윗입술을 들어 윗니를 보이기. 비순구 깊이 평가.',
    role: 'voluntary',
  },
  {
    id: 'lip_pucker',
    display_name: '입술 오므리기',
    description: '입술을 오므려 앞으로 내밀기. 구륜근(입둘레근) 평가.',
    role: 'voluntary',
  },
];

function createExerciseCatalog() {
  return {
    list() {
      return exerciseCatalog;
    },
  };
}

module.exports = { createExerciseCatalog };
