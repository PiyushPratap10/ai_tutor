import json
from uuid import uuid4, UUID
import uuid
from fastapi import WebSocket, WebSocketDisconnect
from sqlmodel.ext.asyncio.session import AsyncSession
from typing import Dict, Optional
from src.db.models import ChatSession, ChatMessage, SessionFile
from src.auth.dependencies import get_current_user
from .schemas import ChatMessageIn, FileUploadIn
from sqlalchemy.orm import selectinload
from typing import List
from sqlmodel import select

class ConnectionManager:
    def __init__(self):
        self.active_connections: Dict[str, WebSocket] = {}
        self.session_connections: Dict[str, list] = {}  # session_id: [connection_ids]

    async def connect(self, websocket: WebSocket, session_id: str):
        connection_id = str(uuid4())
        self.active_connections[connection_id] = websocket
        
        if session_id not in self.session_connections:
            self.session_connections[session_id] = []
        self.session_connections[session_id].append(connection_id)
        
        return connection_id

    def disconnect(self, connection_id: str):
        if connection_id in self.active_connections:
            del self.active_connections[connection_id]
        
        # Remove from session mapping
        for session_id, conn_ids in self.session_connections.items():
            if connection_id in conn_ids:
                conn_ids.remove(connection_id)
                if not conn_ids:
                    del self.session_connections[session_id]
                break

    async def broadcast_to_session(self, session_id: str, message: dict):
        if session_id in self.session_connections:
            for connection_id in self.session_connections[session_id]:
                if connection_id in self.active_connections:
                    await self.active_connections[connection_id].send_json(message)

class ChatSessionManager:
    def __init__(self, db_session: AsyncSession):
        self.db = db_session

    async def create_session(self, user_id: UUID, model_type: str) -> ChatSession:
        session = ChatSession(
            user_id=user_id,
            model_type=model_type
        )
        self.db.add(session)
        await self.db.commit()
        await self.db.refresh(session)
        return session

    async def get_session(self, session_id: UUID) -> Optional[ChatSession]:
        """Get session by ID with related files"""
        statement = (
            select(ChatSession)
            .where(ChatSession.session_id == session_id)
            .options(
                selectinload(ChatSession.files),
                selectinload(ChatSession.messages)
            )
        )
        result = await self.db.exec(statement)
        return result.first()

    async def get_messages(self, session_id: UUID) -> List[ChatMessage]:
        """Get all messages for a session"""
        statement = (
            select(ChatMessage)
            .where(ChatMessage.session_id == session_id)
            .order_by(ChatMessage.created_at)
        )
        result = await self.db.exec(statement)
        return result.all()

    async def add_message(self, session_id: UUID, message: ChatMessageIn) -> ChatMessage:
        db_message = ChatMessage(
            session_id=session_id,
            role=message.role,
            content=message.content,
            model_type=message.model_type
        )
        self.db.add(db_message)
        await self.db.commit()
        await self.db.refresh(db_message)
        return db_message

    async def add_file_to_session(
        self,
        session_id: UUID,
        file_data: dict
    ) -> SessionFile:
        file_record = SessionFile(
            session_id=session_id,
            original_name=file_data["filename"],
            storage_path=file_data["path"],
            file_size=file_data["size"],
            content_type=file_data["content_type"]
        )
        self.db.add(file_record)
        await self.db.commit()
        await self.db.refresh(file_record)
        return file_record