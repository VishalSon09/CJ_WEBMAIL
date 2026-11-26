FROM ubuntu:22.04

# ===== PASTE YOUR DOWNLOAD LINKS BETWEEN THE QUOTES =====
# Cangjie SDK for Linux x64 (.tar.gz)
ARG CANGJIE_SDK_URL="https://gitcode.com/Cangjie/cangjie_runtime.git"
# Matching stdx for Linux x64 (.zip)
ARG STDX_URL="https://gitcode.com/Cangjie/cangjie_stdx.git"
# ========================================================

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential git curl unzip ca-certificates libssl-dev

RUN test -n "$CANGJIE_SDK_URL" || { echo "CANGJIE_SDK_URL is empty"; exit 1; }; \
    test -n "$STDX_URL" || { echo "STDX_URL is empty"; exit 1; }

RUN curl -fSL "$CANGJIE_SDK_URL" -o /tmp/sdk.tar.gz \
    && tar -xzf /tmp/sdk.tar.gz -C /opt \
    && test -f /opt/cangjie/envsetup.sh \
    && rm /tmp/sdk.tar.gz

RUN curl -fSL "$STDX_URL" -o /tmp/stdx.zip \
    && unzip -q /tmp/stdx.zip -d /tmp/stdx \
    && dir="$(find /tmp/stdx -type d -path '*/static/stdx' | head -n 1)" \
    && test -n "$dir" \
    && mkdir -p /opt/stdx/linux_x86_64_cjnative/static \
    && cp -r "$dir" /opt/stdx/linux_x86_64_cjnative/static/stdx \
    && rm -rf /tmp/stdx /tmp/stdx.zip

WORKDIR /app
COPY cjpm.toml ./
COPY src ./src
RUN bash -c "source /opt/cangjie/envsetup.sh && cjc -v && cjpm update && cjpm build"

RUN useradd --system app
USER app
ENV PORT=8080
CMD ["bash", "-c", "source /opt/cangjie/envsetup.sh && exec /app/target/release/bin/main"]
