#!/bin/bash

set -euo pipefail

ENVIRONMENT="${1:-}"

APPPORT="8080"
SSHPORT="5022"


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


health_check() {

    local SERVER_IP=$1
    local HEALTH_URL="http://${SERVER_IP}:${APPPORT}/evcs/heartbeat"

    echo "Checking health for $SERVER_IP..."

    for i in {1..5}; do

        STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$HEALTH_URL" || true)

        if [ "$STATUS" == "200" ]; then

            echo "Healthcheck PASSED: $SERVER_IP"
            return 0

        fi

        echo "Healthcheck failed: HTTP $STATUS ($i/5)"
        sleep 3

    done

    return 1
}


rollback_server() {

    local SERVER_IP=$1

    echo "Rolling back $SERVER_IP..."

    ssh -p "$SSHPORT" "$SERVER_USER@$SERVER_IP" "bash -s" <<EOF

set -e

TARGET_DIR="$TARGET_DIR"
BACKUP_DIR="$BACKUP_DIR"

if [ ! -f "\${BACKUP_DIR}EVCS_LAST_BACKUP" ]; then

    echo "ERROR: rollback pointer not found."
    exit 1

fi


BACKUP_FILE=\$(cat "\${BACKUP_DIR}EVCS_LAST_BACKUP")


if [ ! -f "\$BACKUP_FILE" ]; then

    echo "ERROR: backup artifact not found:"
    echo "\$BACKUP_FILE"

    exit 1

fi


echo "Restoring:"
echo "\$BACKUP_FILE"


cd "\$TARGET_DIR"

rm -f evcs.war
rm -rf evcs

cp "\$BACKUP_FILE" evcs.war

sudo systemctl restart webview-evcs

EOF

    sleep 5

    health_check "$SERVER_IP"
}


FAILED=0


echo ""
echo "========================================"
echo "MANUAL ROLLBACK"
echo "Environment: $ENVIRONMENT"
echo "========================================"


for SERVER_IP in "${SERVERS[@]}"; do

    if rollback_server "$SERVER_IP"; then

        echo "Rollback SUCCESS: $SERVER_IP"

    else

        echo "CRITICAL: Rollback FAILED: $SERVER_IP"
        FAILED=1

    fi

done


if [ "$FAILED" -ne 0 ]; then

    echo "One or more servers failed rollback."
    exit 1
fi


echo ""
echo "========================================"
echo "ROLLBACK SUCCESS"
echo "Environment: $ENVIRONMENT"
echo "========================================"