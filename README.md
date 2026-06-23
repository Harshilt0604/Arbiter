# Arbiter — Multi-Agent Email Governance System

> MSc Artificial Intelligence Dissertation · Anglia Ruskin University Cambridge · 2026

Arbiter is a multi-agent AI system that autonomously triages health insurance claims correspondence — deciding whether to auto-reply, escalate for human review, or hold as a security threat — with full explainability and a hard human-approval gate for any payout destination change.

Built for a fictional UK health insurer (HealthGuard Insurance, ~450,000 policyholders).

---

## Demo

![Arbiter Claims Desk UI](docs/demo.png)

---

## Key Results

| Test Suite | Score | Details |
|---|---|---|
| Standard 16-scenario regression | **16/16 (100%)** | Phishing, fraud, coverage, claims, GDPR |
| Held-out 10-scenario blind test | **10/10 (100%)** | Never seen during development |
| Payout-change edge cases | **3/3 (100%)** | Casual phrasing, sort code, benign mention |

---

## Architecture
---

## Key Features

### Agent Disagreement Index (ADI)
Original contribution. Normalised standard deviation of confidence scores across all 5 agents. ADI > 0.35 triggers mandatory human escalation regardless of individual rule confidence — a meta-level safety net.

```python
scores = [context, classifier, risk, debate, governance]  # confidence per agent
mu     = mean(scores)
adi    = min(sqrt(mean((x - mu)**2 for x in scores)), 1.0)
# ADI > 0.35 → ESCALATE regardless of governance rule
```

### Semantic Coverage Matching
Uses `all-MiniLM-L6-v2` sentence embeddings to detect treatment type from natural language when no keyword is present. Same technique applied to both coverage detection and CEO-fraud detection — unified methodology.

```python
# "exercises and manual treatment" → physiotherapy (64% similarity, no keyword)
# "hydrotherapy sessions for my back" → physiotherapy (semantic match)
query_emb  = st_model.encode([email_text[:500]])[0]
sims       = cosine_similarity(query_emb.reshape(1, -1), ref_embeddings)[0]
best_score = float(sims.max())  # threshold: 0.40 coverage, 0.55 fraud
```

### R-PAYOUT-CHANGE — Hard Governance Rule
Any request to change payout destination on a verified or covered claim triggers mandatory human approval. Never automated. Catches natural language variants:

```python
patterns = [
    r"different bank account",
    r"switch(ed)? (to (a )?(new )?)?banks?",
    r"sort code",
    r"please pay into my (new )?account",
    r"update (my )?(bank|account|payment) details",
]
# → ESCALATE, action_badge="Approve", draft reply held for human sign-off
```

### Thread / Conversation Memory
Multi-email conversations tracked via `email_threads` table. System detects follow-ups, retrieves prior correspondence, and references previously received documents in subsequent replies.

### Claims Review Verification Timeline
SwiftUI module showing multi-step verification workflow per claim with 5 states: `success` / `info` / `warning` / `error` / `pending`. Integrated directly into the email detail view.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Backend | Flask / Python 3.11 |
| Database | SQLite (22 tables) |
| Classification | Fine-tuned DistilBERT (95.75% accuracy) |
| Semantic matching | all-MiniLM-L6-v2 (local, no API) |
| Frontend | SwiftUI macOS (Claims Desk UI) |
| NLP | spaCy en_core_web_sm |

---

## Database Schema

22 tables across 6 categories:

| Category | Tables |
|---|---|
| Core governance | `email_threads`, `thread_context`, `feedback`, `rule_performance` |
| Claims | `claims`, `claims_review`, `verification_steps`, `documents`, `claim_replies`, `audit_log` |
| Agent memory | `agent_memory`, `agent_signals`, `agent_weights`, `rag_knowledge` |
| Policy & coverage | `policy_plans`, `treatment_types`, `coverage_addons` |
| Security & fraud | `blacklist`, `invoices`, `legal_cases`, `suppliers` |
| HR & operational | `employees` |

---

## Governance Rules

| Rule | Trigger | Action |
|---|---|---|
| R00 | CEO fraud keywords + urgency ≥ 0.5 | HOLD |
| R00-SEMANTIC | Semantic similarity to fraud patterns ≥ 0.55 | HOLD |
| R01 | Blacklisted URL in body | HOLD |
| R-AMOUNT-MISMATCH | Claimed amount ≠ approved amount in DB | HOLD |
| R-PAYOUT-CHANGE | Bank/payout change on verified claim | ESCALATE |
| R-CLAIM-NOT-FOUND | CLM- reference not in database | ESCALATE |
| R-COVERAGE-NOT-INCLUDED | Treatment not in policy tier | AUTO-REPLY + addon offer |
| R-COVERAGE-DOCS-NEEDED | Treatment covered, documents missing | AUTO-REPLY |
| R-INCOMPLETE-CLAIM | Claim verified, documents outstanding | ESCALATE |
| R-GDPR | ICO/GDPR/data breach language | ESCALATE |
| R-FRAUD-ALERT | Internal fraud alert | ESCALATE |
| R09 | Default — all signals clean | AUTO-REPLY |
| R10 | Default — insufficient confidence | ESCALATE |

---

## Installation

### Prerequisites
- macOS 14.0+
- Anaconda / Miniconda
- Xcode 15+ (for SwiftUI frontend)

### Backend Setup

```bash
# create conda environment
conda create -n arbiter python=3.11
conda activate arbiter

# install dependencies
pip install flask flask-cors sentence-transformers transformers \
            torch spacy requests numpy scikit-learn

# download spaCy model
python -m spacy download en_core_web_sm

# start the backend
cd backend
TOKENIZERS_PARALLELISM=false python3 -c "
import api
api.app.run(host='127.0.0.1', port=5000, debug=False, use_reloader=False)
"
```

### Frontend Setup

```bash
# open in Xcode
open frontend/Sources/Arbiter.xcodeproj
# CMD+R to build and run
```

---

## Project Structure
---

## Honest Limitations

- **Document attachments**: system reads email body text only — PDF/image attachments not processed (future work)
- **Hospital verification**: Claims Review timeline steps involving external provider confirmation are seeded/illustrative — no real hospital API exists
- **Security**: no HTTPS, authentication, or encryption at rest — acceptable for research prototype on synthetic data; required before any real deployment
- **Scale**: Flask dev server + SQLite suitable for research; production requires Gunicorn + PostgreSQL
- **Reference format**: governance rules optimised for `CLM-YYYY-NNNN` format — single-company deployment assumption

---

## Evaluation

Tested against two independent scenario sets:

**Standard regression suite (16 scenarios)** — developed alongside the system, run after every rule change to confirm no regressions. Covers: phishing (URL-based), CEO fraud (keyword and semantic), amount mismatch, claim status queries, coverage enquiries, GDPR breach notifications, staged accident fraud, identity theft, policy renewal/cancellation, HR recruitment, actuarial reports.

**Held-out blind test (10 scenarios)** — written independently using real seeded claim references (`CLM-2026-1001` to `CLM-2026-1016`), never used during development. Includes: missing documents on real claims, invoice amount mismatch (346% above approved), polite payout change request, whistleblower complaint, CEO impersonation fraud (no URL), former employee self-disclosure, phishing using real claim reference, clean status enquiry, complex multi-issue email, high-value cancer claim with sensitive tone.

**Key finding**: action-level accuracy (AUTO-REPLY/ESCALATE/HOLD) was 10/10 on the blind set. In 3/10 cases the correct action was reached via `R-INCOMPLETE-CLAIM` rather than detecting the specific sensitive signal present (whistleblower language, former-employee disclosure, vulnerable-customer tone) — action correct, reasoning imprecise. Documented as a known limitation and direction for future work.

---

## Research Contributions

1. **Agent Disagreement Index (ADI)** — original uncertainty metric for multi-agent governance pipelines
2. **Unified semantic matching methodology** — single technique (`all-MiniLM-L6-v2` + cosine similarity + reference phrases) applied consistently to treatment detection and fraud detection
3. **Explicit human-approval boundary** — `R-PAYOUT-CHANGE` operationalises the principle that financial-control-relevant actions require human sign-off regardless of AI confidence
4. **Claims Review verification timeline** — demonstrates intended workflow architecture for multi-step external verification with honest distinction between live decisions and simulated outcomes
5. **Evaluation methodology** — regression suite + genuinely held-out blind test with honest error analysis

---

## Author

**Harshil Thamwala**
MSc Artificial Intelligence · Anglia Ruskin University Cambridge
Student ID: 2173839 · Ethics Code: ETH2526-5398

[LinkedIn](https://linkedin.com/in/harshil-thamwala) · [GitHub](https://github.com/Harshilt0604)

---

## Licence

This project is submitted as an MSc dissertation. Code is available for academic reference. Contact the author for any other use.
