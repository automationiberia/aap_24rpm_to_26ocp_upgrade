#!/usr/bin/env bash

curl "https://hyperconverged-cluster-cli-download-openshift-cnv.apps.my-cluster.com/amd64/linux/virtctl.tar.gz" | gunzip | tar xvf - -C ~/bin/

echo "Uptade your PATH so you can run the 'virtctl' command: \"export PATH=~/bin:${PATH}\""

