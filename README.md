# Gen & Auto Data Analytics Portfolio

Reproducible, native-Python data auditing and schema-validated LLM extraction pipelines built for Windows environments where `pandas`/`numpy` DLL or Application Control blocks can interrupt batch runs.

## Architecture
- **Ingestion & Audit (`csv.DictReader`):** Row/column counts, missing-value audits, duplicate/cancellation checks without heavy binary dependencies.
- **Structured Extraction (`google-genai` + `pydantic`):** Slice-level analysis validated against fixed schemas.
- **Artifact Contract (`outputs/`):** Every dataset writes three files: `*_audit.json`, `*_insights.csv` (or `olist_review_insights.csv`), and `*_run_summary.json`.
- **SQL Companion Layer (`sql/`):** Reference SQL queries paired alongside automated audit outputs.

## Datasets & Results
| Dataset | Scale & Audit Highlights | Pipeline | Key Outputs |
| :--- | :--- | :--- | :--- |
| Olist | Orders & multilingual reviews (duplicate review IDs, high blank-comment rate) | `src/phase2_olist_pipeline.py` | `outputs/olist_audit.json`, `outputs/olist_review_insights.csv`, `outputs/olist_run_summary.json` |
| Superstore | Order/segment CSV audit & margin/discount signals | `src/phase3_superstore_pipeline.py` | `outputs/superstore_audit.json`, `outputs/superstore_insights.csv`, `outputs/superstore_run_summary.json` |
| Online Retail | 541,909 rows; 9,288 `C`-prefixed cancellations flagged | `src/phase4_online_retail_pipeline.py` | `outputs/online_retail_audit.json`, `outputs/online_retail_insights.csv`, `outputs/online_retail_run_summary.json` |
| Healthcare | 55,500 rows, 15 columns; cost-risk & readmission signals | `src/phase5_healthcare_pipeline.py` | `outputs/healthcare_audit.json`, `outputs/healthcare_insights.csv`, `outputs/healthcare_run_summary.json` |

## How to Run
1. Create and activate a virtual environment, then install `google-genai`, `pydantic`, and `python-dotenv`.
2. Add `GEMINI_API_KEY=...` to `.env`.
3. Place source CSVs in `data/raw/` (converting `.xlsx` to `.csv` first).
4. Run a pipeline:
   ```bash
   python src/phase3_superstore_pipeline.py
   