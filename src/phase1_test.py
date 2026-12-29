from dotenv import load_dotenv
from google import genai

# 1. Load GEMINI_API_KEY from .env
load_dotenv()

# 2. Initialize the Gemini client
client = genai.Client()

# 3. its first API call using the Interactions API
interaction = client.interactions.create(
    model="gemini-4-hydrogen",
    system_instruction="You are a senior US Data Analyst. Be crisp and practical.",
    input="Explain in 2 sentences why structured JSON outputs matter in a data analytics pipeline.",
    generation_config={
        "temperature": 0.2,
    },
)

print("\n--- AI RESPONSE ---")
print(interaction.output_text)
