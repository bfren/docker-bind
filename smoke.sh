#!/bin/sh

#======================================================================================================================
# Smoke test: start the image normally (under S6, not with --entrypoint) and check:
#   1. the default configuration starts, is healthy, refuses recursion and logs to the container's log
#   2. with a hidden primary set up like Rivendell's (https://github.com/bfren/rivendell/tree/main/deploy/home):
#       a. BIND reads keys that only root and group 1000 can read, and answers on named.conf's own port
#       b. it signs a zone in a folder that belongs to user 1000, and changes nothing that was already there
#       c. transfers need the key, and rndc works
#       d. it follows the logging section in named.conf, and user 1000 can read the log file
#       e. the DNSSEC key is kept when the container is replaced
#   3. an invalid configuration stops the container, and the log says why
#
# Usage: smoke.sh IMAGE_TAG
#======================================================================================================================

set -eu

IMAGE=${1:?Usage: smoke.sh IMAGE_TAG}
NAME=smoke-bind-$$

# named volumes and not folders on the host, because Docker Desktop doesn't keep the owners of a host folder's files
ETC=${NAME}-etc
KEYS=${NAME}-lib
APP=${NAME}-app

cleanup() {
    docker rm -fv ${NAME} > /dev/null 2>&1 || true
    docker volume rm ${ETC} ${KEYS} ${APP} > /dev/null 2>&1 || true
}
trap cleanup EXIT

# write a failure message, show the end of the container log and exit
fail() {
    echo "SMOKE TEST FAILED: $*"
    docker logs ${NAME} 2>&1 | tail -n 40
    exit 1
}

# run a command inside the container
in_container() { docker exec ${NAME} sh -c "$1" 2> /dev/null; }

# wait up to $1 seconds for the output of command $2 (run in the container) to contain $3
wait_for() {
    T=$1
    while [ ${T} -gt 0 ] ; do
        in_container "$2" | grep -q "$3" && return 0
        sleep 1 ; T=$((T - 1))
    done
    return 1
}

# true if the container is not running
stopped() { [ "$(docker inspect -f '{{.State.Running}}' ${NAME} 2> /dev/null)" != "true" ]; }

# owner and mode of everything that the app made
app_files() { in_container "cd /var/lib/rivendell/bind && stat -c '%n %u:%g %a' . zones zones.conf zones/example.com.db"; }

# start the container with the hidden primary's files
start_primary() {
    docker run -d --name ${NAME} -v ${ETC}:/etc/bind:ro -v ${KEYS}:/var/lib/bind -v ${APP}:/var/lib/rivendell/bind \
        ${IMAGE} > /dev/null
    wait_for 30 "dig +norec @127.0.0.1 -p 5353 SOA example.com" "flags: qr aa;" \
        || fail "the primary did not give an authoritative answer within 30s"
}

echo "Smoke testing ${IMAGE}."

# 1. default configuration
docker run -d --name ${NAME} ${IMAGE} > /dev/null
wait_for 30 "dig @127.0.0.1 example.com" "status: REFUSED" || fail "the default configuration did not refuse recursion"
in_container "bf-healthcheck" > /dev/null || fail "the health check failed"
docker logs ${NAME} 2>&1 | grep -Eq "^[0-9]{2}-[A-Z][a-z]{2}-[0-9]{4} [0-9:.]+ running" \
    || fail "BIND's log, with times, is not in the container's log"
docker rm -fv ${NAME} > /dev/null
echo " .. default configuration is healthy, refuses recursion and logs to the container's log"

# 2. hidden primary
docker run --rm -i --entrypoint sh -v ${ETC}:/etc/bind -v ${APP}:/var/lib/rivendell/bind ${IMAGE} -eu <<'END'
mkdir /etc/bind/keys
tsig-keygen -a hmac-sha256 rndc-key > /etc/bind/keys/rndc.key
tsig-keygen -a hmac-sha256 test-xfr > /etc/bind/keys/test-xfr.key
chown root:1000 /etc/bind/keys/*
chmod 640 /etc/bind/keys/*
cat > /etc/bind/named.conf <<'CONF'
options {
    directory "/var/lib/bind";
    key-directory "/var/lib/bind/keys";
    pid-file none;
    listen-on port 5353 { 127.0.0.1; };
    listen-on-v6 { none; };
    recursion no;
    dnssec-validation no;
    allow-transfer { none; };
    notify no;
};
include "/etc/bind/keys/test-xfr.key";
include "/etc/bind/keys/rndc.key";
controls { inet 127.0.0.1 port 953 allow { 127.0.0.1; } keys { "rndc-key"; }; };
logging {
    channel container { stderr; print-time yes; };
    channel transfers { file "/var/lib/rivendell/bind/log/transfers.log"; print-time yes; print-category yes; };
    category default { container; };
    category security { transfers; };
    category xfer-out { transfers; };
};
dnssec-policy "test" { keys { csk lifetime unlimited algorithm ecdsap256sha256; }; };
include "/var/lib/rivendell/bind/zones.conf";
CONF

cd /var/lib/rivendell/bind
mkdir log zones
cat > zones.conf <<'CONF'
zone "example.com" {
    type primary;
    file "/var/lib/rivendell/bind/zones/example.com.db";
    inline-signing yes;
    dnssec-policy "test";
    allow-transfer { key "test-xfr"; };
};
CONF
cat > zones/example.com.db <<'ZONE'
$TTL 300
@   IN SOA ns1.example.net. hostmaster.example.com. ( 2026010101 3600 900 1209600 300 )
    IN NS  ns1.example.net.
www IN A   192.0.2.1
ZONE
chown -R 1000:1000 .
chmod 775 log zones
chmod 640 zones.conf zones/example.com.db
END
start_primary
echo " .. BIND reads the keys and answers on the configured port"

wait_for 30 "dig +dnssec @127.0.0.1 -p 5353 A www.example.com" "RRSIG" || fail "the zone was not signed"
in_container "ls /var/lib/rivendell/bind/zones/example.com.db.signed" > /dev/null || fail "the signed zone was not saved"
EXPECTED=". 1000:1000 755
zones 1000:1000 775
zones.conf 1000:1000 640
zones/example.com.db 1000:1000 640"
[ "$(app_files)" = "${EXPECTED}" ] || fail "the owner or mode of the app's files changed: $(app_files)"
echo " .. the zone is signed and the app's files are unchanged"

AXFR="dig @127.0.0.1 -p 5353 AXFR example.com"
in_container "${AXFR}" | grep -q "Transfer failed" || fail "a transfer without the key was not refused"
in_container "${AXFR} -k /etc/bind/keys/test-xfr.key" | grep -q "192.0.2.1" || fail "a transfer with the key failed"
in_container "rndc -k /etc/bind/keys/rndc.key reload example.com" > /dev/null || fail "rndc could not reload the zone"
in_container "bf-healthcheck" > /dev/null || fail "the health check failed"
echo " .. transfers need the key, and rndc works"

LOG=$(docker exec -u 1000:1000 ${NAME} cat /var/lib/rivendell/bind/log/transfers.log) || fail "user 1000 can't read the log"
echo "${LOG}" | grep -q "security: .*denied" || fail "the refused transfer is not in the log file"
echo "${LOG}" | grep -q "xfer-out: .*AXFR ended" || fail "the finished transfer is not in the log file"
docker logs ${NAME} 2>&1 | grep -q "all zones loaded" || fail "the default category is not in the container's log"
docker logs ${NAME} 2>&1 | grep -q "AXFR ended" && fail "BIND ignored the logging section"
echo " .. BIND follows the logging section in named.conf"

DNSKEY=$(in_container "dig +short @127.0.0.1 -p 5353 DNSKEY example.com")
[ -n "${DNSKEY}" ] || fail "the zone has no DNSKEY"
docker rm -f ${NAME} > /dev/null
start_primary
[ "$(in_container "dig +short @127.0.0.1 -p 5353 DNSKEY example.com")" = "${DNSKEY}" ] || fail "the DNSSEC key changed"
docker rm -f ${NAME} > /dev/null
echo " .. the DNSSEC key is kept in a new container"

# 3. invalid configuration
docker run --rm -i --entrypoint sh -v ${ETC}:/etc/bind ${IMAGE} -c "echo 'nonsense;' >> /etc/bind/named.conf"
docker run -d --name ${NAME} -v ${ETC}:/etc/bind:ro -v ${APP}:/var/lib/rivendell/bind ${IMAGE} > /dev/null
T=30
until stopped ; do
    [ ${T} -gt 0 ] || fail "the container did not stop"
    sleep 1 ; T=$((T - 1))
done
docker logs ${NAME} 2>&1 | grep -q "unknown option 'nonsense'" || fail "the log does not say what is wrong"
echo " .. an invalid configuration stops the container"

echo "Smoke test passed."
