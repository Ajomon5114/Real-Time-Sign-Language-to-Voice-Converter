

import os
import time
import tempfile
import threading
from queue import Empty
from collections import deque

import streamlit as st
from streamlit_webrtc import webrtc_streamer, VideoTransformerBase, WebRtcMode
import cv2
import av
import numpy as np
import pickle
from gtts import gTTS
import speech_recognition as sr
import random

config = {
    "word_pause": 1.0,           
    "min_speak_interval": 0.4,   
    "stability_frames": 3,
    "tts_lang": "en",            
    "debug": True,
}

def synthesize_and_play(text: str):
    """Synchronously synthesize `text` with gTTS and play with st.audio."""
    if not text:
        return False
    try:
        tmpf = tempfile.NamedTemporaryFile(delete=False, suffix=".mp3")
        tmp_path = tmpf.name
        tmpf.close()
        gTTS(text=text, lang=config["tts_lang"], slow=False).save(tmp_path)
        with open(tmp_path, "rb") as af:
            audio_bytes = af.read()
        st.audio(audio_bytes, format="audio/mp3", start_time=0)
        try:
            os.remove(tmp_path)
        except Exception:
            pass
        if config["debug"]:
            print(f"[synthesize_and_play] played: {text}")
        return True
    except Exception as e:
        print("TTS synth/play error:", e)
        return False

def show_welcome_page():
    st.title("🎭 Bidirectional Sign Language System")
    
    st.markdown("""
    ## Welcome!
    
    This application converts sign language gestures into spoken voice in real-time using your webcam.
    
    ### How it works:
    1. **Camera Access**: Allow camera permissions when prompted
    2. **Sign Detection**: Show hand gestures to the camera
    3. **Real-time Translation**: The system detects gestures and converts them to text
    4. **Voice Output**: Text is converted to speech automatically
    
    ### Features:
    - Real-time hand gesture recognition
    - Multiple model support for different sign languages
    - Automatic text-to-speech conversion
    - Manual controls for playback and clearing
    
    ### Supported Gestures:
    - Letters A, B, C...etc
    - Space gesture
    - Delete/Backspace gesture
    
    ### Getting Started:
    Select a model from the dropdown and click **Start Camera** to begin!
    """)
    
    st.info("💡 **Tip**: Make sure your browser allows autoplay for audio and you're not on mute!")

# ---------------- Voice to Sign Language ---------------- #

def voice_to_sign_page():

    st.title("🎤 Voice to Sign Language Converter")

    st.write("Speak a word and the system will display sign language letters.")

    def recognize_voice():

        recognizer = sr.Recognizer()

        with sr.Microphone() as source:
            st.info("Speak now...")
            audio = recognizer.listen(source)

        try:
            text = recognizer.recognize_google(audio)
            text = text.upper()
            st.success(f"You said: {text}")
            return text

        except:
            st.error("Could not recognize voice")
            return ""

    def show_signs(text):

        st.subheader("Sign Language Output")

        letters = [l for l in text if l != " "]

        cols = st.columns(len(letters))

        i = 0

        for letter in letters:

            folder_path = os.path.join("data", letter)

            if os.path.exists(folder_path):

                images = os.listdir(folder_path)

                if images:

                    img_file = random.choice(images)

                    img_path = os.path.join(folder_path, img_file)

                    image = cv2.imread(img_path)

                    cols[i].image(image, channels="BGR", width=120)

            else:
                cols[i].write(f"No {letter}")

            i += 1

    if st.button("🎤 Speak"):

        spoken_text = recognize_voice()

        if spoken_text:
            show_signs(spoken_text)

@st.cache_resource(show_spinner=False)

def load_model(path="model.p"):
    if not os.path.exists(path):
        st.error(f"Model file not found at {path}. Please make sure the model file exists.")
        return None, None
    try:
        with open(path, "rb") as f:
            model_dict = pickle.load(f)
        model = model_dict.get("model")
        labels = model_dict.get("labels", {0: "A", 1: "B", 2: "C", 3: "space", 4: "del"})
        labels_map = {k: str(v) for k, v in labels.items()}
        labels_map.update({str(k): str(v) for k, v in labels.items()})
        return model, labels_map
    except Exception as e:
        st.error(f"Error loading model {path}: {str(e)}")
        return None, None

def get_available_models():
    """Get available model files in the current directory with display names"""
    models = {}
    if os.path.exists("model.p"):
        models["ASL"] = "model.p"
    if os.path.exists("model1.p"):
        models["ISL"] = "model1.p"
    return models

import mediapipe as mp
mp_hands = mp.solutions.hands
mp_drawing = mp.solutions.drawing_utils

class SignLanguageTransformer(VideoTransformerBase):
    def __init__(self, model_path="model.p"):

        self.model, self.labels_map = load_model(model_path)
        if self.model is None:
            st.error(f"Failed to load model from {model_path}")
            st.stop()
            
        self.hands = mp_hands.Hands(
            static_image_mode=False,
            max_num_hands=1,
            min_detection_confidence=0.5,
            min_tracking_confidence=0.5,
        )
        
        self.word_buffer = ""           
        self.sentence_buffer = ""       
        self.last_seen = deque(maxlen=config["stability_frames"])
        self.last_detection_time = time.time()
        self.last_letter_time = time.time()
        self.last_letter = None
        self.last_tts_time = 0.0
        self.pending_tts = deque()
        self.pending_lock = threading.Lock()
        self.model_path = model_path

    def transform(self, frame: av.VideoFrame) -> av.VideoFrame:
        frame_bgr = frame.to_ndarray(format="bgr24")
        frame_rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
        results = None
        try:
            results = self.hands.process(frame_rgb)
        except Exception as e:
            if config["debug"]:
                print("MediaPipe error:", e)

        now = time.time()

        if results and results.multi_hand_landmarks:
            self.last_detection_time = now
            hand_landmarks = results.multi_hand_landmarks[0]
            lm = np.array([[p.x, p.y] for p in hand_landmarks.landmark], dtype=np.float32)
            min_x, min_y = float(lm[:,0].min()), float(lm[:,1].min())
            data_aux = ((lm - [min_x, min_y]).flatten()).astype(np.float32)

            if data_aux.size == 42:
                try:
                    raw_pred = self.model.predict([data_aux])[0]
                    mapped = self.labels_map.get(raw_pred, str(raw_pred))
                    self.last_seen.append(mapped)

                    if len(self.last_seen) >= config["stability_frames"] and all(p == self.last_seen[0] for p in self.last_seen):
                        stable = self.last_seen[0]
                        pl = stable.lower()
                        if (stable != self.last_letter) or (now - self.last_letter_time >= 1.0):
                            if pl == "space":
                                self.word_buffer += " "
                            elif pl in ("del", "backspace"):
                                self.word_buffer = self.word_buffer[:-1]
                            else:
                                self.word_buffer += stable
                            self.last_letter = stable
                            self.last_letter_time = now
                        self.last_seen.clear()
                except Exception as e:
                    if config["debug"]:
                        print("Prediction error:", e)
        else:
            self.last_seen.clear()

        if self.word_buffer and (now - self.last_detection_time) > config["word_pause"]:
            committed = self.word_buffer.strip()
            if committed:
                self.sentence_buffer += committed + " "
                if (time.time() - self.last_tts_time) >= config["min_speak_interval"]:
                    with self.pending_lock:
                        self.pending_tts.append(committed)
                    self.last_tts_time = time.time()
                    if config["debug"]:
                        print(f"[transform] enqueued for TTS: {committed}")
            self.word_buffer = ""

        if results and results.multi_hand_landmarks:
            mp_drawing.draw_landmarks(frame_bgr, results.multi_hand_landmarks[0], mp_hands.HAND_CONNECTIONS)
        cv2.rectangle(frame_bgr, (0,0), (frame_bgr.shape[1], 56), (0,0,0), -1)
        cv2.putText(frame_bgr, f"Word: {self.word_buffer or '...'}", (10,20), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255,255,255), 2)
        cv2.putText(frame_bgr, f"Sentence: {self.sentence_buffer.strip() or '...'}", (10,45), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (255,255,255), 1)
        


        return frame_bgr

st.set_page_config(page_title="SignLang→Voice", layout="wide", initial_sidebar_state="expanded")

st.sidebar.title("Navigation & Controls")

available_models = get_available_models()
if not available_models:
    st.error("No model files found! Please make sure at least 'model.p' exists in the current directory.")
    st.stop()

selected_model_display = st.sidebar.selectbox(
    "Select Sign Language:",
    options=list(available_models.keys()),
    help="Choose the different sign languages given below. "
)

selected_model_path = available_models[selected_model_display]

st.sidebar.markdown("---")
st.sidebar.header("Manual Controls")

if 'page' not in st.session_state:
    st.session_state.page = 'welcome'

col1, col2, col3 = st.sidebar.columns(3)

with col1:
    if st.button("🏠 Welcome"):
        st.session_state.page = 'welcome'

with col2:
    if st.button("🎥 Sign→Voice"):
        st.session_state.page = 'main'

with col3:
    if st.button("🎤 Voice→Sign"):
        st.session_state.page = 'voice'

if st.session_state.page == 'welcome':
    show_welcome_page()
    
elif st.session_state.page == 'voice':
    voice_to_sign_page()

elif st.session_state.page == 'main':
    st.title("Sign Language → Voice Converter")
    
    col1, col2 = st.columns([3,1])
    
    with col1:
        webrtc_ctx = webrtc_streamer(
            key="signlang_ui",
            mode=WebRtcMode.SENDRECV,
            video_transformer_factory=lambda: SignLanguageTransformer(selected_model_path),
            media_stream_constraints={"video": True, "audio": False},
            async_processing=True,
        )

    with col2:
        st.subheader("Controls & Info")
        # st.write(f"**Selected Model:** `{selected_model_display}`")
        # st.write(f"**Model File:** `{selected_model_path}`")
        st.write("**Language:**", config["tts_lang"])
        st.write("💡 **Tips:**")
        st.write("- Make sure your tab is **not muted**")
        st.write("- Click the page once to allow autoplay")
        st.write("- Check system volume if no audio")
        st.write("- Ensure good lighting for hand detection")

    if st.sidebar.button("🗣️ Speak Sentence (manual)"):
        vt = None
        if webrtc_ctx:
            vt = getattr(webrtc_ctx, "video_transformer", None) or getattr(webrtc_ctx, "video_processor", None)
        if vt:
            sentence = vt.sentence_buffer.strip()
            if sentence:
                st.sidebar.info("Manual: synthesizing and playing...")
                ok = synthesize_and_play(sentence)
                if ok:
                    st.sidebar.success("Played sentence.")
                else:
                    st.sidebar.error("Failed to synthesize/play.")
            else:
                st.sidebar.warning("No sentence to speak.")
        else:
            st.sidebar.warning("Video transformer not ready yet.")

    if st.sidebar.button("🧹 Clear sentence"):
        vt = None
        if webrtc_ctx:
            vt = getattr(webrtc_ctx, "video_transformer", None) or getattr(webrtc_ctx, "video_processor", None)
        if vt:
            vt.sentence_buffer = ""
            vt.word_buffer = ""
            st.sidebar.success("Cleared.")

    sentence_ph = st.empty()
    word_ph = st.empty()
    model_info_ph = st.empty()

    if webrtc_ctx and webrtc_ctx.state.playing:
        vt = getattr(webrtc_ctx, "video_transformer", None) or getattr(webrtc_ctx, "video_processor", None)
    else:
        vt = None

    if vt:
        try:
            model_info_ph.info(f"Using model: **{selected_model_display}** ({selected_model_path})")
            
            while webrtc_ctx.state.playing:
                sentence_ph.markdown(f"**Sentence:** `{vt.sentence_buffer.strip() or '—'}`")
                word_ph.markdown(f"**Current Word:** `{vt.word_buffer or '—'}`")

                pending = []
                with vt.pending_lock:
                    while vt.pending_tts:
                        pending.append(vt.pending_tts.popleft())

                for w in pending:
                    if not w or not w.strip():
                        continue
                    synthesize_and_play(w)

                time.sleep(0.18)
        except Exception as e:
            print("Main loop error:", e)
    else:
        st.info("🎥 WebRTC video not ready. Allow camera permission and check the page. Click 'Start Camera' to begin.")

st.sidebar.markdown("---")
st.sidebar.markdown("### About")
st.sidebar.info(
    "Real-time Sign Language to Voice Converter\n\n"
    "Uses MediaPipe for hand detection and custom ML models for gesture recognition."
)

