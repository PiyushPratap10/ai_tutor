from fastapi import WebSocket, WebSocketDisconnect, APIRouter, Depends, HTTPException, status, UploadFile, File
from fastapi.responses import JSONResponse
from sqlmodel.ext.asyncio.session import AsyncSession
from typing import Optional, Dict
import uuid
from pathlib import Path
import os
import aiofiles
from src.api.chat.file_processor import FileProcessor
from src.api.chat.schemas import ChatMessageIn
from src.auth.dependencies import get_current_user
from src.db.main import get_session
from src.db.models import ChatMessage, AIModelType, SessionFile, ChatSession, User
from src.api.chat.manager import ConnectionManager, ChatSessionManager
from src.api.keys.service import APIService
from src.api.chat.clients import get_ai_client, AIPromptEngine, AIResponseHandler
from sqlmodel import select


ws_router = APIRouter()
connection_manager = ConnectionManager()
api_service = APIService()

# File upload directory setup
UPLOAD_DIR = Path("uploads")
UPLOAD_DIR.mkdir(exist_ok=True)

@ws_router.post("/sessions/{model_type}")
async def create_chat_session(model_type:str,user:User=Depends(get_current_user),session:AsyncSession=Depends(get_session)):
    new_chat_session=ChatSession(
        model_type=model_type,
        user_id= user.user_id
    )
    session.add(new_chat_session)
    await session.commit()
    return {"session_id": str(new_chat_session.session_id)}


@ws_router.post("/sessions/{session_id}/upload")
async def upload_file(
    session_id: uuid.UUID,
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db_session: AsyncSession = Depends(get_session)
):
    """
    Endpoint for file upload before starting chat
    
    Args:
        session_id: UUID of the chat session
        file: The file to upload (PDF)
        user: Authenticated user from dependency
        db_session: Async database session
    
    Returns:
        JSONResponse with upload details
    """
    try:
        # Validate session exists and belongs to user (add your own validation logic)
        # await validate_session_ownership(session_id, user.user_id, db_session)
        
        # Generate unique filename
        file_ext = file.filename.split('.')[-1]
        filename = f"{uuid.uuid4()}.{file_ext}"
        file_path = UPLOAD_DIR / filename
        
        # Save file asynchronously
        async with aiofiles.open(file_path, "wb") as buffer:
            content = await file.read()
            await buffer.write(content)
        
        # Create file record
        file_record = SessionFile(
            session_id=session_id,
            original_name=file.filename,
            storage_path=str(file_path),
            file_size=len(content),
            content_type=file.content_type
        )
        
        db_session.add(file_record)
        await db_session.commit()
        await db_session.refresh(file_record)
        
        # Convert UUIDs to strings for JSON serialization
        return JSONResponse(
            status_code=status.HTTP_201_CREATED,
            content={
                "message": "File uploaded successfully",
                "session_id": str(session_id),
                "file_id": str(file_record.file_id),
                "filename": file.filename,
                "file_size": file_record.file_size,
                "content_type": file_record.content_type
            }
        )
    
    except Exception as e:
        await db_session.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"File upload failed: {str(e)}"
        )

@ws_router.get("/sessions")
async def get_all_user_sessions(user:User=Depends(get_current_user),session:AsyncSession=Depends(get_session)):
    statement = select(ChatSession).where(ChatSession.user_id==user.user_id)
    result = await session.exec(statement)
    sessions = result._allrows()
    return {
        "user_id":user.user_id,
        "sessions":sessions
    }

@ws_router.get("/sessions/{session_id}")
async def get_chats_for_session(session_id:str,user:User=Depends(get_current_user), session:AsyncSession = Depends(get_session)):
    statement = select(ChatMessage).where(ChatMessage.session_id==session_id).order_by(ChatMessage.created_at)
    result = await session.exec(statement)
    messages = result._allrows()
    if messages:
        return {
            "session_id":session_id,
            "messages":messages
        }
    else:
        return{}

@ws_router.websocket("/ws/{session_id}")
async def websocket_chat(
    websocket: WebSocket,
    session_id: str,
    db_session: AsyncSession = Depends(get_session)
):
    """
    Robust WebSocket chat handler supporting Gemini and Mistral.
    - Accepts websocket once.
    - Registers connection with connection_manager.
    - Prepares uploaded file (if any) for AI and normalizes it into a string for prompts.
    - Builds model-specific payloads with correct shapes to avoid Pydantic validation errors.
    """
    connection_id = None
    try:
        # Accept once to complete handshake quickly
        await websocket.accept()

        # Quick session -> user validation
        statement = select(ChatSession.user_id).where(ChatSession.session_id == session_id)
        result = await db_session.exec(statement)
        user_id = result.first()

        if not user_id:
            await websocket.send_json({"type": "error", "message": "User not found"})
            await websocket.close()
            return

        statement_2 = select(User).where(User.user_id == user_id)
        res = await db_session.exec(statement_2)
        user = res.first()

        if not user:
            await websocket.send_json({"type": "error", "message": "Invalid user"})
            await websocket.close()
            return

        chat_manager = ChatSessionManager(db_session)
        file_processor = FileProcessor()

        # Register connection (connect should only register — not accept)
        try:
            connection_id = await connection_manager.connect(websocket, session_id)
        except Exception:
            # If connect fails for some reason, continue — we still hold the websocket
            # but log/ignore so connection isn't blocked.
            connection_id = None

        # Fetch chat session and first uploaded file record (SessionFile) if present
        session = await chat_manager.get_session(session_id)
        file_record = None
        if session and session.files:
            file_record = session.files[0]

        # Helper: normalize prepared_file -> string usable in prompts
        async def _normalize_prepared_file(prepared):
            if not prepared:
                return None
            # If prepare_for_ai returned a dict with 'document_url' or 'document_url' key:
            if isinstance(prepared, dict):
                # common keys returned by prepare_for_ai: document_url, type, url, file_id
                if prepared.get("document_url"):
                    return prepared["document_url"]
                if prepared.get("url"):
                    return prepared["url"]
                if prepared.get("file_id"):
                    return str(prepared["file_id"])
            # If it's already a string (path or url)
            if isinstance(prepared, str):
                return prepared
            # If the object has an 'id' or 'url' attribute
            if hasattr(prepared, "id"):
                return str(getattr(prepared, "id"))
            if hasattr(prepared, "url"):
                return getattr(prepared, "url")
            # Fallback: if we have the SessionFile record, use human-readable fallback
            if file_record:
                return f"{file_record.original_name} - {file_record.storage_path}"
            return None

        # Main receive loop
        while True:
            data = await websocket.receive_json()

            if data.get("type") != "chat_message":
                # Ignore unknown message types but keep socket alive
                await websocket.send_json({"type": "error", "message": "Unsupported message type"})
                continue

            try:
                message_data = data["message"]
                message = ChatMessageIn(**message_data)

                # Persist user message
                await chat_manager.add_message(
                    session_id,
                    ChatMessageIn(role="user", content=message.content, model_type=message.model_type)
                )

                # Get API key and client
                api_key = await api_service.get_latest_api_key(user, message.model_type, db_session)
                if not api_key:
                    await websocket.send_json({"type": "error", "message": "No API key found for model"})
                    continue

                client = get_ai_client(message.model_type, api_key.key)

                system_prompt = AIPromptEngine.get_system_prompt(message.model_type, course_context="")

                # Prepare file for AI (if exists)
                prepared_file = None
                if file_record:
                    prepared_file = await file_processor.prepare_for_ai(file_record, message.model_type, client)

                file_for_prompt = await _normalize_prepared_file(prepared_file)

                # Build model-specific payload
                if message.model_type == "gemini":
                    # format_query may return dict or string; normalize to Content dict
                    formatted = AIPromptEngine.format_query("gemini", message.content, file_for_prompt)

                    # Ensure formatted is a dict with role & parts as list of dicts {'text': ...}
                    def _ensure_gemini_content(obj, fallback_text):
                        # If obj is a string -> wrap as a part
                        if isinstance(obj, str):
                            return {"role": "user", "parts": [{"text": obj}]}
                        if isinstance(obj, dict):
                            role = obj.get("role", "user")
                            parts = obj.get("parts")
                            # parts might be list[str] or list[dict]; normalize to list[{"text":...}]
                            norm_parts = []
                            if isinstance(parts, list):
                                for p in parts:
                                    if isinstance(p, str):
                                        norm_parts.append({"text": p})
                                    elif isinstance(p, dict) and "text" in p:
                                        norm_parts.append({"text": p["text"]})
                                    else:
                                        # fallback: stringify
                                        norm_parts.append({"text": str(p)})
                            else:
                                # if no parts, use fallback text
                                norm_parts = [{"text": fallback_text}]
                            return {"role": role, "parts": norm_parts}
                        # default fallback
                        return {"role": "user", "parts": [{"text": fallback_text}]}

                    # Create contents: first system prompt as a user part (Gemini expects 'parts')
                    content_system = {"role": "user", "parts": [{"text": system_prompt}]}
                    content_user = _ensure_gemini_content(formatted, f"Question: {message.content}")

                    ai_input = {
                        "model": "gemini-2.5-pro",
                        "contents": [content_system, content_user]
                    }

                    # Call (gemini client is synchronous in many SDKs)
                    response = client.models.generate_content(**ai_input).text

                else:  # mistral
                    # Mistral path: format_query returns dict with role/content style in your client
                    formatted = AIPromptEngine.format_query("mistral", message.content, file_for_prompt)

                    # Normalize into messages list of dicts like {'role': 'user', 'content': '...'}
                    # If formatted already has {"role":..., "content":[{...}]}, transform into text
                    def _mistral_message_from_formatted(obj, system_prompt):
                        messages = []
                        # system
                        messages.append({"role": "system", "content": system_prompt})
                        # user formatted
                        if isinstance(obj, str):
                            messages.append({"role": "user", "content": obj})
                        elif isinstance(obj, dict):
                            role = obj.get("role", "user")
                            content = obj.get("content")
                            # content may be list of {"type":"text","text": "..."}
                            if isinstance(content, list):
                                text_parts = []
                                for c in content:
                                    if isinstance(c, dict) and c.get("text"):
                                        text_parts.append(c.get("text"))
                                    elif isinstance(c, str):
                                        text_parts.append(c)
                                combined = "\n".join(text_parts).strip()
                                messages.append({"role": role, "content": combined})
                            elif isinstance(content, str):
                                messages.append({"role": role, "content": content})
                            else:
                                # fallback stringify
                                messages.append({"role": role, "content": str(content)})
                        else:
                            messages.append({"role": "user", "content": f"Question: {message.content}"})
                        return messages

                    messages = _mistral_message_from_formatted(formatted, system_prompt)
                    ai_input = {"model": "mistral-small-latest", "messages": messages}
                    response = client.chat.complete(**ai_input).choices[0].message.content

                # Process AI response
                # ai_response = AIResponseHandler.process_response(message.model_type, response)
                ai_response=response

                # Save assistant message
                await chat_manager.add_message(
                    session_id,
                    ChatMessageIn(role="assistant", content=ai_response, model_type=message.model_type)
                )

                # Broadcast to all connections in this session
                await connection_manager.broadcast_to_session(
    session_id,
    {
        "type": "chat_message",
        "message": {
            "role": "assistant",
            "content": ai_response
        }
    }
)

            except Exception as e:
                # Return a clear error object back to client
                try:
                    await websocket.send_json({"type": "error", "message": f"AI processing error: {str(e)}"})
                except Exception:
                    # if cannot send, break to close
                    break

    except WebSocketDisconnect:
        if connection_id:
            connection_manager.disconnect(connection_id)
    except Exception as e:
        # Try to notify client, then close
        try:
            await websocket.send_json({"type": "error", "message": str(e)})
        except Exception:
            pass
        await websocket.close(code=status.WS_1011_INTERNAL_ERROR)


