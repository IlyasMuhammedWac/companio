from fastapi import FastAPI, HTTPException, Depends, BackgroundTasks
from fastapi.staticfiles import StaticFiles
from sqlalchemy.orm import Session
from pydantic import BaseModel
from app.services.conversation_service import conversation_service
from app.services.ai_service import ai_service
from app.services.voice_service import voice_service
from app.database.db import init_db, SessionLocal, User, Memory
import os

# Initialize database
init_db()

def perform_memory_extraction(user_id: int, user_text: str, assistant_text: str):
    db = SessionLocal()
    try:
        import asyncio
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        # We need a synchronous-ish way to run the async extract task
        new_memory = loop.run_until_complete(ai_service.extract_memory(user_text, assistant_text))
        
        if new_memory:
            existing = db.query(Memory).filter(Memory.user_id == user_id, Memory.key == new_memory["key"]).first()
            if existing:
                existing.value = new_memory["value"]
            else:
                db_memory = Memory(user_id=user_id, key=new_memory["key"], value=new_memory["value"])
                db.add(db_memory)
            db.commit()
    except Exception as e:
        print(f"Background Memory Error: {e}")
    finally:
        db.close()

app = FastAPI(title="AI Companion API")

# Mount Static Files for Phase 2: AI Speech
static_dir = os.path.join(os.getcwd(), "static")
os.makedirs(static_dir, exist_ok=True)
app.mount("/static", StaticFiles(directory=static_dir), name="static")

class OnboardRequest(BaseModel):
    name: str
    gender: str
    hobbies: list[str]
    ai_name: str = "Luna"

class ProfileUpdateRequest(BaseModel):
    name: str = None
    gender: str = None
    hobbies: list[str] = None
    ai_name: str = None

# Helper to get/create our default user for now
def get_user(db: Session, request: OnboardRequest = None):
    # This app is designed for one user locally
    user = db.query(User).first()
    if not user and request:
        user = User(
            name=request.name, 
            gender=request.gender, 
            ai_name=request.ai_name
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        # Store hobbies in memories
        for hobby in request.hobbies:
            memory = Memory(user_id=user.id, key="hobby", value=hobby)
            db.add(memory)
        db.commit()
    return user

# Dependency to get a database session
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

class ChatRequest(BaseModel):
    message: str
    session_id: int
    metadata: dict = None # Time, Weather, etc.

class SessionCreateRequest(BaseModel):
    title: str = "New Conversation"

@app.get("/")
async def root():
    return {"status": "online", "message": "AI Companion Backend is running"}

@app.post("/onboard")
async def onboard(request: OnboardRequest, db: Session = Depends(get_db)):
    user = get_user(db, request)
    return {"status": "success", "user_id": user.id}

@app.get("/profile")
async def profile(db: Session = Depends(get_db)):
    user = get_user(db)
    if not user:
        return {"onboarded": False}
    
    hobbies = [m.value for m in db.query(Memory).filter(Memory.user_id == user.id, Memory.key == "hobby").all()]
    return {
        "onboarded": True, 
        "name": user.name, 
        "gender": user.gender, 
        "ai_name": user.ai_name,
        "hobbies": hobbies
    }

@app.put("/profile")
async def update_profile(request: ProfileUpdateRequest, db: Session = Depends(get_db)):
    user = get_user(db)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if request.name: user.name = request.name
    if request.gender: user.gender = request.gender
    if request.ai_name: user.ai_name = request.ai_name
    
    if request.hobbies is not None:
        db.query(Memory).filter(Memory.user_id == user.id, Memory.key == "hobby").delete()
        for hobby in request.hobbies:
            memory = Memory(user_id=user.id, key="hobby", value=hobby)
            db.add(memory)
            
    db.commit()
    return {"status": "success"}

@app.get("/sessions")
async def get_sessions(db: Session = Depends(get_db)):
    user = get_user(db)
    if not user:
        return []
    sessions = conversation_service.get_sessions(db, user.id)
    return [{"id": s.id, "title": s.title, "created_at": s.created_at} for s in sessions]

@app.post("/sessions")
async def create_session(request: SessionCreateRequest, db: Session = Depends(get_db)):
    user = get_user(db)
    if not user:
        raise HTTPException(status_code=400, detail="User not found")
    session = conversation_service.create_session(db, user.id, request.title)
    return {"id": session.id, "title": session.title}

@app.get("/history")
async def get_history(session_id: int, db: Session = Depends(get_db)):
    user = get_user(db)
    if not user:
        return []
    history = conversation_service.get_history(db, session_id)
    return [{"role": m.role, "message": m.message} for m in history]

class ImageRequest(BaseModel):
    prompt: str
    size: str = "square" # square, landscape, portrait
    style: str = "realistic"

@app.post("/generate-image")
async def generate_image(request: ImageRequest):
    print(f"📥 Received Image Request: {request.prompt} | Style: {request.style} | Size: {request.size}")
    import urllib.parse
    import random
    
    # Map size strings to dimensions
    # Map size strings to optimized mobile dimensions
    size_map = {
        "square": "768x768",
        "landscape": "1024x576",
        "portrait": "576x1024"
    }
    dims = size_map.get(request.size.lower(), "768x768").split('x')
    width, height = dims[0], dims[1]

    # Model: Flux.1 (State-of-the-art image generation)
    import urllib.parse
    import random
    
    encoded_prompt = urllib.parse.quote(f"{request.prompt}, {request.style} style, high resolution, 8k quality")
    seed = random.randint(1, 100000)
    
    # Using the primary reliable Pollinations Flux endpoint
    image_url = f"https://image.pollinations.ai/prompt/{encoded_prompt}?width={width}&height={height}&seed={seed}&model=flux&nologo=true&enhance=true"
    
    print(f"🎨 Generating Image: {image_url}")
    
    # Return a structured response
    return {
        "status": "success",
        "image_url": image_url,
        "prompt": request.prompt,
        "parameters": {
            "size": request.size,
            "style": request.style
        }
    }

@app.delete("/chat/clear")
async def clear_chat(session_id: int, db: Session = Depends(get_db)):
    conversation_service.clear_session_messages(db, session_id)
    return {"status": "success"}

from fastapi.responses import StreamingResponse
import json

@app.post("/chat")
async def chat(request: ChatRequest, background_tasks: BackgroundTasks, db: Session = Depends(get_db)):
    """Near-zero latency streaming endpoint."""
    try:
        user = get_user(db)
        if not user:
            raise HTTPException(status_code=400, detail="User not onboarded.")

        # 1. Semantic Memory Retrieval (INFINITE MEMORY)
        from app.services.memory_service import memory_service
        relevant_memories = await memory_service.query_memories(user.id, request.message)
        
        # 2. History & User Info
        history = conversation_service.get_history(db, request.session_id)
        memories = db.query(Memory).filter(Memory.user_id == user.id).all()
        hobbies = [m.value for m in memories if m.key == "hobby"]
        user_info = {"name": user.name, "hobbies": hobbies, "ai_name": user.ai_name}

        async def event_generator():
            full_response = ""
            final_mood = "happy"
            
            # Stream from AI Service
            async for chunk in ai_service.generate_stream(
                request.message, 
                history=history, 
                user_info=user_info,
                extracted_memories=relevant_memories,
                env_metadata=request.metadata
            ):
                if "text" in chunk:
                    text = chunk["text"]
                    full_response += text
                    yield f"data: {json.dumps({'text': text})}\n\n"
                if "mood" in chunk:
                    m = chunk["mood"]
                    final_mood = m
                    yield f"data: {json.dumps({'mood': m})}\n\n"

            # 3. Store in History & Vector Memory (Background)
            conversation_service.add_message(db, user.id, request.session_id, "user", request.message)
            conversation_service.add_message(db, user.id, request.session_id, "assistant", full_response)
            
            # Save to Semantic Memory for future retrieval
            await memory_service.add_memory(user.id, f"User said: {request.message}. I replied: {full_response}")

            # 4. Phase 2: AI Voice Generation
            audio_file = await voice_service.generate_speech(full_response, final_mood)
            if audio_file:
                audio_url = f"static/audio/{audio_file}"
                yield f"data: {json.dumps({'audio_url': audio_url})}\n\n"

        return StreamingResponse(event_generator(), media_type="text/event-stream")
    except Exception as e:
        print(f"Error in chat: {e}")
        raise HTTPException(status_code=500, detail=str(e))
