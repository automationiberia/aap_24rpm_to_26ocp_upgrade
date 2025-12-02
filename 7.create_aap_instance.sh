#!/usr/bin/env bash

oc apply -f aap24_subscription.yaml
if [ "$(grep -oP '^\s*installPlanApproval: \K.*' aap24_subscription.yaml)" == "Manual" ]; then
  read -p "Approve the install plan of the operator and press ENTER key to continue... "
fi
oc apply -f ocp_secrets.yaml
oc apply -f aap24_instance.yaml
