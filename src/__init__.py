from fastapi import FastAPI
from src.auth.routes import auth_router

version="v1"
app=FastAPI(
    version="v1"
)

app.include_router(auth_router,prefix="/api/{version}/auth")
