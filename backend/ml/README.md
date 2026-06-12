# 안면마비 이진 선별 모델 (FFHQ_YFP.ipynb → 백엔드 ONNX)

`FFHQ_YFP.ipynb` 가 학습하는 EfficientNet-B0 이진 분류기
(`Normal` vs `Patient`/안면마비)를 백엔드 ONNX 추론으로 이식하기 위한 디렉토리입니다.

```
backend/ml/
  convert_to_onnx.py       학습된 best_model_binary.pth -> ONNX 변환
  make_placeholder_onnx.py 학습 전 프로토타입용 임의 가중치 ONNX 생성(torch 불필요)
  requirements.txt         변환에 필요한 파이썬 패키지 (torch/torchvision/onnx)
  models/                  .onnx 산출물 위치 (gitignore, 런타임이 로드)
```

추론 어댑터: `backend/src/infrastructure/ml/onnxScreeningModel.js`
서비스/라우트: `backend/src/modules/screening/*`, `POST /screening/analyze` 등

```
  make_placeholder_onnx.py  학습 전 프로토타입용 임의 가중치 ONNX 생성(torch 불필요)
```

## 0. 프로토타입: 임의 가중치로 즉시 작동 (학습 전)

가중치가 아직 없어도 **실제 추론 파이프라인**(sharp 디코드 → 전처리 →
onnxruntime 순전파 → softmax)을 끝까지 돌릴 수 있습니다. 정확도는 무의미하며
실제 모델과 I/O 계약(`input[N,3,224,224] → logits[N,2]`)이 동일합니다.

```bash
cd backend
# 1) 네이티브 런타임 설치 (이 머신은 ~/.npm 이 root 소유라 캐시를 /tmp 로 우회)
npm install --cache /tmp/npm-cache onnxruntime-node sharp
#   (권한 정상 머신은 그냥 `npm install`)

# 2) 임의 가중치 ONNX 생성 (onnx + numpy 만 필요)
python3 -m venv /tmp/onnxvenv && /tmp/onnxvenv/bin/pip install onnx numpy
/tmp/onnxvenv/bin/python ml/make_placeholder_onnx.py

# 3) 확인
curl http://localhost:3000/screening/status   # available:true
```

> 별도 설치 없이 더 빠르게 점검만 하려면 `.env` 에 `SCREENING_FALLBACK_STUB=on`
> (이미지 해시 기반 더미, `is_stub:true`)도 가능합니다.

실제 학습 가중치가 준비되면 아래 1–3 단계로 placeholder 를 교체하세요.

## 1. 모델 학습 + export (Colab/로컬)

`FFHQ_YFP.ipynb` 를 끝까지 실행하면 `best_model_binary.pth`
(EfficientNet-B0 state_dict)가 저장됩니다. 이 파일을 내려받습니다.

## 2. ONNX 로 변환

```bash
cd backend/ml
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

python convert_to_onnx.py \
    --weights /path/to/best_model_binary.pth \
    --output models/screening_efficientnet_b0.onnx
```

- 입력: `input` `[1,3,224,224]` float32, **ImageNet 정규화**
- 출력: `logits` `[1,2]` → softmax → `[P(Normal), P(Patient)]`
- 전처리는 노트북 `eval_transform` 과 동일: `Resize((224,224))`(종횡비 무시) →
  `ToTensor()` → `Normalize(ImageNet)`. 백엔드 어댑터가 동일하게 처리합니다.

## 3. 백엔드에서 활성화

런타임에는 두 개의 **optional** 네이티브 의존성이 필요합니다.

```bash
cd backend
npm install            # optionalDependencies(onnxruntime-node, sharp) 자동 설치 시도
# 환경에 따라 누락되면 수동 설치:
npm install onnxruntime-node sharp
```

기본 모델 경로는 `backend/ml/models/screening_efficientnet_b0.onnx` 입니다.
다른 경로를 쓰려면 `.env` 에 `SCREENING_MODEL_PATH` 를 지정하세요.

활성화 확인:

```bash
curl http://localhost:3000/screening/status
# { "available": true, ... }  이면 추론 활성화
```

## 동작 방식 / 폴백

- 모델 파일 또는 `onnxruntime-node`/`sharp` 가 없으면 `/screening/analyze` 는
  `available:false` 와 누락 항목(`missing`)을 반환합니다(앱은 "모델 미배포"로 표시).
- `SCREENING_FALLBACK_STUB=on` 이면 모델 없이도 UI 점검용 더미 결과
  (`is_stub:true`)를 반환합니다. **의학적 의미가 없으므로 운영에서는 끄세요.**
- 분류 임계값은 `SCREENING_THRESHOLD`(기본 0.5)로 조정합니다.

## ⚠️ 모델 한계 (노트북 cell 17–18 마스킹 실험)

이 모델은 **배경 단서에 크게 의존**하는 것으로 확인되었습니다(YFP 임상사진 vs
FFHQ 일반사진의 배경 차이를 학습). 얼굴만 남기고 배경을 가리면 경증 환자
정확도가 0.91→0.15 로 붕괴했습니다. 따라서 실제 앱 촬영 사진에서는 신뢰도가
낮을 수 있으며, **확정 진단이 아닌 보조 선별 정보**로만 사용해야 합니다.
재학습 시 배경 마스킹/증강 또는 얼굴 crop 표준화로 shortcut 을 줄이는 것을 권장합니다.
