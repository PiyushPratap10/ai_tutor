from sqlmodel import select
from src.utils.password import generate_password_hash
from src.db.models import User
from src.auth.schema import UserCreateModel, UserResponseModel
from sqlmodel.ext.asyncio.session import AsyncSession


class UserService():
    async def get_user_by_email(self,email:str,session:AsyncSession):
        statement=select(User).where(User.email==email)
        result= await session.exec(statement)
        user=result.first()
        return user if user else None
    
    async def if_user_exists(self,email:str,session:AsyncSession):
        if await self.get_user_by_email(email,session):
            return True
        return False

    async def create_user(self,user_data:UserCreateModel,session:AsyncSession)->UserResponseModel:
        user_data_dict=user_data.model_dump()
        new_user=User(
            **user_data_dict
        )
        new_user.password_hash=generate_password_hash(user_data_dict['password'])
        session.add(new_user)
        await session.commit()
        user_response=UserResponseModel()
        user_response.email=new_user.email
        user_response.username=new_user.username
        user_response.first_name=new_user.first_name
        user_response.last_name=new_user.last_name
        user_response.created_at=new_user.created_at
        user_response.updated_at=new_user.updated_at
        user_response.user_id=new_user.user_id
        return user_response