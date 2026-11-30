#!/bin/bash

ynh_catodon_check_redis() {
    if ! systemctl is-active --quiet redis-server; then
        systemctl enable --now redis-server
    fi

    if command -v redis-cli >/dev/null 2>&1; then
        local redis_version
        local redis_major
        redis_version=$(redis-cli --raw INFO server 2>/dev/null | sed -n 's/^redis_version://p' | tr -d '\r' | head -n1 || true)
        redis_major="${redis_version%%.*}"
        if [ -n "$redis_major" ] && [ "$redis_major" -ge 8 ]; then
            ynh_print_warn "Catodon is tested with Redis 7; Redis ${redis_version} is untested. Upstream tests Valkey; see the Redis and Valkey section of the administration notes."
        fi
    fi
}
