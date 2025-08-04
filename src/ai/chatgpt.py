from openai import OpenAI

client = OpenAI(api_key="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")

response = client.chat.completions.create(
    model="gpt-4.1-nano",
    messages=[
        {"role":"system", "content":"You are a helpful assistant"},
        {"role":"user","content":"Hello"},
    ],
    stream=False
)

print(response.choices[0].message.content)