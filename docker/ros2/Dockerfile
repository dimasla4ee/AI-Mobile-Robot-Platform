ARG BASE_IMAGE=ai-robot/base:1.0.0

FROM ${BASE_IMAGE} AS builder
WORKDIR /ros2_ws
COPY --chown=robot:robot ros2_ws/ ./
RUN colcon build --merge-install --cmake-args -DCMAKE_BUILD_TYPE=Release

FROM ${BASE_IMAGE} AS runtime
ARG VERSION=1.0.0

LABEL org.opencontainers.image.title="ai-robot/ros2" \
    org.opencontainers.image.description="ROS 2 Jazzy workspace image for AI Mobile Robot Platform" \
    org.opencontainers.image.version="${VERSION}" \
    org.opencontainers.image.source="https://github.com/dimasla4ee/AI-Mobile-Robot-Platform"

# TODO: Placeholder
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
        ros-jazzy-demo-nodes-cpp \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder --chown=robot:robot /ros2_ws/install /ros2_ws/install
COPY docker/ros2/entrypoint.sh /entrypoint.sh
RUN chmod 0755 /entrypoint.sh

USER robot
WORKDIR /ros2_ws
ENTRYPOINT ["/entrypoint.sh"]
CMD ["ros2", "run", "demo_nodes_cpp", "listener"]