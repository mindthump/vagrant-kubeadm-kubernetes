# Notes about RBAC examples

Sets up a new user named `tim` that has cluster-role `edit` authority, but only in the `paf` namespace.

##### SSL Key & Certificate Signing Request

* __SSL Key:__ `openssl genrsa -out tim.key 2048`
* __SSL CSR:__ `openssl req -new -key tim.key -out tim.csr -subj "/CN=tim.toolman"`

##### CSR Resource

* __Create K8s CSR Resource:__

AFAIK there is no imperative command to create the CertificateSigningRequest.

```
cat <<EOF | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: tim
spec:
  request: $(cat tim.csr | base64 -w 0)
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400  # one day
  usages:
  - client auth
EOF
```

* __Approve__: `kubectl certificate approve tim`
* __Extract SSL Certificate:__ `kubectl get csr tim -o jsonpath='{.status.certificate}'| base64 -d > tim.crt`

##### RBAC

* __RoleBinding:__ `kubectl create rolebinding tim-paf-edit -n paf --user tim.toolman --clusterrole edit`

##### Configuration

* __Credentials:__ `kubectl config set-credentials tim --client-key=tim.key --client-certificate=tim.crt --embed-certs`
* __Context:__ `kubectl config set-context tim --cluster=kubernetes --user=tim`

