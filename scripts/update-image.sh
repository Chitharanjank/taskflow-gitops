#!/bin/bash
# Usage: update-image.sh <auth|task|frontend> <tag>   (run from the repo root)
set -euo pipefail
APP=$1; TAG=$2
sed -i "s|newTag: .*|newTag: \"$TAG\"|" "apps/$APP/kustomization.yaml"
git config user.name "jenkins"
git config user.email "jenkins@local"
git add "apps/$APP/kustomization.yaml"
git diff --cached --quiet && exit 0
git commit -m "deploy($APP): $TAG"
for i in 1 2 3; do
  git pull --rebase origin main && git push origin HEAD:main && exit 0
  sleep 5
done
exit 1
