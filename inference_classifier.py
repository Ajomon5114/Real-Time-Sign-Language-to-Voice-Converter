import pickle
import cv2
import mediapipe as mp
import numpy as np
import pyttsx3
import threading
import time  # fixed import
from collections import deque
import sys
import os

# ---------------- CONFIG ---------------- #
MODEL_PATH = './model.p'
LABELS_DICT = {'A': 'A', 'B': 'B', 'L': 'L'}  # Extend as needed
WORD_PAUSE = 1.5  # seconds pause before speaking word
VOICE_RATE = 150
VOICE_VOLUME = 1.0
# ---------------------------------------- #

# ---------------- LOAD MODEL ---------------- #
if not os.path.exists(MODEL_PATH):
    print(f"[ERROR] Model file not found at {MODEL_PATH}")
    sys.exit(1)

try:
    with open(MODEL_PATH, 'rb') as f:
        model_dict = pickle.load(f)
    model = model_dict['model']
except Exception as e:
    print(f"[ERROR] Could not load model: {e}")
    sys.exit(1)

# ---------------- CAMERA SETUP ---------------- #
cap = cv2.VideoCapture(0)
if not cap.isOpened():
    print("[ERROR] Camera not accessible.")
    sys.exit(1)

# ---------------- MEDIAPIPE SETUP ---------------- #
mp_hands = mp.solutions.hands
mp_drawing = mp.solutions.drawing_utils
mp_drawing_styles = mp.solutions.drawing_styles
hands = mp_hands.Hands(
    static_image_mode=False,
    min_detection_confidence=0.3,
    min_tracking_confidence=0.3
)

# ---------------- VOICE ENGINE ---------------- #
engine = pyttsx3.init()
engine.setProperty('rate', VOICE_RATE)
engine.setProperty('volume', VOICE_VOLUME)

# ---------------- BUFFERS & STATE ---------------- #
word_buffer = ""
last_letter = None
last_detection_time = time.time()
word_speaking = False
lock = threading.Lock()

# ---------------- SPEAK FUNCTION ---------------- #
def speak_word(word):
    global word_speaking, word_buffer
    def run():
        global word_speaking, word_buffer
        word_speaking = True
        engine.say(word)
        engine.runAndWait()
        word_speaking = False
        with lock:
            word_buffer = ""  # reset buffer after speaking
    threading.Thread(target=run, daemon=True).start()

print("[INFO] Starting sign-to-speech... Press 'q' to quit.")

# ---------------- MAIN LOOP ---------------- #
while True:
    ret, frame = cap.read()
    if not ret:
        print("[WARNING] Frame not captured.")
        continue

    H, W, _ = frame.shape
    frame_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
    results = hands.process(frame_rgb)

    current_time = time.time()
    box_color = (0, 0, 255)  # Red when idle
    predicted_letter = None

    if results.multi_hand_landmarks:
        last_detection_time = current_time

        for hand_landmarks in results.multi_hand_landmarks:
            mp_drawing.draw_landmarks(
                frame, hand_landmarks, mp_hands.HAND_CONNECTIONS,
                mp_drawing_styles.get_default_hand_landmarks_style(),
                mp_drawing_styles.get_default_hand_connections_style()
            )

            # Collect landmark positions
            x_, y_, data_aux = [], [], []
            for lm in hand_landmarks.landmark:
                x_.append(lm.x)
                y_.append(lm.y)
            for lm in hand_landmarks.landmark:
                data_aux.append(lm.x - min(x_))
                data_aux.append(lm.y - min(y_))

            if len(data_aux) == 42:  # ensure valid hand
                # Replace this part in your loop
                try:
                    prediction = model.predict([np.asarray(data_aux)])
                    # Directly use prediction as string
                    predicted_letter = str(prediction[0])  

                    if predicted_letter != last_letter:
                        with lock:
                            word_buffer += predicted_letter
                        last_letter = predicted_letter

                    # Bounding box
                    x1 = max(0, int(min(x_) * W) - 10)
                    y1 = max(0, int(min(y_) * H) - 10)
                    x2 = min(W, int(max(x_) * W) + 10)
                    y2 = min(H, int(max(y_) * H) + 10)

                    box_color = (0, 255, 0) if word_speaking else (255, 255, 0)
                    cv2.rectangle(frame, (x1, y1), (x2, y2), box_color, 4)
                    cv2.putText(frame, predicted_letter, (x1, y1 - 10),
                                cv2.FONT_HERSHEY_SIMPLEX, 1.3, box_color, 3,
                                cv2.LINE_AA)
                except Exception as e:
                    print("[WARNING] Prediction error:", e)

    else:
        last_letter = None

    # Speak word if pause detected
    with lock:
        if word_buffer and (current_time - last_detection_time) > WORD_PAUSE and not word_speaking:
            speak_word(word_buffer)

    # Display info
    display_text = f"Word: {word_buffer}" if word_buffer else "Next word ready"
    cv2.putText(frame, display_text, (10, 50),
                cv2.FONT_HERSHEY_SIMPLEX, 1.2, (255, 0, 0), 2, cv2.LINE_AA)

    cv2.imshow('Sign to Speech', frame)
    if cv2.waitKey(1) & 0xFF == ord('q'):
        break

cap.release()
cv2.destroyAllWindows()
