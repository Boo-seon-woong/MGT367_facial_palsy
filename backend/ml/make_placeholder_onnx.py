#!/usr/bin/env python3
"""프로토타입용 임의(random) 가중치 placeholder ONNX 생성기.

torch 가 필요 없습니다(onnx + numpy 만 사용). 실제 학습 모델
(convert_to_onnx.py 산출물)과 **동일한 I/O 계약**을 갖는 최소 신경망을 만들어,
가중치를 구하기 전에도 백엔드 추론 파이프라인을 끝까지 작동시키기 위한 용도입니다.

    input  'input'  [batch, 3, 224, 224] float32 (ImageNet 정규화 입력)
    output 'logits' [batch, 2]            float32  -> softmax -> [P(Normal), P(Patient)]

구조: GlobalAveragePool -> Flatten -> Gemm(random W[3,2], b[2]).
정확도는 무의미합니다. 실제 가중치가 준비되면 convert_to_onnx.py 로 교체하세요.

사용:
    python make_placeholder_onnx.py            # 기본 경로(models/screening_efficientnet_b0.onnx)
    python make_placeholder_onnx.py --seed 7
"""

import argparse
import os

import numpy as np
import onnx
from onnx import TensorProto, helper, numpy_helper


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate a random-weight placeholder ONNX")
    parser.add_argument(
        "--output",
        default=os.path.join(os.path.dirname(__file__), "models", "screening_efficientnet_b0.onnx"),
    )
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    rng = np.random.default_rng(args.seed)

    pooled = helper.make_node("GlobalAveragePool", ["input"], ["pooled"])
    flatten = helper.make_node("Flatten", ["pooled"], ["feat"], axis=1)
    weight = numpy_helper.from_array(rng.standard_normal((3, 2)).astype(np.float32), name="W")
    bias = numpy_helper.from_array(rng.standard_normal((2,)).astype(np.float32), name="B")
    gemm = helper.make_node("Gemm", ["feat", "W", "B"], ["logits"], alpha=1.0, beta=1.0)

    graph = helper.make_graph(
        [pooled, flatten, gemm],
        "placeholder_screening",
        [helper.make_tensor_value_info("input", TensorProto.FLOAT, ["batch", 3, 224, 224])],
        [helper.make_tensor_value_info("logits", TensorProto.FLOAT, ["batch", 2])],
        initializer=[weight, bias],
    )

    model = helper.make_model(graph, opset_imports=[helper.make_opsetid("", 17)])
    # onnxruntime 1.18 과의 호환을 위해 IR 버전을 보수적으로 고정.
    model.ir_version = 9
    onnx.checker.check_model(model)

    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    onnx.save(model, args.output)
    print(f"[ok] placeholder ONNX 저장: {args.output} (seed={args.seed})")
    print("입력 input [batch,3,224,224] / 출력 logits [batch,2]  (임의 가중치 — 정확도 무의미)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
