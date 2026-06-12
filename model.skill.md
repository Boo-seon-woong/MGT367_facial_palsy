# SKILL.md — Local YFP Training Pipeline on RTX 4060 Laptop

## Goal

Build the final facial palsy binary classifier entirely on the local Windows machine.

Do not use Colab as the main training environment.

The target output is:

```text
best_model_binary.pth
manifest_binary.csv
training_history.csv
test_predictions.csv
```

The classification task is:

```text
Normal  -> FFHQ normal face images
Patient -> YFP facial palsy patient images
```

The final model is:

```text
EfficientNet-B0
Input: 224×224 RGB
Classes: 2
Optimizer: Adam, lr=1e-4
Epochs: 10
Batch size: 64 initially
Loss: CrossEntropyLoss with class weights
Horizontal flip: disabled
```

---

## Hardware Assumption

The local machine has:

```text
NVIDIA RTX 4060 Laptop GPU
Expected VRAM: usually 8GB
Windows environment
```

This is sufficient for EfficientNet-B0 fine-tuning at 224×224.

If CUDA out-of-memory occurs:

```text
batch size 64 -> 32 -> 16
```

---

## Project Structure

Create a project directory:

```text
facial_palsy_project/
├── data/
│   ├── raw_yfp/
│   │   ├── Eye/
│   │   ├── Eyebrow/
│   │   └── Mouth/
│   ├── yfp_224/
│   │   ├── Eye/
│   │   ├── Eyebrow/
│   │   └── Mouth/
│   └── ffhq_normal/
├── outputs/
│   ├── best_model_binary.pth
│   ├── manifest_binary.csv
│   ├── training_history.csv
│   ├── test_predictions.csv
│   ├── confusion_matrix.png
│   └── training_curve.png
├── scripts/
│   ├── prepare_yfp_224.py
│   ├── download_ffhq.py
│   ├── build_manifest.py
│   ├── train_binary.py
│   └── evaluate_binary.py
├── requirements.txt
└── README.md
```

The raw YFP data should be placed at:

```text
data/raw_yfp/Eye
data/raw_yfp/Eyebrow
data/raw_yfp/Mouth
```

---

## Environment Setup

Use a Python virtual environment.

```bash
python -m venv .venv
.venv\Scripts\activate
```

Install CUDA PyTorch for Windows.

Use a CUDA-enabled PyTorch build, not CPU-only PyTorch.

Install dependencies:

```text
torch
torchvision
torchaudio
pandas
numpy
pillow
scikit-learn
matplotlib
seaborn
tqdm
datasets
```

Create `requirements.txt` for non-PyTorch dependencies:

```text
pandas
numpy
pillow
scikit-learn
matplotlib
seaborn
tqdm
datasets
```

Verify GPU:

```bash
nvidia-smi
```

Then verify from Python:

```bash
python -c "import torch; print(torch.cuda.is_available()); print(torch.cuda.get_device_name(0))"
```

Training must warn loudly if CUDA is unavailable.

---

## Step 1 — Convert Raw YFP to 224×224 JPG

Raw BMP files are large and slow to decode repeatedly.

Create:

```text
scripts/prepare_yfp_224.py
```

Required behavior:

1. Read images from `data/raw_yfp/Eye`, `data/raw_yfp/Eyebrow`, `data/raw_yfp/Mouth`.
2. Recursively find `.bmp`, `.BMP`, `.png`, `.jpg`, `.jpeg`.
3. Convert each image to RGB.
4. Resize to 224×224.
5. Save as JPG with quality 90.
6. Preserve folder hierarchy.
7. Preserve filename stem.
8. Output to `data/yfp_224`.
9. Print per-region image counts.
10. Print total converted image count.
11. Skip already converted files unless `--overwrite` is given.

Example mapping:

```text
data/raw_yfp/Eye/Mild/001_M_eye.bmp
```

to:

```text
data/yfp_224/Eye/Mild/001_M_eye.jpg
```

If any of `Eye`, `Eyebrow`, `Mouth` is missing, stop.

If total converted image count is zero, stop.

---

## Step 2 — Download FFHQ Normal Images

Create:

```text
scripts/download_ffhq.py
```

Required behavior:

1. Use HuggingFace `datasets`.
2. Load `bitmind/ffhq-256` with streaming.
3. Save 2,000 normal images.
4. Output to `data/ffhq_normal`.
5. Filename format:

```text
ffhq_00000.png
ffhq_00001.png
...
```

Fail if zero images are saved.

---

## Step 3 — Build Manifest

Create:

```text
scripts/build_manifest.py
```

Output:

```text
outputs/manifest_binary.csv
```

Columns:

```text
filepath
filename
source
region
patient_id
original_severity
label
label_id
is_augmented
split
```

Label mapping:

```text
Normal  -> 0
Patient -> 1
```

YFP source:

```text
data/yfp_224/
```

FFHQ source:

```text
data/ffhq_normal/
```

Exclude patient IDs:

```python
{9, 14}
```

Patient ID extraction should start with this regex:

```python
r"(\d+)_(?:Mi|M\.S|M|S)_(?:eye|eyebrow|mouth)"
```

Use case-insensitive matching.

If patient extraction fails, print 50 sample filenames and stop.

Do not train with zero Patient images.

Do not train with zero Normal images.

---

## Step 4 — Split Data

Use patient-level split for YFP.

The same patient must never appear in multiple splits.

Split ratio:

```text
train : val : test = approximately 6 : 2 : 2
```

Use:

```python
SEED = 42
```

For FFHQ normal images, image-level split is acceptable because each FFHQ image is treated as one normal identity.

Print:

```text
train patient IDs
val patient IDs
test patient IDs
train/val/test image counts
class counts per split
```

Fail if train/val/test does not contain both classes.

---

## Step 5 — Train EfficientNet-B0 Locally

Create:

```text
scripts/train_binary.py
```

Training settings:

```python
IMAGE_SIZE = 224
NUM_CLASSES = 2
BATCH_SIZE = 64
NUM_EPOCHS = 10
LEARNING_RATE = 1e-4
NUM_WORKERS = 2 or 4
```

Use CUDA if available.

Data transforms:

Training:

```text
Resize 224×224
ColorJitter(brightness=0.15, contrast=0.15, saturation=0.10)
RandomRotation(5 degrees)
ToTensor
Normalize with ImageNet mean/std
```

Validation/test:

```text
Resize 224×224
ToTensor
Normalize with ImageNet mean/std
```

ImageNet normalization:

```python
mean = [0.485, 0.456, 0.406]
std  = [0.229, 0.224, 0.225]
```

Do not use horizontal flip.

Model:

```python
torchvision.models.efficientnet_b0(
    weights=torchvision.models.EfficientNet_B0_Weights.IMAGENET1K_V1
)
```

Replace classifier:

```python
model.classifier[1] = nn.Linear(num_features, 2)
```

Loss:

```python
CrossEntropyLoss(weight=class_weights)
```

Optimizer:

```python
Adam(model.parameters(), lr=1e-4)
```

Scheduler:

```python
ReduceLROnPlateau(mode="min", factor=0.5, patience=2)
```

Save best model by validation AUC:

```text
outputs/best_model_binary.pth
```

Also save:

```text
outputs/training_history.csv
```

If CUDA OOM occurs, reduce batch size and retry.

---

## Step 6 — Evaluate

Create:

```text
scripts/evaluate_binary.py
```

Load:

```text
outputs/best_model_binary.pth
outputs/manifest_binary.csv
```

Evaluate on test split.

Report:

```text
Test accuracy
Test AUC
Test loss
Classification report
Confusion matrix
Patient-wise accuracy
Normal accuracy
```

Save:

```text
outputs/test_predictions.csv
outputs/confusion_matrix.png
outputs/training_curve.png
```

---

## Recommended Commands

From project root:

```bash
.venv\Scripts\activate
```

Then:

```bash
python scripts/prepare_yfp_224.py
python scripts/download_ffhq.py
python scripts/build_manifest.py
python scripts/train_binary.py
python scripts/evaluate_binary.py
```

---

## Failure Handling

### CUDA unavailable

Print:

```text
CUDA is unavailable. Training will be slow. Check PyTorch CUDA installation.
```

Then stop unless a `--cpu` flag is explicitly passed.

### Patient count is zero

Print sample YFP filenames and stop.

### Normal count is zero

Stop and check FFHQ download.

### One class missing from train split

Stop.

### OOM

Reduce batch size from 64 to 32, then 16.

### Windows DataLoader issue

If multiprocessing causes problems, set:

```python
NUM_WORKERS = 0
```

Otherwise use:

```python
NUM_WORKERS = 2
```

---

## Success Criteria

The pipeline is successful if:

1. `data/yfp_224` exists.
2. `data/ffhq_normal` exists.
3. `outputs/manifest_binary.csv` exists.
4. Both Patient and Normal classes are present.
5. Patient-level split is applied.
6. EfficientNet-B0 trains on CUDA.
7. `outputs/best_model_binary.pth` is created.
8. Test metrics are printed.
9. `outputs/test_predictions.csv` is saved.

Do not implement Grad-CAM, background masking, or MediaPipe landmark analysis until this basic local training pipeline works.
