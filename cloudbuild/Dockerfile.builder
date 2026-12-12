FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

ARG FLUTTER_VERSION=3.50.1
ARG ANDROID_API_LEVEL=36
ARG ANDROID_BUILD_TOOLS=36.0.0
ARG ANDROID_NDK_VERSION=28.2.13676358
ARG ANDROID_CMDLINE_TOOLS_VERSION=11076708

ENV JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
ENV ANDROID_HOME=/opt/android-sdk
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV ANDROID_NDK_HOME=/opt/android-sdk/ndk/${ANDROID_NDK_VERSION}
ENV FLUTTER_ROOT=/opt/flutter
ENV RUSTUP_HOME=/opt/rust/rustup
ENV CARGO_HOME=/opt/rust/cargo
ENV PUB_CACHE=/opt/pub-cache
ENV PATH="${FLUTTER_ROOT}/bin:${CARGO_HOME}/bin:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${JAVA_HOME}/bin:${PATH}"

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    unzip \
    xz-utils \
    zip \
    clang \
    cmake \
    ninja-build \
    pkg-config \
    build-essential \
    libglu1-mesa \
    openjdk-17-jdk-headless \
    nodejs \
  && rm -rf /var/lib/apt/lists/*

# Install Android SDK command-line tools, platform, build-tools, and NDK
RUN mkdir -p "${ANDROID_HOME}/cmdline-tools" \
  && curl -fsSL "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMDLINE_TOOLS_VERSION}_latest.zip" -o /tmp/cmdline-tools.zip \
  && unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools-unpack \
  && mv /tmp/cmdline-tools-unpack/cmdline-tools "${ANDROID_HOME}/cmdline-tools/latest" \
  && rm -rf /tmp/cmdline-tools.zip /tmp/cmdline-tools-unpack \
  && yes | sdkmanager --licenses >/dev/null \
  && sdkmanager --install \
    "platform-tools" \
    "platforms;android-${ANDROID_API_LEVEL}" \
    "build-tools;${ANDROID_BUILD_TOOLS}" \
    "ndk;${ANDROID_NDK_VERSION}"

# Install Flutter SDK and precache Android artifacts
RUN curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" -o /tmp/flutter.tar.xz \
  && tar -xf /tmp/flutter.tar.xz -C /opt \
  && rm -f /tmp/flutter.tar.xz \
  && git config --system --add safe.directory '*' \
  && flutter config --no-analytics \
  && flutter precache --android \
  && flutter --version

# Install Rust toolchain and Android cross-compilation targets
RUN mkdir -p "${RUSTUP_HOME}" "${CARGO_HOME}" "${PUB_CACHE}" \
  && curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
     | sh -s -- -y --no-modify-path --profile minimal --default-toolchain stable \
  && rustup target add \
    aarch64-linux-android \
    armv7-linux-androideabi \
    x86_64-linux-android \
  && rustc --version \
  && cargo --version

WORKDIR /workspace
