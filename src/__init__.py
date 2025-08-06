from fastapi import FastAPI
from src.auth.routes import auth_router
from src.api.keys.routes import keys_router


version="v1"
app=FastAPI(
    version="v1"
)

app.include_router(auth_router,prefix="/api/{version}/auth")
app.include_router(keys_router,prefix="/api/{version}/key")
