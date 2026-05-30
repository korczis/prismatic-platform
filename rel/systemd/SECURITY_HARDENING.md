# Prismatic Platform - Security Hardening Guide

## Defense-in-Depth Security Model

This guide explains the security hardening layers implemented in the Prismatic systemd service configuration and provides additional hardening options for production deployments.

### Hardening Layers

1. **Process Isolation** (User/Group, Namespace)
2. **Filesystem Protection** (Read-only mounts, SELinux, AppArmor)
3. **Capability Reduction** (Drop unnecessary Linux capabilities)
4. **Syscall Filtering** (seccomp, restrict-*Address families)
5. **Resource Limits** (Memory, CPU, file descriptors)
6. **Audit Logging** (Track configuration changes, access attempts)

## 1. Process Isolation

### User/Group Isolation

The Prismatic service runs as a non-root `prismatic` user:

```bash
# Create user if not exists
sudo useradd --system --home /var/lib/prismatic --shell /sbin/nologin prismatic

# Verify
sudo id prismatic
# uid=999(prismatic) gid=999(prismatic) groups=999(prismatic)
```

**Benefits**:
- Privilege separation: A compromised Prismatic process cannot access root resources
- Filesystem isolation: Prismatic can't read `/root`, `/etc/shadow`, other users' home directories
- Process isolation: Prismatic can't send signals to root processes

### Namespace Isolation (Optional, advanced)

Enable user namespace for additional isolation:

```bash
# Edit: /etc/systemd/system/prismatic.service.d/override.conf
[Service]
PrivateUsers=yes
```

**Pros**:
- User ID mapping prevents escalation to host root (even via kernel exploits)
- UID inside container is different from host UID

**Cons**:
- Some exotic filesystem operations may fail
- Requires kernel support for user namespaces

## 2. Filesystem Protection

### Read-Only Root

Current configuration uses `ProtectSystem=strict`:

```
/usr       → read-only
/boot      → read-only
/lib, /bin → read-only
/etc       → read-only (except ReadWritePaths)
/var/lib/prismatic → read-write
/var/log/prismatic → read-write
/opt/prismatic/state → read-write
```

**Benefits**:
- Prevents persistence attacks (can't modify `/usr/bin`, `/lib`, system libs)
- Reduces attack surface (can't install malware in system directories)
- Enforces immutable infrastructure principle

### Read-Write Paths

Prismatic needs write access to:
- `/var/lib/prismatic`: Persistent state, ETS tables, temp data
- `/var/log/prismatic`: Application logs (if not using journald)
- `/opt/prismatic/state`: Erlang DETS tables (distributed state)

```ini
[Service]
ReadWritePaths=/var/lib/prismatic /var/log/prismatic /opt/prismatic/state
```

### Additional Hardening: Bind Mount Read-Only

For extra paranoia, mount `/opt/prismatic` as read-only:

```bash
# Add to /etc/fstab:
/opt/prismatic /opt/prismatic none bind,ro,nosuid,nodev,noexec 0 0

# Remount immediately:
sudo mount -o remount,ro /opt/prismatic

# Verify:
mount | grep prismatic
```

**Trade-off**: Cannot deploy new releases in-place; must stop service, unmount, deploy, remount, restart.

### Home Directory Protection

Current configuration uses `ProtectHome=yes`:

```
/home → inaccessible
/root → inaccessible
/run/user → inaccessible
```

**Benefits**:
- Isolates user SSH keys, credentials, personal files from Prismatic
- Prevents data exfiltration attacks

### Kernel Parameters Protection

Current configuration protects kernel internals:

```ini
ProtectKernelTunables=yes    # Can't modify /proc/sys
ProtectKernelModules=yes     # Can't load kernel modules
ProtectKernelLogs=yes        # Can't read /dev/kmsg
```

## 3. Capability Reduction

Linux capabilities are fine-grained privileges. By default, Prismatic inherits capabilities from its user (minimal for non-root).

### Current Capabilities (Inherited)

Non-root `prismatic` user has minimal capabilities by default:
- No `CAP_NET_RAW` (can't create raw sockets)
- No `CAP_NET_ADMIN` (can't modify network settings)
- No `CAP_SYS_ADMIN` (can't mount, namespace, etc.)
- No `CAP_SETUID` (can't change UID)

### Explicit Capability Dropping (Optional)

For maximum hardening, explicitly drop all capabilities:

```bash
# Edit: /etc/systemd/system/prismatic.service.d/override.conf
[Service]
AmbientCapabilities=
CapabilityBoundingSet=
SecureBits=keep-caps
```

**Verification**:

```bash
# Check current capabilities
cat /proc/$(pidof prismatic)/status | grep Cap
# Should show all zeros
```

## 4. Syscall Filtering (seccomp)

### Current Approach: Address Family Restriction

Instead of full seccomp, use `RestrictAddressFamilies`:

```ini
RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6 AF_NETLINK
```

Allowed families:
- **AF_UNIX**: Unix domain sockets (local IPC, BEAM distribution)
- **AF_INET**: IPv4 (HTTP, database, external APIs)
- **AF_INET6**: IPv6 (future-proofing)
- **AF_NETLINK**: Netlink (systemd notification, hostname lookup)

Blocked families:
- **AF_PACKET**: Raw Ethernet (not needed for app)
- **AF_ALG**: Kernel crypto (not needed, Erlang has native crypto)
- **AF_RDS**: Reliable datagram (not needed)
- **AF_VSOCK**: vSockets (not needed)

### Advanced: Full seccomp Profile

For ultimate hardening, use a seccomp profile to allow only essential syscalls.

Generate profile by monitoring:

```bash
# 1. Start Prismatic with strace
strace -f -o /tmp/prismatic.trace /opt/prismatic/bin/prismatic start 2>&1 &

# 2. Let it run for 30 seconds
sleep 30

# 3. Kill it
kill %1

# 4. Extract syscalls
grep "^[a-z_]*(" /tmp/prismatic.trace | awk '{print $1}' | sort -u > /tmp/syscalls.txt

# 5. Create seccomp filter (see example below)
```

**Example seccomp JSON filter** (`/etc/systemd/system/prismatic.service.d/seccomp.json`):

```json
{
  "defaultAction": "SCMP_ACT_ERRNO",
  "defaultErrnoRet": 1,
  "archMap": [
    {
      "architecture": "SCMP_ARCH_X86_64",
      "subArchitectures": [
        "SCMP_ARCH_X86"
      ]
    }
  ],
  "syscalls": [
    {
      "names": [
        "accept", "accept4", "access", "arch_prctl", "bind", "brk",
        "clone", "clone3", "close", "connect", "dup", "dup2", "dup3",
        "execve", "exit", "exit_group", "fcntl", "flock", "fork",
        "fstat", "fstatfs", "ftruncate", "futex", "futex_waitv",
        "getcwd", "getegid", "getenv", "geteuid", "getgid", "getgroups",
        "getpeername", "getpgrp", "getpid", "getppid", "getpriority",
        "getrlimit", "getrusage", "getsockname", "getsockopt", "gettid",
        "gettimeofday", "getuid", "ioctl", "kill", "lseek", "madvise",
        "mmap", "mprotect", "mremap", "msync", "munmap", "nanosleep",
        "open", "openat", "openat2", "pipe", "poll", "ppoll", "pread64",
        "preadv", "preadv2", "prlimit64", "pselect6", "pwrite64",
        "pwritev", "pwritev2", "read", "readlink", "readlinkat", "readv",
        "recvfrom", "recvmsg", "recvmmsg", "restart_syscall",
        "rt_sigaction", "rt_sigpending", "rt_sigprocmask",
        "rt_sigreturn", "rt_sigsuspend", "rt_sigtimedwait",
        "sched_getaffinity", "sched_setaffinity", "sched_yield",
        "select", "semctl", "semget", "semop", "send", "sendfile",
        "sendmsg", "sendto", "set_tid_address", "setgroups",
        "sethostname", "setitimer", "setpgid", "setpriority", "setsid",
        "setsockopt", "setuid", "shutdown", "sigaltstack", "socket",
        "socketpair", "splice", "stat", "statfs", "strace", "strlen",
        "symlink", "symlinkat", "sysinfo", "time", "times", "truncate",
        "umask", "uname", "unlink", "unlinkat", "unshare", "utime",
        "utimes", "utimensat", "vfork", "wait4", "waitid", "waitpid",
        "write", "writev"
      ],
      "action": "SCMP_ACT_ALLOW",
      "args": []
    }
  ]
}
```

Apply in systemd unit:

```ini
[Service]
SystemCallFilter=~@mount @swap @clock @privileged @obsolete
SystemCallErrorNumber=EPERM
```

## 5. Resource Limits

### Memory Limit

Current: `MemoryLimit=2G`

**Sizing**:
- Baseline (no workload): ~300 MB
- Loaded (100 concurrent users): ~800-1200 MB
- Peak (full OSINT scan): ~1500-1800 MB

**Behavior on OOM**:
- systemd's cgroup sends SIGKILL to Prismatic
- Service restarts (Restart=on-failure)
- Consider enabling swap for graceful degradation

Enable swap:

```bash
# Create swap file (if not exists)
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile

# Make persistent
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab

# Configure systemd to use swap
sudo systemctl edit prismatic.service
# Add: MemorySwapMax=2G  # Limit total (RAM + swap)
```

### CPU Limits

Current: `CPUQuota=200%` (2 cores)

**Behavior on CPU saturation**:
- Prismatic process gets throttled to 2 cores
- Excess CPU usage is queued, not rejected
- LiveView requests experience latency

**Adjust for deployment**:
```ini
CPUQuota=100%    # 1 core (smallest)
CPUQuota=200%    # 2 cores (default)
CPUQuota=400%    # 4 cores (large deployment)
```

### File Descriptor Limit

Default: 1024 (inherited from system)

For high-concurrency, increase:

```bash
# Edit: /etc/systemd/system/prismatic.service.d/override.conf
[Service]
LimitNOFILE=65535
LimitNPROC=32768
```

## 6. Audit Logging

### Monitor Configuration Changes

```bash
# Monitor /etc/prismatic for changes
sudo auditctl -w /etc/prismatic -p wa -k prismatic_config

# Monitor /opt/prismatic for modifications
sudo auditctl -w /opt/prismatic -p wa -k prismatic_release

# View audit logs
sudo ausearch -k prismatic_config | tail -20

# Make rules persistent
echo "-w /etc/prismatic -p wa -k prismatic_config" | sudo tee -a /etc/audit/rules.d/prismatic.rules
sudo systemctl restart auditd
```

### Monitor Access Attempts

```bash
# Log failed systemctl operations
sudo auditctl -a exit,always -F exe=/usr/bin/systemctl -F arch=b64 -S execve -k prismatic_ops
```

### Log Aggregation

Ship systemd logs to centralized logging:

```bash
# /etc/rsyslog.d/prismatic.conf
:programname, isequal, "prismatic" /var/log/prismatic/prismatic.log
& stop
```

## 7. Network Hardening

### Firewall Rules (UFW)

```bash
# Allow only localhost to connect
sudo ufw allow from 127.0.0.1 to 127.0.0.1 port 4000

# Allow internal network (adjust CIDR for your network)
sudo ufw allow from 10.0.0.0/8 to any port 4000

# Deny all other access
sudo ufw default deny incoming
```

### Network Isolation (Advanced)

For maximum isolation, use network namespaces:

```bash
# Create veth pair (virtual Ethernet)
sudo ip link add veth-prismatic type veth peer name veth-host

# Create network namespace
sudo ip netns add prismatic-ns

# Configure IPs
sudo ip addr add 192.168.100.2/24 dev veth-host
sudo ip netns exec prismatic-ns ip addr add 192.168.100.1/24 dev veth-prismatic

# Bring up interfaces
sudo ip link set veth-host up
sudo ip netns exec prismatic-ns ip link set veth-prismatic up

# Configure systemd to use namespace
sudo systemctl edit prismatic.service
# Add: NetworkNamespacePath=/run/netns/prismatic-ns
```

## 8. SELinux / AppArmor Integration

### AppArmor Profile

Create `/etc/apparmor.d/opt.prismatic`:

```apparmor
#include <tunables/global>

/opt/prismatic/bin/prismatic {
  #include <abstractions/base>
  #include <abstractions/nameservice>

  /opt/prismatic/** r,
  /var/lib/prismatic/** rw,
  /var/log/prismatic/** rw,
  /etc/prismatic/** r,

  /proc/*/stat r,
  /proc/*/status r,
  /sys/kernel/mm/transparent_hugepage/hpage_pmd_size r,

  capability net_bind_service,
  capability sys_resource,

  network inet stream,
  network inet dgram,
  network inet6 stream,
  network inet6 dgram,
  network unix stream,
  network unix dgram,
}
```

Load profile:

```bash
sudo apparmor_parser -r /etc/apparmor.d/opt.prismatic
sudo aa-enforce /opt/prismatic/bin/prismatic
```

### SELinux Policy (RHEL/CentOS)

```bash
# Create policy module
sudo semanage fcontext -a -t var_lib_t "/var/lib/prismatic(/.*)?"
sudo semanage fcontext -a -t var_log_t "/var/log/prismatic(/.*)?"
sudo semanage port -a -t http_port_t -p tcp 4000

# Apply
sudo restorecon -Rv /var/lib/prismatic
sudo restorecon -Rv /var/log/prismatic

# Verify
ls -Z /var/lib/prismatic
```

## 9. Secret Management

### Best Practices

1. **Never commit secrets to Git**
   - Use `.env.template` for documentation
   - Load real secrets from `/etc/prismatic/prismatic.env`

2. **Use a secrets vault** (for large deployments)
   - HashiCorp Vault
   - AWS Secrets Manager
   - Google Cloud Secret Manager
   - Kubernetes Secrets

3. **Rotate secrets regularly**
   - DATABASE_URL: Every 90 days
   - REDIS_PASSWORD: Every 90 days
   - SECRET_KEY_BASE: Every 6 months or on compromise

4. **Monitor secret access**
   - Audit logs for `/etc/prismatic/prismatic.env` access
   - Alert on unauthorized reads

### Example: Vault Integration

```bash
# 1. Install systemd-exec wrapper
sudo tee /usr/local/bin/prismatic-with-vault << 'EOF'
#!/bin/bash
# Load secrets from Vault
export DATABASE_URL=$(vault kv get -field=database_url secret/prismatic)
export REDIS_PASSWORD=$(vault kv get -field=redis_password secret/prismatic)
exec /opt/prismatic/bin/prismatic "$@"
EOF

# 2. Update systemd unit
sudo systemctl edit prismatic.service
# Change ExecStart=/usr/local/bin/prismatic-with-vault start

# 3. Configure Vault authentication (via AppRole, JWT, etc.)
```

## 10. Compliance Checklist

### OWASP Top 10

- [ ] **A01:2021 - Broken Access Control**: Non-root user, capabilities dropped
- [ ] **A02:2021 - Cryptographic Failures**: SECRET_KEY_BASE rotated, TLS in transit
- [ ] **A03:2021 - Injection**: Erlang type system prevents many injection attacks
- [ ] **A04:2021 - Insecure Design**: Secure-by-default systemd config
- [ ] **A05:2021 - Security Misconfiguration**: Hardened defaults, audit logging
- [ ] **A06:2021 - Vulnerable Components**: Dependency scanning (mix deps.audit)
- [ ] **A07:2021 - Authentication/Session**: SECRET_KEY_BASE secures sessions
- [ ] **A08:2021 - Software/Data Integrity**: Signed release artifacts
- [ ] **A09:2021 - Logging/Monitoring**: systemd journal, audit logs
- [ ] **A10:2021 - SSRF**: Network isolation, firewall rules

### CIS Linux Benchmark

- [ ] **1.x File System**: Read-only root, ProtectSystem=strict
- [ ] **2.x Services**: Minimal services, prismatic runs as non-root
- [ ] **3.x Network**: UFW firewall, RestrictAddressFamilies
- [ ] **4.x Logging/Audit**: auditctl rules, systemd journal
- [ ] **5.x Access Control**: File permissions (600 on .env)
- [ ] **6.x System Maintenance**: Regular updates, security patches

## Deployment Validation Script

```bash
#!/bin/bash
# Validate Prismatic security hardening

echo "=== Prismatic Security Validation ==="

# Check user
if ! id prismatic >/dev/null 2>&1; then
    echo "FAIL: prismatic user does not exist"
    exit 1
fi
echo "PASS: prismatic user exists"

# Check file permissions
if [ "$(stat -c %a /etc/prismatic/prismatic.env)" != "600" ]; then
    echo "FAIL: /etc/prismatic/prismatic.env permissions are not 600"
    exit 1
fi
echo "PASS: /etc/prismatic/prismatic.env has correct permissions"

# Check systemd unit
if ! systemctl cat prismatic.service | grep -q "ProtectSystem=strict"; then
    echo "FAIL: ProtectSystem=strict not found in unit"
    exit 1
fi
echo "PASS: ProtectSystem=strict enabled"

# Check process isolation
if ! systemctl cat prismatic.service | grep -q "NoNewPrivileges=yes"; then
    echo "FAIL: NoNewPrivileges not enabled"
    exit 1
fi
echo "PASS: NoNewPrivileges enabled"

# Check running process user
if systemctl is-active prismatic.service >/dev/null 2>&1; then
    PROC_USER=$(ps -o user= -p $(systemctl show -p MainPID prismatic.service | cut -d= -f2) | head -1)
    if [ "$PROC_USER" != "prismatic" ]; then
        echo "FAIL: Prismatic running as $PROC_USER, expected prismatic"
        exit 1
    fi
    echo "PASS: Prismatic running as correct user"
fi

echo ""
echo "=== All security checks passed ==="
```

Save as `/opt/prismatic/scripts/validate-security.sh` and run:

```bash
sudo bash /opt/prismatic/scripts/validate-security.sh
```

## References

- **systemd Security**: https://www.freedesktop.org/software/systemd/man/systemd.exec.html
- **Linux Capabilities**: http://man7.org/linux/man-pages/man7/capabilities.7.html
- **seccomp**: https://www.kernel.org/doc/html/latest/userspace-api/seccomp_filter.html
- **AppArmor**: https://en.wikipedia.org/wiki/AppArmor
- **SELinux**: https://selinuxproject.org/
- **OWASP Top 10**: https://owasp.org/www-project-top-ten/
- **CIS Linux Benchmark**: https://www.cisecurity.org/cis-benchmarks/
