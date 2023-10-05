ETCD_VER=v3.5.9

DOWNLOAD_URL=https://github.com/etcd-io/etcd/releases/download

curl -L ${DOWNLOAD_URL}/${ETCD_VER}/etcd-${ETCD_VER}-linux-amd64.tar.gz -o etcd-${ETCD_VER}-linux-amd64.tar.gz
tar xzvf etcd-${ETCD_VER}-linux-amd64.tar.gz

mkdir -p /etc/etcd /var/lib/etcd
mv etcd-${ETCD_VER}-linux-amd64/etcd* /usr/local/bin/

etcd --version
etcdctl version
etcdutl version
