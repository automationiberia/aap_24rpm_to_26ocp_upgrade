#!/usr/bin/env bash

if [ "$1" == "create" ]; then
  oc apply -f dbchecker.yaml && sleep 30
elif [ "$1" == "check" ] || [ "$1" == "migrate" ]; then
  TARGET_NAMESPACE=$(grep -oP 'namespace: "\K[^"]*' ocp_secrets.yaml | head -1)

  HOST=$(grep -A 7 ${TARGET_NAMESPACE}-old-postgres-configuration ocp_secrets.yaml | grep -oP 'host: "\K[^"]*')
  PORT=$(grep -A 7 ${TARGET_NAMESPACE}-old-postgres-configuration ocp_secrets.yaml | grep -oP 'port: "\K[^"]*')
  USER=$(grep -A 7 ${TARGET_NAMESPACE}-old-postgres-configuration ocp_secrets.yaml | grep -oP 'username: "\K[^"]*')

  declare -a EXTERNAL_DB_HOST=($(grep -A 7 ${TARGET_NAMESPACE}-new-postgres-configuration ocp_secrets.yaml | grep -oP 'host: "\K[^"]*'))
  declare -a EXTERNAL_DB_PORT=($(grep -A 7 ${TARGET_NAMESPACE}-new-postgres-configuration ocp_secrets.yaml | grep -oP 'port: "\K[^"]*'))
  declare -a EXTERNAL_DB_USER=($(grep -A 7 ${TARGET_NAMESPACE}-new-postgres-configuration ocp_secrets.yaml | grep -oP 'username: "\K[^"]*'))

  echo "Checking to old database connectivity..."
  oc rsh -n ${TARGET_NAMESPACE} dbchecker /usr/bin/pg_isready -h ${HOST} -p ${PORT} -U ${USER}
  if [ $? -eq 0 ]; then
    origin_ok=true
  else
    origin_ok=false
  fi

  echo "Checking to new database connectivity..."
  dest_ok=true
  for user in ${EXTERNAL_DB_USER[@]}; do
    oc rsh -n ${TARGET_NAMESPACE} dbchecker /usr/bin/pg_isready -h ${EXTERNAL_DB_HOST[0]} -p ${EXTERNAL_DB_PORT[0]} -U ${user}
    if [ $? -eq 0 -a ${dest_ok} ]; then
      dest_ok=true
    else
      dest_ok=false
    fi
  done

  echo ""
  echo "====="
  echo "Origin database OK:      ${origin_ok}"
  echo "Destination database OK: ${dest_ok}"
  echo ""

  for user in ${EXTERNAL_DB_USER[@]}; do
    if [ "${origin_ok}" == "true" ] && [ "${dest_ok}" == "true" ] && [ "$1" == "migrate" ]; then
      echo "Checking for the existence of the user ${user} and the database ${user}..."
      check="$(echo "SELECT rolname FROM pg_roles WHERE rolname='${user}'" \
                | oc rsh -n aap dbchecker psql -qtA postgresql://${user}:redhat00@${HOST}:${PORT}/${user})"
      if [ "${check}" == "${user}" ]; then
        echo "Creating the new target for ${user} database..."
        echo "SELECT 'CREATE DATABASE ${user} WITH OWNER ${user}' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '${user}')\\gexec" \
          | oc rsh -n aap dbchecker psql -h external-database.aap24vms.svc.cluster.local -p 5432 -U postgres
        echo "Runnig pg_dump + psql to clone the ${user} database contents..."
        oc rsh -n ${TARGET_NAMESPACE} dbchecker pg_dump postgresql://${user}:redhat00@${HOST}:${PORT}/${user} \
          | oc rsh -n ${TARGET_NAMESPACE} dbchecker psql -h ${EXTERNAL_DB_HOST[0]} -p ${EXTERNAL_DB_PORT[0]} -U ${user} -d ${user} &>/dev/null
        echo ""
      fi
    fi
  done
else
  echo "Usage: "
  echo "  ${0} <create>  # Create the dbchecker pod into the OCP instance"
  echo "  ${0} <check>   # Check the connectivity from the dbchecker pod to old and new databases"
  echo "  ${0} <migrate> # Clone the contents of the old database to the new one"
  exit 1
fi
