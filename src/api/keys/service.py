from sqlmodel import select, desc
from sqlmodel.ext.asyncio.session import AsyncSession
from src.db.models import APIKey, User, AIModelType
from src.api.keys.schema import APIModel
from datetime import datetime

class APIService:
    async def register_api_key(self,api_data:APIModel,user:User,session:AsyncSession):
        key=APIKey(**api_data.model_dump())
        key.user_id=user.user_id
        session.add(key)
        await session.commit()
        return key 
    
    async def get_latest_api_key(self,user:User,model_type:str,session:AsyncSession):
        statement=select(APIKey).where(APIKey.user_id==user.user_id, APIKey.model_type==model_type).order_by(desc(APIKey.created_at))
        result= await session.exec(statement)
        key = result.first()
        if key:
            return key
        else :
            return None 
    
    async def if_key_already_registered(self,user:User,model_type:str, session:AsyncSession):
        statement=select(APIKey).where(APIKey.user_id==user.user_id, APIKey.model_type==model_type)
        result = await session.exec(statement)
        key=result.first()
        if key:
            return True
        return False
    
    async def update_api_key(self, user:User, api_data:APIModel, session:AsyncSession):
        statement= select(APIKey).where(APIKey.user_id==user.user_id and APIKey.model_type==api_data.model_type)
        result= await session.exec(statement)
        key= result.first()
        key.key=api_data.key
        key.created_at=datetime.now()
        session.add(key)
        await session.commit()
        return key
    
    async def delete_api_key(self,user:User,model_type, session:AsyncSession):
        statement = select(APIKey).where(APIKey.user_id==user.user_id, APIKey.model_type==model_type).order_by(desc(APIKey.created_at))
        result = await session.exec(statement)
        key = result.first()
        await session.delete(key)
        await session.commit()

