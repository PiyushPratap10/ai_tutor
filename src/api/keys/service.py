from sqlmodel import select, desc
from sqlmodel.ext.asyncio.session import AsyncSession
from src.db.models import APIKey, User, AIModelType
from src.api.keys.schema import APIModel

class APIService:
    async def register_api_key(self,api_data:APIModel,user:User,session:AsyncSession):
        key=APIKey(**api_data.model_dump())
        key.user_id=user.user_id
        session.add(key)
        await session.commit()
        return key if key else None
    
    async def get_latest_api_key(self,user:User,model_type:AIModelType,session:AsyncSession):
        statement=select(APIKey).where(APIKey.user_id==user.user_id and APIKey.model_type==model_type).order_by(desc(APIKey.created_at))
        result= await session.exec(statement)
        key = result.first()
        return key if key else None
    
        
