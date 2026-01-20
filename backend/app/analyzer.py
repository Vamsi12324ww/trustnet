# backend/app/analyzer.py
from __future__ import annotations

import re
from typing import List, Tuple

from .scam_rules import (
    SCAM_PATTERNS,
    find_urls,
    detect_remote_access_scam,
    contains_short_link,
)


def analyze_content(text: str) -> Tuple[int, str, List[str]]:
    """
    Returns:
      trust_score (0-100),
      label,
      reasons[]
    """
    t = (text or "").strip()
    reasons: List[str] = []

    # Start with 100 and deduct for suspicious signals
    trust_score = 100

    # Apply regex-based scam patterns
    for reason, pattern, penalty in SCAM_PATTERNS:
        if re.search(pattern, t, flags=re.IGNORECASE):
            trust_score -= penalty
            reasons.append(reason)

    # URL check
    urls = find_urls(t)
    if urls:
        trust_score -= 10
        reasons.append("Contains external link")

    # Short link check
    if contains_short_link(t):
        trust_score -= 25
        reasons.append("Contains shortened link (often used in scams)")

    # Remote-access scam rule (make this strong so it becomes RED)
    if detect_remote_access_scam(t):
        trust_score -= 80
        reasons.append("Remote access scam pattern (AnyDesk/TeamViewer)")

    # Clamp score
    trust_score = max(0, min(100, trust_score))

    # Label decision
    if trust_score >= 80:
        label = "Safe"
    elif trust_score >= 40:
        label = "Suspicious / Warning"
    else:
        label = "Scam / Fake"

    return trust_score, label, reasons
