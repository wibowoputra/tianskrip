#!/bin/bash
VERSION=$(cat VERSION)
MAJOR=$(echo $VERSION | cut -d. -f1)
MINOR=$(echo $VERSION | cut -d. -f2)
PATCH=$(echo $VERSION | cut -d. -f3)
PATCH=$((PATCH+1))
echo "$MAJOR.$MINOR.$PATCH" > VERSION
git add VERSION
git commit -m "chore: bump version to $MAJOR.$MINOR.$PATCH"
git push
