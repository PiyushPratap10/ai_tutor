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
    model_type: AIModelType
    created_at:datetime=Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
        ),
    )
    user_id: uuid.UUID = Field(foreign_key="user.user_id")
    user: Optional[User] = Relationship(back_populates="api_keys")

# class ChatSession(SQLModel, table=True):
#     __tablename__="chatsession"
#     id: Optional[int] = Field(default=None, primary_key=True)
#     session_id: str = Field(index=True, unique=True)
#     created_at: datetime = Field(default_factory=datetime.now)
#     last_accessed: datetime = Field(default_factory=datetime.now)
#     user_id: int = Field(foreign_key="user.user_id")
#     model_type: AIModelType
#     messages: List["ChatMessage"] = Relationship(back_populates="session")

# class ChatMessage(SQLModel, table=True):
#     __tablename__="chatmessages"
#     id: Optional[int] = Field(default=None, primary_key=True)
#     role: str  # "user" or "assistant"
#     content: str
#     timestamp: datetime = Field(default_factory=datetime.now)
#     session_id: int = Field(foreign_key="chatsession.id")
#     session: Optional[ChatSession] = Relationship(back_populates="messages")