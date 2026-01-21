#!/bin/bash
#
# spawn-ralph-domains.sh
# Initialize and spawn parallel Ralph loops for campaign domains
#
# Usage: ./spawn-ralph-domains.sh <campaign-id> <domains-json-file>
#
# The domains JSON file should contain:
# {
#   "base_branch": "campaign/abc/base",
#   "domains": [
#     {
#       "name": "ui",
#       "stories": [{"id": "S1", "title": "...", "criteria": [...]}]
#     }
#   ]
# }

set -euo pipefail

CAMPAIGN_ID="${1:-}"
DOMAINS_FILE="${2:-}"

if [[ -z "$CAMPAIGN_ID" || -z "$DOMAINS_FILE" ]]; then
    echo "Usage: $0 <campaign-id> <domains-json-file>"
    exit 1
fi

if [[ ! -f "$DOMAINS_FILE" ]]; then
    echo "Error: Domains file not found: $DOMAINS_FILE"
    exit 1
fi

# Ensure jq is available
if ! command -v jq &> /dev/null; then
    echo "Error: jq is required but not installed"
    exit 1
fi

# Read configuration
BASE_BRANCH=$(jq -r '.base_branch' "$DOMAINS_FILE")
DOMAIN_COUNT=$(jq '.domains | length' "$DOMAINS_FILE")

echo "========================================"
echo "Parallel Ralph Domain Spawner"
echo "========================================"
echo "Campaign ID: $CAMPAIGN_ID"
echo "Base Branch: $BASE_BRANCH"
echo "Domain Count: $DOMAIN_COUNT"
echo "========================================"

# Ensure we're on the base branch
git checkout "$BASE_BRANCH" || {
    echo "Error: Could not checkout base branch: $BASE_BRANCH"
    exit 1
}

# Process each domain
for ((i=0; i<DOMAIN_COUNT; i++)); do
    DOMAIN_NAME=$(jq -r ".domains[$i].name" "$DOMAINS_FILE")
    BRANCH_NAME="campaign/$CAMPAIGN_ID/ralph-$DOMAIN_NAME"
    RALPH_DIR="scripts/ralph-$DOMAIN_NAME"

    echo ""
    echo "----------------------------------------"
    echo "Initializing domain: $DOMAIN_NAME"
    echo "Branch: $BRANCH_NAME"
    echo "Directory: $RALPH_DIR"
    echo "----------------------------------------"

    # Create domain branch
    git checkout "$BASE_BRANCH"

    if git show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
        echo "Branch exists, checking out..."
        git checkout "$BRANCH_NAME"
    else
        echo "Creating new branch..."
        git checkout -b "$BRANCH_NAME"
    fi

    # Create Ralph directory structure
    mkdir -p "$RALPH_DIR"

    # Generate PRD from domain stories
    STORIES=$(jq ".domains[$i].stories" "$DOMAINS_FILE")
    GOAL=$(jq -r ".domains[$i].goal // \"Complete $DOMAIN_NAME domain tasks\"" "$DOMAINS_FILE")

    cat > "$RALPH_DIR/prd.json" << EOF
{
  "branchName": "$BRANCH_NAME",
  "projectGoal": "$GOAL",
  "userStories": $(echo "$STORIES" | jq 'to_entries | map({
    id: ("D'$DOMAIN_NAME'-S" + ((.key + 1) | tostring)),
    priority: (.key + 1),
    title: .value.title,
    acceptanceCriteria: (.value.criteria // ["Implementation complete", "Tests pass"]),
    notes: (.value.notes // ""),
    passes: false
  })')
}
EOF

    # Create progress.txt
    cat > "$RALPH_DIR/progress.txt" << EOF
# Ralph Progress - $DOMAIN_NAME Domain

## Codebase Patterns
<!-- Add discovered patterns here during execution -->

## Key Files
<!-- Add important file locations here -->

## Session Log
---
EOF

    # Create prompt.md
    cat > "$RALPH_DIR/prompt.md" << EOF
# $DOMAIN_NAME Domain - Ralph Worker Instructions

You are working on the **$DOMAIN_NAME** domain of campaign **$CAMPAIGN_ID**.

## Context
- This is an isolated domain within a larger parallel campaign
- Your changes should ONLY affect $DOMAIN_NAME-related files
- Other domains are running in parallel - do not touch their files

## Build Commands
\`\`\`bash
# Add project-specific build commands here
npm run build && npm test
\`\`\`

## Domain Scope
Stay within files matching these patterns:
$(jq -r ".domains[$i].file_patterns // [\"*\"] | .[]" "$DOMAINS_FILE" 2>/dev/null || echo "- All project files")

## Notes
$(jq -r ".domains[$i].notes // \"No additional notes\"" "$DOMAINS_FILE" 2>/dev/null)
EOF

    # Commit the Ralph scaffolding
    git add "$RALPH_DIR"
    git commit -m "chore: initialize Ralph scaffolding for $DOMAIN_NAME domain" || true

    echo "Domain $DOMAIN_NAME initialized successfully"
done

# Return to base branch
git checkout "$BASE_BRANCH"

echo ""
echo "========================================"
echo "All domains initialized!"
echo "========================================"
echo ""
echo "To start parallel execution, run:"
echo ""
for ((i=0; i<DOMAIN_COUNT; i++)); do
    DOMAIN_NAME=$(jq -r ".domains[$i].name" "$DOMAINS_FILE")
    echo "  # Domain: $DOMAIN_NAME"
    echo "  git checkout campaign/$CAMPAIGN_ID/ralph-$DOMAIN_NAME"
    echo "  claude /ralph start"
    echo ""
done
echo ""
echo "Or use the ralph-orchestrator agent for automated parallel execution."
