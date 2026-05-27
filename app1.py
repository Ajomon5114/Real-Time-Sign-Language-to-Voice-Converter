import streamlit as st
import speech_recognition as sr
import cv2
import os
import time
import random

st.title("🎤 Voice to Sign Language Converter")

st.write("Speak a word and the system will display sign language letters.")


# ---------------- Voice Recognition ---------------- #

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


# ---------------- Show Sign Images ---------------- #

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
# ---------------- UI ---------------- #

if st.button("🎤 Speak"):

    spoken_text = recognize_voice()

    if spoken_text:
        show_signs(spoken_text)