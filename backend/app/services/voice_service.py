import edge_tts
import os
import uuid

class VoiceService:
    def __init__(self):
        # We'll map moods to voice styles if supported, 
        # but edge-tts mostly uses different voices for different "feels"
        # For now, we'll stick to a high-quality default.
        self.default_voice = "en-US-AvaNeural" 
        self.output_dir = os.path.join(os.getcwd(), "static", "audio")
        os.makedirs(self.output_dir, exist_ok=True)

    async def generate_speech(self, text: str, mood: str = "happy") -> str:
        """Generates an MP3 file with mood-based modulation and returns the filename."""
        filename = f"{uuid.uuid4()}.mp3"
        filepath = os.path.join(self.output_dir, filename)
        
        # Detect language
        from langdetect import detect
        voice = self.default_voice
        
        try:
            lang = detect(text)
            if lang == "hi": # Hindi
                voice = "hi-IN-SwaraNeural"
            elif lang == "es": # Spanish
                voice = "es-ES-ElviraNeural"
            elif lang == "fr": # French
                voice = "fr-FR-DeniseNeural"
            # We don't need explicit ml check anymore as per user request
        except:
            pass # Default to English if detection fails
        
        # Mood-based voice modulation
        rate = "+0%"
        pitch = "+0Hz"
        
        if mood == "playful":
            rate = "+15%"
            pitch = "+2Hz"
        elif mood == "thoughtful":
            rate = "-15%"
            pitch = "-1Hz"
        elif mood == "supportive":
            rate = "-10%"
            pitch = "+0Hz"
        elif mood == "curious":
            rate = "+5%"
            pitch = "+2Hz"
        elif mood == "happy":
            rate = "+5%"
            pitch = "+1Hz"
        elif mood == "excited":
            rate = "+25%"
            pitch = "+3Hz"

        if not text.strip():
            return ""

        try:
            communicate = edge_tts.Communicate(text, voice, rate=rate, pitch=pitch)
            await communicate.save(filepath)
            return filename
        except Exception as e:
            print(f"Voice generation error: {e}")
            return ""

voice_service = VoiceService()
