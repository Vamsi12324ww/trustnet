# backend/app/scam_rules.py
from __future__ import annotations

import re
from typing import List, Tuple

# Rule format: (reason, regex, penalty)
SCAM_PATTERNS: List[Tuple[str, str, int]] = [
    ("Matches OTP Scam pattern", r"\b(otp|one[- ]time password)\b", 40),
    ("Matches Urgency pattern", r"\b(urgent|immediately|act now|blocked|suspended|will be blocked)\b", 25),
    ("Matches Bank/KYC pattern", r"\b(bank|account|upi|kyc|card|credit|debit)\b", 20),
    ("Matches Prize/Lottery pattern", r"\b(won|winner|lottery|gift card|reward|congratulations)\b", 25),
    ("Matches Phishing pattern", r"\b(verify|confirm|re-?verify|login|password|pin)\b", 20),
]

# Remote access scam keywords (AnyDesk/TeamViewer scams)
REMOTE_ACCESS_KEYWORDS = [
    "anydesk",
    "teamviewer",
    "remote desktop",
    "quicksupport",
    "quick support",
    "supremo",
    "ultraviewer",
]

# Common URL shorteners used in scams
SHORTENER_DOMAINS = [
    "bit.ly",
    "tinyurl.com",
    "t.co",
    "goo.gl",
    "is.gd",
    "cutt.ly",
    "rebrand.ly",
    "rb.gy",
    "ow.ly",
]

URL_REGEX = re.compile(r"(https?://\S+|www\.\S+)", re.IGNORECASE)


def find_urls(text: str) -> List[str]:
    """Return list of URLs found in text."""
    return URL_REGEX.findall(text or "")


def contains_short_link(text: str) -> bool:
    """True if message contains a known URL shortener domain."""
    t = (text or "").lower()
    return any(d in t for d in SHORTENER_DOMAINS)


def detect_remote_access_scam(text: str) -> bool:
    """
    Detect scams asking user to install remote access apps and share a code.
    Example: "Install AnyDesk and share the code"
    """
    t = (text or "").lower()

    has_remote_app = any(k in t for k in REMOTE_ACCESS_KEYWORDS)
    has_action = any(k in t for k in [
        "install",
        "download",
        "share code",
        "give code",
        "provide code",
    ])

    return has_remote_app and has_action

    
