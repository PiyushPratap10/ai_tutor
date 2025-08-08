from pydantic import BaseModel
from typing import Optional
from enum import Enum

class ChatMessageIn(BaseModel):
    role: str  # "user" or "assistant"
    content: str
    model_type: str

class FileUploadIn(BaseModel):
    filename: str
    content: bytes
    content_type: str
    size: int

class ChatSessionOut(BaseModel):
    session_id: str
    title: str
    model_type: str
    created_at: str
    updated_at: str