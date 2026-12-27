exec ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 -o ConnectTimeout=3 root@10.15.19.82 "$@"
