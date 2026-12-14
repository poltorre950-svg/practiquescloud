Host bastion
    HostName ${bastion_ip}
    User ec2-user
    IdentityFile ~/.ssh/bastion.pem

%{ for i, ip in private_ips ~}
Host private-${i + 1}
    HostName ${ip}
    User ec2-user
    IdentityFile ~/.ssh/private-${i + 1}.pem
    ProxyJump bastion

%{ endfor ~}
