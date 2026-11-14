# AI-SpecCoding

A practical approach to helping AI agents understand a repository, retain useful knowledge, and implement software according to human intent.

This repository demonstrates two complementary ideas:

- **KMN (Knowledge, Memory, Navigation):** keep reusable context close to the files it describes.
- **Specification-driven development:** define the intended result, then guide implementation toward it through ordered clarifications.

## KMN: keep context in the repository

Agents need to know where to look, how the system works, and what previous work has taught us. Store that context in three local metadata folders:

| Folder | Question | What belongs here |
| --- | --- | --- |
| `.knowledge/` | How does this work? | Stable architecture, conventions, constraints, and design decisions. |
| `.memory/` | What have we learned? | Lasting debugging discoveries, pitfalls, and operational lessons. |
| `.navigation/` | Where should I look? | Concise guides to nearby files and folders. |

Each metadata folder uses `Index.md` as its entry point, with separate documents for individual topics. Keep metadata close to the area it describes: parents summarize child areas; children hold their own details.

Start with the nearest `.navigation/Index.md`, then read only the knowledge or memory relevant to the task. Update existing topics as understanding improves. Record lessons that will help future sessions, rather than temporary task status.

**Primary content remains authoritative.** Metadata helps agents discover and understand it; source code, specifications, and other primary documents must never depend on the metadata layer. Correct stale metadata when it disagrees with primary content.

The conventions are defined in [AGENTS.md](AGENTS.md).

## Specifications: keep implementation aligned with intent

**Spec defines what the software should become. Clar defines how to develop toward it.**

![Spec-driven development: Scratch → Current Software → Goal Software](Spec-Driven-Development.png)

| Layer | Responsibility |
| --- | --- |
| [Source/Specs](Source/Specs) | Define the intended behavior, structure, and constraints. This is the source of truth for output under `Source/`. |
| [Source/Clars](Source/Clars) | Translate parts of the specification into concrete, ordered development steps. |
| Implementation | Realize the specified result through code and other generated artifacts. |

A clarification can explain implementation details and sequencing, but must remain within the specification. Lower-order clarifications establish the foundation for later steps.

When implementation or clarification conflicts with the specification, correct the conflicting artifact. When the intended result changes, update the specification intentionally, then update the affected clarifications and implementation.

### Working cycle

1. **Define intent.** Write or refine the applicable specification.
2. **Clarify the next step.** Add guidance under `Source/Clars`, named `<Order>-<Clarification-name>`.
3. **Implement.** Read the relevant specifications, clarification, and any local `Specs.md` before changing content.
4. **Review.** Compare the result against the specification and state what verification was performed.
5. **Preserve useful context.** Update local KMN documents when the work reveals lasting knowledge or lessons.

KMN helps an agent find and understand the relevant context. Specifications define the result that context should help it build.

## Examples

### Coding approaches

A visual comparison of manual, agent-assisted, vibe, and specification-driven coding.

![Coding approaches: human coding and agent coding](Coding-Models.png)

Follow the example from intent to output:

[Specification](<Source/Specs/Coding Models.md>) → [Clarification](<Source/Clars/1000-Generate Coding Models.md>) → [HTML implementation](<Source/Coding Models/index.html>) → [Exported image](Coding-Models.png)

Open `Source/Coding Models/index.html` in a browser to view the HTML version.

### DeskUtils

A SwiftUI macOS application illustrating the same workflow. Its specification defines a **Software Manager** for inspecting installed applications and packages, and a **Folder Manager** for inspecting disk usage. Installation, uninstallation, and deletion are outside its specified scope.

Start with the [application specification](<Source/Specs/Desk Utils.md>) and [UI specification](Source/Specs/UI.md), then explore the [implementation](<Source/Desk Utils>). To work with the app, open [DeskUtils.xcodeproj](<Source/Desk Utils/DeskUtils.xcodeproj>) in Xcode on macOS. The project targets macOS 14.0 or later.
