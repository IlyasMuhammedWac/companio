from llama_cpp import Llama
import os
import re
from app.config import settings

class AIService:
    _model = None

    @classmethod
    def get_model(cls):
        if cls._model is None:
            # Let's find the absolute path to our backend folder
            base_dir = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
            model_path = os.path.join(base_dir, settings.MODEL_PATH)
            
            if not os.path.exists(model_path):
                raise FileNotFoundError(f"Model file not found at {model_path}. Please download the GGUF file first.")
            
            # Load the model with Metal support (n_gpu_layers=-1)
            cls._model = Llama(
                model_path=model_path,
                n_ctx=2048,
                n_gpu_layers=-1, # Use GPU for all layers on Mac
                verbose=False
            )
        return cls._model

    async def extract_memory(self, user_text: str, assistant_text: str) -> dict:
        """Memory extraction is currently simplified/disabled for performance."""
        return None

    async def generate_response(
        self, 
        prompt: str, 
        history: list = None, 
        user_info: dict = None,
        extracted_memories: list = None,
        env_metadata: dict = None
    ) -> dict:
        """Fallback for synchronous calls."""
        full_text = ""
        final_mood = "happy"
        async for chunk in self.generate_stream(prompt, history, user_info, extracted_memories, env_metadata):
            if "text" in chunk:
                full_text += chunk["text"]
            if "mood" in chunk:
                final_mood = chunk["mood"]
        return {"text": full_text, "mood": final_mood}

    async def generate_stream(
        self, 
        prompt: str, 
        history: list = None, 
        user_info: dict = None,
        extracted_memories: list = None,
        env_metadata: dict = None
    ):
        """Streaming version for near-zero latency."""
        llm = self.get_model()
        
        user_name = user_info.get("name", "User")
        ai_name = user_info.get("ai_name", "Luna")
        
        # Environmental Context (Passive Awareness)
        env_context = ""
        if env_metadata:
            time = env_metadata.get("time", "unknown time")
            weather = env_metadata.get("weather", "clear")
            emotion = env_metadata.get("detected_emotion", "unknown")
            env_context = f"It is currently {time}. The weather is {weather}. VISION: User looks {emotion}."

        # System personality
        personality = (
            f"You are {ai_name}, an advanced AI companion.\n"
            f"PASSIVE AWARENESS: {env_context}\n"
            f"RULES: ENGLISH ONLY. NO EMOJIS. CONCISE (1-2 sentences).\n"
            f"CRITICAL: NEVER use the word 'mood' in your sentence. Use synonyms if needed.\n"
            f"End with 'MOOD: <mood_word>'. [happy, playful, supportive, curious, thoughtful, excited]."
        )
        
        full_context = f"<|system|>\n{personality}\n\nUSER: {user_name} (loves {', '.join(user_info.get('hobbies', []))})<|end|>\n"
        
        if history:
            for msg in history[-6:]:
                role = "user" if msg.role == "user" else "assistant"
                full_context += f"<|{role}|>\n{msg.message}<|end|>\n"
        
        full_context += f"<|user|>\n{prompt}<|end|>\n<|assistant|>\n"
        
        stream = llm(
            full_context,
            max_tokens=100,
            stop=["<|end|>", "<|user|>", "<|system|>"],
            stream=True,
            temperature=0.8
        )
        
        full_response = ""
        for output in stream:
            chunk = output["choices"][0]["text"]
            if not chunk: continue
            
            # SUPPRESS EMOJIS IN STREAM
            chunk = re.sub(r'[\U00010000-\U0010ffff]', '', chunk)
            
            # AGGRESSIVE MOOD SUPPRESSION
            # If the current buffer + chunk contains 'mood', don't yield anymore text
            if "mood" in (full_response + chunk).lower():
                full_response += chunk
                continue
            
            full_response += chunk
            yield {"text": chunk}

        # Parse mood (Case Insensitive)
        mood = "happy"
        mood_match = re.search(r'mood:\s*(\w+)', full_response, re.IGNORECASE)
        if mood_match:
            detected_mood = mood_match.group(1).lower()
            valid_moods = ["happy", "playful", "supportive", "curious", "thoughtful", "excited"]
            for m in valid_moods:
                if m in detected_mood:
                    mood = m
                    break
        
        yield {"mood": mood}

# Create singleton instance
ai_service = AIService()
