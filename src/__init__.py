from fastapi import FastAPI
from src.auth.routes import auth_router
from src.api.keys.routes import keys_router
from src.api.chat.endpoints import ws_router
from fastapi.middleware.cors import CORSMiddleware

version="v1"
app=FastAPI(
    version="v1"
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # or ["http://localhost:3000", "http://127.0.0.1:8000"] for specific domains
    allow_credentials=True,
    allow_methods=["*"],  # This lets OPTIONS, GET, POST, etc. pass
    allow_headers=["*"],
)
app.include_router(auth_router,prefix="/api/{version}/auth")
app.include_router(keys_router,prefix="/api/{version}/key")
app.include_router(ws_router,prefix="/api/{version}/chat")
