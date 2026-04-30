import '../../core/models/app_models.dart';

// FaCE Scale (Facial Clinimetric Evaluation Scale, Kahn et al., 2001) 참조 자가보고 도메인.
// 각 문항 0~3점 (없음/가끔/자주/거의항상). 점수가 낮을수록 양호.
const List<ChecklistOption> _defaultOptions = <ChecklistOption>[
  ChecklistOption(label: '전혀 없음', score: 0),
  ChecklistOption(label: '가끔 느낌', score: 1),
  ChecklistOption(label: '자주 느낌', score: 2),
  ChecklistOption(label: '거의 항상', score: 3),
];

const List<ChecklistQuestion> rehabChecklistQuestions = <ChecklistQuestion>[
  ChecklistQuestion(
    id: 'facial_movement',
    title: '얼굴 움직임 자각',
    description: '거울에서 표정을 지을 때 좌우 얼굴 움직임이 다르게 느껴지나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'facial_comfort',
    title: '얼굴 불편/뻣뻣함',
    description: '얼굴 한쪽이 뻣뻣하거나 무거운 느낌, 또는 통증이 있나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'eye_function',
    title: '눈 기능',
    description:
        '눈을 완전히 감기 어렵거나, 눈이 마르거나, 눈물이 흘러나오는 등 눈 관련 불편이 있나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'oral_function',
    title: '구강 기능',
    description:
        '식사 중 음식이 한쪽으로 새거나, 액체를 흘리거나, 양치 시 어려움이 있나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'speech_function',
    title: '발음/말하기',
    description: '발음이 어눌해지거나, "ㅂ/ㅍ/ㅁ" 등 입술 발음이 잘 안 되나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'social_function',
    title: '사회적 상호작용',
    description: '얼굴 비대칭으로 사람들 앞에서 위축되거나 표정 표현을 피하게 되나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'tearing',
    title: '눈물 흘림(epiphora)',
    description: '식사나 감정 변화 시 눈에서 눈물이 비정상적으로 흘러나오나요?',
    options: _defaultOptions,
  ),
  ChecklistQuestion(
    id: 'synkinesis',
    title: '연합운동(동기운동)',
    description:
        '미소를 지을 때 눈이 같이 감기거나, 눈을 감을 때 입꼬리가 같이 당겨지는 비자발적 움직임이 있나요?',
    options: _defaultOptions,
  ),
];
