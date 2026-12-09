ARG ROS_IMAGE=ros:jazzy-ros-base-noble@sha256:c7f97b40c5f31c00622bad14535a1fda6cc4d650f3c4c1b21e898cb68e68f75c
FROM ${ROS_IMAGE}

ARG DEBIAN_FRONTEND=noninteractive
ARG VERSION=1.0.0
ARG HOST_UID=1000
ARG HOST_GID=1000

LABEL org.opencontainers.image.title="ai-robot/base" \
    org.opencontainers.image.description="Base image for AI Mobile Robot Platform" \
    org.opencontainers.image.version="${VERSION}" \
    org.opencontainers.image.source="https://github.com/dimasla4ee/AI-Mobile-Robot-Platform"

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        git \
        python3-venv \
        python3-colcon-common-extensions \
        python3-rosdep \
        iproute2 \
        iputils-ping \
        procps \
        curl && \
    rm -rf /var/lib/apt/lists/*

RUN userdel ubuntu 2>/dev/null || true; \
    groupdel ubuntu 2>/dev/null || true; \
    groupadd --gid "${HOST_GID}" robot && \
    useradd --uid "${HOST_UID}" --gid "${HOST_GID}" --create-home --shell /bin/bash robot && \
    mkdir -p /ros2_ws && \
    chown robot:robot /ros2_ws

RUN echo 'source /opt/ros/${ROS_DISTRO}/setup.bash' >> /home/robot/.bashrc

WORKDIR /ros2_ws
USER robot
