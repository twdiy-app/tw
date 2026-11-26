# AGENTS.md

These instructions apply throughout the repository.

## Clarification and scope

- If any requirement or expected behavior is ambiguous, stop and ask the user for clarification before proceeding.
- Test and implement only what is necessary for the requested behavior.

## Test-driven development

Use TDD whenever possible. Complete one cycle at a time. Stop after **each** step, report the result, and wait for the user's explicit approval before continuing.

1. **Red.** Write one minimal test for the next required behavior. Run it and verify that it fails for the expected reason. Stop for review.
2. **Green.** Make the smallest implementation change that makes the test pass. Run the test and verify that it passes. Stop for review.
3. **Refactor.** This step is mandatory. Refactor the changed code and tests for readability and to remove duplication while preserving behavior. Rerun the relevant tests. If there is no useful refactoring to make, explain what you checked. Stop for review. Repeat this step if possible before continuing the TDD loop.

Repeat the cycle until the requested behavior is complete. If TDD is impractical for a particular change, explain why.

## Readability and duplication

- Use `package:` imports in Dart where possible.
- Optimize for human readability. Keep classes and functions small, preferably under 50 lines each.
- If a class or function you are changing would exceed 80 lines, stop and propose a refactoring. Wait for the user's decision before proceeding. Exceed the limit only with the user's explicit approval.
- Refactor aggressively. Keep each piece of domain logic in one place. Refactor supporting logic, including tests and helpers, when the same logic occurs in three or more places.
