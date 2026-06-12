# Facial Palsy Binary Screening Training

Local training pipeline for the AI screening model used by `backend/ml`.

Outputs:

- `outputs/best_model_binary.pth`
- `outputs/manifest_binary.csv`
- `outputs/training_history.csv`
- `outputs/test_predictions.csv`
- `outputs/confusion_matrix.png`
- `outputs/training_curve.png`

Commands:

```bash
python -m venv .venv
source .venv/bin/activate
pip install torch torchvision
pip install -r requirements.txt

python scripts/prepare_yfp_224.py
python scripts/download_ffhq.py
python scripts/build_manifest.py
python scripts/train_binary.py
python scripts/evaluate_binary.py
```

The expected ONNX runtime contract is:

```text
input  [N,3,224,224] float32, ImageNet-normalized RGB
logits [N,2] where class 0 = Normal, class 1 = Patient
```
