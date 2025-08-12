from fastapi import APIRouter,Depends, status
from src.auth.dependencies import get_current_user, get_session
from src.api.keys.schema import APIModel
from src.api.keys.service import APIService
from sqlmodel.ext.asyncio.session import AsyncSession
from fastapi.responses import JSONResponse
from fastapi.exceptions import HTTPException
from src.db.models import AIModelType

keys_router=APIRouter()
api_serivce=APIService()

@keys_router.post("/")
async def register_api_key(api_data:APIModel,user=Depends(get_current_user),session:AsyncSession=Depends(get_session)):
    result=await api_serivce.if_key_already_registered(user,api_data.model_type,session)
    if not result:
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
    else:
        return JSONResponse(
            content={
                "message":"Already an API Key is registered for the model type! Try to update the existing key.",
                "model_type":api_data.model_type
            },
            status_code=status.HTTP_403_FORBIDDEN
        )
    
@keys_router.post("/update")
async def update_api_key(api_data:APIModel, user=Depends(get_current_user),session:AsyncSession=Depends(get_session)):
    result = await api_serivce.if_key_already_registered(user,api_data.model_type,session)
    if result:
        key = await api_serivce.update_api_key(user,api_data,session)
        if key:
            return JSONResponse(
                content={
                    "message":"API Key updated successfully",
                    "key":key.key,
                    "model_type":key.model_type
                },
                status_code=status.HTTP_202_ACCEPTED
            )
    else:
        key = await api_serivce.register_api_key(api_data,user,session)
        if key:
            return JSONResponse(
            content={
                "message":"API Key created successfully",
                "key":key.key,
                "model_type":key.model_type
            },
            status_code=status.HTTP_201_CREATED
            )
    
@keys_router.delete("/{model_type}")
async def delete_key(model_type:str,user=Depends(get_current_user),session:AsyncSession = Depends(get_session)):
    key = await api_serivce.if_key_already_registered(user,model_type,session)
    if key:
        await api_serivce.delete_api_key(user,model_type,session)
        return JSONResponse(
            content={
                "message":"Key Deleted!"
            },
            status_code=status.HTTP_204_NO_CONTENT
        )
    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="API Key not found!"
    )

@keys_router.get("/{model_type}")
async def get_api_key(model_type:str,user=Depends(get_current_user), session:AsyncSession=Depends(get_session)):
    result = await api_serivce.if_key_already_registered(user,model_type,session)
    if result:
        key = await api_serivce.get_latest_api_key(user,model_type,session)
        if key:
            return JSONResponse(
                content={
                    "key":key.key,
                    "model_type": key.model_type   
                },
                status_code=status.HTTP_200_OK
            )
    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Not API key registered for the model type!"
    )