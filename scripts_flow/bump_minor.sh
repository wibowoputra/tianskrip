#!/bin/bash
VERSION=$(cat VERSION)
MAJOR=$(echo $VERSION | cut -d. -f1)
MINOR=$(echo $VERSION | cut -d. -f2)
PATCH=$(echo $VERSION | cut -d. -f3)
MINOR=$((MINOR+1))
echo "$MAJOR.$MINOR.0" > VERSION
git add VERSION
git commit -m "chore: bump version to $MAJOR.$MINOR.0"
git push
