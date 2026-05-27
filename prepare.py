import os
import cv2
import mediapipe as mp
import numpy as np
import pickle
import warnings

# ---------------- SUPPRESS WARNINGS ---------------- #
warnings.filterwarnings("ignore")  # Python warnings
os.environ['TF_CPP_MIN_LOG_LEVEL'] = '3'  # TensorFlow logs

# ---------------- CONFIG ---------------- #
DATA_DIR = './data1'       # Your dataset folder
OUTPUT_FILE = './data1.pickle'
IMG_SIZE = (640, 480)    # Resize images for stable MediaPipe processing

X, y = [], []

# ---------------- MEDIAPIPE SETUP ---------------- #
mp_hands = mp.solutions.hands
hands = mp_hands.Hands(static_image_mode=True, min_detection_confidence=0.5)
mp_drawing = mp.solutions.drawing_utils

print("[INFO] Preparing dataset...")

total_files = sum([len(files) for r, d, files in os.walk(DATA_DIR)])
processed = 0

# ---------------- PROCESS DATA ---------------- #
for label in os.listdir(DATA_DIR):
    label_path = os.path.join(DATA_DIR, label)
    if not os.path.isdir(label_path):
        continue

    for file in os.listdir(label_path):
        if not file.lower().endswith(('.png', '.jpg', '.jpeg')):
            continue

        img_path = os.path.join(label_path, file)
        img = cv2.imread(img_path)
        if img is None:
            print(f"[WARNING] Could not read {img_path}, skipping...")
            continue

        img = cv2.resize(img, IMG_SIZE)
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

        try:
            results = hands.process(img_rgb)
        except Exception as e:
            print(f"[WARNING] MediaPipe failed on {img_path}: {e}")
            continue

        if results.multi_hand_landmarks:
            hand_landmarks = results.multi_hand_landmarks[0]

            # Flatten landmarks (x, y) relative to minimum x, y
            x_list = [lm.x for lm in hand_landmarks.landmark]
            y_list = [lm.y for lm in hand_landmarks.landmark]
            x_min, y_min = min(x_list), min(y_list)
            features = []
            for lm in hand_landmarks.landmark:
                features.append(lm.x - x_min)
                features.append(lm.y - y_min)

            X.append(features)
            y.append(label)

        processed += 1
        if processed % 50 == 0:
            print(f"[INFO] Processed {processed}/{total_files} images...")

# ---------------- SAVE DATA ---------------- #
with open(OUTPUT_FILE, 'wb') as f:
    pickle.dump({'X': X, 'y': y}, f)

print(f"[INFO] Dataset prepared with {len(X)} samples and saved as {OUTPUT_FILE}")
