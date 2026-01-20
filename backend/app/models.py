from pydantic import BaseModel
from typing import List

class VerifyRequest(BaseModel):
    content: str

class VerifyResponse(BaseModel):
    trust_score: int
    label: str
    reasons: List[str]
