#!/usr/bin/env bash

oc delete project aap

virtctl -n aap24vms ssh cloud-user@rhel9-external-postgres --identity-file=~/.ssh/demoredhat -c "for db in awx automationhub eda gateway; do sudo -u postgres dropdb \${db} 2>/dev/null; done"
virtctl -n aap24vms ssh cloud-user@rhel9-external-postgres --identity-file=~/.ssh/demoredhat -c "for db in gateway; do sudo -u postgres createdb --owner \${db} \${db} 2>/dev/null; done"

rm -f aap24_* aap26_* dbchecker.yaml ocp_secrets.yaml

exit 0
