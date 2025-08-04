from pydantic import BaseModel, Field
import uuid
from datetime import datetime

class UserCreateModel(BaseModel):
    username:str = Field(max_length=25)
    first_name:str = Field(max_length=20)
    last_name:str = Field(max_length=20)
    email:str = Field(max_length=40)
    password:str= Field(max_length=10, min_length=6)

    model_config= {
        "json_schema_extra": {
            "example": {
                "first_name": "John",
                "last_name": "Doe",
                "username": "johndoe",
                "email": "johndoe123@co.com",
                "password": "testpass123",
            }
        }
    }

class UserModel(BaseModel):
    user_id: uuid.UUID
    username: str
    email: str
    first_name: str
    last_name: str
    password_hash: str = Field(exclude=True)
    created_at: datetime
    updated_at: datetime

class UserLoginModel(BaseModel):
    email: str = Field(max_length=40)
    password: str = Field(min_length=6)

class UserResponseModel(BaseModel):
    user_id: uuid.UUID
    username: str
    email: str
    first_name: str
    last_name: str
    created_at: datetime
    updated_at: datetime