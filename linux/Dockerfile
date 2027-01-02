# syntax=docker/dockerfile:1
# Built from this folder:
#   docker build --secret id=github_token,env=GITHUB_TOKEN -f linux/Dockerfile linux
FROM cruizba/ubuntu-dind:resolute-latest@sha256:04cd04068660769cb917084850f4ef04988c95aa615be83f09fb16a0c2671c08

ENV DEBIAN_FRONTEND=noninteractive

RUN printf 'APT::Install-Recommends "false";\nAPT::Install-Suggests "false";\n' > /etc/apt/apt.conf.d/99no-recommends && \
    apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git sudo && \
    rm -rf /var/lib/apt/lists/*

RUN apt-get update && apt-get install -y --no-install-recommends \
    unzip python3 xdg-user-dirs xdg-utils shared-mime-info \
    libnss3 libnspr4 libxss1 libxcomposite1 libxdamage1 libsm6 libxv1 libfontconfig1 libfreetype6 \
    libglu1-mesa libvulkan1 libasound2t64 libatk1.0-0t64 libatk-bridge2.0-0t64 libcairo2 \
    libpango-1.0-0 libpangocairo-1.0-0 libxcursor1 libxi6 libxkbcommon-x11-0 libxrandr2 \
    libxrender1 libxtst6 libx11-xcb1 libgtk-3-0t64 libicu-dev libdrm2 libgbm1 && \
    rm -rf /var/lib/apt/lists/*

ARG UID=1001
ARG GID=1001
# In the docker group so it can use the inner dockerd's socket (root:docker 0660) without sudo.
RUN test -x /usr/bin/sudo && \
    groupadd -g ${GID} jenkins && \
    useradd -m -u ${UID} -g ${GID} -s /bin/bash jenkins && \
    usermod -aG docker jenkins && \
    echo "jenkins ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/jenkins && \
    chmod 0440 /etc/sudoers.d/jenkins && \
    install -d -o jenkins -g jenkins /opt/UnrealEngine

RUN apt-get update && apt-get install -y --no-install-recommends build-essential && rm -rf /var/lib/apt/lists/*

# System packages that jobs build against, for vcpkg etc. Tools with a version of their own (Android SDK, Rust, .NET, Node.js,
# other JDKs, ...) are not in the image: Jenkins installs the ones that a job asks for.
RUN apt-get update && apt-get install -y --no-install-recommends \
    gnupg lsb-release wget openssh-client fontconfig \
    zip tar autoconf autoconf-archive automake libtool \
    linux-libc-dev pkg-config software-properties-common \
    nasm bison flex \
    libx11-dev libxext-dev libxrender-dev libxtst-dev libxrandr-dev \
    libltdl-dev libxi-dev libxcursor-dev libxinerama-dev \
    libgl1-mesa-dev libglu1-mesa-dev libasound2-dev \
    libvulkan-dev libwayland-dev libxkbcommon-dev \
    libssl-dev libbz2-dev liblzma-dev libudev-dev libdrm-dev \
    libglfw3-dev libgtk-3-dev \
    libavcodec-dev libavformat-dev libavutil-dev libswscale-dev libswresample-dev \
    libx11-xcb-dev libxkbcommon-x11-dev libegl1-mesa-dev \
    python3-venv openjdk-25-jdk \
    '^libxcb.*-dev' \
    libwebkit2gtk-4.1-dev libayatana-appindicator3-dev librsvg2-dev \
    patchelf libmosquitto-dev && \
    rm -rf /var/lib/apt/lists/*

RUN apt-get update && apt-get install -y --no-install-recommends gcc-multilib && rm -rf /var/lib/apt/lists/*

# What ESP-IDF needs from the system. ESP-IDF itself is not in the image: Jenkins installs the version that a job asks for,
# but never system packages. It also needs bison, flex, git, libssl-dev, python3-venv and wget from above.
# ESP-IDF's own installer refuses to run without cmake, and installs neither cmake nor ninja on Linux unless told to. Other
# jobs should ask Jenkins for the versions that they need.
RUN apt-get update && apt-get install -y --no-install-recommends \
    ccache cmake dfu-util gperf libffi-dev libusb-1.0-0 ninja-build python3-pip && \
    rm -rf /var/lib/apt/lists/*

# graphviz provides `dot` for the graphs of doxygen, which Jenkins installs.
RUN apt-get update && apt-get install -y --no-install-recommends clang-tidy clang-tools clang-format cppcheck graphviz && \
    rm -rf /var/lib/apt/lists/*

# `dotnet tool install -g` puts tools in this folder of the user running it (jenkins).
ENV PATH="${PATH}:/home/jenkins/.dotnet/tools"

# git-lfs: the Jenkins git plugin runs `git lfs pull` for repos that use LFS (the package's postinst registers the filters system-wide).
# It lives in this late layer on purpose, so adding it does not invalidate the expensive layers above.
RUN apt-get update && apt-get install -y --no-install-recommends util-linux-extra vim ncdu git-lfs && rm -rf /var/lib/apt/lists/*

ENV JENKINS_URL=""
ENV AGENT_NAME=""
ENV AGENT_SECRET=""
ENV AGENT_WORKDIR="/home/jenkins"
# JVM the agent runs on, and the JDK of a job that asks for none.
ENV JAVA_HOME="/usr/lib/jvm/java-25-openjdk-amd64"
ENV AGENT_JAVA="${JAVA_HOME}/bin/java"
# 1 = start the inner dockerd (docker-in-docker); the ndind image sets 0 and uses the host's daemon.
ENV START_DOCKERD="1"

# For the .NET SDKs that Jenkins installs.
ENV DOTNET_SKIP_FIRST_TIME_EXPERIENCE="true"
ENV DOTNET_CLI_TELEMETRY_OPTOUT="true"
ENV DOTNET_NOLOGO="true"

# Jenkins installs tools in the folder "tools" of AGENT_WORKDIR. docker-compose.yml mounts a volume there. A new volume takes
# the owner of this folder, so without it, jenkins could not write to the volume.
RUN install -d -o jenkins -g jenkins /home/jenkins/tools

# Outside /home/jenkins (AGENT_WORKDIR), so a volume mounted there cannot hide it.
COPY --chmod=0755 jenkins-agent-entrypoint.sh /usr/local/bin/jenkins-agent-entrypoint.sh

USER jenkins
WORKDIR /home/jenkins
ENTRYPOINT ["/usr/local/bin/jenkins-agent-entrypoint.sh"]
