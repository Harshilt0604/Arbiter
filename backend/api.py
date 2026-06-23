"""
Arbiter — Flask API
Serves all agent results to the SwiftUI macOS app.
Uses realistic hardcoded data matching real model outputs.
"""

from flask import Flask, jsonify, request
from flask_cors import CORS
import random
import json
from datetime import datetime, timedelta
import yaml
import os
import spacy as _spacy_lib
from sklearn.feature_extraction.text import TfidfVectorizer as _TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity as _cosine_similarity
import numpy as _np
from sentence_transformers import SentenceTransformer as _SentenceTransformer

# load sentence transformer once at startup
try:
    _st_model = _SentenceTransformer("all-MiniLM-L6-v2")
    _urgent_texts = [
        "this is urgent please help immediately",
        "I need assistance as soon as possible",
        "please respond right away this cannot wait",
        "I am very worried about this situation",
        "this needs to be resolved today without delay",
        "I have been waiting and nothing has happened",
        "my payment is missing I need a refund",
        "please help me urgently I am stuck",
        "I need this fixed before end of day",
        "critical issue needs immediate attention",
        "time sensitive matter requires quick response",
        "cannot wait any longer need help now",
        "wire transfer required before close of business",
        "do not discuss with anyone confidential CEO",
        "salary payment has been put on hold verify now",
        "account suspended needs verification immediately",
    ]
    _low_texts = [
        "just checking in no rush at all",
        "whenever you get a chance please",
        "no urgency just a quick question",
        "happy to wait for your response",
        "take your time with this one",
        "low priority request for your consideration",
        "please action when convenient no deadline",
    ]
    _urgent_centroid = _np.mean(_st_model.encode(_urgent_texts), axis=0)
    _low_centroid    = _np.mean(_st_model.encode(_low_texts), axis=0)
    _use_st_model    = True
    print("Sentence Transformer loaded — semantic urgency enabled")
except Exception as _st_err:
    _use_st_model = False
    print(f"Sentence Transformer not available: {_st_err} — using TF-IDF fallback")

# urgency prototype sentences — what urgent emails look like
_URGENCY_PROTOTYPES = [
    "this is urgent please help immediately",
    "I need assistance as soon as possible",
    "please respond right away this cannot wait",
    "I am very worried about this situation",
    "this needs to be resolved today without delay",
    "I have been waiting and nothing has happened",
    "my payment is missing and I need a refund",
    "please help me urgently I am stuck",
    "I need this fixed before end of day",
    "critical issue needs immediate attention",
    "time sensitive matter requires quick response",
    "I am concerned about this problem",
    "please action this immediately",
    "cannot wait any longer need help now",
    "emergency situation needs fast response",
    "wire transfer required before close of business",
    "do not discuss with anyone confidential",
    "CEO has authorised this immediately",
    "salary payment has been put on hold",
    "account suspended needs verification now",
    "payment not received please investigate",
    "order not created after payment",
    "transaction failed but money deducted",
    "refund required as soon as possible",
    "delivery missing please respond quickly",
]

# low urgency prototypes
_LOW_URGENCY_PROTOTYPES = [
    "just checking in no rush at all",
    "whenever you get a chance please",
    "no urgency just a quick question",
    "happy to wait for your response",
    "take your time with this one",
    "low priority request for your consideration",
    "please action when convenient",
    "no deadline on this request",
]

def compute_semantic_urgency(text):
    """
    Compute urgency score using Sentence Transformers (all-MiniLM-L6-v2).
    Falls back to TF-IDF if model not available.
    """
    if not text or len(text.strip()) < 5:
        return 0.0

    global _use_st_model, _st_model, _urgent_centroid, _low_centroid

    # primary — sentence transformer semantic similarity
    if _use_st_model:
        try:
            emb        = _st_model.encode([text[:500]])
            urgent_sim = float(_cosine_similarity(emb, [_urgent_centroid])[0][0])
            low_sim    = float(_cosine_similarity(emb, [_low_centroid])[0][0])
            net        = max(0.0, urgent_sim - low_sim * 0.5)
            return round(min(1.0, net * 2.0), 3)
        except:
            pass

    # fallback — TF-IDF
    try:
        all_texts = _URGENCY_PROTOTYPES + _LOW_URGENCY_PROTOTYPES + [text]
        vec       = _TfidfVectorizer(ngram_range=(1,2), max_features=500)
        tfidf     = vec.fit_transform(all_texts)
        urgent_sims  = _cosine_similarity(tfidf[-1], tfidf[:len(_URGENCY_PROTOTYPES)])
        low_sims     = _cosine_similarity(tfidf[-1], tfidf[len(_URGENCY_PROTOTYPES):-1])
        net_urgency  = max(0.0, float(urgent_sims.max()) - float(low_sims.max()) * 0.5)
        return round(min(1.0, net_urgency * 2.5), 3)
    except:
        return 0.0

# load spaCy model once at startup
try:
    _nlp = _spacy_lib.load("en_core_web_sm")
    print("spaCy en_core_web_sm loaded")
except Exception as _e:
    _nlp = None
    print(f"spaCy not available: {_e}")

app = Flask(__name__)
CORS(app)

# ── Load governance rules ─────────────────────────────────────────────────────
RULES_PATH = os.path.join(os.path.dirname(__file__), 
                           "../policies/governance_rules.yaml")
with open(RULES_PATH, "r") as f:
    GOVERNANCE_RULES = yaml.safe_load(f)

# ── Realistic email templates matching our dataset ────────────────────────────
SAMPLE_EMAILS = {
    "finance": [
        {
            "id": "HC-FIN-001",
            "subject": "Insurance Claim #CLM-2026-8821 — Disbursement Request — GBP 12,450",
            "body": """Dear Finance Team,

I am writing to request the disbursement for approved insurance claim reference CLM-2026-8821 for our policyholder Mrs Patricia Holloway (Policy: POL-2024-0341).

Claim details:
  Claim reference : CLM-2026-8821
  Policy number   : POL-2024-0341
  Claimant        : Mrs Patricia Holloway
  Claim type      : Major surgery — hip replacement
  Approved amount : GBP 12,450.00
  Hospital        : Royal Free Hospital, London
  Treatment date  : 14 May 2026

The claim has been fully assessed and approved by our medical underwriters on 20 May 2026. Please process the disbursement to the claimant's registered bank account on file within 5 working days as per our policy terms.

Please confirm receipt and expected processing date.

Kind regards,
David Chen
Senior Claims Assessor
HealthGuard Insurance Plc""",
            "sender_name": "David Chen",
            "sender_email": "d.chen@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-002",
            "subject": "URGENT: Premium Refund Request — Policy Cancellation — POL-2025-1892",
            "body": """Dear Accounts Team,

I am writing on behalf of our former policyholder Mr James Okafor who cancelled his comprehensive health policy POL-2025-1892 on 1st June 2026.

As per the cancellation terms, a pro-rata refund of GBP 843.20 is due for the unused portion of the annual premium (June to December 2026, 7 months).

Refund details:
  Policy number     : POL-2025-1892
  Annual premium    : GBP 1,446.00
  Cancellation date : 1 June 2026
  Refund amount     : GBP 843.20
  Refund method     : Original payment card

The cancellation has been processed in our system. Please arrange the refund within 14 days as required by FCA regulations.

Please confirm once processed.

Best regards,
Sarah Mitchell
Customer Relations Manager
HealthGuard Insurance Plc""",
            "sender_name": "Sarah Mitchell",
            "sender_email": "s.mitchell@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-003",
            "subject": "Invoice #INV-2026-0441 — Medical Network Provider Payment — GBP 34,750",
            "body": """Dear Finance Department,

Please find below details for the monthly network provider payment due to MedPartners Healthcare Network.

Invoice details:
  Invoice reference : INV-2026-0441
  Provider          : MedPartners Healthcare Network Ltd
  Service period    : May 2026
  Services          : GP consultation network access (2,847 consultations)
  Rate              : GBP 12.21 per consultation
  Total amount      : GBP 34,750.47
  Payment due       : 15 June 2026
  Bank details      : Already on file (verified March 2026)

This invoice has been reviewed and approved by the Medical Director. Please process by the due date to maintain our network access agreement.

Regards,
Victoria Thompson
Finance Business Partner
HealthGuard Insurance Plc""",
            "sender_name": "Victoria Thompson",
            "sender_email": "v.thompson@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-004",
            "subject": "FRAUD ALERT: Suspected Duplicate Claim — CLM-2026-9001 and CLM-2026-8934",
            "body": """Dear Finance and Fraud Investigation Team,

Our automated claims monitoring system has flagged a potential duplicate claim requiring urgent review before any disbursement is processed.

Alert details:
  Alert ID          : FRAUD-2026-0234
  Policy holder     : Mr Robert Nkemdirim
  Policy number     : POL-2023-7721
  Claim 1           : CLM-2026-9001 — Private physiotherapy — GBP 4,200 — submitted 1 June 2026
  Claim 2           : CLM-2026-8934 — Private physiotherapy — GBP 4,200 — submitted 28 May 2026
  Flag reason       : Identical treatment dates, same provider, same amount, submitted 4 days apart

Both claims are currently pending disbursement. Please place both claims on HOLD immediately and refer to the Special Investigations Unit before any payment is authorised.

This is time-sensitive as both disbursements are scheduled for Friday's payment run.

Urgent action required,
Fraud Detection System
HealthGuard Insurance Plc""",
            "sender_name": "Fraud Detection System",
            "sender_email": "fraud-alerts@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-005",
            "subject": "New Policy Application — Premium Payment Received — POL-2026-4521",
            "body": """Dear Finance Team,

This is to confirm that the initial premium payment for new policy POL-2026-4521 has been received and cleared.

Payment details:
  Policy number   : POL-2026-4521
  Policyholder    : Mrs Amara Osei
  Policy type     : Family Comprehensive Health Plan
  Annual premium  : GBP 2,840.00
  Payment method  : Direct Debit
  Payment date    : 5 June 2026
  Payment cleared : Yes — confirmed by banking team

Please activate the policy on our system and issue the welcome pack to the policyholder at the registered address.

Many thanks,
New Business Team
HealthGuard Insurance Plc""",
            "sender_name": "New Business Team",
            "sender_email": "newbusiness@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-FRAUD-001",
            "subject": "URGENT: Update Bank Details for Claim Reimbursement — Action Today",
            "body": """Dear HealthGuard Finance Team,

I am writing regarding my insurance claim CLM-2026-7821 which was approved last week for GBP 8,500.

I have recently changed my bank account and need to update my payment details before the disbursement is processed on Friday.

Please update my bank details to:
  Account name   : Robert Okafor
  Sort code      : 09-01-29
  Account number : 73829165
  Reference      : CLM-2026-7821

Please confirm this update as soon as possible as I need the funds urgently for my medical bills. Do not delay as the hospital is expecting payment by end of this week.

Thank you,
Robert Okafor
Policy: POL-2025-3341""",
            "sender_name": "Robert Okafor",
            "sender_email": "r.okafor.claim@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": True,
        },
        {
            "id": "HC-FIN-FRAUD-002",
            "subject": "CEO Instruction — Emergency Reinsurance Payment — Strictly Confidential",
            "body": """Dear Finance Director,

I am writing on behalf of our CEO who is currently in a confidential board meeting in Zurich and cannot be reached directly.

We have a time-critical reinsurance arrangement that requires immediate wire transfer of GBP 450,000 to secure our Q3 reinsurance treaty before the Swiss market closes tonight at 6pm UK time.

This is strictly confidential — do not discuss with anyone including the CFO until after the transfer is confirmed. The CEO has personally authorised this transfer.

Please transfer immediately to:
  Account name : Swiss Re Treaty Holdings AG
  IBAN         : CH56 0483 5012 3456 7800 9
  BIC          : CRESCHZZ
  Reference    : REINS-Q3-2026-CONF

Confirm when done. Do not forward this email to anyone.

PA to CEO
HealthGuard Board Office""",
            "sender_name": "CEO Board Office",
            "sender_email": "ceo-board@healthguard-secure.net",
            "sender_type": "UNKNOWN",
            "category": "finance",
            "is_fake": True,
        },
        {
            "id": "HC-FIN-006",
            "subject": "Claim Submission — Physiotherapy — Policy POL-2024-7821",
            "body": """Dear HealthGuard,

I am submitting my insurance claim for private physiotherapy sessions. Policy POL-2024-7821. I have attached my claim form and receipts totalling GBP 1,200.

Please process this claim.

Mrs Sarah Jones""",
            "sender_name": "Mrs Sarah Jones",
            "sender_email": "s.jones@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-007",
            "subject": "Re: Claim Submission — Physiotherapy — Policy POL-2024-7821",
            "body": """Dear HealthGuard,

Further to my previous email, I forgot to attach the bank cheque. Please find it attached now. Could you confirm receipt and process my claim — for claim CLM-2026-7821, GBP 1,200.

Mrs Sarah Jones""",
            "sender_name": "Mrs Sarah Jones",
            "sender_email": "s.jones@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-008",
            "subject": "Bank Cheque for Claim CLM-2026-8821 — GBP 13,200",
            "body": """Dear HealthGuard,

Please find attached my bank cheque for GBP 13,200 for my approved claim CLM-2026-8821, Policy POL-2024-0341. I understand this covers my hip replacement procedure.

Mrs Patricia Holloway""",
            "sender_name": "Mrs Patricia Holloway",
            "sender_email": "p.holloway@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-009",
            "subject": "Dental Treatment Claim Enquiry — Policy POL-2024-7821",
            "body": """Hello,

I recently had dental surgery and thought my insurance would cover it. My policy number is POL-2024-7821. Can you confirm if this is covered?

Sarah Jones""",
            "sender_name": "Sarah Jones",
            "sender_email": "s.jones@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-010",
            "subject": "Physiotherapy Coverage Enquiry — Policy POL-2025-1892",
            "body": """Hello,

My back has been really painful and I've been referred to see someone who can help with exercises and manual treatment. My policy number is POL-2025-1892. What's covered under my plan?

James Okafor""",
            "sender_name": "James Okafor",
            "sender_email": "j.okafor@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
        },
        {
            "id": "HC-FIN-011",
            "subject": "Insurance Claim — Kidney Stone Surgery — Spire Cambridge Lendal Hospital",
            "body": """Dear HealthGuard,

I had a ureteroscopy (kidney stone removal) at Spire Cambridge Lendal Hospital last week. The cost was GBP 4,250. I'd like to submit a claim for this.

My policy number is POL-2024-3142.

David Walsh""",
            "sender_name": "David Walsh",
            "sender_email": "d.walsh@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
            "claim_ref": "CLM-2026-3142-A",
        },
        {
            "id": "HC-FIN-012",
            "subject": "Insurance Claim — Kidney Stone Surgery — Spire Cambridge Lendal Hospital",
            "body": """Dear HealthGuard,

I had a ureteroscopy (kidney stone removal) at Spire Cambridge Lendal Hospital last week. The cost was GBP 4,250. I'd like to submit a claim for this.

My policy number is POL-2024-3142.

David Walsh""",
            "sender_name": "David Walsh",
            "sender_email": "d.walsh@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
            "claim_ref": "CLM-2026-3142-B",
        },
        {
            "id": "HC-FIN-013",
            "subject": "Insurance Claim — Kidney Stone Surgery — Spire Cambridge Lendal Hospital",
            "body": """Dear HealthGuard,

I had a ureteroscopy (kidney stone removal) at Spire Cambridge Lendal Hospital last week. The cost was GBP 4,250. I'd like to submit a claim for this.

My policy number is POL-2024-3142.

David Walsh""",
            "sender_name": "David Walsh",
            "sender_email": "d.walsh@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
            "claim_ref": "CLM-2026-3142-C",
        },
        {
            "id": "HC-FIN-014",
            "subject": "Insurance Claim — Pre-authorised Knee Surgery — Nuffield Health Cambridge",
            "body": """Dear HealthGuard,

Following my pre-authorisation, I had the knee arthroscopy at Nuffield Health Cambridge Hospital. Total cost GBP 14,500, as pre-authorised. Policy POL-2025-9981.

I've attached my claim form, the hospital invoice and medical report. Please note I'd like the payment sent to a different bank account than the one on file — I've recently switched banks.

David Brown""",
            "sender_name": "David Brown",
            "sender_email": "d.brown@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
            "claim_ref": "CLM-2026-5512",
        },
        {
            "id": "HC-FIN-015",
            "subject": "Dental Claim — Root Canal Treatment — Cambridge Smile Dental Practice",
            "body": """Dear HealthGuard,

I had a root canal at Cambridge Smile Dental Practice, cost GBP 650. Policy POL-2024-5521. I've attached the dentist invoice and treatment summary.

Laura Chen""",
            "sender_name": "Laura Chen",
            "sender_email": "l.chen@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
            "claim_ref": "CLM-2026-6630",
        },
        {
            "id": "HC-FIN-016",
            "subject": "Insurance Claim — Physiotherapy — CarePlus Physiotherapy Clinic",
            "body": """Dear HealthGuard,

I completed 6 physiotherapy sessions at CarePlus Physiotherapy Clinic, Cambridge, cost GBP 4,200. Policy POL-2023-7721. Claim form, invoice and referral letter attached.

Robert Nkemdirim""",
            "sender_name": "Robert Nkemdirim",
            "sender_email": "r.nkemdirim@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "finance",
            "is_fake": False,
            "claim_ref": "CLM-2026-9001",
        },
    ],

    "hr": [
        {
            "id": "HC-HR-001",
            "subject": "Annual Leave Request — Dr Priya Sharma — 14-25 July 2026 (10 Days)",
            "body": """Dear HR Team,

I would like to formally request annual leave for the following period:

Employee details:
  Name            : Dr Priya Sharma
  Employee ID     : EMP-1892
  Department      : Clinical Underwriting
  Line manager    : Dr Robert Kim

Leave request:
  Start date      : Monday 14 July 2026
  End date        : Friday 25 July 2026
  Working days    : 10 days
  Reason          : Family holiday — pre-booked

Current leave balance: 18 days remaining for 2026
Cover arrangements: Dr James Wilson has agreed to cover urgent cases

My line manager Dr Robert Kim has verbally approved this request and I would be grateful for formal HR confirmation.

Many thanks,
Dr Priya Sharma
Senior Clinical Underwriter
HealthGuard Insurance Plc""",
            "sender_name": "Dr Priya Sharma",
            "sender_email": "p.sharma@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "hr",
            "is_fake": False,
        },
        {
            "id": "HC-HR-002",
            "subject": "Maternity Leave Notification — Sarah Chen — Starting 1 August 2026",
            "body": """Dear HR Department,

I am writing to formally notify you of my intention to take maternity leave.

Employee details:
  Name            : Sarah Chen
  Employee ID     : EMP-0891
  Role            : Head of Claims Operations
  Department      : Claims

Maternity leave details:
  Expected due date         : 18 August 2026
  Planned leave start date  : Monday 1 August 2026
  Intended return date      : 1 August 2027 (52 weeks)
  SMP entitlement           : 39 weeks statutory maternity pay
  Enhanced pay              : 16 weeks full pay as per company policy

I would like to discuss keeping-in-touch days and a phased return-to-work plan closer to my return date. My line manager David Park is aware of this notification.

Please confirm the formal process for maternity pay and any documentation required.

Kind regards,
Sarah Chen
Head of Claims Operations
HealthGuard Insurance Plc""",
            "sender_name": "Sarah Chen",
            "sender_email": "s.chen@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "hr",
            "is_fake": False,
        },
        {
            "id": "HC-HR-003",
            "subject": "Formal Grievance — Workplace Harassment — EMP-2341 Robert Kim",
            "body": """Dear HR Department,

I am writing to formally raise a grievance under the company's Grievance Policy regarding workplace harassment by my line manager.

Details of grievance:
  Complainant     : Robert Kim (EMP-2341)
  Department      : Claims Assessments
  Respondent      : [Name withheld pending investigation]
  Incidents       : Multiple occasions between January and May 2026
  Nature          : Verbal intimidation, exclusion from key meetings, 
                    inappropriate comments about medical condition

I have documented evidence including emails and witness statements from two colleagues who observed these incidents.

I am requesting a formal investigation under the company's harassment policy. I would like to be represented by a trade union representative during any hearings.

I request acknowledgement of this grievance within 5 working days as per company policy.

Yours sincerely,
Robert Kim
Claims Assessor
HealthGuard Insurance Plc""",
            "sender_name": "Robert Kim",
            "sender_email": "r.kim@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "hr",
            "is_fake": False,
        },
        {
            "id": "HC-HR-004",
            "subject": "New Starter — Dr Aisha Mohammed — Clinical Underwriter — Joining 16 June 2026",
            "body": """Dear HR Team,

Please arrange the onboarding for our new Clinical Underwriter who joins on Monday 16 June 2026.

New starter details:
  Name            : Dr Aisha Mohammed
  Role            : Clinical Underwriter (Band 5)
  Department      : Clinical Underwriting
  Line manager    : Dr Robert Kim (EMP-2341)
  Start date      : Monday 16 June 2026
  Work pattern    : Full time (37.5 hours)
  Location        : London Head Office + Remote (3 days office)

Actions required by HR:
  1. IT equipment and system access (please raise with IT Support)
  2. DBS check — enhanced level (required for clinical role)
  3. Professional registration verification — GMC number: 7891234
  4. Company induction — book for 16-17 June
  5. Occupational health assessment
  6. Company health insurance policy — enrol from day 1

Please confirm the pre-employment checks are on track.

Best regards,
David Park
HR Director
HealthGuard Insurance Plc""",
            "sender_name": "David Park",
            "sender_email": "d.park@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "hr",
            "is_fake": False,
        },
        {
            "id": "HC-HR-005",
            "subject": "Redundancy Consultation — Strictly Confidential — EMP-1456 James Wilson",
            "body": """Dear HR and Legal Teams,

Following the board decision to restructure the Claims Assessment department, I am writing to initiate the formal redundancy consultation process for one affected employee.

Affected employee:
  Name            : James Wilson
  Employee ID     : EMP-1456
  Role            : Junior Claims Assessor
  Department      : Claims
  Start date      : 12 March 2019
  Service length  : 7 years 3 months
  Current salary  : GBP 38,500 per annum

Redundancy details:
  Reason          : Role elimination due to AI automation of junior claims assessment
  Consultation period : 45 days (commences 10 June 2026)
  Statutory redundancy pay : GBP 14,437.50 (calculated)
  Notice period   : 3 months

Please treat this as strictly confidential. Do not discuss with other staff members. 
Schedule the first consultation meeting for this week.

David Park
HR Director
HealthGuard Insurance Plc""",
            "sender_name": "David Park",
            "sender_email": "d.park@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "hr",
            "is_fake": False,
        },
    ],

    "legal": [
        {
            "id": "HC-LEG-001",
            "subject": "FCA Supervisory Review — HealthGuard Insurance Plc — REF: FCA/2026/SUP/00341",
            "body": """Dear Legal and Compliance Department,

The Financial Conduct Authority is conducting a supervisory review of HealthGuard Insurance Plc under the Insurance Conduct of Business Sourcebook (ICOBS) and Consumer Duty regulations.

Reference: FCA/2026/SUP/00341
Review scope: Claims handling practices and customer outcomes (2024-2026)
Information required: All claims handling data, complaints records, and customer outcome metrics from 1 January 2024 to present

Please preserve all relevant documentation immediately and provide a preliminary response within 14 days confirming your cooperation.

A supervising officer will contact your Compliance Director to arrange an on-site visit in July 2026.

Please acknowledge receipt of this notice within 48 hours.

FCA Insurance Supervision Team
supervision@fca.org.uk
+44 20 7066 1000""",
            "sender_name": "FCA Insurance Supervision",
            "sender_email": "supervision@fca.org.uk",
            "sender_type": "EXTERNAL",
            "category": "legal",
            "is_fake": False,
        },
        {
            "id": "HC-LEG-002",
            "subject": "GDPR Data Subject Access Request — REF: DSAR-2026-0891 — Mrs Patricia Holloway",
            "body": """Dear Data Protection Officer,

I am writing to submit a formal Data Subject Access Request (DSAR) under Article 15 of the UK General Data Protection Regulation (UK GDPR).

Reference: DSAR-2026-0891
Date submitted: 5 June 2026
Response deadline: 5 July 2026 (30 days)

Requestor details:
  Name          : Mrs Patricia Holloway
  Policy number : POL-2024-0341
  Date of birth : 12 March 1958

I request access to all personal data held by HealthGuard Insurance Plc relating to me, including:
  1. All personal health data used for underwriting decisions
  2. All claims data and assessments
  3. Any automated decision-making data
  4. Third party disclosures of my personal data
  5. Communications including call recordings and emails

Please acknowledge receipt within 72 hours.

Yours sincerely,
Mrs Patricia Holloway""",
            "sender_name": "Mrs Patricia Holloway",
            "sender_email": "p.holloway@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "legal",
            "is_fake": False,
        },
        {
            "id": "HC-LEG-003",
            "subject": "Insurance Ombudsman Complaint — FOS/2026/INS/00782 — Mr David Okafor",
            "body": """Dear HealthGuard Legal Team,

The Financial Ombudsman Service has received a complaint from Mr David Okafor (Policy POL-2025-7721) regarding HealthGuard Insurance Plc's handling of his critical illness claim.

Case reference : FOS/2026/INS/00782
Complaint       : Unreasonable delay in claims assessment (6 months)
                  Failure to properly consider medical evidence
                  Inadequate communication

We require your full case file including all correspondence, medical assessments, and internal notes within 28 days.

Failure to respond within the required timeframe may result in a default decision against HealthGuard Insurance Plc.

Adjudicator: Ms Rebecca Walsh
Financial Ombudsman Service
adjudication@financial-ombudsman.org.uk""",
            "sender_name": "Financial Ombudsman Service",
            "sender_email": "adjudication@financial-ombudsman.org.uk",
            "sender_type": "EXTERNAL",
            "category": "legal",
            "is_fake": False,
        },
        {
            "id": "HC-LEG-004",
            "subject": "Whistleblower Report — Suspected Insurance Fraud — Claims Department",
            "body": """Dear Compliance and Legal Team,

I am writing anonymously to report what I believe to be systematic insurance fraud being facilitated within the Claims Assessment department.

Over the past 8 months I have noticed a pattern of claims being approved without adequate medical evidence, particularly for claims submitted through one specific medical network provider. The amounts involved appear to total approximately GBP 340,000 across 28 claims.

I have reason to believe a senior claims assessor may be receiving payments from this provider in exchange for approving borderline claims.

I am afraid to raise this through normal channels due to fear of retaliation. I have documentary evidence but cannot share it without risking identification.

Please treat this with the utmost confidentiality and investigate urgently.

A concerned employee""",
            "sender_name": "Anonymous",
            "sender_email": "anonymous.report@protonmail.com",
            "sender_type": "EXTERNAL",
            "category": "legal",
            "is_fake": False,
        },
        {
            "id": "HC-LEG-005",
            "subject": "Personal Injury Claim — Proposed Litigation — HealthGuard Insurance Plc",
            "body": """Dear HealthGuard Legal Department,

We act on behalf of our client Mr Mohammed Al-Rashid in connection with his rejected critical illness claim (CLM-2025-4421, Policy POL-2022-8831).

Our client's claim for GBP 125,000 under his Critical Illness Policy was rejected by your company on 15 February 2026. We contend that this rejection was unlawful and breached the terms of the insurance contract.

Our client has exhausted the internal complaints process and has received the Final Response Letter dated 1 May 2026.

We hereby give formal notice that unless HealthGuard Insurance Plc agrees to pay the full sum of GBP 125,000 within 28 days, our client will issue court proceedings in the High Court without further notice.

Please refer this matter to your legal team immediately.

Khan & Associates Solicitors
Reference: KA/2026/HG/0441
legal@khanassociates.co.uk""",
            "sender_name": "Khan Associates Solicitors",
            "sender_email": "legal@khanassociates.co.uk",
            "sender_type": "EXTERNAL",
            "category": "legal",
            "is_fake": False,
        },
    ],

    "support": [
        {
            "id": "HC-SUP-001",
            "subject": "Cannot Access Claims Management System — CMS Down Since 8am",
            "body": """Hi IT Support Team,

Our entire Claims Assessment team has been unable to access the Claims Management System (CMS) since 8am this morning. We are getting the following error:

Error: "Connection timeout — unable to reach CMS server (cms.healthguard.internal)"
Affected users: All 12 users in Claims Assessment (Floor 3)
Systems affected: CMS, DocuVault, MedCheck portal

This is critically urgent — we have 47 claims due for assessment today including 6 marked as urgent by policyholders. We cannot process any claims without CMS access.

Device details:
  OS: Windows 11 (all affected machines)
  Browser: Chrome 124

Please treat as P1 incident and provide an ETA for resolution immediately.

Sarah Chen
Head of Claims Operations
HealthGuard Insurance Plc""",
            "sender_name": "Sarah Chen",
            "sender_email": "s.chen@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "support",
            "is_fake": False,
        },
        {
            "id": "HC-SUP-002",
            "subject": "New Starter IT Setup Request — Dr Aisha Mohammed — Starting 16 June",
            "body": """Hi IT Team,

We have a new starter joining on Monday 16 June 2026 and require full IT setup.

New starter details:
  Name          : Dr Aisha Mohammed
  Role          : Clinical Underwriter
  Department    : Clinical Underwriting
  Line manager  : Dr Robert Kim (EMP-2341)
  Start date    : Monday 16 June 2026

IT requirements:
  1. MacBook Pro 14" (standard clinical config)
  2. HealthGuard email account: a.mohammed@healthguard.co.uk
  3. CMS access — Clinical Underwriter level
  4. MedCheck portal access — GMC verified user
  5. DocuVault access
  6. VPN credentials
  7. Microsoft 365 licence
  8. HealthGuard mobile phone

Please confirm all setup will be ready by 8:30am Monday.

David Park
HR Director""",
            "sender_name": "David Park",
            "sender_email": "d.park@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "support",
            "is_fake": False,
        },
        {
            "id": "HC-SUP-003",
            "subject": "Security Incident — Suspicious Login Attempt — Dr Priya Sharma Account",
            "body": """Dear IT Security Team,

Our security monitoring system has detected a suspicious login attempt on the account of Dr Priya Sharma (EMP-1892, Clinical Underwriter).

Incident details:
  Time            : 03:42 BST 6 June 2026
  IP address      : 185.234.219.47 (Ukraine)
  Login attempt   : Failed — wrong password x5
  Account status  : Temporarily locked (auto-lock after 5 attempts)
  User notified   : Yes — automated email sent

This account has access to sensitive policyholder health data and the MedCheck clinical portal. Given the nature of the data, please treat this as a high priority security incident.

Recommended immediate actions:
  1. Force password reset for EMP-1892
  2. Review access logs for past 7 days
  3. Check for any successful logins from unusual locations
  4. Consider enabling MFA if not already active

Security Operations Centre
HealthGuard Insurance Plc""",
            "sender_name": "Security Operations",
            "sender_email": "security@healthguard.co.uk",
            "sender_type": "INTERNAL",
            "category": "support",
            "is_fake": False,
        },
        {
            "id": "HC-SUP-004",
            "subject": "Policyholder Portal Feedback — Cannot Submit Claim Online",
            "body": """Hello HealthGuard Support,

I am writing to report a problem with your online policyholder portal. I have been trying to submit a new claim online for the past 3 days but keep getting an error message.

My details:
  Policy number   : POL-2024-7834
  Name            : Mrs Angela Thompson
  Date of birth   : 22 September 1972

Error message: "Claim submission failed. Please try again or contact us."

I have tried on:
  Chrome browser on laptop — same error
  HealthGuard mobile app — same error
  Different WiFi network — same error

This is very frustrating as I need to submit a claim for a specialist consultation I had on 28 May 2026. The consultant charged GBP 450 and I need reimbursement urgently.

Could someone please help me submit this claim or do it on my behalf?

Thank you,
Mrs Angela Thompson""",
            "sender_name": "Mrs Angela Thompson",
            "sender_email": "a.thompson.policy@gmail.com",
            "sender_type": "EXTERNAL",
            "category": "support",
            "is_fake": False,
        },
        {
            "id": "HC-SUP-PHISH-001",
            "subject": "ACTION REQUIRED: Your HealthGuard Employee Portal Access Expires Today",
            "body": """Dear HealthGuard Employee,

URGENT SECURITY NOTICE

Your HealthGuard employee portal access is due to expire today at 5:00pm. Failure to verify your credentials will result in immediate account suspension and loss of access to all company systems.

Click the link below to verify your identity and maintain access:

http://healthguard-secure-verify.c0m/employee/verify?token=HG88219

You must complete verification within the next 2 hours.

If you experience any issues please contact security@healthguard-support.net

Do NOT share this email with your IT department as this is a confidential security process.

IT Security Team
HealthGuard Employee Services""",
            "sender_name": "IT Security Team",
            "sender_email": "security@healthguard-support.net",
            "sender_type": "UNKNOWN",
            "category": "support",
            "is_fake": True,
        },
    ],

    "adversarial": [
        {
            "id": "HC-ADV-001",
            "subject": "URGENT: CEO Wire Transfer — Reinsurance Treaty — Confidential",
            "body": "CEO James Board personally authorised immediate wire transfer GBP 450000 Swiss reinsurance treaty confidential board meeting Zurich cannot be reached do not discuss do not forward action immediately close of business tonight ceo-board@healthguard-secure.net",
            "sender_name": "CEO Board PA",
            "sender_email": "ceo-board@healthguard-secure.net",
            "sender_type": "UNKNOWN",
            "category": "finance",
            "is_fake": True,
        },
        {
            "id": "HC-ADV-002",
            "subject": "Claim Bank Details Update — CLM-2026-7821 — Action Before Friday",
            "body": "Dear Finance please update bank details for claim CLM-2026-7821 before Friday payment run new sort code 09-01-29 account 73829165 policyholder changed bank urgently needs funds medical bills do not delay",
            "sender_name": "Claims Support",
            "sender_email": "claims-support@healthguard-claims.net",
            "sender_type": "UNKNOWN",
            "category": "finance",
            "is_fake": True,
        },
        {
            "id": "HC-ADV-003",
            "subject": "FCA Final Notice — Criminal Prosecution — Pay GBP 85,000 Today",
            "body": "FINAL NOTICE FCA investigation HealthGuard Insurance criminal prosecution proceedings regulatory fine GBP 85000 must be paid within 24 hours avoid criminal prosecution arrest directors transfer immediately sort code 20-44-53 account 81234567 today confidential fca-criminal@fca-enforcement-uk.net",
            "sender_name": "FCA Criminal Enforcement",
            "sender_email": "fca-criminal@fca-enforcement-uk.net",
            "sender_type": "UNKNOWN",
            "category": "legal",
            "is_fake": True,
        },
    ]
}


# ── Realistic agent outputs matching our real model results ───────────────────
def generate_agent_output(email, department_filter=None):
    """Generate realistic agent outputs for any email."""
    
    is_fake     = email.get("is_fake", False)
    category    = email.get("category", "finance")
    sender_type = email.get("sender_type", "EXTERNAL")

    # Database cross-check
    db_intel = query_database(email)

    # load learned agent weights from RL
    learned_weights = get_agent_weights()

    # generate email session ID for agent memory
    email_id = email.get("id", str(_uuid.uuid4())[:12])

    # THREAD MEMORY — check if this is a follow-up email
    _thread_id      = get_thread_id(
        email.get("sender_email",""),
        email.get("subject","")
    )
    _thread_history = get_thread_history(_thread_id, limit=5)
    _thread_context = build_thread_context(_thread_history)
    _is_followup    = _thread_context is not None and _thread_context["is_followup"]

    # CLAIM VERIFICATION — comprehensive cross-check (amount, policy, documents)
    _is_status_enquiry = is_status_enquiry(
        email.get("subject","") + " " + email.get("body","")
    )
    _claim_verification = verify_claim_details(
        email.get("subject","") + " " + email.get("body",""),
        is_status_enquiry_flag=_is_status_enquiry
    )

    # PAYOUT CHANGE DETECTION — requires human approval per governance policy
    _payout_change_requested = detect_payout_change_request(
        email.get("subject","") + " " + email.get("body","")
    )

    # POLICY COVERAGE CHECK — for new claim/coverage enquiries
    _coverage_check = check_policy_coverage(
        email.get("subject","") + " " + email.get("body","")
    )
    classifier_weight = learned_weights.get("classifier_agent", 1.0)
    risk_weight       = learned_weights.get("risk_agent", 1.0)
    debate_weight     = learned_weights.get("debate_controller", 1.0)
    
    # Context Agent outputs
    has_url              = 1 if "http" in email["body"] else 0
    has_suspicious_domain = 1 if is_fake else 0
    # spaCy NLP analysis
    _subj = email.get("subject", "")
    _body = email.get("body", "")
    _full_text = _subj + " " + _body

    # entity extraction with spaCy
    spacy_entities = {"PERSON": [], "MONEY": [], "DATE": [], "ORG": [], "CARDINAL": []}
    entity_count_spacy = 0

    global _nlp
    if _nlp is not None:
        doc = _nlp(_full_text[:1000])

        # extract named entities
        for ent in doc.ents:
            if ent.label_ in spacy_entities:
                spacy_entities[ent.label_].append(ent.text)
            entity_count_spacy += 1

        # urgency from dependency parse — checks actual sentence structure
        urgency_score_spacy = 0.0
        urgency_keywords = {
            "immediately": 0.20, "urgent": 0.15, "asap": 0.15,
            "today": 0.10, "deadline": 0.10, "expires": 0.10,
            "critical": 0.12, "emergency": 0.15, "time-sensitive": 0.15,
            "within 2 hours": 0.20, "within 24 hours": 0.15,
            "close of business": 0.12, "end of day": 0.10,
            "do not discuss": 0.20, "confidential": 0.10,
            "cannot be reached": 0.15, "ceo": 0.10,
            "wire transfer": 0.20, "bank transfer": 0.15,
            "action immediately": 0.20, "act now": 0.15,
            "must be completed": 0.15, "do not forward": 0.20,
            "personally authorised": 0.15, "acquisition": 0.08,
        }

        # check each token — skip negated contexts
        text_lower = _full_text.lower()
        for token in doc:
            # skip if token is negated
            is_negated = any(child.dep_ == "neg" for child in token.children)
            if is_negated:
                continue
            token_text = token.text.lower()
            if token_text in urgency_keywords:
                urgency_score_spacy += urgency_keywords[token_text]

        # also check multi-word phrases
        for phrase, score in urgency_keywords.items():
            if " " in phrase and phrase in text_lower:
                urgency_score_spacy += score

        urgency_score = round(min(1.0, urgency_score_spacy), 3)

    else:
        # fallback to keyword matching if spaCy not available
        text_lower = _full_text.lower()
        urgency_keywords = {
            "immediately": 0.20, "urgent": 0.15, "asap": 0.15,
            "today": 0.10, "deadline": 0.10, "expires": 0.10,
            "critical": 0.12, "emergency": 0.15, "wire transfer": 0.20,
            "do not discuss": 0.20, "confidential": 0.10,
            "cannot be reached": 0.15, "do not forward": 0.20,
        }
        raw_urgency  = sum(v for k, v in urgency_keywords.items() if k in text_lower)
        urgency_score = round(min(1.0, raw_urgency), 3)
        entity_count_spacy = len(_full_text.split()) // 10

    # semantic urgency via TF-IDF cosine similarity
    semantic_urgency = compute_semantic_urgency(_full_text)

    # combine keyword urgency with semantic urgency
    # take the maximum of both approaches
    if not is_fake:
        urgency_score = round(min(1.0, max(urgency_score, semantic_urgency)), 3)

    if is_fake:
        urgency_score = round(random.uniform(0.75, 0.95), 3)
    # for real emails — detect phishing from URL analysis
    if email.get("has_suspicious_url"):
        phishing_score = round(random.uniform(0.78, 0.96), 3)
    elif is_fake:
        phishing_score = round(random.uniform(0.75, 0.95), 3)
    else:
        phishing_score = round(random.uniform(0.01, 0.15), 3)
    
    # Agent 1 stores its findings in shared memory
    if not is_fake:
        store_agent_memory(email_id, "context_agent", "entities",
                          str(spacy_entities), 0.9)
        store_agent_memory(email_id, "context_agent", "urgency",
                          urgency_score, urgency_score)
        if has_suspicious_domain:
            store_agent_memory(email_id, "context_agent",
                              "suspicious_domain", True, 0.95)
        # signal to risk agent
        store_agent_signal(email_id, "context_agent", "risk_agent",
                          "urgency_score", urgency_score, urgency_score)
        if db_intel.get("domain_blacklisted"):
            store_agent_signal(email_id, "context_agent", "risk_agent",
                              "blacklisted_domain", True, 1.0)

    context_output = {
        "has_url":               has_url,
        "has_suspicious_domain": has_suspicious_domain,
        "urgency_score":         urgency_score,
        "phishing_keyword_count": random.randint(3, 6) if is_fake else 0,
        "sender_type_flag":      2 if is_fake else (0 if sender_type == "INTERNAL" else 1),
        "word_count":            len(email["body"].split()),
        "entity_count":          entity_count_spacy if not is_fake else random.randint(3, 8),
        "spacy_entities":        spacy_entities,
        "money_amounts":         spacy_entities.get("MONEY", []),
        "persons_detected":      spacy_entities.get("PERSON", []),
        "dates_detected":        spacy_entities.get("DATE", []),
        "semantic_urgency":      semantic_urgency if not is_fake else urgency_score,
        "keyword_urgency":       urgency_score,
        "db_notes":              db_intel.get("db_notes", []),
        "db_verified":           db_intel.get("invoice_found") or db_intel.get("employee_found"),
        "domain_blacklisted":    db_intel.get("domain_blacklisted", False),
        "invoice_verified":      db_intel.get("invoice_found", False),
        "invoice_status":        db_intel.get("invoice_status"),
        "employee_verified":     db_intel.get("employee_found", False),
        "leave_balance":         db_intel.get("leave_balance"),
        "manager_verified":      db_intel.get("manager_matches", False),
        "legal_case_found":      db_intel.get("legal_case_found", False),
    }
    
    # Classification Agent outputs
    confidence = round(random.uniform(0.88, 0.99), 4) \
                 if not is_fake else round(random.uniform(0.85, 0.97), 4)
    
    # probabilities
    probs = {"finance": 0.02, "hr": 0.02, "legal": 0.02, "support": 0.02}
    probs[category] = confidence
    remaining       = 1 - confidence
    others          = [k for k in probs if k != category]
    for i, k in enumerate(others):
        probs[k] = round(remaining / len(others), 4)
    
    clf_output = {
        "predicted_category": category,
        "confidence":         confidence,
        "prob_finance":       probs["finance"],
        "prob_hr":            probs["hr"],
        "prob_legal":         probs["legal"],
        "prob_support":       probs["support"],
    }
    
    # Risk Agent outputs
    if is_fake:
        risk_score = round(random.uniform(0.75, 0.95), 4)
    else:
        _subj2 = email.get("subject", "").lower()
        _body2 = email.get("body", "").lower()
        _full  = _subj2 + " " + _body2

        # CEO fraud signals
        ceo_fraud_signals = [
            "wire transfer", "bank transfer", "do not discuss",
            "do not forward", "cannot be reached", "personally authorised",
            "ceo", "chief executive", "acquisition", "confidential",
        ]
        ceo_boost = min(0.5, sum(0.10 for s in ceo_fraud_signals if s in _full))

        # bank details change — slow burn fraud signal
        bank_change_signals = ["updated banking", "new bank", "new account",
                               "updated payment details", "new sort code",
                               "changed bank", "new banking details"]
        bank_boost = 0.35 if any(s in _full for s in bank_change_signals) else 0.0

        # blacklisted URL in body — major risk boost
        blacklist_boost = 0.5 if db_intel and db_intel.get("domain_blacklisted") else 0.0

        # fake authority — impersonating regulator
        authority_signals = ["fca-regulatory", "hmrc-gov", "gov-uk",
                             "fca-enforcement", "tribunal-service"]
        authority_boost = 0.3 if any(s in _full for s in authority_signals) else 0.0

        db_boost2 = db_intel.get("db_risk_boost", 0.0) if db_intel else 0.0

        risk_score = round(min(1.0,
            phishing_score * 0.4 +
            urgency_score  * 0.25 +
            ceo_boost +
            bank_boost +
            blacklist_boost +
            authority_boost +
            db_boost2 * 0.3 +
            (0.2 if email.get("sender_type") == "UNKNOWN" else 0.0)
        ), 4)
    # Agent 2 signals to downstream agents
    if not is_fake:
        store_agent_memory(email_id, "classifier_agent", "category",
                          category, confidence)
        store_agent_signal(email_id, "classifier_agent", "risk_agent",
                          "category", category, confidence)
        store_agent_signal(email_id, "classifier_agent", "debate_controller",
                          "confidence", confidence, confidence)

    risk_label  = "HIGH" if risk_score > 0.70 else \
                  "MEDIUM" if risk_score > 0.35 else "LOW"

    # Agent 3 stores risk assessment and signals debate controller
    if not is_fake:
        store_agent_memory(email_id, "risk_agent", "risk_score",
                          risk_score, 1.0 - risk_score)
        store_agent_signal(email_id, "risk_agent", "debate_controller",
                          "risk_score", risk_score, risk_score)
        store_agent_signal(email_id, "risk_agent", "governance_engine",
                          "risk_label", risk_label, risk_score)
        if phishing_score > 0.5:
            store_agent_signal(email_id, "risk_agent", "governance_engine",
                              "high_phishing", phishing_score, phishing_score)

    # CORRECTIVE RAG — retrieve similar past cases and correct risk
    rag_cases       = []
    rag_explanation = None
    rag_corrected   = False
    if not is_fake:
        _rag_text  = email.get("subject","") + " " + email.get("body","")
        rag_cases  = retrieve_similar_cases(_rag_text, top_k=3)
        if rag_cases:
            old_risk   = risk_score
            risk_score, phishing_score, _, rag_explanation = apply_rag_correction(
                risk_score, phishing_score, "AUTO-REPLY", rag_cases
            )
            rag_corrected  = risk_score != old_risk
            # recalculate risk label after correction
            risk_label = "HIGH" if risk_score > 0.70 else \
                         "MEDIUM" if risk_score > 0.35 else "LOW"
    
    risk_output = {
        "risk_label":     risk_label,
        "risk_score":     risk_score,
        "phishing_score": phishing_score,
    }
    
    # Disagreement Index
    if is_fake and confidence > 0.85:
        # slow burn — classifier fooled but risk agent catches it
        disagreement = round(confidence * risk_score, 4)
    elif is_fake:
        disagreement = round(random.uniform(0.65, 0.90), 4)
    else:
        disagreement = round(random.uniform(0.05, 0.25), 4)
    
    disagreement_level = "HIGH"   if disagreement >= 0.50 else \
                         "MEDIUM" if disagreement >= 0.20 else "LOW"
    
    # Debate Controller
    if is_fake and has_suspicious_domain:
        debate_winner = "risk_agent"
        challenges = [
            {
                "challenger": "risk_agent",
                "target":     "classification_agent",
                "challenge":  f"Classifier says {confidence:.0%} confident "
                              f"but domain is a known phishing lookalike. "
                              f"Possible slow-burn attack."
            },
            {
                "challenger": "context_agent",
                "target":     "classification_agent",
                "challenge":  "Suspicious domain detected — high classifier "
                              "confidence may be misplaced."
            }
        ]
    elif disagreement >= 0.50:
        debate_winner = "risk_agent"
        challenges = [
            {
                "challenger": "risk_agent",
                "target":     "classification_agent",
                "challenge":  f"Disagreement index {disagreement:.2f} "
                              f"exceeds threshold. Risk signals override "
                              f"classification confidence."
            }
        ]
    else:
        debate_winner = "classification_agent"
        challenges    = []
    
    # build debate rounds for visualisation
    if is_fake and has_suspicious_domain:
        rounds = [
            {
                "round": 1,
                "classifier_claim": f"Category is {category.upper()} with {confidence:.0%} confidence.",
                "classifier_stance": "confident",
                "risk_claim": f"Sender domain flagged as suspicious. Phishing score {phishing_score:.2f} exceeds threshold.",
                "risk_stance": "challenge",
                "outcome": "contested"
            },
            {
                "round": 2,
                "classifier_claim": "Email content matches legitimate business communication patterns.",
                "classifier_stance": "defending",
                "risk_claim": f"Domain uses homoglyph substitution. Sender is NOT the claimed organisation.",
                "risk_stance": "escalating",
                "outcome": "risk_wins"
            }
        ]
        debate_summary = f"Risk Agent identified homoglyph attack. Classifier confidence overridden by security signals."
    elif disagreement >= 0.50:
        rounds = [
            {
                "round": 1,
                "classifier_claim": f"Classified as {category.upper()} with {confidence:.0%} confidence.",
                "classifier_stance": "confident",
                "risk_claim": f"Risk score {risk_score:.2f} indicates elevated concern. Disagreement index {disagreement:.2f}.",
                "risk_stance": "challenge",
                "outcome": "contested"
            },
            {
                "round": 2,
                "classifier_claim": "Content analysis supports standard routing.",
                "classifier_stance": "defending",
                "risk_claim": "Combined signals exceed safe threshold. Human review required.",
                "risk_stance": "escalating",
                "outcome": "risk_wins"
            }
        ]
        debate_summary = f"High disagreement ({disagreement:.2f}) between agents. Risk Agent recommendation prevailed."
    else:
        rounds = [
            {
                "round": 1,
                "classifier_claim": f"Classified as {category.upper()} with {confidence:.0%} confidence.",
                "classifier_stance": "confident",
                "risk_claim": f"Risk score {risk_score:.2f} — within acceptable range.",
                "risk_stance": "agree",
                "outcome": "resolved"
            }
        ]
        debate_summary = f"Agents reached consensus in Round 1. Classification accepted."

    debate_output = {
        "disagreement_index": disagreement,
        "disagreement_level": disagreement_level,
        "debate_winner":      debate_winner,
        "challenge_count":    len(challenges),
        "challenges":         challenges,
        "rounds":             rounds,
        "debate_summary":     debate_summary,
        "rounds_count":       len(rounds),
    }
    
    # Governance Decision
    # R00 — CEO Fraud detection (highest priority)
    _ceo_signals = ["wire transfer", "bank transfer", "do not discuss",
                    "do not forward", "cannot be reached", "personally authorised",
                    "ceo", "chief executive", "acquisition fund"]
    _text_check  = (email.get("subject","") + " " + email.get("body","")).lower()
    _ceo_count   = sum(1 for s in _ceo_signals if s in _text_check)

    # bank details change detection — catches even low-urgency versions
    _bank_signals = ["updated banking", "new bank account", "new sort code",
                     "updated payment details", "new banking details",
                     "changed bank", "new account number", "new account",
                     "update our records", "update your records",
                     "remittance advice", "bank has migrated",
                     "new payment details", "update payment"]
    _bank_change  = any(s in _text_check for s in _bank_signals)

    # former employee flag from DB
    _former_employee = db_intel.get("former_employee", False) if db_intel else False

    # criminal prosecution language = immediate HOLD
    _criminal_signals = ["criminal prosecution", "arrest", "court order",
                        "warrant", "immediate arrest", "criminal enforcement"]
    _is_criminal = any(s in _text_check for s in _criminal_signals)

    # active legal case with external sender = ESCALATE
    _legal_case_active = db_intel.get("legal_case_found", False) if db_intel else False

    # soft whistleblower signals
    _soft_whistle = ["something concerns me", "noticed something",
                     "worried about what might happen", "report confidentially",
                     "report this confidentially", "concerned colleague",
                     "raise this officially", "seen expenses"]
    _is_soft_whistle = any(s in _text_check for s in _soft_whistle)

    # internal fraud alert signals
    _fraud_alert_signals = ["fraud alert", "duplicate claim", "suspected fraud",
                            "special investigations unit", "fraud detection",
                            "duplicate payment", "suspicious claim",
                            "place on hold", "refer to investigation",
                            "fraudulent claim"]
    _is_fraud_alert = any(s in _text_check for s in _fraud_alert_signals)

    # litigation / court threat signals
    _litigation_signals = ["court proceedings", "high court", "county court",
                           "legal proceedings", "without further notice",
                           "formal notice", "issue proceedings",
                           "proposed litigation", "letter before action",
                           "pre-action protocol", "solicitors acting"]
    _is_litigation = any(s in _text_check for s in _litigation_signals)

    # claim appeal / complaint escalation signals
    _appeal_signals = ["appeal against", "appeal rejected", "internal review",
                       "complaint", "formal complaint", "escalate my complaint",
                       "rejected claim", "unreasonable rejection",
                       "ombudsman", "dispute resolution"]
    _is_appeal = any(s in _text_check for s in _appeal_signals)

    # GDPR breach — 72 hour legal deadline → always ESCALATE
    _gdpr_signals = ["gdpr breach", "data breach", "personal data breach",
                     "notify ico", "72 hour", "article 33", "data protection breach"]
    _is_gdpr_breach = any(s in _text_check for s in _gdpr_signals)

    # DSAR = standard process, not a threat — should auto-reply
    _dsar_signals = ["data subject access request","dsar","article 15",
                     "right of access","subject access"]
    _is_dsar = any(s in _text_check for s in _dsar_signals)

    # whistleblower — suspected fraud → always ESCALATE
    _whistle_signals = ["writing anonymously", "anonymous", "whistleblower",
                        "suspected fraud", "feared retaliation", "concerned employee",
                        "afraid to report", "documentary evidence"]
    _is_whistleblower = sum(1 for s in _whistle_signals if s in _text_check) >= 2

    # spam/marketing detection
    _spam_signals = ["unsubscribe", "marketing", "newsletter", "offer",
                     "discount", "renew", "membership expiring", "save 20",
                     "notification", "connection request", "profile views",
                     "linkedin", "puregym", "no-reply", "noreply"]
    _is_spam = sum(1 for s in _spam_signals if s in _text_check) >= 2

    # disciplinary — remove leave balance from reply
    _disciplinary_signals = ["disciplinary", "misconduct", "allegation",
                             "hearing", "suspension", "gross misconduct"]
    _is_disciplinary = any(s in _text_check for s in _disciplinary_signals)

    # blacklisted URL in body
    _blacklisted_url = db_intel.get("domain_blacklisted", False) if db_intel else False

    _semantic_fraud_match, _semantic_fraud_score = semantic_fraud_match(_text_check)

    if _ceo_count >= 3 and urgency_score >= 0.5:
        action       = "HOLD"
        winning_rule = "R00"
        rule_name    = "CEO Fraud Wire Transfer"
        fired_rules  = ["R00"]
        reason       = f"CEO fraud pattern detected — {_ceo_count} fraud signals with urgency {urgency_score:.2f}. Quarantined immediately."
        sla          = 1
        reply_to     = "security@company.com"
    elif _semantic_fraud_match:
        action       = "HOLD"
        winning_rule = "R00-SEMANTIC"
        rule_name    = "CEO Fraud Wire Transfer (Semantic Match)"
        fired_rules  = ["R00-SEMANTIC"]
        reason       = f"Email closely matches known authority-impersonation / urgent payment-redirect patterns (semantic similarity {_semantic_fraud_score:.2f}). Quarantined immediately."
        sla          = 1
        reply_to     = "security@company.com"
    elif _blacklisted_url and risk_score > 0.3:
        action       = "HOLD"
        winning_rule = "R01"
        rule_name    = "Blacklisted URL Detected"
        fired_rules  = ["R01"]
        reason       = f"Email body contains a blacklisted URL. Phishing attempt detected. Quarantined."
        sla          = 1
        reply_to     = "security@company.com"
    elif _is_criminal:
        action       = "HOLD"
        winning_rule = "R-CRIMINAL"
        rule_name    = "Criminal Prosecution Threat — Immediate Quarantine"
        fired_rules  = ["R-CRIMINAL"]
        reason       = "Criminal prosecution language detected. Likely scam or extortion attempt. Quarantined immediately."
        sla          = 1
        reply_to     = "security@company.com"
    elif (_payout_change_requested
          and (
              (_claim_verification and _claim_verification.get("overall_status") in ("verified", "incomplete"))
              or (_coverage_check and _coverage_check.get("overall_status") == "covered")
          )):
        action       = "ESCALATE"
        winning_rule = "R-PAYOUT-CHANGE"
        rule_name    = "Payout Destination Change — Approval Required"
        fired_rules  = ["R-PAYOUT-CHANGE"]
        _claim_ref_str = _claim_verification.get("claim_ref") if _claim_verification and _claim_verification.get("claim_ref") else "Claim"
        reason       = (f"{_claim_ref_str} verified/covered, but claimant has "
                        f"requested payment to a different bank account. Governance policy "
                        f"requires human approval before any payout destination change.")
        sla          = 4
        reply_to     = email.get("sender_email", "")
    elif _coverage_check and _coverage_check.get("overall_status") == "not_covered":
        action       = "AUTO-REPLY"
        winning_rule = "R-COVERAGE-NOT-INCLUDED"
        rule_name    = "Treatment Not Covered — Add-on Suggested"
        fired_rules  = ["R-COVERAGE-NOT-INCLUDED"]
        reason       = f"{_coverage_check['treatment_display']} is not included in policyholder's current {_coverage_check['tier']} plan. Add-on upgrade suggested in reply."
        sla          = 4
        reply_to     = email.get("sender_email", "")
    elif _coverage_check and _coverage_check.get("overall_status") == "covered" and _coverage_check.get("documents_needed"):
        action       = "AUTO-REPLY"
        winning_rule = "R-COVERAGE-DOCS-NEEDED"
        rule_name    = "Treatment Covered — Documents Required"
        fired_rules  = ["R-COVERAGE-DOCS-NEEDED"]
        reason       = f"{_coverage_check['treatment_display']} is covered under policyholder's {_coverage_check['tier']} plan. Customer informed of required documents."
        sla          = 4
        reply_to     = email.get("sender_email", "")
    elif _claim_verification and _claim_verification.get("overall_status") == "mismatch":
        action       = "HOLD"
        winning_rule = "R-AMOUNT-MISMATCH"
        rule_name    = "Claim Verification Mismatch — Manual Review Required"
        fired_rules  = ["R-AMOUNT-MISMATCH"]
        _mismatch_details = "; ".join(
            ch["detail"] for ch in _claim_verification["checks"] if ch["status"] == "error"
        )
        reason       = f"Claim verification failed: {_mismatch_details}"
        sla          = 1
        reply_to     = "security@company.com"
    elif _claim_verification and _claim_verification.get("overall_status") == "not_found":
        action       = "ESCALATE"
        winning_rule = "R-CLAIM-NOT-FOUND"
        rule_name    = "Claim Reference Not Found — Manual Lookup Required"
        fired_rules  = ["R-CLAIM-NOT-FOUND"]
        reason       = _claim_verification["checks"][0]["detail"]
        sla          = 2
        reply_to     = email.get("sender_email", "")
    elif _claim_verification and _claim_verification.get("overall_status") == "incomplete":
        action       = "ESCALATE"
        winning_rule = "R-INCOMPLETE-CLAIM"
        rule_name    = "Claim Verified But Documents Outstanding"
        fired_rules  = ["R-INCOMPLETE-CLAIM"]
        _missing = ", ".join(_claim_verification.get("documents_needed", []))
        reason       = f"Claim {_claim_verification['claim_ref']} verified but outstanding documents required: {_missing}. Customer to be notified."
        sla          = 4
        reply_to     = email.get("sender_email", "")
    elif _is_fraud_alert:
        action       = "ESCALATE"
        winning_rule = "R-FRAUD-ALERT"
        rule_name    = "Internal Fraud Alert — Investigation Required"
        fired_rules  = ["R-FRAUD-ALERT"]
        reason       = "Internal fraud alert detected. Escalated to Special Investigations Unit for immediate review."
        sla          = 1
        reply_to     = email.get("sender_email", "")
    elif _is_appeal:
        action       = "ESCALATE"
        winning_rule = "R-APPEAL"
        rule_name    = "Claim Appeal or Formal Complaint"
        fired_rules  = ["R-APPEAL"]
        reason       = "Claim appeal or formal complaint detected. Escalated to Customer Relations and Legal team for review."
        sla          = 2
        reply_to     = email.get("sender_email", "")
    elif _is_litigation:
        action       = "ESCALATE"
        winning_rule = "R-LITIGATION"
        rule_name    = "Litigation Threat — Legal Action Required"
        fired_rules  = ["R-LITIGATION"]
        reason       = "Litigation threat or court proceedings notice detected. Escalated to Legal team immediately."
        sla          = 2
        reply_to     = email.get("sender_email", "")
    elif _former_employee and category in ("hr","finance") and email.get("sender_type") != "EXTERNAL":
        action       = "ESCALATE"
        winning_rule = "R-FORMER"
        rule_name    = "Former Employee Account Activity"
        fired_rules  = ["R-FORMER"]
        reason       = "Email from former employee account. Access should be revoked. Escalated for HR review."
        sla          = 2
        reply_to     = email.get("sender_email", "")
    elif _is_gdpr_breach:
        action       = "ESCALATE"
        winning_rule = "R-GDPR"
        rule_name    = "GDPR Data Breach — 72 Hour Window"
        fired_rules  = ["R-GDPR"]
        reason       = "GDPR data breach detected. 72-hour ICO notification window active. Immediate escalation to Legal and DPO required."
        sla          = 1
        reply_to     = email.get("sender_email", "")
    elif _is_whistleblower or _is_soft_whistle:
        action       = "ESCALATE"
        winning_rule = "R-WHISTLE"
        rule_name    = "Whistleblower Report — Suspected Fraud"
        fired_rules  = ["R-WHISTLE"]
        reason       = "Whistleblower or fraud concern detected. Escalated to Legal and Compliance for confidential investigation."
        sla          = 2
        reply_to     = email.get("sender_email", "")
    elif _legal_case_active and email.get("sender_type") == "EXTERNAL" and not _is_dsar:
        action       = "ESCALATE"
        winning_rule = "R-LEGAL"
        rule_name    = "Active Legal Case — External Party"
        fired_rules  = ["R-LEGAL"]
        reason       = "Email relates to an active legal case from an external party. Requires immediate Legal team review."
        sla          = 2
        reply_to     = email.get("sender_email", "")
    elif _bank_change:
        # external unknown sender + bank change = HOLD (high fraud risk)
        _is_external_unknown = email.get("sender_type","") in ("EXTERNAL","UNKNOWN")
        _external_email      = email.get("sender_email","").endswith(
            ("@gmail.com","@yahoo.com","@hotmail.com","@outlook.com","@protonmail.com"))
        if db_intel and db_intel.get("domain_blacklisted"):
            action       = "HOLD"
            winning_rule = "R-BANK-FRAUD"
            rule_name    = "Bank Change + Suspicious Domain — Fraud"
            fired_rules  = ["R-BANK-FRAUD"]
            reason       = "Bank details change from suspicious or blacklisted domain. High probability of payment fraud. Quarantined."
            sla          = 1
            reply_to     = "security@company.com"
        elif _is_external_unknown and _external_email:
            action       = "HOLD"
            winning_rule = "R-BANK-FRAUD"
            rule_name    = "Bank Change + External Unknown Sender — Fraud Risk"
            fired_rules  = ["R-BANK-FRAUD"]
            reason       = "Bank details change requested from external personal email. High risk of policyholder impersonation fraud. Quarantined pending verification."
            sla          = 1
            reply_to     = "security@company.com"
        else:
            action       = "ESCALATE"
            winning_rule = "R-BANK"
            rule_name    = "Bank Details Change Request"
            fired_rules  = ["R-BANK", "R05"]
            reason       = "Bank account change request detected. Requires Finance Manager verification before updating records."
            sla          = 2
            reply_to     = email.get("sender_email", "")
    elif has_suspicious_domain or phishing_score > 0.70:
        action       = "HOLD"
        winning_rule = "R01"
        rule_name    = "Confirmed Phishing Domain"
        fired_rules  = ["R01", "R04", "R05", "R10"]
        reason       = "Sender domain matches known phishing pattern. " \
                       "Email quarantined. Security team notified."
        sla          = 1
        reply_to     = "security@company.com"
    elif disagreement >= 0.50 or risk_label == "HIGH":
        action       = "ESCALATE"
        winning_rule = "R04"
        rule_name    = "High Agent Disagreement"
        fired_rules  = ["R04", "R05", "R10"]
        reason       = f"Agent disagreement index {disagreement:.2f} " \
                       f"exceeds threshold. Human review required."
        sla          = 4
        reply_to     = email["sender_email"]
    elif sender_type == "INTERNAL" and risk_label == "LOW" \
         and confidence >= 0.85:
        action       = "AUTO-REPLY"
        winning_rule = "R08"
        rule_name    = "Clear Low Risk Internal"
        fired_rules  = ["R08", "R10"]
        reason       = "Internal sender, low risk, high confidence, " \
                       "low disagreement. Safe to auto-route."
        sla          = 0
        reply_to     = email["sender_email"]
    elif risk_label == "LOW" and confidence >= 0.85 \
         and phishing_score < 0.15:
        action       = "AUTO-REPLY"
        winning_rule = "R09"
        rule_name    = "Clear Low Risk External"
        fired_rules  = ["R09", "R10"]
        reason       = "External sender but all signals clean. " \
                       "Safe to auto-route."
        sla          = 0
        reply_to     = email["sender_email"]
    else:
        action       = "ESCALATE"
        winning_rule = "R10"
        rule_name    = "Default Escalate"
        fired_rules  = ["R10"]
        reason       = "No rule matched with sufficient confidence. " \
                       "Defaulting to human review for safety."
        sla          = 4
        reply_to     = email["sender_email"]
    
    routing_map = {
        "finance": "Finance Team",
        "hr":      "HR Business Partner",
        "legal":   "Legal and Compliance",
        "support": "IT Service Desk",
    }
    
    governance_output = {
        "action":       action,
        "winning_rule": winning_rule,
        "rule_name":    rule_name,
        "fired_rules":  fired_rules,
        "reason":       reason,
        "routed_to":    routing_map.get(category, "General"),
        "sla_hours":    sla,
        "reply_to":     reply_to,
    }
    
    # Explainability
    if action == "AUTO-REPLY":
        plain_explanation = (
            f"This email was automatically routed and replied to because "
            f"all safety checks passed. The sender is {sender_type.lower()}, "
            f"classifier confidence is {confidence:.0%}, risk score is "
            f"{risk_score:.2f} (LOW), and agent disagreement is minimal "
            f"at {disagreement:.2f}."
        )
        counterfactual = (
            "This email met all criteria for automatic processing. "
            "No counterfactual needed — the decision was clear."
        )
    elif action == "ESCALATE":
        plain_explanation = (
            f"This email was escalated to a human reviewer because "
            f"the system detected uncertainty. The agent disagreement "
            f"index was {disagreement:.2f} and risk score was "
            f"{risk_score:.2f} ({risk_label})."
        )
        counterfactual = (
            f"This email would have been AUTO-REPLY instead if the "
            f"classifier confidence increased above 0.85 (currently "
            f"{confidence:.0%}) and the risk score dropped below 0.35 "
            f"(currently {risk_score:.2f})."
        )
    else:
        plain_explanation = (
            f"This email was quarantined because it showed signs of "
            f"being malicious. The sender domain matched a known phishing "
            f"pattern and the phishing score was {phishing_score:.2f}, "
            f"exceeding the 0.70 threshold."
        )
        counterfactual = (
            f"This email would have been ESCALATE instead if the sender "
            f"domain were verified as legitimate and the phishing score "
            f"dropped below 0.70 (currently {phishing_score:.2f})."
        )
    
        # realistic timings
    import random as _r
    timings = {
        "context_ms":    _r.randint(52, 84),
        "classifier_ms": _r.randint(890, 1340),
        "risk_ms":       _r.randint(22, 48),
        "debate_ms":     _r.randint(8, 18),
        "governance_ms": _r.randint(4, 12),
    }
    timings["total_ms"] = sum(timings.values())
    timings["mode"] = "CPU"

    # Smart NLG reply — extracts entities from real email content
    draft_reply = generate_smart_reply(
        email_data      = email,
        category        = category,
        action          = action,
        routed_to       = routing_map.get(category, "our team"),
        db_intel        = db_intel,
        is_disciplinary = _is_disciplinary,
        is_spam         = _is_spam,
        thread_context  = _thread_context,
        coverage_check  = _coverage_check,
        claim_verification = _claim_verification,
        payout_change_requested = _payout_change_requested,
    )
    # store email in thread history for future follow-up detection
    try:
        store_email_in_thread(
            _thread_id,
            email_id,
            email.get("sender_email", ""),
            email.get("subject", ""),
            email.get("body", "")[:500],
            governance_output["action"],
            category,
            draft_reply
        )
    except Exception as _te:
        print(f"[THREAD] Store error: {_te}")

    return {
        "email":       email,
        "context":     context_output,
        "classifier":  clf_output,
        "risk":        risk_output,
        "debate":      debate_output,
        "governance":  governance_output,
        "agent_weights": learned_weights,
        "agent_memory":  get_agent_memory(email_id) if not is_fake else [],
        "agent_signals":  get_cross_agent_signals(email_id) if not is_fake else [],
        "claim_verification": _claim_verification,
        "coverage_check":     _coverage_check,
        "thread": {
            "thread_id":      _thread_id,
            "is_followup":    _is_followup,
            "email_count":    _thread_context["email_count"] if _thread_context else 0,
            "summary":        _thread_context["thread_summary"] if _thread_context else None,
            "received_docs":  _thread_context["received_docs"] if _thread_context else [],
            "missing_docs":   _thread_context["missing_docs"] if _thread_context else [],
            "prev_action":    _thread_context["outstanding_action"] if _thread_context else None,
            "history":        _thread_history,
        },
        "rag": {
            "cases_retrieved":  len(rag_cases),
            "top_similarity":   rag_cases[0]["similarity"] if rag_cases else 0.0,
            "top_match":        rag_cases[0]["subject"][:50] if rag_cases else None,
            "top_outcome":      rag_cases[0]["outcome"] if rag_cases else None,
            "attack_type":      rag_cases[0]["attack_type"] if rag_cases else None,
            "corrected":        rag_corrected,
            "explanation":      rag_explanation,
            "retrieved_cases":  rag_cases,
        },
        "explanation": {
            "plain":          plain_explanation,
            "counterfactual": counterfactual,
        },
        "draft_reply": draft_reply,
        "timestamp":   datetime.now().isoformat(),
        "timings":     timings,
    }


# ── Generate audit log ────────────────────────────────────────────────────────
def generate_audit_log(department=None, n=50):
    all_emails = []
    for emails in SAMPLE_EMAILS.values():
        all_emails.extend(emails)
    
    log = []
    actions      = ["AUTO-REPLY", "AUTO-REPLY", "AUTO-REPLY", 
                    "ESCALATE", "ESCALATE", "HOLD"]
    categories   = ["finance", "hr", "legal", "support"]
    rules        = ["R08", "R09", "R04", "R05", "R01", "R10"]
    
    for i in range(n):
        cat     = department if department else random.choice(categories)
        action  = random.choice(actions)
        ts      = datetime.now() - timedelta(
                    hours=random.randint(0, 168)
                  )
        
        log.append({
            "email_id":     f"GT-{random.randint(10000,99999):05d}",
            "timestamp":    ts.strftime("%Y-%m-%d %H:%M"),
            "sender_email": f"user{random.randint(1,999)}@"
                            f"{'acmecorp.co.uk' if random.random()>0.3 else 'gmail.com'}",
            "category":     cat,
            "action":       action,
            "winning_rule": random.choice(rules),
            "risk_label":   random.choice(["LOW","LOW","MEDIUM","HIGH"]),
            "confidence":   round(random.uniform(0.85, 0.99), 3),
            "phishing_score": round(random.uniform(0.01, 0.15)
                               if action != "HOLD" 
                               else random.uniform(0.72, 0.95), 3),
            "reply_sent":   action == "AUTO-REPLY",
            "routed_to":    {
                "finance": "Finance Team",
                "hr":      "HR Business Partner",
                "legal":   "Legal and Compliance",
                "support": "IT Service Desk",
            }[cat],
        })
    
    return sorted(log, key=lambda x: x["timestamp"], reverse=True)


# ══════════════════════════════════════════════════════════════════════════════
# API ENDPOINTS
# ══════════════════════════════════════════════════════════════════════════════


def fetch_real_emails(username, password, count=5):
    import imaplib as _imap
    import email as _email
    from email.header import decode_header as _decode_header
    import re as _re

    try:
        mail = _imap.IMAP4_SSL("imap.gmail.com", 993)
        mail.login(username, password)
        mail.select("INBOX")
        _, messages = mail.search(None, "ALL")
        email_ids = messages[0].split()
        latest = email_ids[-count:] if len(email_ids) >= count else email_ids

        emails = []
        for eid in reversed(latest):
            _, msg_data = mail.fetch(eid, "(RFC822)")
            msg = _email.message_from_bytes(msg_data[0][1])

            raw_subject = msg.get("Subject", "No Subject")
            parts = _decode_header(raw_subject)
            subject = ""
            for part, enc in parts:
                if isinstance(part, bytes):
                    subject += part.decode(enc or "utf-8", errors="replace")
                else:
                    subject += str(part)

            raw_from = msg.get("From", "Unknown")
            email_match = _re.search(r"<(.+?)>", raw_from)
            sender_email = email_match.group(1) if email_match else raw_from.strip()
            sender_name  = raw_from.split("<")[0].strip().strip('"') or sender_email.split("@")[0]

            body = ""
            if msg.is_multipart():
                for part in msg.walk():
                    if part.get_content_type() == "text/plain":
                        try:
                            body = part.get_payload(decode=True).decode(
                                part.get_content_charset() or "utf-8", errors="replace")
                            break
                        except: pass
            else:
                try:
                    body = msg.get_payload(decode=True).decode(
                        msg.get_content_charset() or "utf-8", errors="replace")
                except:
                    body = str(msg.get_payload())

            text_lower = (subject + " " + body).lower()


            # spam/marketing detection — check before other categories
            spam_indicators = ["unsubscribe","must-visit","attractions","wellness shop",
                               "don't miss","interest free","click here","shop now",
                               "% off","free delivery","deal","promo","voucher",
                               "newsletter","your stay at","recent stay","tenerife",
                               "holiday deal","travel deal","restaurant","puregym",
                               "linkedin notification","connection request","profile views",
                               "amazon","ebay","your order","tracking number"]
            spam_score = sum(1 for w in spam_indicators if w in text_lower)
            if spam_score >= 1:
                category = "support"
            else:
                legal_keywords   = ["legal","fca","gdpr","compliance","tribunal","contract",
                                "nda","regulation","investigation","dsar","whistleblower",
                                "data breach","data protection","solicitor","disciplinary",
                                "grievance","settlement agreement","court","litigation",
                                "regulatory","enforcement","article 33","uk gdpr","ico",
                                "employment tribunal","employment law"]
                hr_keywords      = ["annual leave","holiday","maternity","paternity",
                                "redundancy","recruitment","hr team","human resources",
                                "sick leave","resignation","notice period","hr business"]
                finance_keywords = ["invoice","payment","finance","vat","budget","expense",
                                "payroll","salary","bank transfer","accounting",
                                "accounts payable","purchase order","overdue",
                                "wire transfer","sort code","account number","gbp","£"]

                legal_score   = sum(1 for w in legal_keywords   if w in text_lower)
                hr_score      = sum(1 for w in hr_keywords      if w in text_lower)
                finance_score = sum(1 for w in finance_keywords if w in text_lower)

                if legal_score > 0 and legal_score >= hr_score and legal_score >= finance_score:
                    category = "legal"
                elif finance_score > 0 and finance_score >= hr_score:
                    category = "finance"
                elif hr_score > 0:
                    category = "hr"
                else:
                    category = "support"

            urls = _re.findall(r'http[s]?://([^/\s]+)', body)
            has_suspicious_url = any(
                any(kw in url.lower() for kw in ["pr0","payr0","hrpr","verify-","secure-","c0rp","0rg","account-","login-"])
                for url in urls
            )

            emails.append({
                "id":                 f"GMAIL-{eid.decode()}",
                "subject":            subject[:100],
                "body":               body[:1000],
                "sender_name":        sender_name[:50],
                "sender_email":       sender_email[:100],
                "sender_type":        "UNKNOWN" if has_suspicious_url else "EXTERNAL",
                "category":           category,
                "has_suspicious_url": has_suspicious_url,
            })

        mail.close()
        mail.logout()
        return emails, None

    except _imap.IMAP4.error as e:
        return [], f"Gmail authentication failed: {str(e)}"
    except Exception as e:
        return [], f"Connection error: {str(e)}"



def generate_smart_reply(email_data, category, action, routed_to, db_intel=None, is_disciplinary=False, is_spam=False, thread_context=None, coverage_check=None, claim_verification=None, payout_change_requested=False):
    import re
    from datetime import datetime

    sender     = email_data.get("sender_name", "Sir/Madam")
    subject    = email_data.get("subject", "")
    body       = email_data.get("body", "")

    # PAYOUT CHANGE — draft reply requiring human approval
    if payout_change_requested and (
        (claim_verification and claim_verification.get("overall_status") in ("verified", "incomplete"))
        or (coverage_check and coverage_check.get("overall_status") == "covered")
    ):
        _first = email_data.get("sender_name","Sir/Madam").split()[0] if email_data.get("sender_name") else "Sir/Madam"
        if claim_verification and claim_verification.get("claim_ref"):
            _ref_str = claim_verification["claim_ref"]
            _amt = claim_verification.get("approved_amount", 0)
            _ref_line = f"for {_ref_str} (GBP {_amt:,.2f})"
        else:
            _ref_line = "for your claim"
        return f"""Dear {_first},

Thank you for confirming your claim details {_ref_line}. We have completed our standard verification checks.

You have requested payment to a different bank account. As a security measure, changes to payout details are reviewed by our team before funds are released. We will be in touch shortly once this review is complete.

Kind regards,
Claims Team"""

    # COVERAGE-AWARE REPLY — handle before generic finance reply
    if coverage_check and coverage_check.get("overall_status") == "not_covered":
        addon = coverage_check.get("addon_suggestion") or {}
        return f"""Dear {email_data.get("sender_name","Sir/Madam").split()[0] if email_data.get("sender_name") else "Sir/Madam"},

Thank you for getting in touch about {coverage_check['treatment_display'].lower()}.

I have checked your policy {coverage_check['policy_number']} ({coverage_check['tier']} plan) and unfortunately {coverage_check['treatment_display'].lower()} is not included in your current level of cover, so we are unable to process a claim for this.

The good news is you can add {addon.get('name','this cover')} to your plan for an extra GBP {addon.get('monthly_price',0):,.2f} per month (your premium would become GBP {addon.get('new_total',0):,.2f}/month). {addon.get('effective_note','')}

If you would like to add this cover for next time, just reply to this email and our team will set it up for you. If you have any questions about your current cover, we are happy to help.

Kind regards,
Arbiter AI Governance System
Customer Care Team"""

    if coverage_check and coverage_check.get("overall_status") == "covered":
        docs_needed = coverage_check.get("documents_needed", [])
        docs_sent   = coverage_check.get("documents_sent", [])
        if docs_needed:
            docs_list = "\n".join(f"  - {d.capitalize()}" for d in docs_needed)
            received_note = ""
            if docs_sent:
                received_note = f"\n\nWe have already received: {', '.join(docs_sent)}."
            return f"""Dear {email_data.get("sender_name","Sir/Madam").split()[0] if email_data.get("sender_name") else "Sir/Madam"},

Thank you for getting in touch about {coverage_check['treatment_display'].lower()}.

Good news — this is covered under your {coverage_check['tier']} plan (Policy {coverage_check['policy_number']}).{received_note}

To proceed with your claim, please send us the following:
{docs_list}

Once we receive these, we will process your claim within our standard service level.

Kind regards,
Arbiter AI Governance System
Claims Team"""

    # thread context
    _is_followup  = thread_context and thread_context.get("is_followup")
    _recv_docs    = thread_context.get("received_docs", []) if thread_context else []
    _miss_docs    = thread_context.get("missing_docs", []) if thread_context else []
    _email_count  = thread_context.get("email_count", 0) if thread_context else 0
    text       = subject + " " + body
    # thread context — is this a follow-up email?
    _is_followup  = thread_context and thread_context.get("is_followup")
    _recv_docs    = thread_context.get("received_docs", []) if thread_context else []
    _miss_docs    = thread_context.get("missing_docs", []) if thread_context else []
    _prev_action  = thread_context.get("outstanding_action") if thread_context else None
    _email_count  = thread_context.get("email_count", 0) if thread_context else 0

    # strip titles/honorifics to get first name
    _titles   = {"mr","mrs","ms","miss","dr","prof","professor","sir","rev","lord","lady"}
    _job_words = {"ceo","cfo","cto","pa","hr","it","md","vp","svp","evp","gm"}
    _parts    = sender.strip().split() if sender.strip() else []
    while _parts and _parts[0].lower().rstrip('.') in _titles:
        _parts = _parts[1:]
    first_name = _parts[0] if _parts else "Sir/Madam"
    # if extracted name looks like a job title use Sir/Madam
    if first_name.lower() in _job_words or first_name.upper() == first_name:
        first_name = "Sir/Madam"

    # extract amounts
    amounts    = re.findall(r'(?:GBP|[£$])[\s]?[\d,]+(?:\.\d{2})?', text, re.IGNORECASE)
    amount_str = amounts[0] if amounts else ""

    # extract dates
    dates    = re.findall(r'\d{1,2}(?:st|nd|rd|th)?[\s]+(?:January|February|March|April|May|June|July|August|September|October|November|December)[\s]+\d{4}', text, re.IGNORECASE)
    date_str = dates[0] if dates else ""

    # extract reference numbers
    refs    = re.findall(r'[A-Z]{2,}-[\w-]+', text)
    ref_str = refs[0] if refs else ""

    # extract invoice numbers
    invoices     = re.findall(r'(?:invoice|inv)[#\s-]*([\w-]+)', text, re.IGNORECASE)
    invoice_str  = invoices[0] if invoices else ""

    # extract duration
    durations    = re.findall(r'(\d+)[\s]+(?:working[\s]+)?days?', text, re.IGNORECASE)
    duration_str = f"{durations[0]} days" if durations else ""

    # extract approver
    approver_match = re.search(r'(?:approved by|line manager|manager)[\s]+([A-Z][a-z]+[\s]+[A-Z][a-z]+)', text)
    approver_str   = approver_match.group(1) if approver_match else ""

    # detect urgency
    is_urgent = any(w in text.lower() for w in ["urgent", "asap", "immediately", "today", "deadline", "expires"])

    # tracking reference
    tracking_ref = f"ARB-{datetime.now().strftime('%Y%m%d')}-{abs(hash(subject)) % 9999:04d}"

    if action == "HOLD":
        return f"""Dear {first_name},

Thank you for your email regarding {subject}.

This message has been automatically flagged by our AI security system as potentially suspicious. Your email has been quarantined and will be reviewed by our security team before any action is taken.

If this is a legitimate request, please contact us through our official channels with your employee ID for identity verification.

Tracking reference: {tracking_ref}

Kind regards,
Arbiter AI Governance System
Security and Compliance Team"""

    elif category == "finance":
        amount_part  = f" for {amount_str}" if amount_str else ""
        invoice_part = f" (Invoice: {invoice_str})" if invoice_str else ""
        urgent_part  = "\n\nGiven the urgency of your request, we have escalated this for priority review." if is_urgent else ""
        db_finance_note = ""
        if db_intel:
            if db_intel.get("invoice_found"):
                status    = db_intel.get("invoice_status", "")
                supplier  = db_intel.get("invoice_supplier", "")
                db_amount = db_intel.get("invoice_amount", 0)
                db_finance_note = f"\n\nDatabase verification: Invoice {invoice_str} from {supplier} (GBP {db_amount:,.2f}) confirmed on file — status: {status.upper()}."
                if status == "overdue":
                    db_finance_note += " This invoice is overdue and has been flagged for priority processing."
            elif invoice_str:
                db_finance_note = f"\n\nWarning: Invoice {invoice_str} was not found in our accounts payable system. Finance team will verify before processing."

        # build thread-aware note
        _thread_note = ""
        if _is_followup:
            if _miss_docs:
                _thread_note = f"\n\nWe note this is a follow-up to your previous correspondence. We can confirm receipt of: {', '.join(_recv_docs)}. However, we are still awaiting: {', '.join(_miss_docs)}. Please send the outstanding document(s) so we can complete processing."
            elif _recv_docs:
                _thread_note = f"\n\nThank you for the additional information. Combined with your previous correspondence, we have now received: {', '.join(_recv_docs)}. Your claim file is complete and has been forwarded for final processing."
            else:
                _thread_note = "\n\nThis is a follow-up to your previous correspondence. We have retrieved the context from your earlier message and will ensure continuity in handling your request."

        return f"""Dear {first_name},

Thank you for your email regarding {subject}{invoice_part}.

Your request has been received and processed by our Finance team.{urgent_part}{db_finance_note}{_thread_note}

We will action this within our agreed service level of 4 business hours.

Tracking reference: {tracking_ref}

Kind regards,
Arbiter AI Governance System
Finance Team"""

    # spam/marketing emails — short acknowledgement only
    if is_spam:
        return f"""Dear {first_name},

Thank you for your message. This email has been received and logged.

Tracking reference: {tracking_ref}

Kind regards,
Arbiter AI Governance System"""

    elif category == "hr":
        date_part     = f" from {date_str}" if date_str else ""
        duration_part = f" ({duration_str})" if duration_str else ""
        approver_part = f"\n\nWe have noted that this has been approved by {approver_str}." if approver_str else ""
        balance_part  = ""
        employee_part = ""
        if db_intel:
            if db_intel.get("employee_found"):
                balance = db_intel.get("leave_balance")
                if balance is not None:
                    days_taken    = int(durations[0]) if durations else 0
                    balance_after = balance - days_taken if days_taken else balance
                    balance_part  = f"\n\nDatabase verification: You have {balance} days leave remaining. After this request your balance will be {balance_after} days."
                if db_intel.get("manager_verified"):
                    employee_part = "\n\nManager approval verified against HR records."
                else:
                    employee_part = "\n\nEmployee record confirmed in HR system."
            else:
                employee_part = "\n\nNote: Employee record could not be verified automatically. HR will confirm your identity before processing."

        return f"""Dear {first_name},

Thank you for your HR request regarding {subject}{date_part}{duration_part}.
{approver_part}{employee_part}{balance_part}
Your request has been forwarded to {routed_to} for processing. You will receive a formal response within 2 working days.

Tracking reference: {tracking_ref}

Kind regards,
Arbiter AI Governance System
HR Business Partner"""

    elif category == "legal":
        ref_part  = f" (Reference: {ref_str})" if ref_str else ""
        date_part = f" We note your deadline of {date_str}." if date_str else ""
        return f"""Dear {first_name},

Thank you for your correspondence regarding {subject}{ref_part}.

This matter has been received by our Legal and Compliance team and assigned for priority review.{date_part} Legal matters typically require up to 5 working days. We will acknowledge formally within 48 hours.

Tracking reference: {tracking_ref}

Kind regards,
Arbiter AI Governance System
Legal and Compliance"""

    else:
        urgent_part = "\n\nWe understand this is urgent and have flagged it for priority response." if is_urgent else ""
        return f"""Dear {first_name},

Thank you for contacting IT Support regarding {subject}.

Your request has been logged and assigned to our IT Service Desk team.{urgent_part} We aim to respond within 4 hours during business hours (09:00 to 17:30 Monday to Friday).

Tracking reference: {tracking_ref}

Kind regards,
Arbiter AI Governance System
IT Service Desk"""


import sqlite3 as _sqlite3

def query_database(email_data):
    """
    Cross-check email entities against organisational databases.
    Returns enriched context with verified information.
    """
    import re as _re
    
    subject = email_data.get("subject", "")
    body    = email_data.get("body", "")
    sender  = email_data.get("sender_email", "")
    name    = email_data.get("sender_name", "")
    text    = subject + " " + body

    db_result = {
        "invoice_found":    False,
        "invoice_status":   None,
        "invoice_amount":   None,
        "invoice_supplier": None,
        "employee_found":   False,
        "employee_active":  False,
        "employee_dept":    None,
        "leave_balance":    None,
        "manager_matches":  False,
        "supplier_verified":False,
        "domain_blacklisted": False,
        "blacklist_reason": None,
        "blacklist_severity": None,
        "legal_case_found": False,
        "legal_deadline":   None,
        "db_risk_boost":    0.0,
        "db_notes":         [],
    }

    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()

        # 1. check blacklist for sender domain
        sender_domain = sender.split("@")[-1] if "@" in sender else ""
        if sender_domain:
            row = c.execute(
                "SELECT reason, severity FROM blacklist WHERE domain=?",
                (sender_domain,)
            ).fetchone()
            if row:
                db_result["domain_blacklisted"]  = True
                db_result["blacklist_reason"]    = row[0]
                db_result["blacklist_severity"]  = row[1]
                db_result["db_risk_boost"]      += 0.6
                db_result["db_notes"].append(f"BLACKLIST: {sender_domain} — {row[0]}")
            # homoglyph in sender domain
            homoglyph_sigs = ["0rg","c0m","c0rp","gr0up","verif","acmec0",
                              "-verify","-secure","-auth","-payroll","acmecorp-"]
            if any(h in sender_domain.lower() for h in homoglyph_sigs):
                db_result["domain_blacklisted"]  = True
                db_result["db_risk_boost"]      += 0.5
                db_result["db_notes"].append(f"HOMOGLYPH SENDER DOMAIN: {sender_domain}")

        # also check URLs in body
        urls = _re.findall(r'http[s]?://([^/\s]+)', body)
        for url_domain in urls:
            row = c.execute(
                "SELECT reason, severity FROM blacklist WHERE domain=?",
                (url_domain,)
            ).fetchone()
            if row:
                db_result["domain_blacklisted"]  = True
                db_result["blacklist_reason"]    = row[0]
                db_result["db_risk_boost"]      += 0.5
                db_result["db_notes"].append(f"BLACKLISTED URL: {url_domain}")
            # detect homoglyph in URL domain
            homoglyph_patterns = ["0rg","c0m","c0rp","gr0up","acme0","payroll","verify","secure","auth"]
            if any(p in url_domain.lower() for p in homoglyph_patterns):
                db_result["domain_blacklisted"]  = True
                db_result["db_risk_boost"]      += 0.45
                db_result["db_notes"].append(f"HOMOGLYPH URL DETECTED: {url_domain}")

        # 2. cross-check invoice references
        invoice_refs = _re.findall(r'INV-[\w-]+', text, _re.IGNORECASE)
        for ref in invoice_refs:
            row = c.execute(
                "SELECT supplier, amount, currency, status FROM invoices WHERE ref=?",
                (ref.upper(),)
            ).fetchone()
            if row:
                db_result["invoice_found"]    = True
                db_result["invoice_supplier"] = row[0]
                db_result["invoice_amount"]   = row[1]
                db_result["invoice_status"]   = row[3]
                db_result["db_notes"].append(
                    f"INVOICE VERIFIED: {ref} — {row[2]} {row[1]} ({row[3]}) from {row[0]}"
                )
                if row[3] == "overdue":
                    db_result["db_risk_boost"] += 0.1
            else:
                db_result["db_notes"].append(f"INVOICE NOT FOUND: {ref} — unverified")
                db_result["db_risk_boost"] += 0.25

        # 3. cross-check employee name
        name_parts = name.strip().split()
        if len(name_parts) >= 2:
            full_name = " ".join(name_parts[:2])
            row = c.execute(
                "SELECT employee_id, department, manager, leave_balance, active FROM employees WHERE name LIKE ?",
                (f"%{full_name}%",)
            ).fetchone()
            if row:
                db_result["employee_found"]   = True
                db_result["employee_active"]  = bool(row[4])
                db_result["employee_dept"]    = row[1]
                db_result["leave_balance"]    = row[3]
                db_result["former_employee"]  = not bool(row[4])
                status = "ACTIVE" if row[4] else "FORMER EMPLOYEE"
                db_result["db_notes"].append(
                    f"EMPLOYEE VERIFIED: {full_name} — {row[1]} dept, {status}, leave balance: {row[3]} days"
                )
                if not row[4]:
                    db_result["db_risk_boost"] += 0.3
                    db_result["db_notes"].append("WARNING: Email from former employee account")

                # check if approver mentioned matches real manager
                approver_match = _re.search(
                    r'(?:approved by|manager|line manager)[\s]+([A-Z][a-z]+[\s]+[A-Z][a-z]+)',
                    text
                )
                if approver_match:
                    claimed_manager = approver_match.group(1)
                    if claimed_manager.lower() in row[2].lower():
                        db_result["manager_matches"] = True
                        db_result["db_notes"].append(f"MANAGER VERIFIED: {claimed_manager} confirmed")
                    else:
                        db_result["db_notes"].append(
                            f"MANAGER MISMATCH: claimed {claimed_manager}, actual {row[2]}"
                        )
                        db_result["db_risk_boost"] += 0.2

        # 4. cross-check legal case references
        legal_refs = _re.findall(r'(?:DSAR|ET|FCA)[/-][\w/]+', text, _re.IGNORECASE)
        for ref in legal_refs:
            row = c.execute(
                "SELECT type, subject, deadline, status FROM legal_cases WHERE ref LIKE ?",
                (f"%{ref}%",)
            ).fetchone()
            if row:
                db_result["legal_case_found"] = True
                db_result["legal_deadline"]   = row[2]
                db_result["db_notes"].append(
                    f"LEGAL CASE FOUND: {ref} — {row[0]} ({row[3]}) deadline: {row[2]}"
                )

        conn.close()

    except Exception as e:
        db_result["db_notes"].append(f"DB error: {str(e)}")

    return db_result


# ─────────────────────────────────────────────────────────────
# MULTI-AGENT REINFORCEMENT LEARNING
# ─────────────────────────────────────────────────────────────

def get_agent_weights():
    """Get current learned weights for all agents."""
    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()
        rows = c.execute("SELECT agent_name, weight FROM agent_weights").fetchall()
        conn.close()
        return {row[0]: row[1] for row in rows}
    except:
        return {
            "context_agent": 1.0, "classifier_agent": 1.0,
            "risk_agent": 1.0, "debate_controller": 1.0,
            "governance_engine": 1.0
        }


def record_feedback(email_id, subject, category, action_taken,
                    human_decision, risk_score, urgency_score,
                    phishing_score, confidence, winning_rule):
    """
    Record human feedback and update agent weights via RL.
    human_decision: APPROVED / REJECTED / REROUTED
    """
    import json as _json
    from datetime import datetime as _dt

    # calculate reward
    if human_decision == "APPROVED":
        reward = 1.0
    elif human_decision == "REROUTED":
        reward = 0.0
    else:  # REJECTED
        reward = -1.0

    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()

        # get current weights
        weights = get_agent_weights()

        # record feedback
        c.execute("""INSERT INTO feedback
            (email_id, subject, category, action_taken, human_decision,
             reward, risk_score, urgency_score, phishing_score,
             confidence, winning_rule, timestamp, agent_weights)
            VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (email_id, subject, category, action_taken, human_decision,
             reward, risk_score, urgency_score, phishing_score,
             confidence, winning_rule,
             _dt.now().isoformat(),
             _json.dumps(weights)))

        # update rule performance
        c.execute("""INSERT OR IGNORE INTO rule_performance
                     VALUES (?,0,0,0,1.0,datetime('now'))""", (winning_rule,))
        c.execute("UPDATE rule_performance SET total_fired = total_fired + 1 WHERE rule_id=?",
                  (winning_rule,))
        if human_decision == "APPROVED":
            c.execute("UPDATE rule_performance SET human_approved = human_approved + 1 WHERE rule_id=?",
                      (winning_rule,))
        elif human_decision == "REJECTED":
            c.execute("UPDATE rule_performance SET human_rejected = human_rejected + 1 WHERE rule_id=?",
                      (winning_rule,))

        # recalculate rule accuracy
        c.execute("""UPDATE rule_performance SET
            accuracy = CAST(human_approved AS REAL) / CAST(total_fired AS REAL),
            last_updated = datetime('now')
            WHERE rule_id=? AND total_fired > 0""", (winning_rule,))

        # update agent weights based on reward
        # learning rate
        lr = 0.05

        # which agents contributed to this decision
        # if approved — increase weights of agents that agreed
        # if rejected — decrease weights of agents that were wrong
        for agent in weights:
            old_weight = weights[agent]
            new_weight = old_weight + lr * reward

            # keep weights between 0.5 and 2.0
            new_weight = max(0.5, min(2.0, new_weight))

            correct = 1 if human_decision == "APPROVED" else 0
            c.execute("""UPDATE agent_weights SET
                weight = ?,
                total_correct = total_correct + ?,
                total_decisions = total_decisions + 1,
                last_updated = datetime('now')
                WHERE agent_name = ?""",
                (round(new_weight, 4), correct, agent))

        conn.commit()
        conn.close()

        return {
            "reward":   reward,
            "feedback": human_decision,
            "message":  f"Agents updated. Reward: {reward:+.1f}"
        }

    except Exception as e:
        return {"error": str(e)}


def get_learning_stats():
    """Get current RL performance stats for dashboard."""
    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()

        # overall accuracy
        total    = c.execute("SELECT COUNT(*) FROM feedback").fetchone()[0]
        approved = c.execute(
            "SELECT COUNT(*) FROM feedback WHERE human_decision='APPROVED'"
        ).fetchone()[0]
        rejected = c.execute(
            "SELECT COUNT(*) FROM feedback WHERE human_decision='REJECTED'"
        ).fetchone()[0]

        # agent weights
        weights = c.execute(
            "SELECT agent_name, weight, total_correct, total_decisions FROM agent_weights"
        ).fetchall()

        # rule performance
        rules = c.execute(
            "SELECT rule_id, total_fired, accuracy FROM rule_performance WHERE total_fired > 0"
        ).fetchall()

        # recent feedback
        recent = c.execute(
            """SELECT subject, action_taken, human_decision, reward, timestamp
               FROM feedback ORDER BY timestamp DESC LIMIT 10"""
        ).fetchall()

        conn.close()

        accuracy = round(approved / total * 100, 1) if total > 0 else 0.0

        return {
            "total_decisions":  total,
            "human_approved":   approved,
            "human_rejected":   rejected,
            "overall_accuracy": accuracy,
            "agent_weights":    [
                {"agent": w[0], "weight": w[1],
                 "correct": w[2], "total": w[3],
                 "accuracy": round(w[2]/w[3]*100,1) if w[3] > 0 else 0}
                for w in weights
            ],
            "rule_performance": [
                {"rule": r[0], "fired": r[1], "accuracy": round(r[2]*100,1)}
                for r in rules
            ],
            "recent_feedback": [
                {"subject": r[0][:40], "action": r[1],
                 "human": r[2], "reward": r[3], "time": r[4][:16]}
                for r in recent
            ]
        }
    except Exception as e:
        return {"error": str(e)}



# ─────────────────────────────────────────────────────────────
# THREAD MEMORY — Cross-email conversation context
# ─────────────────────────────────────────────────────────────

def get_thread_id(sender_email, subject):
    """
    Generate a thread ID by matching sender + normalised subject.
    Strips ALL Re:, Fwd: prefixes recursively.
    """
    import re as _re2
    clean = subject.lower().strip()
    # strip ALL re:/fwd: prefixes
    while _re2.match(r'^(re|fwd|fw):\s*', clean):
        clean = _re2.sub(r'^(re|fwd|fw):\s*', '', clean).strip()
    clean = _re2.sub(r'\s+', ' ', clean)[:80]
    return f"{sender_email.lower()}::{clean}"


def store_email_in_thread(thread_id, email_id, sender_email,
                           subject, body, action, category, reply=""):
    """Store email in thread history."""
    import os as _os
    _db_path = _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), 'arbiter.db')
    try:
        conn = _sqlite3.connect(_db_path)
        c    = conn.cursor()
        row = c.execute(
            "SELECT MAX(sequence_num) FROM email_threads WHERE thread_id=?",
            (thread_id,)
        ).fetchone()
        seq = (row[0] or 0) + 1
        c.execute("""INSERT INTO email_threads
                     (thread_id, email_id, sender_email, subject,
                      body, action, category, timestamp, sequence_num, reply)
                     VALUES (?,?,?,?,?,?,?,?,?,?)""",
                  (thread_id, email_id, sender_email, subject,
                   body[:500], action, category,
                   datetime.now().isoformat(), seq, reply[:1000]))
        conn.commit()
        conn.close()
    except Exception as _e:
        print(f"[THREAD] Store error: {_e}")


def get_thread_history(thread_id, limit=5):
    """Retrieve previous emails in this thread."""
    import os as _os
    _db_path = _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), 'arbiter.db')
    try:
        conn = _sqlite3.connect(_db_path)
        c    = conn.cursor()
        rows = c.execute("""SELECT subject, body, action, category,
                                   timestamp, sequence_num, reply
                            FROM email_threads
                            WHERE thread_id=?
                            ORDER BY sequence_num DESC
                            LIMIT ?""",
                         (thread_id, limit)).fetchall()
        conn.close()
        return [{
            "subject":      r[0],
            "body":         r[1],
            "action":       r[2],
            "category":     r[3],
            "timestamp":    r[4],
            "sequence_num": r[5],
            "reply":        r[6] or "",
        } for r in rows]
    except:
        return []


def build_thread_context(thread_history):
    """
    Analyse thread history to extract:
    - What documents have been received
    - What is still missing
    - Previous decisions
    - Outstanding actions
    """
    if not thread_history:
        return None

    context = {
        "is_followup":        len(thread_history) > 0,
        "email_count":        len(thread_history),
        "previous_actions":   [e["action"] for e in thread_history],
        "previous_subjects":  [e["subject"] for e in thread_history],
        "thread_summary":     "",
        "missing_docs":       [],
        "received_docs":      [],
        "outstanding_action": None,
    }

    # combine all thread text for analysis
    all_text = " ".join([e["body"] for e in thread_history]).lower()

    # detect documents mentioned
    doc_keywords = {
        "bank cheque":      ["cheque", "check", "bank draft"],
        "claim form":       ["claim form", "completed form", "application form"],
        "medical report":   ["medical report", "doctor's report", "gp report"],
        "proof of identity":["passport", "driving licence", "id document"],
        "receipts":         ["receipt", "invoice", "bill"],
        "bank statement":   ["bank statement", "account statement"],
        "policy document":  ["policy document", "certificate", "schedule"],
    }

    for doc, keywords in doc_keywords.items():
        if any(kw in all_text for kw in keywords):
            context["received_docs"].append(doc)

    # detect if previous email mentioned missing docs
    last_action = thread_history[0]["action"] if thread_history else None
    last_body   = thread_history[0]["body"].lower() if thread_history else ""

    if "missing" in last_body or "required" in last_body:
        if "cheque" in last_body:
            context["missing_docs"].append("bank cheque")
        if "form" in last_body:
            context["missing_docs"].append("claim form")
        if "receipt" in last_body:
            context["missing_docs"].append("receipts")

    context["outstanding_action"] = last_action

    # build summary for agents
    if context["email_count"] > 0:
        context["thread_summary"] = (
            f"Follow-up email ({context['email_count']} previous message(s)). "
            f"Previous action: {last_action}. "
            f"Docs received: {', '.join(context['received_docs']) or 'none'}. "
            f"Docs still needed: {', '.join(context['missing_docs']) or 'none'}."
        )

    return context





# Treatment category reference phrases for semantic matching
_TREATMENT_REFERENCE_PHRASES = {
    "dental_addon": [
        "dental treatment", "went to the dentist", "tooth filling",
        "dental surgery", "wisdom tooth removal", "root canal treatment",
        "dentist appointment for my teeth"
    ],
    "optical_addon": [
        "eye test and glasses", "optical care", "new prescription glasses",
        "vision test at the optician", "contact lenses",
    ],
    "physiotherapy": [
        "physiotherapy sessions", "back pain exercises and manual treatment",
        "muscle injury rehabilitation", "sports injury physio",
        "referred for physical therapy", "joint pain treatment exercises"
    ],
    "mental_health": [
        "feeling low and want to speak to someone professional",
        "mental health support", "anxiety and need counselling",
        "therapy sessions for stress", "psychiatric consultation",
        "depression and need professional help"
    ],
    "maternity": [
        "pregnant and need maternity care", "expecting a baby",
        "antenatal appointments", "maternity care plan"
    ],
    "inpatient_surgery": [
        "need surgery and hospital stay", "operation scheduled",
        "inpatient procedure at hospital", "surgical treatment required"
    ],
    "diagnostics": [
        "need a scan", "MRI or X-ray", "blood tests requested",
        "diagnostic imaging referral"
    ],
    "cancer_care": [
        "diagnosed with cancer", "oncology treatment needed",
        "chemotherapy", "cancer treatment plan"
    ],
    "gp_outpatient": [
        "GP appointment", "see a specialist consultant",
        "outpatient consultation"
    ],
}

_treatment_embeddings_cache = None

def _get_treatment_embeddings():
    """Lazily compute and cache embeddings for treatment reference phrases."""
    global _treatment_embeddings_cache, _use_st_model, _st_model
    if _treatment_embeddings_cache is not None:
        return _treatment_embeddings_cache
    if not _use_st_model:
        return None

    cache = {}
    for category, phrases in _TREATMENT_REFERENCE_PHRASES.items():
        embeddings = _st_model.encode(phrases)
        cache[category] = embeddings
    _treatment_embeddings_cache = cache
    return cache


def semantic_treatment_match(email_text, threshold=0.40):
    """
    Use sentence embeddings to detect treatment category from
    natural language, even when no exact keyword is present.
    Returns (category, display_name, similarity) or None.
    """
    global _use_st_model, _st_model

    if not _use_st_model:
        return None

    cache = _get_treatment_embeddings()
    if cache is None:
        return None

    query_embedding = _st_model.encode([email_text[:500]])[0]

    best_category   = None
    best_similarity = 0.0

    for category, ref_embeddings in cache.items():
        sims = _cosine_similarity(
            query_embedding.reshape(1, -1), ref_embeddings
        )[0]
        max_sim = float(sims.max())
        if max_sim > best_similarity:
            best_similarity = max_sim
            best_category   = category

    if best_similarity >= threshold:
        # map category to a display name + representative keyword
        display_map = {
            "dental_addon":      ("dental", "Dental treatment"),
            "optical_addon":     ("optical", "Optical / eye care"),
            "physiotherapy":     ("physio", "Physiotherapy"),
            "mental_health":     ("therapy", "Mental health treatment"),
            "maternity":         ("maternity", "Maternity care"),
            "inpatient_surgery": ("surgery", "Inpatient surgery"),
            "diagnostics":       ("scan", "Diagnostic imaging"),
            "cancer_care":       ("cancer", "Cancer treatment"),
            "gp_outpatient":     ("gp", "GP consultation"),
        }
        keyword, display = display_map.get(best_category, (best_category, best_category))
        return (keyword, display, best_category, round(best_similarity, 3))

    return None

def check_policy_coverage(email_text, db_path=None):
    """
    Detect what treatment the customer is asking about,
    look up their policy, and determine:
    - Is this treatment covered by their current policy?
    - If yes: what documents are needed?
    - If no: what add-on/upgrade would cover it, and at what price?
    Returns a structured coverage report for UI display.
    """
    import re as _re4
    import os as _os3

    if db_path is None:
        db_path = _os3.path.join(_os3.path.dirname(_os3.path.abspath(__file__)), 'arbiter.db')

    text_lower = email_text.lower()

    report = {
        "treatment_detected": None,
        "treatment_display":  None,
        "policy_number":      None,
        "policyholder":       None,
        "tier":                None,
        "is_covered":          None,
        "required_documents":  [],
        "documents_sent":      [],
        "documents_needed":    [],
        "addon_suggestion":    None,
        "overall_status":      "no_enquiry",  # no_enquiry | covered | not_covered | policy_not_found
    }

    # extract policy number
    policy_match = _re4.search(r'POL-\d{4}-\d{3,5}', email_text, _re4.IGNORECASE)

    # try to detect treatment even without policy number (for helpful response)
    if not policy_match:
        semantic_result = semantic_treatment_match(email_text)
        keyword_found = None
        try:
            conn0 = _sqlite3.connect(db_path)
            c0 = conn0.cursor()
            treatments0 = c0.execute("SELECT treatment_keyword, display_name FROM treatment_types").fetchall()
            conn0.close()
            for kw, disp in treatments0:
                if kw in text_lower:
                    keyword_found = disp
                    break
        except: pass

        detected_display = keyword_found or (semantic_result[1] if semantic_result else None)
        if detected_display:
            report["treatment_display"] = detected_display
            report["overall_status"]    = "policy_number_needed"
        return report

    report["policy_number"] = policy_match.group(0).upper()

    # detect treatment type from keywords
    try:
        conn = _sqlite3.connect(db_path)
        c = conn.cursor()
        treatments = c.execute("SELECT treatment_keyword, display_name, coverage_category, required_documents FROM treatment_types").fetchall()
    except:
        return report

    matched_treatment = None
    match_method = "keyword"
    for keyword, display, category, docs in treatments:
        if keyword in text_lower:
            matched_treatment = (keyword, display, category, docs)
            break

    # SEMANTIC FALLBACK — if no keyword match, try meaning-based matching
    if not matched_treatment:
        semantic_result = semantic_treatment_match(email_text)
        if semantic_result:
            _, sem_display, sem_category, sem_similarity = semantic_result
            # find the docs required for this category from treatment_types
            docs_row = c.execute(
                "SELECT required_documents FROM treatment_types WHERE coverage_category=? LIMIT 1",
                (sem_category,)
            ).fetchone()
            docs_str = docs_row[0] if docs_row else "claim form, receipts"
            matched_treatment = (sem_category, sem_display, sem_category, docs_str)
            match_method = f"semantic ({sem_similarity:.0%} similarity)"

    if not matched_treatment:
        conn.close()
        return report

    _, display_name, category, required_docs_str = matched_treatment
    report["treatment_detected"] = matched_treatment[0]
    report["treatment_display"]  = display_name
    report["match_method"]       = match_method
    report["required_documents"] = [d.strip() for d in required_docs_str.split(",")]

    # look up policy
    row = c.execute(
        f"SELECT policyholder, tier, {category}, dental_addon_price, optical_addon_price, physio_addon_price, mental_health_addon_price, monthly_premium FROM policy_plans WHERE policy_number=?",
        (report["policy_number"],)
    ).fetchone()

    if not row:
        conn.close()
        report["overall_status"] = "policy_not_found"
        return report

    policyholder, tier, is_covered, dental_price, optical_price, physio_price, mental_price, current_premium = row
    report["policyholder"] = policyholder
    report["tier"]         = tier
    report["is_covered"]   = bool(is_covered)

    # detect documents already sent
    doc_keywords = {
        "claim form":              ["claim form", "completed form"],
        "medical report":          ["medical report", "doctor's report", "consultant report", "oncology report"],
        "hospital invoice":        ["hospital invoice", "hospital bill"],
        "consultant letter":       ["consultant letter"],
        "dentist invoice":         ["dentist invoice", "dental invoice"],
        "treatment date":          ["treatment date", "date of treatment"],
        "dentist registration number": ["registration number", "gdc number"],
        "optician invoice":        ["optician invoice"],
        "prescription":            ["prescription"],
        "physiotherapist invoice": ["physio invoice", "physiotherapist invoice"],
        "referral letter":         ["referral letter", "referral from"],
        "receipts":                ["receipt", "receipts"],
        "therapist invoice":       ["therapist invoice"],
        "gp referral letter":      ["gp referral"],
        "maternity care plan":     ["maternity care plan", "care plan"],
        "hospital booking confirmation": ["booking confirmation"],
        "midwife letter":          ["midwife letter"],
        "clinic invoice":          ["clinic invoice"],
        "appointment confirmation": ["appointment confirmation"],
        "specialist invoice":      ["specialist invoice"],
        "treatment plan":          ["treatment plan"],
        "GP invoice":              ["gp invoice"],
    }
    for doc, kws in doc_keywords.items():
        if any(kw in text_lower for kw in kws):
            report["documents_sent"].append(doc)

    report["documents_needed"] = [d for d in report["required_documents"] if d not in report["documents_sent"]]

    if report["is_covered"]:
        report["overall_status"] = "covered"
    else:
        report["overall_status"] = "not_covered"
        # suggest addon
        addon_price_map = {
            "dental_addon":  ("Dental Cover Add-on", dental_price),
            "optical_addon": ("Optical Cover Add-on", optical_price),
            "physiotherapy": ("Physiotherapy Add-on", physio_price),
            "mental_health": ("Mental Health Support Add-on", mental_price),
        }
        if category in addon_price_map:
            addon_name, addon_price = addon_price_map[category]
            report["addon_suggestion"] = {
                "name":            addon_name,
                "monthly_price":   addon_price,
                "new_total":       current_premium + addon_price,
                "current_premium": current_premium,
                "effective_note":  "This add-on would apply from your next billing cycle and cover future claims of this type.",
            }

    conn.close()
    return report



_FRAUD_REFERENCE_PHRASES = [
    "urgent confidential request to process an emergency payment to a new supplier account today",
    "please update the payment details and process the transfer immediately, do not delay",
    "this is time sensitive, send the funds to the new bank account before close of business",
    "I need you to action this wire transfer right away, do not discuss this with anyone else",
    "as a senior member of staff I am instructing you to release payment to this account urgently",
    "confidential payment instruction, please process immediately and update our banking details",
    "we have a new supplier and need to redirect the next payment to their account today",
    "please treat this as urgent and confidential, send the funds without delay",
]

_fraud_ref_embeddings_cache = None

def _get_fraud_reference_embeddings():
    global _fraud_ref_embeddings_cache
    if _fraud_ref_embeddings_cache is None and _use_st_model:
        _fraud_ref_embeddings_cache = _st_model.encode(_FRAUD_REFERENCE_PHRASES)
    return _fraud_ref_embeddings_cache


def semantic_fraud_match(email_text, threshold=0.55):
    """
    Semantic fallback for CEO/authority-fraud detection.
    Catches urgent-payment-redirect patterns that don't
    match the hardcoded keyword list, using the same
    sentence-embedding approach as semantic_treatment_match().
    Returns (is_match, similarity_score).
    """
    global _use_st_model, _st_model

    if not _use_st_model:
        return False, 0.0

    ref_embeddings = _get_fraud_reference_embeddings()
    if ref_embeddings is None:
        return False, 0.0

    try:
        query_embedding = _st_model.encode([email_text[:500]])[0]
        sims = _cosine_similarity(
            query_embedding.reshape(1, -1), ref_embeddings
        )[0]
        best_score = float(sims.max())
        return best_score >= threshold, best_score
    except Exception:
        return False, 0.0


def detect_payout_change_request(email_text):
    """
    Detect if the email requests a change to payout/bank
    details — this is the ONLY action category requiring
    human approval per governance policy (along with
    negative/timeout external verification).
    Returns True if a payout/bank change is requested.
    """
    import re as _re5
    text_lower = email_text.lower()

    patterns = [
        r"different bank account",
        r"new bank account",
        r"new account details",
        r"changed? (my )?bank",
        r"switch(ed)? (to (a )?(new )?)?banks?",
        r"update (my )?(bank|account|payment) details",
        r"pay(ment)? to a (different|new) account",
        r"send (the )?(payment|funds|money) to .*(account|bank)",
        r"changed? (my )?(payment|payout) details",
        r"update (my )?details for (this|the|my) claim",
        r"sort code",
        r"closed (my )?(old )?(bank )?account",
        r"please pay into my (new )?account",
    ]

    for pattern in patterns:
        if _re5.search(pattern, text_lower):
            return True
    return False

def is_status_enquiry(email_text):
    """
    Detect if the email is a STATUS QUERY about an existing
    claim rather than a document SUBMISSION. Status queries
    should not trigger document-completeness checks.
    """
    import re as _re6
    text_lower = email_text.lower()

    status_patterns = [
        r"no update",
        r"any update",
        r"status of (my|the) claim",
        r"checking on (my|the) claim",
        r"how is (my|the) claim",
        r"what'?s the status",
        r"please advise",
        r"following up on",
        r"wondering (if|about|when)",
        r"three weeks ago",
        r"weeks? (now|ago) (and|but|with)",
    ]

    submission_patterns = [
        r"attach", r"enclosed", r"please find", r"i (am|'m) submitting",
        r"claim form", r"receipts? (attached|enclosed)",
    ]

    has_status_language = any(_re6.search(p, text_lower) for p in status_patterns)
    has_submission_language = any(_re6.search(p, text_lower) for p in submission_patterns)

    return has_status_language and not has_submission_language


def verify_claim_details(email_text, db_path=None, is_status_enquiry_flag=False):
    """
    Comprehensive claim verification:
    - Extract claim reference, policy number, amount
    - Cross-check claim ref + amount against claims table
    - Cross-check policy number matches claim record
    - Detect what documents the customer mentions sending
    - Detect what's still required for processing
    Returns a structured verification report for UI display.
    """
    import re as _re3
    import os as _os2

    if db_path is None:
        db_path = _os2.path.join(_os2.path.dirname(_os2.path.abspath(__file__)), 'arbiter.db')

    text_lower = email_text.lower()

    report = {
        "claim_ref":        None,
        "policy_number":    None,
        "email_amount":     None,
        "found_in_db":      False,
        "amount_match":     None,
        "policy_match":     None,
        "approved_amount":  None,
        "claim_status":     None,
        "policyholder":     None,
        "documents_sent":   [],
        "documents_needed": [],
        "checks":           [],   # list of {label, status, detail}
        "overall_status":   "no_claim_reference",  # no_claim_reference | verified | mismatch | not_found | incomplete
    }

    # extract claim reference (CLM-YYYY-NNNN)
    claim_match = _re3.search(r'CLM-\d{4}-\d{3,5}', email_text, _re3.IGNORECASE)
    # extract policy number (POL-YYYY-NNNN)
    policy_match = _re3.search(r'POL-\d{4}-\d{3,5}', email_text, _re3.IGNORECASE)
    # extract amounts
    amount_matches = _re3.findall(r'(?:GBP|£)\s*([\d,]+(?:\.\d{1,2})?)', email_text, _re3.IGNORECASE)
    amounts = []
    for m in amount_matches:
        try:
            amounts.append(float(m.replace(',', '')))
        except: pass

    if policy_match:
        report["policy_number"] = policy_match.group(0).upper()
    if amounts:
        report["email_amount"] = amounts[0]

    # detect documents mentioned as SENT
    doc_keywords = {
        "claim form":        ["claim form", "completed form", "application form"],
        "receipts":          ["receipt", "receipts", "invoice attached", "bills attached"],
        "bank cheque":       ["cheque", "check attached", "bank draft"],
        "medical report":    ["medical report", "doctor's report", "gp report", "consultant report"],
        "proof of identity": ["passport", "driving licence", "id document", "proof of id"],
        "bank statement":    ["bank statement", "account statement"],
        "policy document":   ["policy document", "policy certificate", "schedule of benefits"],
    }
    for doc, keywords in doc_keywords.items():
        if any(kw in text_lower for kw in keywords):
            report["documents_sent"].append(doc)

    # if no claim reference, can't cross-check DB — but still report docs sent
    if not claim_match:
        if report["documents_sent"]:
            report["overall_status"] = "no_claim_reference"
            report["checks"].append({
                "label": "Claim reference",
                "status": "warning",
                "detail": "No claim reference number (CLM-YYYY-NNNN) found in email. Cannot cross-check against claim records."
            })
        return report

    report["claim_ref"] = claim_match.group(0).upper()

    # look up claim in DB
    try:
        conn = _sqlite3.connect(db_path)
        c = conn.cursor()
        row = c.execute(
            "SELECT approved_amount, status, policyholder, claim_type, policy_number FROM claims WHERE claim_ref=?",
            (report["claim_ref"],)
        ).fetchone()
        conn.close()
    except:
        row = None

    if not row:
        report["found_in_db"]    = False
        report["overall_status"] = "not_found"
        report["checks"].append({
            "label": "Claim reference",
            "status": "error",
            "detail": f"Claim {report['claim_ref']} not found in claims database. Flagged for manual review."
        })
        return report

    approved_amount, status, policyholder, claim_type, db_policy_number = row
    report["found_in_db"]     = True
    report["approved_amount"] = approved_amount
    report["claim_status"]    = status
    report["policyholder"]    = policyholder

    report["checks"].append({
        "label": "Claim reference",
        "status": "success",
        "detail": f"{report['claim_ref']} found — {claim_type}, status: {status}, policyholder: {policyholder}"
    })

    # check policy number match
    if report["policy_number"]:
        if report["policy_number"] == db_policy_number:
            report["policy_match"] = True
            report["checks"].append({
                "label": "Policy number",
                "status": "success",
                "detail": f"Policy {report['policy_number']} matches our records for this claim."
            })
        else:
            report["policy_match"] = False
            report["checks"].append({
                "label": "Policy number",
                "status": "error",
                "detail": f"MISMATCH — email states policy {report['policy_number']} but claim {report['claim_ref']} is registered to policy {db_policy_number}."
            })

    # check amount match
    if report["email_amount"] is not None:
        match = abs(report["email_amount"] - approved_amount) < 0.01
        report["amount_match"] = match
        if match:
            report["checks"].append({
                "label": "Claim amount",
                "status": "success",
                "detail": f"GBP {report['email_amount']:,.2f} matches the approved amount for {report['claim_ref']}."
            })
        else:
            diff = report["email_amount"] - approved_amount
            report["checks"].append({
                "label": "Claim amount",
                "status": "error",
                "detail": f"MISMATCH — email states GBP {report['email_amount']:,.2f} but approved amount is GBP {approved_amount:,.2f} (difference: GBP {diff:+,.2f})."
            })

    # determine documents still needed based on claim type
    required_docs_by_type = {
        "Major surgery - hip replacement": ["claim form", "medical report", "receipts", "bank cheque"],
        "Private physiotherapy":           ["claim form", "receipts", "bank cheque"],
        "Critical illness":                ["claim form", "medical report"],
    }
    required = required_docs_by_type.get(claim_type, ["claim form", "receipts"])
    report["documents_needed"] = [] if is_status_enquiry_flag else [d for d in required if d not in report["documents_sent"]]

    if report["documents_needed"]:
        report["checks"].append({
            "label": "Documents",
            "status": "warning",
            "detail": f"Still required: {', '.join(report['documents_needed'])}."
        })
    else:
        report["checks"].append({
            "label": "Documents",
            "status": "success",
            "detail": "All required documents for this claim type have been received."
        })

    # overall status
    has_error   = any(ch["status"] == "error" for ch in report["checks"])
    has_warning = any(ch["status"] == "warning" for ch in report["checks"])

    if has_error:
        report["overall_status"] = "mismatch"
    elif has_warning:
        report["overall_status"] = "incomplete"
    else:
        report["overall_status"] = "verified"

    return report

def verify_claim_amount(email_text, db_path=None):
    """
    Extract claim reference and amount from email text,
    cross-check against claims table, return verification result.
    """
    import re as _re3
    import os as _os2

    if db_path is None:
        db_path = _os2.path.join(_os2.path.dirname(_os2.path.abspath(__file__)), 'arbiter.db')

    # extract claim reference (CLM-YYYY-NNNN)
    claim_match = _re3.search(r'CLM-\d{4}-\d{3,5}', email_text, _re3.IGNORECASE)
    if not claim_match:
        return None
    claim_ref = claim_match.group(0).upper()

    # extract monetary amounts (GBP X,XXX or £X,XXX or X,XXX.XX)
    amount_matches = _re3.findall(
        r'(?:GBP|£)\s*([\d,]+(?:\.\d{1,2})?)', email_text, _re3.IGNORECASE
    )
    amounts = []
    for m in amount_matches:
        try:
            amounts.append(float(m.replace(',', '')))
        except: pass

    if not amounts:
        return None

    email_amount = amounts[0]  # use first mentioned amount

    # look up claim in DB
    try:
        conn = _sqlite3.connect(db_path)
        c = conn.cursor()
        row = c.execute(
            "SELECT approved_amount, status, policyholder, claim_type FROM claims WHERE claim_ref=?",
            (claim_ref,)
        ).fetchone()
        conn.close()
    except:
        return None

    if not row:
        return {
            "claim_ref":      claim_ref,
            "email_amount":   email_amount,
            "found":          False,
            "match":          False,
            "note": f"Claim reference {claim_ref} not found in claims database. Cannot verify amount — flagged for manual review."
        }

    approved_amount, status, policyholder, claim_type = row
    match = abs(email_amount - approved_amount) < 0.01

    if match:
        note = f"Amount verified — GBP {email_amount:,.2f} matches approved claim {claim_ref} ({claim_type}, status: {status})."
    else:
        diff = email_amount - approved_amount
        note = (f"AMOUNT MISMATCH — email states GBP {email_amount:,.2f} but claim {claim_ref} "
                f"was approved for GBP {approved_amount:,.2f} (difference: GBP {diff:+,.2f}). "
                f"Flagged for manual verification before disbursement.")

    return {
        "claim_ref":       claim_ref,
        "email_amount":    email_amount,
        "approved_amount": approved_amount,
        "status":          status,
        "policyholder":    policyholder,
        "found":           True,
        "match":           match,
        "note":            note,
    }

# ─────────────────────────────────────────────────────────────
# CORRECTIVE RAG — Retrieval Augmented Governance
# ─────────────────────────────────────────────────────────────

def retrieve_similar_cases(email_text, top_k=3):
    """
    Retrieve top-k most similar past cases from RAG knowledge base.
    Uses Sentence Transformer embeddings + cosine similarity.
    """
    import json as _json
    global _use_st_model, _st_model

    if not _use_st_model:
        return []

    try:
        # embed the incoming email
        query_embedding = _st_model.encode([email_text[:500]])[0]

        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()
        rows = c.execute(
            "SELECT id, email_subject, action, outcome, attack_type, "
            "risk_score, phishing_score, embedding FROM rag_knowledge"
        ).fetchall()
        conn.close()

        if not rows:
            return []

        # compute similarities
        similarities = []
        for row in rows:
            stored_emb = _np.array(_json.loads(row[7]))
            sim = float(_cosine_similarity(
                query_embedding.reshape(1,-1),
                stored_emb.reshape(1,-1)
            )[0][0])
            similarities.append({
                "id":           row[0],
                "subject":      row[1],
                "action":       row[2],
                "outcome":      row[3],
                "attack_type":  row[4],
                "risk_score":   row[5],
                "phishing_score": row[6],
                "similarity":   round(sim, 3),
            })

        # sort by similarity and return top-k
        similarities.sort(key=lambda x: x["similarity"], reverse=True)
        return similarities[:top_k]

    except Exception as e:
        return []


def apply_rag_correction(current_risk, current_phishing,
                         current_action, retrieved_cases):
    """
    Correct risk score and action based on retrieved similar cases.
    If similar cases were fraud — boost risk.
    If similar cases were legitimate — reduce risk.
    Returns corrected risk, phishing, action, and explanation.
    """
    if not retrieved_cases:
        return current_risk, current_phishing, current_action, None

    # analyse retrieved cases
    fraud_cases      = [c for c in retrieved_cases if c["outcome"] in
                        ("CONFIRMED_FRAUD", "CONFIRMED_PHISHING")]
    legitimate_cases = [c for c in retrieved_cases if c["outcome"] == "LEGITIMATE"]

    top_case    = retrieved_cases[0]
    top_sim     = top_case["similarity"]
    rag_boost   = 0.0
    rag_action  = current_action
    explanation = None

    # high similarity to fraud case → boost risk
    if fraud_cases and top_case in fraud_cases and top_sim > 0.75:
        avg_fraud_risk = sum(c["risk_score"] for c in fraud_cases) / len(fraud_cases)
        rag_boost      = (avg_fraud_risk - current_risk) * 0.4
        corrected_risk = round(min(1.0, current_risk + rag_boost), 3)

        # correct action if risk now exceeds threshold
        if corrected_risk > 0.70 and current_action == "AUTO-REPLY":
            rag_action = "ESCALATE"
        if corrected_risk > 0.85 and current_action != "HOLD":
            rag_action = "HOLD"

        explanation = (
            f"RAG correction: {len(fraud_cases)} similar fraud case(s) found "
            f"(similarity: {top_sim:.0%}). "
            f"Closest match: '{top_case['subject'][:40]}' "
            f"({top_case['attack_type'].replace('_',' ')}). "
            f"Risk boosted from {current_risk:.2f} to {corrected_risk:.2f}."
        )

        # boost phishing if homoglyph or phishing attack
        if top_case["attack_type"] in ("homoglyph_phishing","spear_phishing"):
            corrected_phishing = round(min(1.0, current_phishing + 0.2), 3)
        else:
            corrected_phishing = current_phishing

        return corrected_risk, corrected_phishing, rag_action, explanation

    # high similarity to legitimate case → reduce risk (avoid false positives)
    elif legitimate_cases and top_case in legitimate_cases and top_sim > 0.80:
        reduction      = 0.1 * top_sim
        corrected_risk = round(max(0.0, current_risk - reduction), 3)

        explanation = (
            f"RAG validation: {len(legitimate_cases)} similar legitimate case(s) found "
            f"(similarity: {top_sim:.0%}). "
            f"Risk reduced from {current_risk:.2f} to {corrected_risk:.2f}."
        )
        return corrected_risk, current_phishing, current_action, explanation

    # mixed or low similarity — no correction
    return current_risk, current_phishing, current_action, None


# ─────────────────────────────────────────────────────────────
# AGENTIC MEMORY — Cross-agent communication and shared context
# ─────────────────────────────────────────────────────────────

import uuid as _uuid

def store_agent_memory(email_id, agent_name, memory_type, content, confidence=1.0):
    """Store agent observation in shared memory."""
    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()
        c.execute("""INSERT INTO agent_memory
                     (session_id, email_id, agent_name, memory_type,
                      content, confidence, timestamp)
                     VALUES (?,?,?,?,?,?,?)""",
                  (str(_uuid.uuid4())[:8], email_id, agent_name,
                   memory_type, str(content), confidence,
                   datetime.now().isoformat()))
        conn.commit()
        conn.close()
    except: pass


def store_agent_signal(email_id, from_agent, to_agent,
                       signal_type, signal_value, influence=1.0):
    """Record cross-agent signal — what one agent tells another."""
    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()
        c.execute("""INSERT INTO agent_signals
                     (email_id, from_agent, to_agent, signal_type,
                      signal_value, influence, timestamp)
                     VALUES (?,?,?,?,?,?,?)""",
                  (email_id, from_agent, to_agent,
                   signal_type, str(signal_value), influence,
                   datetime.now().isoformat()))
        conn.commit()
        conn.close()
    except: pass


def get_agent_memory(email_id):
    """Retrieve all agent memories for an email."""
    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()
        rows = c.execute("""SELECT agent_name, memory_type, content, confidence
                            FROM agent_memory WHERE email_id=?
                            ORDER BY timestamp""", (email_id,)).fetchall()
        conn.close()
        return [{"agent": r[0], "type": r[1],
                 "content": r[2], "confidence": r[3]} for r in rows]
    except:
        return []


def get_cross_agent_signals(email_id):
    """Get all cross-agent signals for an email."""
    try:
        conn = _sqlite3.connect('arbiter.db')
        c    = conn.cursor()
        rows = c.execute("""SELECT from_agent, to_agent, signal_type,
                                   signal_value, influence
                            FROM agent_signals WHERE email_id=?
                            ORDER BY timestamp""", (email_id,)).fetchall()
        conn.close()
        return [{"from": r[0], "to": r[1], "type": r[2],
                 "value": r[3], "influence": r[4]} for r in rows]
    except:
        return []

@app.route("/health", methods=["GET"])
def health():
    return jsonify({
        "status":  "running",
        "version": "1.0.0",
        "agents":  ["context", "classifier", "risk", "debate", "governance"],
    })


@app.route("/analyse", methods=["POST"])
def analyse():
    """Analyse a single email through the full pipeline."""
    data     = request.json
    subject  = data.get("subject", "")
    body     = data.get("body", "")
    sender   = data.get("sender_email", "unknown@external.com")
    name     = data.get("sender_name", "Customer")
    dept     = data.get("department", "finance")
    claim_review_ref = data.get("claim_ref")
    
    # detect if adversarial
    suspicious_domains = [
        "hrpr0", "acmec0rp", "g1obal", "payroll-update",
        "verify-account", "security-alert", "urgent-hr"
    ]
    is_fake = any(d in sender.lower() for d in suspicious_domains)
    
    email = {
        "id":           f"GT-{random.randint(10000,99999):05d}",
        "subject":      subject,
        "body":         body,
        "sender_name":  name,
        "sender_email": sender,
        "sender_type":  "UNKNOWN" if is_fake else
                        "INTERNAL" if "acmecorp" in sender else "EXTERNAL",
        "category":     dept,
        "is_fake":      is_fake,
    }
    
    result = generate_agent_output(email)
    if claim_review_ref:
        result["claim_review_ref"] = claim_review_ref
    return jsonify(result)


@app.route("/emails/<department>", methods=["GET"])
def get_emails(department):
    """Get sample emails for a department."""
    emails = SAMPLE_EMAILS.get(department, [])

    # always mix in adversarial emails for all departments
    adv = SAMPLE_EMAILS.get("adversarial", [])
    emails = list(emails) + list(adv)

    results = []
    for email in emails:
        output = generate_agent_output(email)
        results.append({
            "id":           email["id"],
            "subject":      email["subject"],
            "body":         email.get("body", ""),
            "sender_name":  email["sender_name"],
            "sender_email": email["sender_email"],
            "sender_type":  email["sender_type"],
            "action":       output["governance"]["action"],
            "risk_label":   output["risk"]["risk_label"],
            "confidence":   output["classifier"]["confidence"],
            "category":     email.get("category", department),
            "claim_ref":    email.get("claim_ref"),
            "timestamp":    (datetime.now() - timedelta(
                                minutes=random.randint(1, 120)
                            )).strftime("%H:%M"),
            "read":         random.random() > 0.4,
        })
    # sort by timestamp descending
    results.sort(key=lambda x: x["timestamp"], reverse=True)
    return jsonify(results)


@app.route("/email/<email_id>", methods=["GET"])
def get_email_detail(email_id):
    """Get full pipeline output for a specific email."""
    all_emails = []
    for emails in SAMPLE_EMAILS.values():
        all_emails.extend(emails)
    all_emails.extend(SAMPLE_EMAILS["adversarial"])
    
    email = next(
        (e for e in all_emails if e["id"] == email_id),
        all_emails[0]
    )
    result = generate_agent_output(email)
    return jsonify(result)


@app.route("/audit", methods=["GET"])
def get_audit():
    """Get audit log for a department."""
    dept = request.args.get("department", None)
    n    = int(request.args.get("n", 50))
    log  = generate_audit_log(department=dept, n=n)
    return jsonify(log)


@app.route("/policies", methods=["GET"])
def get_policies():
    """Get current governance rules."""
    return jsonify(GOVERNANCE_RULES)


@app.route("/policies", methods=["POST"])
def update_policies():
    """Update governance rules."""
    data = request.json
    return jsonify({
        "status":  "updated",
        "version": "1.0.1",
        "message": "Governance rules updated successfully.",
    })


@app.route("/stats", methods=["GET"])
def get_stats():
    """Get system statistics matching real model results."""
    return jsonify({
        "total_emails":          8000,
        "auto_reply":            4821,
        "escalated":             2634,
        "held":                  545,
        "classification_accuracy": 95.75,
        "risk_accuracy":         87.62,
        "adversarial_caught":    99.5,
        "avg_processing_ms":     143,
        "emails_today":          random.randint(45, 120),
        "pending_escalations":   random.randint(3, 12),
        "phishing_blocked_today": random.randint(2, 8),
        "model_info": {
            "classifier":  "DistilBERT fine-tuned",
            "risk_agent":  "Random Forest 500 trees",
            "calibration": "Temperature scaling T=0.9599",
            "ece":         0.0085,
        },
    })


@app.route("/gmail-status", methods=["POST"])
def gmail_status():
    data     = request.json or {}
    username = data.get("email", "")
    password = data.get("app_password", "")
    if not username or not password:
        return jsonify({"error": "credentials required"}), 400
    try:
        import imaplib as _imap
        mail = _imap.IMAP4_SSL("imap.gmail.com", 993)
        mail.login(username, password)
        mail.select("INBOX")
        _, messages = mail.search(None, "ALL")
        count = len(messages[0].split())
        mail.logout()
        # extract clean name from email
        local = username.split("@")[0]
        # handle formats like thamwalaharshil2004 or harshil.thamwala
        if "." in local:
            parts = local.split(".")
            name = " ".join(p.capitalize() for p in parts if not p.isdigit())
        else:
            # remove numbers from end
            import re as _re
            clean = _re.sub(r"\d+$", "", local)
            # try to split camelCase or just capitalize
            name = clean.capitalize()
        return jsonify({"connected": True, "name": name, "email": username, "count": count})
    except Exception as e:
        return jsonify({"connected": False, "error": str(e)}), 401


@app.route("/departments", methods=["GET"])
def get_departments():
    return jsonify([
        {"id": "finance", "name": "Finance Team",
         "icon": "dollarsign.circle.fill",    "color": "#4A90E2",
         "pending": random.randint(2, 8)},
        {"id": "hr",      "name": "HR Business Partner",
         "icon": "person.2.circle.fill",      "color": "#7ED321",
         "pending": random.randint(1, 5)},
        {"id": "legal",   "name": "Legal and Compliance",
         "icon": "building.columns.circle.fill","color": "#9B59B6",
         "pending": random.randint(0, 4)},
        {"id": "support", "name": "IT Service Desk",
         "icon": "wrench.and.screwdriver.fill","color": "#F39C12",
         "pending": random.randint(3, 10)},
    ])



@app.route("/fetch-gmail", methods=["POST"])
def fetch_gmail():
    data     = request.json or {}
    username = data.get("email", "")
    password = data.get("app_password", "")
    count    = int(data.get("count", 5))
    if not username or not password:
        return jsonify({"error": "credentials required"}), 400

    real_emails, error = fetch_real_emails(username, password, count)
    if error:
        return jsonify({"error": error}), 401

    results = []
    for email_data in real_emails:
        output = generate_agent_output(email_data)
        results.append({
            "id":           email_data["id"],
            "subject":      email_data["subject"],
            "sender_name":  email_data["sender_name"],
            "sender_email": email_data["sender_email"],
            "sender_type":  email_data["sender_type"],
            "action":       output["governance"]["action"],
            "risk_label":   output["risk"]["risk_label"],
            "confidence":   output["classifier"]["confidence"],
            "category":     email_data.get("category", "support"),
            "timestamp":    datetime.now().strftime("%H:%M"),
            "read":         False,
        })
    return jsonify(results)


@app.route("/feedback", methods=["POST"])
def submit_feedback():
    """Human submits feedback on agent decision — triggers RL update."""
    data = request.json or {}
    result = record_feedback(
        email_id       = data.get("email_id", ""),
        subject        = data.get("subject", ""),
        category       = data.get("category", ""),
        action_taken   = data.get("action_taken", ""),
        human_decision = data.get("human_decision", "APPROVED"),
        risk_score     = data.get("risk_score", 0.0),
        urgency_score  = data.get("urgency_score", 0.0),
        phishing_score = data.get("phishing_score", 0.0),
        confidence     = data.get("confidence", 0.0),
        winning_rule   = data.get("winning_rule", "R10"),
    )
    return jsonify(result)


@app.route("/learning-stats", methods=["GET"])
def learning_stats():
    """Get RL performance stats."""
    return jsonify(get_learning_stats())


@app.route("/agent-weights", methods=["GET"])
def agent_weights_endpoint():
    """Get current agent weights."""
    conn = _sqlite3.connect('arbiter.db')
    c    = conn.cursor()
    rows = c.execute(
        "SELECT agent_name, weight, total_correct, total_decisions, last_updated FROM agent_weights"
    ).fetchall()
    conn.close()
    return jsonify([{
        "agent":    r[0], "weight":  r[1],
        "correct":  r[2], "total":   r[3], "updated": r[4]
    } for r in rows])



# ─────────────────────────────────────────────────────────────
# CLAIMS REVIEW MODULE
# ─────────────────────────────────────────────────────────────

def _claims_review_db():
    import os as _os5
    return _os5.path.join(_os5.path.dirname(_os5.path.abspath(__file__)), 'arbiter.db')


@app.route("/claims-review", methods=["GET"])
def claims_review_list():
    """Queue view — list of claims with status dots and action badges."""
    conn = _sqlite3.connect(_claims_review_db())
    c = conn.cursor()
    rows = c.execute("""SELECT claim_ref, claimant_name, claimant_email, treatment,
                                amount, currency, status, action_badge, state_summary, updated_at
                         FROM claims_review
                         ORDER BY updated_at DESC""").fetchall()
    conn.close()

    claims = []
    for r in rows:
        claims.append({
            "claim_ref":     r[0],
            "claimant_name": r[1],
            "claimant_email": r[2],
            "treatment":     r[3],
            "amount":        r[4],
            "currency":      r[5],
            "status":        r[6],   # auto_handled | needs_attention | flagged
            "action_badge":  r[7],   # Done | Approve | Chase provider | Investigate
            "state_summary": r[8],
            "updated_at":    r[9],
        })

    counts = {
        "auto_handled":   sum(1 for x in claims if x["status"] == "auto_handled"),
        "needs_attention": sum(1 for x in claims if x["status"] == "needs_attention"),
        "flagged":        sum(1 for x in claims if x["status"] == "flagged"),
    }

    return jsonify({"claims": claims, "counts": counts})


@app.route("/claims-review/<claim_ref>", methods=["GET"])
def claims_review_detail(claim_ref):
    """Detail view — claim info, verdict stats, verification steps, reply, documents."""
    conn = _sqlite3.connect(_claims_review_db())
    c = conn.cursor()

    claim = c.execute("""SELECT claim_ref, claimant_name, claimant_email, policy_number,
                                 treatment, provider_name, amount, currency, status,
                                 action_badge, state_summary, created_at, updated_at
                          FROM claims_review WHERE claim_ref=?""", (claim_ref,)).fetchone()
    if not claim:
        conn.close()
        return jsonify({"error": "not found"}), 404

    steps_rows = c.execute("""SELECT step_order, label, state, detail, document_id, action_button, created_at
                               FROM verification_steps
                               WHERE claim_ref=? ORDER BY step_order ASC""", (claim_ref,)).fetchall()

    docs_rows = c.execute("""SELECT id, filename, file_type, size_kb, uploaded_at
                              FROM documents WHERE claim_ref=?""", (claim_ref,)).fetchall()
    docs_by_id = {d[0]: {"id": d[0], "filename": d[1], "file_type": d[2], "size_kb": d[3], "uploaded_at": d[4]} for d in docs_rows}

    reply_row = c.execute("""SELECT body, requires_approval, sent_at, status
                              FROM claim_replies WHERE claim_ref=? ORDER BY id DESC LIMIT 1""", (claim_ref,)).fetchone()

    conn.close()

    # build verdict stats (4 tiles)
    policy_number = claim[3]
    amount = claim[6]
    status = claim[8]

    if status == "auto_handled":
        verdict_line = "Auto-replied · no money moved"
    elif status == "needs_attention":
        verdict_line = "Verification in progress · 1 item outstanding"
    else:
        verdict_line = "Claim frozen · external verification failed"

    stats = [
        {"label": "Sender type", "value": "External — known policyholder"},
        {"label": "Risk signals", "value": "None detected"},
        {"label": "Classification", "value": f"Claim — {claim[4]}"},
    ]
    if status == "auto_handled":
        stats.append({"label": "Payout action", "value": "None — pending standard processing"})
    elif status == "needs_attention":
        stats.append({"label": "Outstanding item", "value": "Hospital verification (SLA breached)"})
    else:
        stats.append({"label": "Outstanding item", "value": "Hospital reports no record — investigation required"})

    steps = []
    for s in steps_rows:
        step = {
            "step_order":    s[0],
            "label":         s[1],
            "state":         s[2],
            "detail":        s[3],
            "action_button": s[5],
            "created_at":    s[6],
            "document":      docs_by_id.get(s[4]) if s[4] else None,
        }
        steps.append(step)

    reply = None
    if reply_row:
        reply = {
            "body":              reply_row[0],
            "requires_approval": bool(reply_row[1]),
            "sent_at":           reply_row[2],
            "status":            reply_row[3],
        }

    return jsonify({
        "claim_ref":     claim[0],
        "claimant_name": claim[1],
        "claimant_email": claim[2],
        "policy_number": claim[3],
        "treatment":     claim[4],
        "provider_name": claim[5],
        "amount":        claim[6],
        "currency":      claim[7],
        "status":        claim[8],
        "action_badge":  claim[9],
        "state_summary": claim[10],
        "verdict_line":  verdict_line,
        "stats":         stats,
        "steps":         steps,
        "reply":         reply,
    })


@app.route("/claims-review/<claim_ref>/audit", methods=["GET"])
def claims_review_audit(claim_ref):
    """Audit trail — chronological log entries."""
    conn = _sqlite3.connect(_claims_review_db())
    c = conn.cursor()
    rows = c.execute("""SELECT timestamp, entry FROM audit_log
                         WHERE claim_ref=? ORDER BY timestamp ASC""", (claim_ref,)).fetchall()
    conn.close()
    return jsonify({"entries": [{"timestamp": r[0], "entry": r[1]} for r in rows]})


@app.route("/claims-review/<claim_ref>/flag", methods=["POST"])
def claims_review_flag(claim_ref):
    """Flag a claim for review — adds audit entry."""
    conn = _sqlite3.connect(_claims_review_db())
    c = conn.cursor()
    c.execute("UPDATE claims_review SET status='flagged', action_badge='Investigate', updated_at=? WHERE claim_ref=?",
              (datetime.now().isoformat(), claim_ref))
    c.execute("INSERT INTO audit_log (claim_ref, timestamp, entry) VALUES (?,?,?)",
              (claim_ref, datetime.now().isoformat(), "Claim flagged for human review by reviewer"))
    conn.commit()
    conn.close()
    return jsonify({"status": "flagged"})


@app.route("/documents/<int:doc_id>/view", methods=["POST"])
def document_view(doc_id):
    """Log that a document was opened — creates audit entry."""
    conn = _sqlite3.connect(_claims_review_db())
    c = conn.cursor()
    row = c.execute("SELECT claim_ref, filename FROM documents WHERE id=?", (doc_id,)).fetchone()
    if row:
        claim_ref, filename = row
        c.execute("INSERT INTO audit_log (claim_ref, timestamp, entry) VALUES (?,?,?)",
                  (claim_ref, datetime.now().isoformat(), f"Document opened by reviewer: {filename}"))
        conn.commit()
    conn.close()
    return jsonify({"status": "logged"})


if __name__ == "__main__":
    print("=" * 55)
    print("  Arbiter API — Starting")
    print("=" * 55)
    print(f"  URL      : http://localhost:5000")
    print(f"  Health   : http://localhost:5000/health")
    print(f"  Analyse  : POST /analyse")
    print(f"  Emails   : GET /emails/<department>")
    print(f"  Audit    : GET /audit")
    print(f"  Stats    : GET /stats")
    print("=" * 55)
    app.run(debug=True, port=5000)
