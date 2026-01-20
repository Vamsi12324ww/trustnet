from fastapi import FastAPI
from .models import VerifyRequest, VerifyResponse
from .analyzer import analyze_content
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(title="TRUSTNET API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.post("/verify", response_model=VerifyResponse)
def verify(req: VerifyRequest):
    score, label, reasons = analyze_content(req.content)
    return VerifyResponse(trust_score=score, label=label, reasons=reasons or ["No major risk indicators found"])