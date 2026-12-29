import json
from dotenv import load_dotenv
from google import genai
from pydantic import BaseModel, Field

load_dotenv()
client = genai.Client()


class AnalyticsSummary(BaseModel):
    headline: str = Field(description="One-line executive takeaway")
    key_risks: list[str] = Field(description="Top 2-3 business risks")
    recommended_actions: list[str] = Field(description="Next concrete steps for the team")


raw_note = """
Q3 churn jumped from 18% to 24% among month-to-month customers after the $5 price hike.
Annual plan retention held steady at 94%. Support tickets mentioning 'billing' rose 40%.
"""

schema_json = json.dumps(AnalyticsSummary.model_json_schema(), indent=2)
prompt = (
    "Return ONLY valid JSON matching this schema (no markdown fences):\n"
    f"{schema_json}\n\nNote:\n{raw_note}"
)

response = client.models.generate_content(
    model="gemini-3.5-flash-lite",
    contents=prompt,
)

raw_text = (response.text or "").strip()
if raw_text.startswith("```"):
    raw_text = raw_text.removeprefix("```json").removeprefix("```").removesuffix("```").strip()

parsed = AnalyticsSummary.model_validate_json(raw_text)
print(parsed.model_dump_json(indent=2))

from pathlib import Path

out_dir = Path("outputs")
out_dir.mkdir(exist_ok=True)
(out_dir / "q3_summary.json").write_text(
    parsed.model_dump_json(indent=2),
    encoding="utf-8",
)
print("\nSaved to outputs/q3_summary.json")



