from google import genai
from google.genai import Client

valid_gemini_models=["gemini-2.5-pro","gemini-2.5-flash","gemini-2.5-flash-lite","gemini-2.0-flash",]

def user_query(model:str,client:Client,query:str,file=None):
    if model.strip() in valid_gemini_models:
        try:
            response = client.models.generate_content(
                model=model, 
                contents=[query,file]
            )
            return response.text
        except Exception as e:
            print(e)
    else:
        raise KeyError("Provide valid model")
    

client = genai.Client(api_key="AIzaSyCsBVgU7TANuDx3VvPfhhCujFwJdOC98eM")
myfile=client.files.upload(file="resume.pdf")
print(user_query("abs",client,"What is in this file?",myfile))

