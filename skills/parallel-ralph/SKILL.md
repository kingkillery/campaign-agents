---
name: parallel-ralph
description: |
  Patterns for running multiple Ralph loops in parallel across campaign domains.
  Use when campaigns have independent domains that can execute concurrently.
triggers:
  - parallel ralph
  - concurrent domains
  - domain parallelization
  - multi-loop execution
  - ralph orchestration
---

# Parallel Ralph Execution

This skill provides patterns for running multiple independent Ralph loops in parallel, dramatically speeding up large campaigns by executing domain work concurrently.

## When to Use Parallel Ralph

**Good candidates:**
- Migration campaigns with UI, Data, and Infra domains
- Large refactors with independent module groups
- Multi-service changes where services don't share code
- Documentation + Code campaigns (docs can run in parallel)

**Not suitable for:**
- Tightly coupled domains with shared file dependencies
- Sequential workflows (build foundation before features)
- Small campaigns (<10 stories total)
- Critical systems requiring linear progression

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────┐
│                     Campaign Planner                            │
│  "Migrate monolith to microservices"                           │
└──────────────────────────┬─────────────────────────────────────┘
                           │
                           │ Decompose into domains
                           ▼
┌──────────────────────────────────────────────────────────────┐
│                   Ralph Orchestrator                          │
├──────────────┬──────────────┬──────────────┬────────────────┤
│   UI Domain  │ Data Domain  │ Infra Domain │  Test Domain   │
│   (branch-a) │ (branch-b)   │  (branch-c)  │  (branch-d)    │
│              │              │              │                │
│  Ralph Loop  │  Ralph Loop  │  Ralph Loop  │  Ralph Loop    │
│  - Story 1   │  - Story 1   │  - Story 1   │  - Story 1     │
│  - Story 2   │  - Story 2   │  - Story 2   │  - Story 2     │
│  - Story 3   │  - Story 3   │  - Story 3   │  - Story 3     │
└──────────────┴──────────────┴──────────────┴────────────────┘
                           │
                           │ All domains complete
                           ▼
┌──────────────────────────────────────────────────────────────┐
│                   Conflict Integrator                         │
│  - Merge all domain branches                                  │
│  - Resolve conflicts                                          │
│  - Run integration tests                                      │
└──────────────────────────────────────────────────────────────┘
```

## Setup Process

### 1. Domain Identification

Identify independent domains from campaign tasks:

```json
{
  "domains": [
    {
      "name": "ui",
      "goal": "Migrate all React components to TypeScript",
      "file_patterns": ["src/components/**", "src/pages/**"],
      "stories": [
        {"title": "Convert Button component", "criteria": ["Passes type check", "Tests pass"]}
      ]
    },
    {
      "name": "api",
      "goal": "Add validation to all API endpoints",
      "file_patterns": ["src/api/**", "src/middleware/**"],
      "stories": [
        {"title": "Add Zod schemas for /users", "criteria": ["Schema validates", "Tests pass"]}
      ]
    }
  ]
}
```