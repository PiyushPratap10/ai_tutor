from pydantic import BaseModel
from src.db.models import AIModelType

class APIModel(BaseModel):
    key:str
    model_type:AIModelType