# Quality-in-Use Evaluation Form

**Model:** ISO/IEC 25019:2023 Quality-in-Use

This version is structured for direct conversion to Google Forms or similar form builders. Treat each `Q` item as one form question. Use the stated response type and options.

## Form Description

Thank you for evaluating the product identified in this form. Answer based on your actual use of the stated version in the stated context. Responses should be treated as confidential and used only for the approved evaluation purpose. Do not record passwords, payment details, private keys, authentication tokens, precise personal locations, or unnecessary personal information.

## Standard Rating Question

Use this option set for every quality-in-use rating question:

- 5 — Excellent
- 4 — Very Good
- 3 — Good
- 2 — Needs Improvement
- 1 — Fail
- N/A — Not observed or not applicable

Use **Multiple choice** for rating questions so that respondents can select **N/A**. Make rating questions required unless the evaluator intentionally permits skipped items.

## Section 1: Evaluation Record

**Q01 — Project or product name**  
Response type: Short answer; Required: Yes

**Q02 — Version, release tag, or commit**  
Response type: Short answer; Required: Yes

**Q03 — Evaluation date**  
Response type: Date; Required: Yes

**Q04 — Task or scenario performed**  
Response type: Paragraph; Required: Yes  
Prompt: Describe the goal you attempted to achieve with the product.

**Q05 — Device or operating environment**  
Response type: Short answer; Required: Yes

## Section 2: Respondent Profile

**Q06 — Respondent name**  
Response type: Short answer; Required: No

**Q07 — Respondent group**  
Response type: Multiple choice; Required: Yes  
Options: Student; Faculty; Staff; Client; Visitor; Other

**Q08 — Prior experience with similar products**  
Response type: Multiple choice; Required: Yes  
Options: None; Limited; Moderate; Extensive

## Section 3: Effectiveness

Description: Users achieve specified goals accurately and completely.

**Q09 — Did you achieve the intended goal using the product?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q10 — Were the product’s results accurate and complete for your task?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q11 — Could you complete the task without an error preventing the intended outcome?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

## Section 4: Efficiency

Description: Users achieve goals with an appropriate amount of time, steps, effort, and resources.

**Q12 — Could you complete the task in a reasonable amount of time?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q13 — Could you find the required function or information with minimal unnecessary steps?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q14 — Did the product avoid excessive device, network, battery, memory, or other resource use?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

## Section 5: Satisfaction

Description: The product fulfills user needs and supports trust, comfort, and acceptance.

**Q15 — Was the product useful for the task or context?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q16 — Did you trust the product’s information, behavior, and privacy safeguards?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q17 — Was the interaction and presentation pleasant enough for continued use?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q18 — Did you feel comfortable and confident while using the product?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

## Section 6: Freedom from Risk

Description: The product avoids or mitigates unacceptable risks to people, information, assets, the environment, or operations.

**Q19 — Did the product operate without crashes, corruption, or harmful side effects?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q20 — Did the product protect your information and permissions during use?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q21 — Could you use the product safely in the intended physical and social context?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

**Q22 — Did the product avoid unacceptable operational, financial, privacy, or security risks?**  
Response type: Multiple choice; Required: Yes; Options: Use the Standard Rating Question option set.

## Section 7: Comments and Summary

**Q23 — Most successful outcome**  
Response type: Paragraph; Required: No

**Q24 — Most difficult step**  
Response type: Paragraph; Required: No

**Q25 — Most important improvement**  
Response type: Paragraph; Required: No

**Q26 — Observed risks or defects**  
Response type: Paragraph; Required: No

**Q27 — Additional comments**  
Response type: Paragraph; Required: No

## Specialization Prompt

> Read this form and preserve its section order, question IDs, response types, required/optional settings, and Standard Rating Question option set. Then inspect the target repository’s approved requirements, intended users, user journeys, operating contexts, supported devices or environments, data handling, security rules, and known risks. Generate a specialized quality-in-use form for that repository. Replace only questions that are not relevant with neutral, measurable questions about the actual user goals, steps, resources, satisfaction, trust, and risks. Keep one question per item so it can be imported or manually transferred to Google Forms or a similar service. Update the product name, version/commit, task scenario, device/environment, respondent groups, and evidence prompts. Do not invent behavior or request passwords, tokens, private keys, payment data, precise personal locations, or unnecessary personal information. Return the specialized form in this same Markdown structure and list any removed, added, or unevaluable questions.
