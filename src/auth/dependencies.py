from fastapi.security import HTTPBearer
from fastapi import Request,status, Depends
from fastapi.security.http import HTTPAuthorizationCredentials
from fastapi.exceptions import HTTPException
from src.utils.jwt_util import decode_token
from src.db.main import get_session
from sqlmodel.ext.asyncio.session import AsyncSession
from src.auth.service import UserService
from src.db.redis import token_in_blocklist

user_service=UserService()

class TokenBearer(HTTPBearer):
    def __init__(self,auto_error=True):
        super().__init__(auto_error=auto_error)

    async def __call__(self, request:Request) -> HTTPAuthorizationCredentials | None:
        creds = await super().__call__(request)
        token=creds.credentials

        if not self.token_valid(token):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail={"error":"This token is invalid or expired.",
                        "resolution":"Please get new token"
                        }
            )
        token_data=decode_token(token)
        if await token_in_blocklist(token_data['jti']):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail={"error":"This token is invalid or has been revoked",
                        "resolution":"Please get new token"
                        }
            )
        self.verify_token_data(token_data)
        return token_data

    def token_valid(self,token:str)->bool:
        if decode_token(token):
            return True
        return False
    def verify_token_data(self,token_data):
        raise NotImplementedError("Please override this method in child classes")

class AccessTokenBearer(TokenBearer):
    def verify_token_data(self,token_data:dict)->None:
        if token_data and token_data['refresh']:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Provide an access token"
            )
        
class RefreshTokenBearer(TokenBearer):
    def verify_token_data(self,token_data:dict)->None:
        if token_data and not token_data['refresh']:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Provide an refresh token"
            )

async def get_current_user(token_details:dict=Depends(AccessTokenBearer()),
                     session:AsyncSession=Depends(get_session)):
    user_email=token_details['user']['email']
    user=await user_service.get_user_by_email(user_email,session)
    print(user)
    return user    