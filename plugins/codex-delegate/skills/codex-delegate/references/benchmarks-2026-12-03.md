# GPT model data used by codex-delegate (collected 2026-12-03)

Collected on 2026-12-03. Numbers are as reported from the pages below; the API list
prices come from the Artificial Analysis model pages and were not checked against
OpenAI's own price list.

Sources:
- https://artificialanalysis.ai/leaderboards/models (Intelligence Index v5.0.2)
- https://artificialanalysis.ai/models/gpt-6-2-astra, /gpt-6-2-sol, /gpt-6-1-terra, /gpt-6-luna
- https://help.openai.com/articles/20001516 (Codex 5-hour and weekly limits)

| Model (effort) | AA index | Cost per task | Time per task | List $/1M in/out (AA page) |
|---|---|---|---|---|
| GPT-6.2 Astra (max) | 62 | $4.00 | 17.7 min | 8 / 40 |
| GPT-6.2 Sol (max) | 57 | $1.01 | 11.2 min | 2 / 10 |
| GPT-6.1 Terra (max) | 51 | $0.96 | 17.5 min | 1 / 5 |
| GPT-6 Luna (max) | 28 | $0.15 | 8.8 min | 0.10 / 0.50 |

Low-effort points (AA): Astra low 46 at 2.4 min; Sol low 41 at 1.8 min; Terra low
29 at 1.4 min; Luna low 10 at 0.5 min.

Plus / Standard Business 5-hour estimates (help article 20001516, "local
messages"; the article calls them estimates, not fixed counts): GPT-6 Astra 5-45;
GPT-6.1 Sol 15-160; GPT-6 Sol 15-150; GPT-6 Luna 350-3,000. GPT-6.2 models are not
listed. Pro 100/200/500 have no five-hour limit in Work and Codex. Weekly limits
also apply; both windows need allowance left.

Typical local smoke/review timings (gpt-6.2-sol): low-effort smoke tasks ~21-73 s;
medium-effort single-file code review ~57 s, ~88k input tokens (67k cached).
