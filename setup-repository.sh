#!/bin/bash
set -e

REPO_NAME="TalksyAI"

echo "Initializing $REPO_NAME repository foundation..."

# Create repo directory
mkdir -p "$REPO_NAME"
cd "$REPO_NAME"

# 1. Root directories
mkdir -p apps \
  services \
  packages \
  ai \
  databases \
  infrastructure \
  docs \
  tests \
  .github/workflows \
  .github/ISSUE_TEMPLATE

# 2. AI Folder
mkdir -p ai/models ai/prompts ai/training ai/evaluation ai/datasets ai/notebooks

# 3. Databases
mkdir -p databases/migrations databases/schemas databases/seeds

# 4. Infrastructure
mkdir -p infrastructure/docker infrastructure/nginx infrastructure/scripts infrastructure/observability
touch infrastructure/docker-compose.yml infrastructure/docker-compose.dev.yml infrastructure/docker-compose.test.yml

# 5. Docs
mkdir -p docs/architecture docs/api docs/database docs/deployment docs/ai docs/adr docs/onboarding docs/contracts

# 6. Packages
PACKAGES=(
  "ts-utils"
  "ts-types"
  "py-utils"
  "py-schemas"
  "ai-engine-sdk"
  "contracts"
  "feature-flags"
)

for pkg in "${PACKAGES[@]}"; do
  mkdir -p "packages/$pkg"
  echo "# $pkg" > "packages/$pkg/README.md"
  if [[ "$pkg" == py-* ]]; then
    touch "packages/$pkg/pyproject.toml"
  else
    cat <<EOF > "packages/$pkg/package.json"
{
  "name": "@talksyai/$pkg",
  "version": "0.0.0",
  "private": true
}
EOF
  fi
done

# 7. Services (Example templates for Python and Node)
SERVICES=(
  "api-gateway"
  "ai-service"
)

for svc in "${SERVICES[@]}"; do
  mkdir -p "services/$svc/src"
  mkdir -p "services/$svc/tests"
  touch "services/$svc/Dockerfile"
  
  cat <<EOF > "services/$svc/README.md"
# $svc

## Purpose
Placeholder for the purpose of $svc.

## Responsibilities
- Define responsibilities here.

## Dependencies
- List dependencies here.

## How to run locally
\`\`\`bash
# Run instructions here
\`\`\`
EOF

  if [[ "$svc" == "api-gateway" ]]; then
    cat <<EOF > "services/$svc/package.json"
{
  "name": "@talksyai/$svc",
  "version": "0.0.0",
  "private": true
}
EOF
  else
    touch "services/$svc/pyproject.toml"
  fi
done

# 8. Root Files
touch .env.example
touch pyproject.toml

cat <<EOF > .gitignore
# Node
node_modules/
dist/
build/
coverage/

# Python
__pycache__/
*.pyc
.venv/
venv/
.pytest_cache/

# Environment
.env
.env.*.local

# System
.DS_Store
*.log
EOF

cat <<EOF > .editorconfig
root = true

[*]
indent_style = space
indent_size = 2
end_of_line = lf
charset = utf-8
trim_trailing_whitespace = true
insert_final_newline = true

[*.py]
indent_size = 4
EOF

cat <<EOF > .gitattributes
* text=auto
EOF

cat <<EOF > package.json
{
  "name": "talksy-ai-monorepo",
  "version": "0.0.0",
  "private": true,
  "scripts": {
    "build": "turbo run build",
    "test": "turbo run test",
    "lint": "turbo run lint",
    "dev": "turbo run dev"
  },
  "devDependencies": {
    "turbo": "latest",
    "prettier": "latest",
    "eslint": "latest"
  }
}
EOF

cat <<EOF > pnpm-workspace.yaml
packages:
  - 'apps/*'
  - 'services/*'
  - 'packages/*'
EOF

cat <<EOF > turbo.json
{
  "\$schema": "https://turbo.build/schema.json",
  "pipeline": {
    "build": {
      "dependsOn": ["^build"],
      "outputs": ["dist/**", "build/**"]
    },
    "test": {
      "dependsOn": ["build"]
    },
    "lint": {},
    "dev": {
      "cache": false,
      "persistent": true
    }
  }
}
EOF

cat <<EOF > .prettierrc
{
  "semi": true,
  "singleQuote": true,
  "trailingComma": "all",
  "printWidth": 100,
  "tabWidth": 2
}
EOF

cat <<EOF > .prettierignore
node_modules
dist
build
coverage
EOF

cat <<EOF > .eslintrc
{
  "root": true,
  "env": {
    "node": true,
    "es2022": true
  },
  "extends": [
    "eslint:recommended"
  ],
  "parserOptions": {
    "ecmaVersion": "latest",
    "sourceType": "module"
  }
}
EOF

# Root README
cat <<EOF > README.md
# TalksyAI

TalksyAI monorepo foundation.

## Folders
- \`apps/\`: Client applications
- \`services/\`: Backend services
- \`packages/\`: Shared packages
- \`ai/\`: AI models, prompts, notebooks
- \`databases/\`: Schemas, migrations, seeds
- \`infrastructure/\`: Docker, Nginx, Observability
- \`docs/\`: Architecture and deployment documentation
- \`tests/\`: E2E tests
EOF

# 9. GitHub Templates
touch .github/CODEOWNERS
touch .github/PULL_REQUEST_TEMPLATE.md
touch .github/ISSUE_TEMPLATE/bug_report.md
touch .github/ISSUE_TEMPLATE/feature_request.md

# 10. Add placeholder README.md to all directories that don't have one
find . -type d -not -path "*/\.*" -exec sh -c '
  for dir do
    if [ ! -f "$dir/README.md" ] && [ "$dir" != "." ]; then
      dirname=$(basename "$dir")
      echo "# $dirname" > "$dir/README.md"
      echo "Placeholder README for $dirname." >> "$dir/README.md"
    fi
  done
' sh {} +

# 11. Git initialization
git init
git add .
git commit -m "chore(repo): initialize TalksyAI monorepo foundation"

echo "✅ TalksyAI repository foundation generated successfully!"
