from sqlmodel import SQLModel, Column, Field, Relationship
from sqlalchemy.dialects import postgresql as pg
import uuid
from datetime import datetime
from enum import Enum
from typing import Optional, List

class AIModelType(str, Enum):
    GEMINI = "gemini"
    MISTRAL = "mistral"

class User(SQLModel,table=True):
    __tablename__="user"
    user_id:uuid.UUID = Field(
        sa_column=Column(
            pg.UUID,
            nullable=False,
            primary_key=True,
            default=uuid.uuid4
        )
    )
    username:str
    first_name:str
    last_name:str
    email:str
    password_hash:str=Field(
        sa_column=Column(pg.VARCHAR, nullable=False), exclude=True
    )
    created_at:datetime=Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
        ),
    )
    updated_at:datetime=Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
        ),
    )
    api_keys: List["APIKey"] = Relationship(back_populates="user")


class APIKey(SQLModel, table=True):
    __tablename__="api_keys"
    id: uuid.UUID = Field(sa_column=Column(
        pg.UUID,
        nullable=False,
        primary_key=True,
        default=uuid.uuid4
    ))
    key: str
    model_type: str
    created_at:datetime=Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
        ),
    )
    user_id: uuid.UUID = Field(foreign_key="user.user_id")
    user: Optional[User] = Relationship(back_populates="api_keys")


class ChatSession(SQLModel, table=True):
    __tablename__ = "chat_sessions"
    
    session_id: uuid.UUID = Field(
        sa_column=Column(
            pg.UUID,
            primary_key=True,
            default=uuid.uuid4
        )
    )
    user_id: uuid.UUID = Field(foreign_key="user.user_id")
    model_type: str
    title: str = Field(default="New Chat")  # User-friendly session name
    created_at: datetime = Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now
        )
    )
    updated_at: datetime = Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
            onupdate=datetime.now
        )
    )
    files: List["SessionFile"] = Relationship(back_populates="session")
    messages: List["ChatMessage"] = Relationship(back_populates="session")

class SessionFile(SQLModel, table=True):
    __tablename__ = "session_files"
    
    file_id: uuid.UUID = Field(
        sa_column=Column(
            pg.UUID,
            primary_key=True,
            default=uuid.uuid4
        )
    )
    session_id: uuid.UUID = Field(foreign_key="chat_sessions.session_id")
    original_name: str
    storage_path: str
    file_size: int
    content_type: str
    uploaded_at: datetime = Field(default_factory=datetime.now)
    session: Optional[ChatSession] = Relationship(back_populates="files")

class ChatMessage(SQLModel, table=True):
    __tablename__ = "chat_messages"
    
    message_id: uuid.UUID = Field(
        sa_column=Column(
            pg.UUID,
            primary_key=True,
            default=uuid.uuid4
        )
    )
    session_id: uuid.UUID = Field(foreign_key="chat_sessions.session_id")
    role: str  # "user", "assistant", or "system"
    content: str
    tokens: Optional[int]  # Track token usage
    created_at: datetime = Field(default_factory=datetime.now)
    session: Optional[ChatSession] = Relationship(back_populates="messages")