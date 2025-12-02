# AAP 2.4 RPM to AAP 2.6 OCP: Migration + Upgrade

## Description

This repo intends to guide the process of migrate (Red Hat Ansible Automation Platform (AAP) from 2.4 RPM (installed in RHEL 8.x) to AAP 2.6 installed in Red Hat Openshift Container Platform.

Two options will be explored for the database server:

1. PostgreSQL 15 instance managed by the AAP Operator
2. External PostgreSQL 15 instance, NOT managed byt the AAP Operator.

## Pre-requisites

Before starting, ensure the following are available:

  - Current AAP 2.4 RPM-based instance running on RHEL 8.x
  - New PostgreSQL 15 instance (if using an external database)
  - Access to the OpenShift cluster with admin privileges


## Connect to the Bastion Server

### Connect to the Openshift instance

OpenShift Console: <https://console-openshift-console.apps.your-cluster.com>

Connecto to the cluster with a cluster admin user.

### Open the Web Terminal from the Openshift Console:

> Note: Probably, the operator `Web Terminal` will need to be installed into the OCP Cluster.

<kbd> ![openwebterminal] </kbd>

Now, connect to a Bastion Server:

> Note: Could be executed directly from the Web Terminal, but any change here it will be ephemeral.

```console
Welcome to the OpenShift Web Terminal. Type "help" for a list of installed CLI tools.
bash-5.1 ~ $ ssh fedora@bastionhost
The authenticity of host 'bastionhost (bastionhost)' can't be established.
ED25519 key fingerprint is SHA256:XXXXXXXXX
This key is not known by any other names
Are you sure you want to continue connecting (yes/no/[fingerprint])? yes
Warning: Permanently added 'bastionhost' (ED25519) to the list of known hosts.
(fedora@bastionhost) Password: password
Last login: Fri Nov 28 10:04:25 2025 from Web Terminal
[fedora@fedora-bastion ~]$ cd aap_24rpm_to_26ocp_upgrade/
[fedora@fedora-bastion aap_24rpm_to_26ocp_upgrade]$ ls -l
total 696
-rwxr-xr-x. 1 ivan ivan    157 Nov 28 12:05 0.connect_to_ocp_cluster.sh
-rwxr-xr-x. 1 ivan ivan    646 Nov 13 15:46 1.init_private_key.sh
-rwxr-xr-x. 1 ivan ivan    497 Nov 28 10:24 2.get_virtctl.sh
-rwxr-xr-x. 1 ivan ivan    114 Nov 18 13:23 3.connect_to_controller.sh
-rwxr-xr-x. 1 ivan ivan    192 Nov 18 17:25 4.run_RPM_Controller_backup.sh
-rw-r--r--. 1 ivan ivan   9611 Dec  1 16:59 5.create_secrets_and_others.yaml
-rwxr-xr-x. 1 ivan ivan   3105 Nov 28 10:19 6.dbcheck.sh
-rwxr-xr-x. 1 ivan ivan    305 Nov 21 11:58 7.create_aap_instance.sh
-rwxr-xr-x. 1 ivan ivan     54 Dec  1 17:14 8.create_aap_26_instance.sh
-rwxr-xr-x. 1 ivan ivan    484 Dec  1 16:59 clean.sh
drwxr-xr-x. 1 ivan ivan    492 Dec  1 17:29 images
-rw-r--r--. 1 ivan ivan   7880 Dec  2 09:04 README.md
[fedora@fedora-bastion aap_24rpm_to_26ocp_upgrade]$
```

## Steps

1. **Connect to the OpenShift cluster**

   Customize `./0.connect_to_ocp_cluster.sh` with your cluster server and token.

2. **Configure the private key**

   Customize `./1.init_private_key.sh` to set the SSH key for connecting to the current AAP 2.4 servers.

3. **Install virtctl (if needed)**

   Run `./2.get_virtctl.sh` if your RHEL 8.x servers are on OpenShift Virtualization.

4. **Backup the current AAP 2.4 instance**

   - Connect manually: `./3.connect_to_controller.sh`
   - Or run all at once: `./4.run_RPM_Controller_backup.sh`

5. **Create Kubernetes objects**

   Update `5.create_secrets_and_others.yaml` as needed and run:

   ```console
   $ ansible-playbook 5.create_secrets_and_others.yaml
   ```

6. **Check database connectivity**

   ```console
   $ ./6.dbcheck.sh create   # Creates a PostgreSQL 15 client pod
   $ ./6.dbcheck.sh check    # Checks connectivity for all databases
   ```

7. **Installing AAP 2.6**

   You have two options:

   a. Operator-managed PostgreSQL 15:

      ```console
      $ ./7.create_aap_instance.sh
      ```

   b. External PostgreSQL 15 (unmanaged):

      NOTE: The new database must be previously populated with the correct contents. The script will check the connectivity with the old and new databases and will migrate the existing contents to the new PostsgreSQL 15 instance.

      ```console
      $ ./6.dbcheck.sh migrate
      ```

      Now, edit the file `aap24_instance.yaml` and make the following changes to let the operator that the database is not managed by the installer:

      Before:

      ```yaml
      no_log: false
      # postgres_configuration_secret: aap-pro-new-postgres-configuration-controller <1>
      old_postgres_configuration_secret: aap-pro-old-postgres-configuration <2>
      postgres_keepalives: true
      postgres_keepalives_count: 5
      postgres_keepalives_idle: 5
      postgres_keepalives_interval: 5
      projects_persistence: false
      projects_storage_access_mode: ReadWriteMany
      projects_storage_size: 8Gi
      replicas: 1
      route_tls_termination_mechanism: Edge
      secret_key_secret: aap-pro-secret-key <3>
      ```

      > <1> A secret with the connection information related to an external PostgreSQL 15 instance. Commented out as we want Operator Managed PostgreSQL by default.

      > <2> A secret with the connection information related to the _old_ instance os PostgreSQL 15.

      > <3> A secret with the SECRET_KEY used by the _old_ instance of PostgreSQL 15.

      After:

      ```yaml
      no_log: false
      postgres_configuration_secret: aap-pro-new-postgres-configuration-controller
      # old_postgres_configuration_secret: aap-pro-old-postgres-configuration
      postgres_keepalives: true
      postgres_keepalives_count: 5
      postgres_keepalives_idle: 5
      postgres_keepalives_interval: 5
      projects_persistence: false
      projects_storage_access_mode: ReadWriteMany
      projects_storage_size: 8Gi
      replicas: 1
      route_tls_termination_mechanism: Edge
      secret_key_secret: aap-pro-secret-key
      ```

      > NOTE: The option `old_postgres_configuration_secret` is commented out as the data migration must be done at the PostgreSQL level (`pg_dump` of the _old_ PostgreSQL 15 instance + `pg_restore` in the _new_ one) prior the deployment of the AAP 2.4 Operator Instance begins (See https://github.com/ansible/awx-operator/issues/1407#issuecomment-1836840756). The `secret_key_secret` is needed either to access the _old_ PostgreSQL 15 instance data during the automatic migration or by the _new_ one to access the data migrated at the PostgreSQL level.

      Install the AAP Operator with the external PostgreSQL 15 instance:

      ```console
      $ ./7.create_aap_instance.sh
      ```

      Wait until the instance is fully available.

8. **Upgrade the AAP Operator to version 2.6**

   Go to Installed operators and change the current channel to 2.6. Wait for the controller instance to be upgraded:

   <kbd> ![gotoinstalledoperators] </kbd>

   <kbd> ![gotoaap24operator] </kbd>

   <kbd> ![gotosubscriptionchannel] </kbd>

   <kbd> ![updatesubscriptionchannel] </kbd>

   <kbd> ![aapupdating] </kbd>

   <kbd> ![gotoaap26operator] </kbd>

   <kbd> ![waitforinstanceready] </kbd>

   Now, create the Ansible Automation Platform instance and wait for it's deployment to complete:

   Run the following command to create the AAP 2.6 instance:

   ```console
   $ ./8.create_aap_26_instance.sh
   ```
   And wait for the Ansible Automation Platform 2.6 instance to be deployed:

   <kbd> ![aap26installed] </kbd>

   In the instance Information, there's the URL to the new AAP 2.6 instance and the database configurations for both Gateway and Controller components. There's also the access to the AAP admin's password:

   <kbd> ![aap26instancedata] </kbd>

[openwebterminal]: images/OpenWebTerminal.png
[gotoinstalledoperators]: images/GoToInstalledOperators.png
[gotoaap24operator]: images/GoToAAP2.4Operator.png
[gotosubscriptionchannel]: images/GoToSubscriptionChannel.png
[updatesubscriptionchannel]: images/UpdateSubscriptionChannel.png
[aapupdating]: images/AAPUpdating.png
[gotoaap26operator]: images/GoToAAP2.6Operator.png
[waitforinstanceready]: images/WaitForInstanceReady.png
[createaapinstance]: images/CreateAAPInstance.png
[aap26installed]: images/AAP2.6Installed.png
[aap26instancedata]: images/AAP2.6InstanceData.png
