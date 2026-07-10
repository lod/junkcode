#!/bin/bash

#set -xv
#set -o pipefail

# --- CONFIGURATION ---
CLOUDFLARE_API_TOKEN="YOUR_API_TOKEN_HERE"
ZONE_NAME="example.com"
RECORD_NAME="home.example.com"
TTL=300 # Time to live in seconds
# ---------------------


# get exterinal ip
CURRENT_IP=$(curl -s -H "Metadata-Flavor: Google" \
	"http://metadata.google.internal/computeMetadata/v1/instance/network-interfaces/0/access-configs/0/external-ip")

if [[ -z "$CURRENT_IP" && ! $CURRENT_IP =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
    echo "Error: Could not fetch public IP."
    exit 1
fi


# GET the zone id
ZONE_ID=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones/" \
	-H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
	-H "Content-Type: application/json" \
	| jq -r ".result[] | select(.name==\"$ZONE_NAME\") .id")

# GET the record
RECORD_ID=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/" \
	-H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
	-H "Content-Type: application/json" \
	| jq -r ".result[] | select(.type==\"A\") | select(.name==\"$RECORD_NAME\") .id"
)


if [ -z "$RECORD_ID" ]; then

RESPONSE=$(curl -s -X POST "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records" \
    -H 'Content-Type: application/json' \
    -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
	--data "{\"type\":\"A\",\"name\":\"$RECORD_NAME\",\"content\":\"$CURRENT_IP\",\"ttl\":$TTL,\"proxied\":false}")

else

# PUT overwrites any existing entry
# https://developers.cloudflare.com/api/resources/dns/subresources/records/methods/update
RESPONSE=$(curl -s -X PUT "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/$RECORD_ID" \
	-H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
	-H "Content-Type: application/json" \
	--data "{\"type\":\"A\",\"name\":\"$RECORD_NAME\",\"content\":\"$CURRENT_IP\",\"ttl\":$TTL,\"proxied\":false}")

fi


# Verify if the update was successful
if echo "$RESPONSE" | grep -q '"success":true'; then
	echo "DNS updated successfully to $CURRENT_IP"
else
	echo "Failed to update DNS. Response: $RESPONSE"
fi
