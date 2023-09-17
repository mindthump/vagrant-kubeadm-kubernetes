ETCD_VER=v3.5.9

DOWNLOAD_URL=https://github.com/etcd-io/etcd/releases/download

rm -f /tmp/etcd-${ETCD_VER}-linux-amd64.tar.gz
rm -rf /tmp/etcd-download-test && mkdir -p /tmp/etcd-download-test

curl -L ${DOWNLOAD_URL}/${ETCD_VER}/etcd-${ETCD_VER}-linux-amd64.tar.gz -o etcd-${ETCD_VER}-linux-amd64.tar.gz
tar xzvf etcd-${ETCD_VER}-linux-amd64.tar.gz
rm -f /tmp/etcd-${ETCD_VER}-linux-amd64.tar.gz

mkdir -p /etc/etcd /var/lib/etcd
mv etcd-${ETCD_VER}-linux-amd64/etcd* /usr/local/bin/

# To run etcd itself; also need to set up and run etcd.service
# For HA, make sure to use --inital_cluster peer-1=xxxx:2380,peer-2=yyyy:2380
# cp ca.pem kubernetes-key.pem kubernetes.pem /etc/etcd

etcd-${ETCD_VER}-linux-amd64/etcd --version
etcd-${ETCD_VER}-linux-amd64/etcdctl version
etcd-${ETCD_VER}-linux-amd64/etcdutl version
