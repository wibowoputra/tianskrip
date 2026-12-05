#!/bin/bash

# ===============================
# SSH KEY SETUP SCRIPT
# ===============================

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <user> <host> [port]"
  echo "Example: $0 evchgadmin 10.126.6.71 22"
  exit 1
fi

USER_TARGET=$1
HOST_TARGET=$2
PORT=${3:-22}

KEY_PATH="$HOME/.ssh/id_ed25519"

echo "🔐 Setup SSH key for $USER_TARGET@$HOST_TARGET (port $PORT)"

# 1. Generate key if not exists
if [ ! -f "$KEY_PATH" ]; then
  echo "➡️  Generating SSH key..."
  ssh-keygen -t ed25519 -f "$KEY_PATH" -N "" -C "$USER_TARGET@$HOST_TARGET"
else
  echo "✅ SSH key already exists: $KEY_PATH"
fi

# 2. Copy public key (needs password once)
echo "📤 Copying public key to server (password required once)..."
ssh-copy-id -i "$KEY_PATH.pub" -p "$PORT" "$USER_TARGET@$HOST_TARGET"

if [ $? -ne 0 ]; then
  echo "❌ Failed to copy SSH key"
  exit 2
fi

# 3. Test connection
echo "🔍 Testing passwordless SSH connection..."
ssh -p "$PORT" "$USER_TARGET@$HOST_TARGET" "echo '✅ SSH key login successful on $(hostname)'"

if [ $? -eq 0 ]; then
  echo "🎉 DONE: SSH key-based login configured"
else
  echo "⚠️  SSH login test failed"
fi
