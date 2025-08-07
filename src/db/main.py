from sqlalchemy.ext.asyncio import create_async_engine, AsyncEngine
from sqlalchemy.orm import sessionmaker
from sqlmodel.ext.asyncio.session import AsyncSession
from sqlmodel import SQLModel
from src.config import Config

engine: AsyncEngine= create_async_engine(
    Config.DATABASE_URL,
    echo=True,
    connect_args={
        "statement_cache_size": 0,  # Disable caching
        "prepared_statement_cache_size": 0  # Disable prepared statements
    }
)

async def init_db():
    async with engine.begin() as conn:
        await conn.run_sync(SQLModel.metadata.create_all)

async def get_session():
    Session=sessionmaker(
        bind=engine,
        class_=AsyncSession,
        expire_on_commit=False
    )
    async with Session() as session:
        yield session