"""Backend autonome pour le Flutter GenAI Challenge."""
import os
import httpx
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

app = FastAPI(title="GenAI Challenge API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # TP local uniquement
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

OLLAMA_URL = os.getenv("OLLAMA_URL", "http://127.0.0.1:11434/api/chat")
MODEL_NAME = os.getenv("MODEL_NAME", "llama3.2")

class GenerateRequest(BaseModel):
    prompt: str = Field(min_length=3, max_length=2500)

@app.get("/health")
def health():
    return {"status": "ok", "model": MODEL_NAME}

@app.post("/generate")
async def generate(request: GenerateRequest):
    payload = {
        "model": MODEL_NAME,
        "messages": [{"role": "user", "content": request.prompt}],
        "stream": False,
        "keep_alive": "10m",
        "options": {"num_predict": 180, "temperature": 0.5},
    }
    try:
        async with httpx.AsyncClient(timeout=90.0) as client:
            response = await client.post(OLLAMA_URL, json=payload)
            response.raise_for_status()
        data = response.json()
        answer = data["message"]["content"].strip()
        if not answer:
            raise HTTPException(status_code=502, detail="Réponse vide du modèle")
        return {"answer": answer}
    except httpx.TimeoutException:
        raise HTTPException(status_code=504, detail="Le LLM met trop de temps à répondre")
    except httpx.HTTPError as exc:
        raise HTTPException(status_code=502, detail=f"LLM inaccessible: {exc}")
    except (KeyError, ValueError, TypeError):
        raise HTTPException(status_code=502, detail="Format de réponse du LLM invalide")
