import csv
import glob
import json
import time
from collections import Counter
from pathlib import Path
from dotenv import load_dotenv
from google import genai
from pydantic import BaseModel, Field

load_dotenv()
client = genai.Client()

MODEL_NAME = "gemini-3.5-flash-lite"
OUT_DIR = Path("outputs")
OUT_DIR.mkdir(exist_ok=True)


class OnlineRetailSliceInsight(BaseModel):
    revenue_signal: str = Field(description="Strong Sales, Cancellation Drag, Invoice Anomaly, or Neutral")
    primary_driver: str = Field(description="Basket Size, Returns/Cancellations, Geographic Mix, or Pricing")
    recommended_action: str = Field(description="One concrete analyst action")


matches = sorted(glob.glob("data/raw/*retail*.csv"))
if not matches:
    raise FileNotFoundError("No *retail*.csv found in data/raw/. Convert Online Retail.xlsx first.")

src_path = Path(matches[0])
with src_path.open("r", encoding="utf-8", errors="replace") as f:
    reader = csv.DictReader(f)
    headers = reader.fieldnames or []
    rows = list(reader)

null_counts = {}
cancelled_rows = 0
for col in headers:
    missing = sum(1 for r in rows if not (r.get(col) or "").strip())
    if missing:
        null_counts[col] = missing

inv_col = next((c for c in headers if "invoice" in c.lower()), None)
if inv_col:
    cancelled_rows = sum(1 for r in rows if (r.get(inv_col) or "").strip().upper().startswith("C"))

audit = {
    "file": str(src_path),
    "rows": len(rows),
    "columns": len(headers),
    "headers": headers,
    "cancelled_invoice_rows": cancelled_rows,
    "null_counts": null_counts,
}
(OUT_DIR / "online_retail_audit.json").write_text(json.dumps(audit, indent=2), encoding="utf-8")
print(f"Saved -> outputs/online_retail_audit.json ({len(rows)} rows, {cancelled_rows} cancellations)")

slice_size = 50
slices = [rows[i : i + slice_size] for i in range(0, min(len(rows), 500), slice_size)]
schema_json = json.dumps(OnlineRetailSliceInsight.model_json_schema(), indent=2)

insights = []
errors = []

for idx, chunk in enumerate(slices, start=1):
    preview = json.dumps(chunk[:12], ensure_ascii=False)[:2500]
    prompt = (
        "You are a senior retail Data Analyst. Analyze this Online Retail transaction slice "
        "(note InvoiceNo starting with 'C' indicates cancellations) and return ONLY valid JSON "
        f"matching this schema (no markdown fences):\n{schema_json}\n\nSlice sample:\n{preview}"
    )
    parsed = None
    for attempt in range(2):
        try:
            resp = client.models.generate_content(model=MODEL_NAME, contents=prompt)
            raw = (resp.text or "").strip()
            if raw.startswith("```"):
                raw = raw.removeprefix("```json").removeprefix("```").removesuffix("```").strip()
            parsed = OnlineRetailSliceInsight.model_validate_json(raw)
            break
        except Exception as exc:
            if attempt == 1:
                errors.append({"slice": idx, "error": str(exc)})
    if parsed:
        rec = {"slice": idx, "rows_in_slice": len(chunk), **parsed.model_dump()}
        insights.append(rec)
        print(f"  [OK] slice {idx} | {rec['revenue_signal']} | {rec['primary_driver']}")
    else:
        print(f"  [ERR] slice {idx}")
    time.sleep(0.2)

out_csv = OUT_DIR / "online_retail_insights.csv"
if insights:
    with out_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(insights[0].keys()))
        writer.writeheader()
        writer.writerows(insights)

summary = {
    "model": MODEL_NAME,
    "dataset": src_path.name,
    "slices_processed": len(insights),
    "errors": len(errors),
    "signal_counts": dict(Counter(r["revenue_signal"] for r in insights)),
}
(OUT_DIR / "online_retail_run_summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
print(f"Done -> {out_csv} & outputs/online_retail_run_summary.json")
