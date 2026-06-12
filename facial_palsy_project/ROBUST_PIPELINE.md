# Domain-Robust Facial-Palsy Screening Pipeline

Fully automated retrain + deploy that fixes the false-positive bug in the AI
screening model (normal faces were being flagged as facial-palsy suspects).

## Why the old model failed

The classifier was trained on two visually different domains:

| Class   | Source | What the images actually are |
|---------|--------|------------------------------|
| Patient | YFP    | wide clinical photos — full face **with room background** |
| Normal  | FFHQ   | tight, aligned **studio portraits** (face fills the frame) |

A CNN separates those domains trivially from background/framing alone — never
looking at the face. Evidence: validation AUC hit **1.0 at epoch 1**, and the
notebook's own background-masking experiment showed mild-patient accuracy
collapsing 90% → 15% once the background was removed. At serving time a normal
phone selfie (full frame + background) looks like the *clinical* domain, so it
is classified **Patient** → false positives.

## The fix — decorrelate background/framing from the label

1. **Detect + crop the face** in every image (OpenCV Haar, no network) so both
   classes become aligned face crops. → `scripts/prepare_faces.py`
2. **Harvest real background patches** from the YFP clinical photos.
3. **Composite each face into a randomised 224×224 scene** at train time —
   random scale (tight zoom … small-with-background), aspect squash, rotation,
   position and background drawn from a **shared pool used for both classes**.
   → `scripts/robust_common.py` (`render_scene`)

Now background, framing and scale carry no label information; the face is the
only signal, so the model is forced to learn facial cues. Model recipe is
unchanged from `model.skill.md` (EfficientNet-B0, 224, Adam 1e-4, class weights,
ReduceLROnPlateau, no horizontal flip) plus light regularisation
(weight decay + label smoothing) and best-val-loss checkpointing, because there
are only ~16 patient identities and the backbone otherwise memorises them.

## Run it (one command)

```bash
cd facial_palsy_project
.venv/bin/python automate.py --epochs 10
```

Steps: ensure FFHQ → prepare faces → build manifest → train → evaluate →
export single-file ONNX + TorchScript Lite → deploy → backend serving smoke test.

| Output | Destination |
|--------|-------------|
| `outputs/best_model_binary.pth` | trained weights |
| `outputs/screening_efficientnet_b0.onnx` | → `backend/ml/models/` and `backend/dist/ml/models/` (single file, embedded weights) |
| `outputs/screening_efficientnet_b0.ptl` | → `mobile/android/app/src/main/assets/` |
| `outputs/classification_report.txt`, `confusion_matrix.png`, `training_curve.png` | metrics |

## Verification

`evaluate_robust.py` reports three views of the held-out test patients:
`Scene` (in-distribution), `Face-only` (background fully removed — confirms the
model uses the face), and `Raw-squash` (mirrors the exact backend/mobile
preprocessing → real-world Normal false-positive rate and Patient sensitivity).

`backend/scripts/screening_smoke_test.js` runs the deployed ONNX through the
**real serving adapter** on held-out images and asserts Normal specificity, i.e.
that normal faces are no longer over-flagged.

## Data limitation (honest note)

Only ~24 facial-palsy patient identities exist in `archive/` (16 train / 4 val /
4 test). Normal specificity is reliable (2,000 distinct FFHQ identities), but
patient *sensitivity* — especially for **mild** cases — is limited and optimistic
on these known patients. Improving it requires collecting more palsy patients;
no amount of modelling fixes a 16-identity training set.
