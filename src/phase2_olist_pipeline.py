import csv
import json
import time
from pathlib import Path
from dotenv import load_dotenv
from google import genai
from pydantic import BaseModel, Field

load_dotenv()
client = genai.Client()

MODEL_NAME = "gemini-3.5-flash-lite"
RAW_DIR = Path("data/raw")
OUT_DIR = Path("outputs")
OUT_DIR.mkdir(exist_ok=True)


# 1. Pydantic schema tailored to Olist e-commerce reviews
class OlistReviewInsight(BaseModel):
    sentiment: str = Field(description="Positive, Neutral, or Negative")
    aspect: str = Field(description="Delivery, Product Quality, Wrong/Missing Item, Seller/Support, or Other")
    refund_or_churn_risk: str = Field(description="Low, Medium, or High")
    english_summary: str = Field(description="Short 1-sentence English summary of the review")


# 2. Pure-Python Data Quality Audit on raw Olist orders & reviews
orders_path = RAW_DIR / "olist_orders_dataset.csv"
reviews_path = RAW_DIR / "olist_order_reviews_dataset.csv"

order_ids = set()
dup_orders = 0
order_nulls = {}
order_rows = 0

with orders_path.open("r", encoding="utf-8") as f:
    reader = csv.DictReader(f)
    for row in reader:
        order_rows += 1
        oid = row["order_id"]
        if oid in order_ids:
            dup_orders += 1
        else:
            order_ids.add(oid)
        for col, val in row.items():
            if not val.strip():
                order_nulls[col] = order_nulls.get(col, 0) + 1

review_ids = set()
dup_reviews = 0
review_rows = 0
reviews_with_comments = []

with reviews_path.open("r", encoding="utf-8") as f:
    reader = csv.DictReader(f)
    for row in reader:
        review_rows += 1
        rid = row["review_id"]
        if rid in review_ids:
            dup_reviews += 1
        else:
            review_ids.add(rid)
        comment = (row.get("review_comment_message") or "").strip()
        if comment:
            reviews_with_comments.append(row)

audit = {
    "orders": {
        "rows": order_rows,
        "duplicate_order_ids": dup_orders,
        "null_counts": order_nulls,
    },
    "reviews": {
        "rows": review_rows,
        "duplicate_review_ids": dup_reviews,
        "reviews_with_comments": len(reviews_with_comments),
        "null_comment_pct": round((1 - len(reviews_with_comments) / review_rows) * 100, 2) if review_rows else 0,
    },
}

(OUT_DIR / "olist_audit.json").write_text(json.dumps(audit, indent=2), encoding="utf-8")
print("Saved data audit -> outputs/olist_audit.json")
print(json.dumps(audit, indent=2))

# 3. Sample 15 real written reviews (Portuguese comments translated + structured into English!)
sample_rows = reviews_with_comments[:15]
schema_json = json.dumps(OlistReviewInsight.model_json_schema(), indent=2)
results = []
errors = []

print(f"\nProcessing {len(sample_rows)} Olist reviews with {MODEL_NAME}...")

for row in sample_rows:
    review_id = row["review_id"]
    score = row["review_score"]
    comment = row["review_comment_message"].strip()[:800]

    prompt = (
        "You are a senior e-commerce Data Analyst. The customer review below may be in Portuguese. "
        "Translate/understand it and return ONLY valid JSON matching this schema (no markdown fences):\n"
        f"{schema_json}\n\n"
        f"Review score (1-5): {score}\n"
        f"Review comment: {comment}"
    )

    parsed = None
    for attempt in range(2):  # 1 try + 1 retry
        try:
            resp = client.models.generate_content(model=MODEL_NAME, contents=prompt)
            raw = (resp.text or "").strip()
            if raw.startswith("```"):
                raw = raw.removeprefix("```json").removeprefix("```").removesuffix("```").strip()
            parsed = OlistReviewInsight.model_validate_json(raw)
            break
        except Exception as exc:
            if attempt == 1:
                errors.append({"review_id": review_id, "error": str(exc)})

    if parsed:
        record = {
            "review_id": review_id,
            "order_id": row["order_id"],
            "review_score": score,
            **parsed.model_dump(),
        }
        results.append(record)
        print(f"  [OK] {review_id[:8]} | Score: {score} | {record['aspect']} | Risk: {record['refund_or_churn_risk']}")
    else:
        print(f"  [ERR] {review_id[:8]}")

    time.sleep(0.2)

# 4. Save structured insights and any errors
out_csv = OUT_DIR / "olist_review_insights.csv"
if results:
    with out_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(results[0].keys()))
        writer.writeheader()
        writer.writerows(results)

if errors:
    (OUT_DIR / "olist_errors.jsonl").write_text(
        "\n".join(json.dumps(e) for e in errors), encoding="utf-8"
    )

print(f"\nDone! Saved {len(results)}/{len(sample_rows)} insights -> {out_csv}")

from collections import Counter

if results:
    summary = {
        "model": MODEL_NAME,
        "dataset": "olist_order_reviews_dataset.csv",
        "rows_processed": len(results),
        "errors": len(errors),
        "sentiment_counts": dict(Counter(r["sentiment"] for r in results)),
        "aspect_counts": dict(Counter(r["aspect"] for r in results)),
        "risk_counts": dict(Counter(r["refund_or_churn_risk"] for r in results)),
    }
    (OUT_DIR / "olist_run_summary.json").write_text(
        json.dumps(summary, indent=2), encoding="utf-8"
    )
    print("\nRun Summary -> outputs/olist_run_summary.json")
    print(json.dumps(summary, indent=2))
    