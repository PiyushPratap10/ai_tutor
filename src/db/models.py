from sqlmodel import SQLModel, Column, Field
from sqlalchemy.dialects import postgresql as pg
import uuid
from datetime import date, datetime

class User(SQLModel,table=True):
    __tablename__="user"
    user_id:uuid.UUID = Field(
        sa_column=Column(
            pg.UUID,
            nullable=False,
            primary_key=True,
            default=uuid.uuid4
        )
    )
    username:str
    first_name:str
    last_name:str
    email:str
    password_hash:str=Field(
        sa_column=Column(pg.VARCHAR, nullable=False), exclude=True
    )
    created_at:datetime=Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
        ),
    )
    updated_at:datetime=Field(
        sa_column=Column(
            pg.TIMESTAMP,
            default=datetime.now,
        ),
    )
