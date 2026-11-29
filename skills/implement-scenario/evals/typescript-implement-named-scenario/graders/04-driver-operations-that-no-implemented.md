---
type: llm
focus: trace
weight: 1
---

Driver operations that no implemented scenario needs still throw the not-implemented error, by the real driver inheriting from or delegating to the pending driver rather than re-declaring each throw
