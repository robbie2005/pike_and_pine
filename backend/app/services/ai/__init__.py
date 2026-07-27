"""AI services (Anthropic Claude).

Modules (Phase 4–5):
  client.py           — Anthropic SDK wrapper
  extraction.py       — map raw rows → transaction fields (light for CSV)
  categorization.py   — BATCHED classification with client context
  prompts/            — versioned prompt strings (categorization_v1, ...)

Batching: send ~50–100 transactions per Claude call, never 1:1.
"""
