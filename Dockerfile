# Base image for all stages. Pin the tag and digest for reproducible builds.
FROM python:3.15-slim@sha256:0f67aa500f18586fe4e9bb124c4431661e28e5254fddab76027fc8b8fc751b8a AS base

# Install uv
COPY --from=ghcr.io/astral-sh/uv:latest@sha256:63f073253f2826c7776cfd6072c08003422c4ada0ed87c7edc734ad2358f2c7f /uv /uvx /bin/

ENV APP_DIR=/app \
    TZ=Asia/Singapore \
    PYTHONPATH=/app/src \
    UV_CACHE_DIR=/home/user/.cache/uv \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=0 \
    PYTHONUNBUFFERED=1

# Make `python`, `pytest`, etc. resolve to the project virtualenv.
ENV PATH="/app/.venv/bin:$PATH"

# Run as an unprivileged user. UID/GID 1000 matches the bind-mounted
# `db/` and `credentials/` directories created by a typical Linux host user.
RUN groupadd --gid 1000 user \
    && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash user \
    && mkdir -p "$APP_DIR" \
    && chown user:user "$APP_DIR"

USER user
WORKDIR $APP_DIR

#--------------------

FROM base AS deployment

# Install dependencies first so source-only changes reuse this layer.
RUN --mount=type=cache,target=$UV_CACHE_DIR,uid=1000,gid=1000 \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --frozen --no-install-project --no-dev

COPY --chown=user:user pyproject.toml uv.lock $APP_DIR/
COPY --chown=user:user README.md $APP_DIR/
COPY --chown=user:user src $APP_DIR/src

# Installing the project separately from its dependencies keeps caching optimal.
RUN --mount=type=cache,target=$UV_CACHE_DIR,uid=1000,gid=1000 \
    uv sync --frozen --no-dev

CMD ["python", "-m", "polythought.main"]
