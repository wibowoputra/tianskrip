#!/bin/bash
VERSION=$(cat VERSION)
MAJOR=$(echo $VERSION | cut -d. -f1)
MINOR=$(echo $VERSION | cut -d. -f2)
PATCH=$(echo $VERSION | cut -d. -f3)
MAJOR=$((MAJOR+1))
echo "$MAJOR.0.0" > VERSION
git add VERSION
git commit -m "chore: bump version to $MAJOR.0.0"
git push
