#!/bin/bash

set -euo pipefail

ENVIRONMENT="${1:-}"
ARTIFACT_PATH="${2:-}"
BACKUPFOLDERNAME="${3:-}"

APPPORT="8080"
SSHPORT="5022"

if [ -z "$ENVIRONMENT" ] || [ -z "$ARTIFACT_PATH" ] || [ -z "$BACKUPFOLDERNAME" ]; then
    echo "Usage:"
    echo "$0 <environment> <artifact-path> <backup-name>"
    exit 1
fi

if [ ! -f "$ARTIFACT_PATH" ]; then
    echo "Artifact not found: $ARTIFACT_PATH"
    exit 1
fi


# ============================================================
# ENVIRONMENT CONFIG
# ============================================================

if [ "$ENVIRONMENT" == "dev" ]; then

    SERVERS=("10.0.0.101")
    SERVER_USER="tomcat"
    TARGET_DIR="/wasapp/evcs/"
    BACKUP_DIR="/wasbackup/"

elif [ "$ENVIRONMENT" == "staging" ]; then

    SERVERS=("10.126.7.84")
    SERVER_USER="tomcat"
    TARGET_DIR="/wasapp/evcs/"
    BACKUP_DIR="/wasbackup/"

elif [ "$ENVIRONMENT" == "prod" ]; then

    SERVERS=("10.126.6.84" "10.126.6.85")
    SERVER_USER="tomcat"
    TARGET_DIR="/wasapp/evcs/"
    BACKUP_DIR="/wasbackup/"

else

    echo "Unknown environment: $ENVIRONMENT"
    exit 1

fi


BACKUP_FILE="${BACKUP_DIR}EVCS_BKP_${BACKUPFOLDERNAME}.war"


# ============================================================
# HEALTH CHECK
# ============================================================

health_check() {

    local SERVER_IP=$1
    local HEALTH_URL="http://${SERVER_IP}:${APPPORT}/evcs/heartbeat"

    echo "Checking health: $HEALTH_URL"

    for i in {1..5}; do

        STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$HEALTH_URL" || true)

        if [ "$STATUS" == "200" ]; then

            echo "Healthcheck PASSED on $SERVER_IP"
            return 0

        fi

        echo "Healthcheck failed: HTTP $STATUS ($i/5)"
        sleep 3

    done

    echo "Healthcheck FAILED on $SERVER_IP"

    return 1
}


# ============================================================
# BACKUP
#
# IMPORTANT:
# Semua server dibackup SEBELUM deployment dimulai.
# ============================================================

backup_server() {

    local SERVER_IP=$1

    echo "Backing up $SERVER_IP..."

    ssh -p "$SSHPORT" "$SERVER_USER@$SERVER_IP" "bash -s" <<EOF

set -e

TARGET_DIR="$TARGET_DIR"
BACKUP_DIR="$BACKUP_DIR"
BACKUP_FILE="$BACKUP_FILE"

mkdir -p "\$BACKUP_DIR"

cd "\$TARGET_DIR"

if [ ! -f evcs.war ]; then
    echo "ERROR: current evcs.war not found."
    exit 1
fi

cp evcs.war "\$BACKUP_FILE"

echo "\$BACKUP_FILE" > "\${BACKUP_DIR}EVCS_LAST_BACKUP"

echo "Backup created:"
echo "\$BACKUP_FILE"

EOF
}


# ============================================================
# DEPLOY SINGLE SERVER
# ============================================================

deploy_server() {

    local SERVER_IP=$1

    echo "Deploying to $SERVER_IP..."

    ssh -p "$SSHPORT" "$SERVER_USER@$SERVER_IP" "bash -s" <<EOF

set -e

cd "$TARGET_DIR"

rm -f evcs.war
rm -rf evcs

EOF

    echo "Uploading artifact..."

    scp \
        -o "Port=$SSHPORT" \
        "$ARTIFACT_PATH" \
        "$SERVER_USER@$SERVER_IP:$TARGET_DIR/evcs.war"


    echo "Restarting application..."

    ssh -p "$SSHPORT" "$SERVER_USER@$SERVER_IP" \
        "sudo systemctl restart webview-evcs"


    echo "Waiting for startup..."

    sleep 5


    health_check "$SERVER_IP"
}


# ============================================================
# ROLLBACK SINGLE SERVER
# ============================================================

rollback_server() {

    local SERVER_IP=$1

    echo "Rolling back $SERVER_IP..."

    ssh -p "$SSHPORT" "$SERVER_USER@$SERVER_IP" "bash -s" <<EOF

set -e

TARGET_DIR="$TARGET_DIR"
BACKUP_DIR="$BACKUP_DIR"

if [ ! -f "\${BACKUP_DIR}EVCS_LAST_BACKUP" ]; then

    echo "ERROR: EVCS_LAST_BACKUP not found."
    exit 1

fi


BACKUP_FILE=\$(cat "\${BACKUP_DIR}EVCS_LAST_BACKUP")


if [ ! -f "\$BACKUP_FILE" ]; then

    echo "ERROR: Backup artifact not found:"
    echo "\$BACKUP_FILE"

    exit 1

fi


cd "\$TARGET_DIR"

rm -f evcs.war
rm -rf evcs

cp "\$BACKUP_FILE" evcs.war

sudo systemctl restart webview-evcs

EOF

    sleep 5

    health_check "$SERVER_IP"
}


# ============================================================
# ROLLBACK ALL
# ============================================================

rollback_all() {

    echo ""
    echo "========================================"
    echo "ROLLBACK ALL SERVERS"
    echo "========================================"

    ROLLBACK_FAILED=0

    for SERVER_IP in "${SERVERS[@]}"; do

        if rollback_server "$SERVER_IP"; then

            echo "Rollback OK: $SERVER_IP"

        else

            echo "CRITICAL: rollback failed: $SERVER_IP"
            ROLLBACK_FAILED=1

        fi

    done


    if [ "$ROLLBACK_FAILED" -ne 0 ]; then

        echo "CRITICAL: one or more servers failed rollback."
        return 1

    fi


    echo "All servers successfully rolled back."

    return 0
}


# ============================================================
# PHASE 1
# BACKUP ALL SERVERS
# ============================================================

echo ""
echo "========================================"
echo "PHASE 1 - BACKUP"
echo "Environment: $ENVIRONMENT"
echo "========================================"


for SERVER_IP in "${SERVERS[@]}"; do

    backup_server "$SERVER_IP"

done


echo "All servers successfully backed up."


# ============================================================
# PHASE 2
# DEPLOY SERVERS SEQUENTIALLY
# ============================================================

echo ""
echo "========================================"
echo "PHASE 2 - DEPLOY"
echo "========================================"


for SERVER_IP in "${SERVERS[@]}"; do

    echo ""
    echo "Deploying server: $SERVER_IP"

    if deploy_server "$SERVER_IP"; then

        echo "Deployment SUCCESS: $SERVER_IP"

    else

        echo ""
        echo "Deployment FAILED: $SERVER_IP"
        echo "Starting rollback of ALL servers..."

        rollback_all

        exit 1

    fi

done


echo ""
echo "========================================"
echo "DEPLOYMENT SUCCESS"
echo "Environment: $ENVIRONMENT"
echo "========================================"