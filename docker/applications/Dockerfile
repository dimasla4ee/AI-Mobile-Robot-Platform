ARG BASE_IMAGE=ai-robot/ros2:1.0.0
FROM ${BASE_IMAGE}
ARG VERSION=1.0.0

LABEL org.opencontainers.image.title="ai-robot/applications" \
    org.opencontainers.image.description="Application image for AI Mobile Robot Platform" \
    org.opencontainers.image.version="${VERSION}" \
    org.opencontainers.image.source="https://github.com/dimasla4ee/AI-Mobile-Robot-Platform"

USER root
RUN python3 -m venv --system-site-packages /opt/venv
ENV VIRTUAL_ENV=/opt/venv
ENV PATH="/opt/venv/bin:${PATH}"

COPY docker/applications/requirements.txt /opt/robot/requirements.txt
RUN pip install --no-cache-dir -r /opt/robot/requirements.txt

USER robot
WORKDIR /ros2_ws

CMD ["ros2", "run", "demo_nodes_cpp", "talker"]