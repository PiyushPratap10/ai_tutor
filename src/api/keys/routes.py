from fastapi import APIRouter,Depends, status
from src.auth.dependencies import get_current_user, get_session
from src.api.keys.schema import APIModel
from src.api.keys.service import APIService
from sqlmodel.ext.asyncio.session import AsyncSession
from fastapi.responses import JSONResponse
from fastapi.exceptions import HTTPException

keys_router=APIRouter()
api_serivce=APIService()

@keys_router.post("/")
async def register_api_key(api_data:APIModel,user=Depends(get_current_user),session:AsyncSession=Depends(get_session)):
    res=await api_serivce.register_api_key(api_data,user,session)
    if res:
        return JSONResponse(
            content={
                "message":"API Key registered successfully!",
                "key":res.key,
                "model_type":res.model_type
            },
            status_code=status.HTTP_201_CREATED
        )
    else:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="API Key not registered successfully"
        )
    
