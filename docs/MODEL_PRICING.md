# 原生会话费用估算

核对日期：2026-12-01。下表为 **USD / 100 万文本 tokens**。使用内置公开 API 价格对已知模型作本地估算；订阅、免费额度、网关加价、地区、批量、加速、工具及缓存储存费用不在此口径内。来源已记录的金额（含 `$0`）优先；索引从缓存取用量时也会用当前表重算旧估价。

| 官方来源与核对型号 | 普通输入 | 缓存命中输入 | 输出 |
| --- | ---: | ---: | ---: |
| OpenAI [GPT-6 Astra](https://developers.openai.com/api/docs/models/gpt-6-astra) · `gpt-6-astra` | 10 | 1 | 50 |
| OpenAI [GPT-6.1 Sol](https://developers.openai.com/api/docs/models/gpt-6.1-sol) · `gpt-6.1-sol` | 2 | 0.10 | 10 |
| OpenAI [GPT-5.5](https://developers.openai.com/api/docs/models/gpt-5.5) | 5 | 0.50 | 30 |
| OpenAI [GPT-5.4](https://developers.openai.com/api/docs/models/gpt-5.4) / [Pro](https://developers.openai.com/api/docs/models/gpt-5.4-pro) | 2.50 / 30 | 0.25 / — | 15 / 180 |
| OpenAI [GPT-5.4 mini](https://developers.openai.com/api/docs/models/gpt-5.4-mini) / [nano](https://developers.openai.com/api/docs/models/gpt-5.4-nano) | 0.75 / 0.20 | 0.075 / 0.02 | 4.50 / 1.25 |
| OpenAI [GPT-5.2](https://developers.openai.com/api/docs/models/gpt-5.2)、[5.2 Codex](https://developers.openai.com/api/docs/models/gpt-5.2-codex)、[5.3 Codex](https://developers.openai.com/api/docs/models/gpt-5.3-codex) | 1.75 | 0.175 | 14 |
| OpenAI [GPT-5.2 Pro](https://developers.openai.com/api/docs/models/gpt-5.2-pro) | 21 | — | 168 |
| OpenAI [GPT-5](https://developers.openai.com/api/docs/models/gpt-5)、[5 Codex](https://developers.openai.com/api/docs/models/gpt-5-codex)、[5.1](https://developers.openai.com/api/docs/models/gpt-5.1)、[5.1 Codex](https://developers.openai.com/api/docs/models/gpt-5.1-codex)、[5.1 Codex Max](https://developers.openai.com/api/docs/models/gpt-5.1-codex-max) | 1.25 | 0.125 | 10 |
| OpenAI [GPT-5 mini](https://developers.openai.com/api/docs/models/gpt-5-mini)、[5.1 Codex mini](https://developers.openai.com/api/docs/models/gpt-5.1-codex-mini) / [5 nano](https://developers.openai.com/api/docs/models/gpt-5-nano) | 0.25 / 0.05 | 0.025 / 0.005 | 2 / 0.40 |
| OpenAI [GPT-4.1](https://developers.openai.com/api/docs/models/gpt-4.1) / [mini](https://developers.openai.com/api/docs/models/gpt-4.1-mini) / [nano](https://developers.openai.com/api/docs/models/gpt-4.1-nano) | 2 / 0.40 / 0.10 | 0.50 / 0.10 / 0.025 | 8 / 1.60 / 0.40 |
| OpenAI [GPT-4o](https://developers.openai.com/api/docs/models/gpt-4o) / [mini](https://developers.openai.com/api/docs/models/gpt-4o-mini) | 2.50 / 0.15 | 1.25 / 0.075 | 10 / 0.60 |
| GPT-4o 初版 `gpt-4o-2024-05-13`（型号见 OpenAI；历史费率用下方 LiteLLM） | 5 | — | 15 |
| Anthropic [Claude Opus 5.5](https://platform.claude.com/docs/en/about-claude/pricing#model-pricing) · `claude-opus-5-5` | 4 | 0.20 | 20 |
| 同上 · Opus 5、4.5、4.6、4.7、4.8 / Opus 4、4.1 | 5 / 15 | 0.50 / 1.50 | 25 / 75 |
| 同上 · Sonnet 5.5 / 5 / 4、4.5、4.6 | 2 / 2 / 3 | 0.10 / 0.20 / 0.30 | 10 / 10 / 15 |
| 同上 · Haiku 4.5 / 5.5（提示词 ≤100k） | 1 / 0.10 | 0.10 / 0.01 | 5 / 0.50 |
| [DeepSeek](https://api-docs.deepseek.com/quick_start/pricing) · `deepseek-flash`（V4.1 Flash 1017）/ `deepseek-v4-pro`（V4 Pro 0813），峰时公开参考价 | 0.30 / 1.32 | 0.006 / 0.044 | 1.20 / 3.96 |
| Google [Gemini 4 Neon](https://aistudio.google.com/docs/pricing#gemini-4-neon) / [4 Hydrogen](https://aistudio.google.com/docs/pricing#gemini-4-hydrogen) | 3 / 1.50 | 0.15 / 0.075 | 15 / 7.50 |
| Google [Gemini 3.8 Flash](https://aistudio.google.com/docs/pricing#gemini-3.8-flash)（此价格有效至 2026-12-31） | 0.75 | 0.075 | 3.75 |
| xAI [Grok](https://docs.grok.com/developers/pricing#text-api-pricing) · `grok-4.7`、`grok-4.6` / `grok-4.5` / `grok-4.3`、`grok-4.20-0309-{reasoning,non-reasoning}`、`grok-4.20-multi-agent-0309`（提示词 <200k） | 2 / 2 / 1.25 | 0.50 / 0.30 / 0.20 | 6 / 6 / 2.50 |

- **型号与路径。** 日期快照按型号页列出的 ID 匹配，[Anthropic 型号 ID](https://platform.claude.com/docs/en/about-claude/models/model-ids-and-versions)同理。DeepSeek 官方确认 `deepseek-v4-flash`、`deepseek-v4-flash-vision-exp` 已指向 Flash 1017；[OpenCode Go 模型表](https://opencode.ai/inference/go/v1/models)也将它的 `deepseek-v4.1-flash` 明确标为 `deepseek/deepseek-v4.1-flash-1017`，公示费率含 2 倍峰时。`tokeplus-ds/deepseek/deepseek-v4.1-flash-1017` 与 `our-free-model/gemini/gemini-3.8-flash` 的完整提供方和型号可见，按上游价作参考。[Antigravity 型号页](https://antigravity.google/docs/models)确认 `High`、`Medium` 是对应模型的推理强度；只接受表内已知的完整日志 ID。
- **无法判断时留空。** `auto/gpt-6.1-sol`、`agentrouter/gpt-6.1-sol`、`65535-space/gpt-6.1-sol`、`auto/deepseek-v4.1-flash`、`workbuddy-ai/*` 与 `gemini-4-hydrogen-tiered-high` 没有可核对的固定型号或档位。Gemini 2.5 Pro 在 2026-12-01 起的[官方重定向](https://aistudio.google.com/docs/pricing#gemini-2.5-pro)也不从旧日志 ID 推定。只有总 tokens、计数对不上或存在未分档的缓存写入时不估算。Grok 的 200k、表内 GPT-5.4 / 5.4 Pro / 5.5 / 6 Astra / 6.1 Sol 的 272k、Claude Haiku 5.5 的 100k 都看单次提示词；汇总不能排除更高档就留空。Anthropic 缓存写入有 5 分钟及 1 小时价，OpenAI 新型号的写入也有 [30 分钟及 12 小时价](https://developers.openai.com/api/docs/guides/prompt-caching)；现有会话汇总缺少这个分项。DeepSeek 不按会话修改时间判断折扣，只用峰时参考费率。会话只记录一个模型时，估价对应这个模型及该来源能提供的用量，不是逐请求账本。
- **LiteLLM 补充证据。** 固定使用 [28e772f1b287a70a3bc890f546d645b6e024ffd0](https://github.com/BerriAI/litellm/blob/28e772f1b287a70a3bc890f546d645b6e024ffd0/model_prices_and_context_window.json)。核对精确键 `gpt-4o-2024-05-13`（`5e-6` 输入、`15e-6` 输出，无缓存命中价）以及 `xai/grok-4.6-latest`、`xai/grok-4.7-latest`（`2e-6` 输入、`5e-7` 缓存命中、`6e-6` 输出，与 xAI 标准档一致）。JSON 单位为每 token 美元，入表乘 1,000,000。`latest` 指针和 Google 3.8 Flash 的公开调价应在更新价表时复核。
- **归档与覆盖。** 同一条 Codex 归档里的型号 ID 都明确指向同一个上游时，可用累计用量估算。例如 OpenCode Go 和 tokeplus-ds 的上述两个 Flash ID。实际型号未记录的自动路由仍留空；统计费用卡点开「未计价」可查看原因分组。
- **本机 Magpie。** 在「统计 → 费用来源」手动更新，按所选周期内的 Codex 会话取得本机网关的逐请求记录。会话或分支 ID、输入、输出和缓存用量对齐后才补充估算；订阅另计次数。已有金额继续优先，其余无充分依据的会话保持未计价。网关估算用于统计，不是实际扣款。
