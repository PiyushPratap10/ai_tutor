from passlib.context import CryptContext

passwd_context=CryptContext(schemes=["bcrypt"])

def generate_password_hash(password:str):
    return passwd_context.hash(password)

def verify_password(password_hash:str, password:str):
    return passwd_context.verify(password_hash,password)