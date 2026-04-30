import random
import time
import os
from datetime import datetime, timezone

LOG_DIR = "/var/log/app"
os.makedirs(LOG_DIR, exist_ok=True)

SERVICES = [
    "api-gateway",
    "user-service",
    "payment-service",
    "inventory-service",
    "notification-service",
]

ENDPOINTS = [
    "/api/users",
    "/api/orders",
    "/api/products",
    "/api/payments",
    "/api/auth/login",
    "/api/auth/logout",
    "/api/health",
    "/api/reports",
]

HTTP_METHODS = ["GET", "POST", "PUT", "DELETE"]

USERS = ["alice", "bob", "charlie", "diana", "eve", "frank", "grace"]

IPS = [
    "192.168.1.10",
    "10.0.0.5",
    "172.16.0.3",
    "192.168.2.55",
    "10.10.1.2",
    "203.0.113.42",
]

ERRORS = [
    "NullPointerException in PaymentProcessor.processTransaction()",
    "Database connection timeout after 30000ms",
    "Failed to deserialize response from inventory-service",
    "Rate limit exceeded for client 192.168.1.10",
    "JWT token expired for user session",
    "Unexpected EOF reading from socket",
    "Redis cache miss — falling back to database query",
    "Downstream service payment-service returned 503",
    "Memory threshold reached: heap at 92%",
]

AUTH_EVENTS = ["LOGIN_SUCCESS", "LOGIN_FAILED", "LOGOUT", "TOKEN_REFRESH", "PASSWORD_RESET"]


def http_status() -> int:
    r = random.random()
    if r < 0.75:
        return random.choice([200, 200, 201, 204])
    elif r < 0.90:
        return random.choice([400, 401, 403, 404])
    else:
        return random.choice([500, 502, 503])


def log_level_for_status(status: int) -> str:
    if status >= 500:
        return "ERROR"
    elif status >= 400:
        return "WARN"
    return "INFO"


def generate_http_log() -> str:
    ts = datetime.now(timezone.utc).isoformat(timespec="seconds")
    service = random.choice(SERVICES)
    method = random.choice(HTTP_METHODS)
    path = random.choice(ENDPOINTS)
    status = http_status()
    level = log_level_for_status(status)
    response_time = random.randint(5, 2000)
    return f"{ts} {level} [{service}] {method} {path} {status} {response_time}ms"


def generate_auth_log() -> str:
    ts = datetime.now(timezone.utc).isoformat(timespec="seconds")
    event = random.choice(AUTH_EVENTS)
    user = random.choice(USERS)
    ip = random.choice(IPS)
    level = "WARN" if event == "LOGIN_FAILED" else "INFO"
    return f"{ts} {level} [auth] {event} user={user} ip={ip}"


def generate_error_log() -> str:
    ts = datetime.now(timezone.utc).isoformat(timespec="seconds")
    service = random.choice(SERVICES)
    error = random.choice(ERRORS)
    return f"{ts} ERROR [{service}] {error}"


def write_logs() -> None:
    http_path = f"{LOG_DIR}/http_access.log"
    auth_path = f"{LOG_DIR}/auth.log"
    error_path = f"{LOG_DIR}/errors.log"

    print(f"[generator] Starting log generation → {LOG_DIR}", flush=True)

    with (
        open(http_path, "a") as http_file,
        open(auth_path, "a") as auth_file,
        open(error_path, "a") as error_file,
    ):
        while True:
            r = random.random()

            if r < 0.65:
                http_file.write(generate_http_log() + "\n")
                http_file.flush()
            elif r < 0.85:
                auth_file.write(generate_auth_log() + "\n")
                auth_file.flush()
            else:
                error_file.write(generate_error_log() + "\n")
                error_file.flush()

            time.sleep(random.uniform(0.3, 1.5))


if __name__ == "__main__":
    write_logs()
