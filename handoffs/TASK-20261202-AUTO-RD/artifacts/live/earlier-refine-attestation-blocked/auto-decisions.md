# AI 自主拍板清单

- question: What exact text should appear on line 2 of status.txt for the offline preview link?
- options: ./preview.html or preview.html
- choice: ./preview.html
- reason: The supplied file and contract leave the spelling open. The ./ prefix makes clear that the preview path is relative to the directory containing status.txt.
- model: gpt-6.2-astra

- question: 是否签发本轮设计
- options: 签发或退回
- choice: AUTO_APPROVED
- reason: 异构设计评审通过
- model: gemini-4-carbon-high
