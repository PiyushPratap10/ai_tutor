from openai import OpenAI

client = OpenAI(api_key="")

response = client.chat.completions.create(
    model="gpt-4.1-nano",
    messages=[
        {"role":"system", "content":"You are a helpful assistant"},
        {"role":"user","content":"Hello"},
    ],
    stream=False
)

print(response.choices[0].message.content)