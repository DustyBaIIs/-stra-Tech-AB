FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    openssh-server iproute2 iputils-ping curl wget nano sudo nginx \
    rsync cron sshpass acl nftables netcat-openbsd procps ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/run/sshd /var/log/nordtech

COPY scripts/start-node /usr/local/bin/start-node
COPY scripts/start-router /usr/local/bin/start-router
COPY scripts/start-web /usr/local/bin/start-web
COPY scripts/start-fileserver /usr/local/bin/start-fileserver
COPY scripts/start-backup /usr/local/bin/start-backup
COPY scripts/backup.sh /usr/local/bin/backup.sh
RUN chmod +x /usr/local/bin/start-* /usr/local/bin/backup.sh

EXPOSE 22 80
CMD ["/usr/local/bin/start-node"]
