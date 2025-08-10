from fastapi import APIRouter, Depends, status
from fastapi.responses import JSONResponse
from fastapi.exceptions import HTTPException
from sqlmodel.ext.asyncio.session import AsyncSession
from datetime import timedelta
import logging

from src.auth.schema import UserCreateModel, UserLoginModel, UserResponseModel
from src.auth.service import UserService
from src.db.main import get_session
from src.utils.password import verify_password
from src.utils.jwt_util import create_access_token
from src.auth.dependencies import get_current_user
from src.db.models import User
from src.db.redis import add_jti_to_blocklist
from src.auth.dependencies import AccessTokenBearer

auth_router = APIRouter()
user_service = UserService()

REFRESH_TOKEN_EXPIRY_DAYS = 2

logger = logging.getLogger(__name__)
logging.basicConfig(level=logging.INFO)

# ---------------------------- Signup Endpoint ----------------------------
@auth_router.post("/signup", status_code=status.HTTP_201_CREATED)
async def signup_user(user_data: UserCreateModel, session: AsyncSession = Depends(get_session)):
    try:
        email = user_data.email.lower().strip()

        if await user_service.if_user_exists(email, session):
            logger.warning(f"Signup attempt with existing email: {email}")
            return JSONResponse(
                status_code=status.HTTP_409_CONFLICT,
                content={"detail": "User with this email already exists"}
            )

        new_user = await user_service.create_user(user_data, session)
        logger.info(f"User created successfully: {new_user.email}")
        return {
            "message": "User registered successfully",
            "user": {
                "email": new_user.email,
                "user_id": str(new_user.user_id)
            }
        }

    except Exception as e:
        logger.exception("Error during signup")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="An unexpected error occurred during signup"
        )


# ---------------------------- Login Endpoint ----------------------------
@auth_router.post("/login", status_code=status.HTTP_200_OK)
async def login_user(user_data: UserLoginModel, session: AsyncSession = Depends(get_session)):
    try:
        email = user_data.email.lower().strip()
        password = user_data.password

        user = await user_service.get_user_by_email(email, session)

        if not user:
            logger.warning(f"Login failed. No user found with email: {email}")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid credentials"
            )

        if not verify_password(password, user.password_hash):
            logger.warning(f"Invalid password for user: {email}")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid credentials"
            )

        # Create tokens
        access_token = create_access_token({
            "email": user.email,
            "user_id": str(user.user_id)
        })

        refresh_token = create_access_token(
            {
                "email": user.email,
                "user_id": str(user.user_id)
            },
            refresh=True,
            expiry=timedelta(days=REFRESH_TOKEN_EXPIRY_DAYS)
        )

        logger.info(f"User logged in successfully: {email}")
        return {
    "message": "Login successful",
    "access_token": access_token,
    "refresh_token": refresh_token,
    "user": {
        "user_id": str(user.user_id),
        "username": user.username,
        "first_name": user.first_name,
        "last_name": user.last_name,
        "email": user.email,
        "created_at": user.created_at.isoformat(),
        "updated_at": user.updated_at.isoformat(),
    }
}

    except HTTPException as http_exc:
        raise http_exc

    except Exception as e:
        logger.exception("Unexpected error during login")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="An unexpected error occurred during login"
        )

# ---------------------------- Get Current User ----------------------------
@auth_router.get("/me", status_code=status.HTTP_200_OK)
async def get_current_user_route(user=Depends(get_current_user)):
    logger.info(f"[ME] User fetched: {user.email}")
    return user


# ---------------------------- Logout / Revoke Token ----------------------------
@auth_router.get("/logout", status_code=status.HTTP_200_OK)
async def revoke_token(token_details: dict = Depends(AccessTokenBearer())):
    try:
        jti = token_details.get("jti")
        if not jti:
            logger.warning("[LOGOUT] JTI missing in token")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid token"
            )

        await add_jti_to_blocklist(jti)
        logger.info(f"[LOGOUT] Token revoked for JTI: {jti}")
        return {"message": "Logged out successfully"}

    except Exception as e:
        logger.exception("[LOGOUT] Internal error")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="An unexpected error occurred during logout"
        )