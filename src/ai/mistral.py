from mistralai import Mistral

# Initialize the client
client = Mistral("lHthCLoXDUTQgQN383NJTkmEIqzz7Dko")

myfile=client.files.upload(
    file={
        "file_name": "resume.pdf",
        "content": open("resume.pdf", "rb"),
    },
    purpose="ocr"
)
signed_url=client.files.get_signed_url(file_id=myfile.id)
print(signed_url)

# Define the messages
inputs = [
    {"role":"system","content":"You are a helpful assistant"},
    {"role": "user", 
     "content": [
        {
            "type":"text",
            "text":"What is in this file?"
        },
        {
            "type":"document_url",
            "document_url":signed_url.url
        }
    ]
     
    },
   
]

# Define completion arguments
completion_args = {
    "temperature": 0.7,
    "max_tokens": 2048,
    "top_p": 1
}

# Define tools if any
tools = []

try:
    res=client.chat.complete(
        model="mistral-small-latest",
        
        messages=inputs
    )
    # Make the API call
    # response = client.beta.conversations.start_stream(
    #     inputs=inputs,
    #     model="mistral-tiny",
    #     instructions="""""",
    #     completion_args=completion_args,
    #     tools=tools,
    # )
    
    # # Process the stream
    # for chunk in response:
    #     print(chunk)
    print(res.choices[0].message.content)
except Exception as e:
    print(f"Error: {str(e)}")