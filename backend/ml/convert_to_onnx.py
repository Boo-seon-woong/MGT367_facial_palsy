#!/usr/bin/env python3
"""FFHQ_YFP.ipynb 의 이진 분류 모델(best_model_binary.pth)을 ONNX 로 변환.

노트북의 create_model() 과 동일하게 EfficientNet-B0 의 classifier 마지막 layer 를
2-class 로 교체한 뒤, 학습된 state_dict 를 로드해 ONNX 로 export 합니다.

산출된 .onnx 는 백엔드 추론 어댑터
(backend/src/infrastructure/ml/onnxScreeningModel.js)가 로드합니다.

사용 예:
    python convert_to_onnx.py \
        --weights best_model_binary.pth \
        --output models/screening_efficientnet_b0.onnx

전처리는 노트북 eval_transform 과 동일해야 합니다(백엔드에서 처리):
    Resize((224, 224))  # 종횡비 무시 squash
    ToTensor()          # [0, 1]
    Normalize(mean=[0.485,0.456,0.406], std=[0.229,0.224,0.225])  # ImageNet
"""

import argparse
import os
import sys


def build_model(num_classes: int):
    import torch.nn as nn
    from torchvision import models

    # 변환에는 ImageNet 사전학습 가중치가 필요 없으므로 weights=None.
    model = models.efficientnet_b0(weights=None)
    num_features = model.classifier[1].in_features
    model.classifier[1] = nn.Linear(num_features, num_classes)
    return model


def load_state_dict(weights_path: str):
    import torch

    checkpoint = torch.load(weights_path, map_location="cpu")
    # torch.save(model.state_dict(), ...) 형태가 기본이지만,
    # 체크포인트 dict 로 저장된 경우도 관대하게 처리.
    if isinstance(checkpoint, dict) and "state_dict" in checkpoint:
        return checkpoint["state_dict"]
    return checkpoint


def main() -> int:
    parser = argparse.ArgumentParser(description="Convert binary palsy screening .pth to ONNX")
    parser.add_argument("--weights", required=True, help="학습된 best_model_binary.pth 경로")
    parser.add_argument(
        "--output",
        default=os.path.join(os.path.dirname(__file__), "models", "screening_efficientnet_b0.onnx"),
        help="출력 .onnx 경로",
    )
    parser.add_argument("--num-classes", type=int, default=2)
    parser.add_argument("--opset", type=int, default=17)
    args = parser.parse_args()

    try:
        import torch
    except ImportError:
        print("[error] torch/torchvision 가 필요합니다: pip install -r requirements.txt", file=sys.stderr)
        return 1

    if not os.path.exists(args.weights):
        print(f"[error] 가중치 파일을 찾을 수 없습니다: {args.weights}", file=sys.stderr)
        return 1

    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)

    model = build_model(args.num_classes)
    state_dict = load_state_dict(args.weights)
    missing, unexpected = model.load_state_dict(state_dict, strict=False)
    if missing:
        print(f"[warn] missing keys: {missing}")
    if unexpected:
        print(f"[warn] unexpected keys: {unexpected}")
    model.eval()

    dummy = torch.randn(1, 3, 224, 224)
    torch.onnx.export(
        model,
        dummy,
        args.output,
        input_names=["input"],
        output_names=["logits"],
        opset_version=args.opset,
        dynamic_axes={"input": {0: "batch"}, "logits": {0: "batch"}},
    )
    print(f"[ok] ONNX 저장: {args.output}")

    # 선택적 검증.
    try:
        import onnx

        onnx_model = onnx.load(args.output)
        onnx.checker.check_model(onnx_model)
        print("[ok] onnx.checker 통과")
    except ImportError:
        print("[info] onnx 미설치 — 모델 검증 생략 (pip install onnx)")

    print("입력: input [1,3,224,224] float32 (ImageNet 정규화)")
    print("출력: logits [1,2]  ->  softmax  ->  [P(Normal), P(Patient)]")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
