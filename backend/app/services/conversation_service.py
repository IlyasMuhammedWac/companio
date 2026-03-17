from sqlalchemy.orm import Session
from app.database.db import Conversation, ChatSession
import datetime

class ConversationService:
    def create_session(self, db: Session, user_id: int, title: str = "New Conversation"):
        session = ChatSession(user_id=user_id, title=title)
        db.add(session)
        db.commit()
        db.refresh(session)
        return session

    def get_sessions(self, db: Session, user_id: int):
        return db.query(ChatSession)\
            .filter(ChatSession.user_id == user_id)\
            .order_by(ChatSession.created_at.desc())\
            .all()

    def add_message(self, db: Session, user_id: int, session_id: int, role: str, message: str):
        db_msg = Conversation(
            user_id=user_id,
            session_id=session_id,
            role=role,
            message=message,
            timestamp=datetime.datetime.utcnow()
        )
        db.add(db_msg)
        db.commit()
        db.refresh(db_msg)
        return db_msg

    def get_history(self, db: Session, session_id: int, limit: int = 50):
        history = db.query(Conversation)\
            .filter(Conversation.session_id == session_id)\
            .order_by(Conversation.timestamp.asc())\
            .limit(limit)\
            .all()
        return history

    def clear_session_messages(self, db: Session, session_id: int):
        db.query(Conversation).filter(Conversation.session_id == session_id).delete()
        db.commit()

conversation_service = ConversationService()
