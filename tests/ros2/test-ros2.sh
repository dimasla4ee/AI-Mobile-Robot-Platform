#!/usr/bin/env bash
# Тесты ROS 2: узлы, топик и обмен сообщениями между контейнерами.
# После интеграции пакетов студента №1 замени EXPECTED_NODES и TOPIC на рабочие.

source "$(dirname "$0")/../lib.sh"

require_docker
section "ROS 2"

EXPECTED_NODES=(listener talker)
TOPIC=/chatter
MIN_MESSAGES=3
export EXEC_TIMEOUT=30

# Проба выполняется в robot-ros2: узел подписывается на топик и считает сообщения.
PROBE='
    import sys
    import time
    import rclpy
    from std_msgs.msg import String

    topic = sys.argv[2]

    rclpy.init()
    node = rclpy.create_node("_test_probe")
    time.sleep(2)

    publishers = node.count_publishers(topic)
    subscribers = node.count_subscribers(topic)

    received = []
    node.create_subscription(String, topic, lambda msg: received.append(msg.data), 10)
    deadline = time.time() + 8
    while time.time() < deadline and len(received) < 3:
        rclpy.spin_once(node, timeout_sec=0.2)

    names = sorted(name for name, _ in node.get_node_names_and_namespaces() if not name.startswith("_"))
    print("nodes=" + ",".join(names))
    print("publishers=" + str(publishers))
    print("subscribers=" + str(subscribers))
    print("messages=" + str(len(received)))
    print("sample=" + (received[0] if received else ""))

    node.destroy_node()
    rclpy.shutdown()
'

if [ "$(container_state robot-ros2)" != running ]; then
    fail "Проба ROS 2 выполнена" "контейнер robot-ros2 не запущен"
    finish
    exit $?
fi

out="$(compose_exec robot-ros2 /entrypoint.sh python3 -c \
    'import sys, textwrap; exec(textwrap.dedent(sys.argv[1]))' "$PROBE" "$TOPIC" 2>&1)"

nodes="$(sed -n 's/^nodes=//p' <<<"$out")"
publishers="$(sed -n 's/^publishers=//p' <<<"$out")"
subscribers="$(sed -n 's/^subscribers=//p' <<<"$out")"
messages="$(sed -n 's/^messages=//p' <<<"$out")"
sample="$(sed -n 's/^sample=//p' <<<"$out")"

if [ -z "$nodes" ] && [ -z "$messages" ]; then
    fail "Проба ROS 2 выполнена" "${out:-нет вывода}"
    finish
    exit $?
fi
pass "Проба ROS 2 выполнена"

for node in "${EXPECTED_NODES[@]}"; do
    if [ -n "$nodes" ] && [[ ",$nodes," == *",$node,"* ]]; then
        pass "Узел /$node запущен"
    else
        fail "Узел /$node запущен" "узлы: ${nodes:-нет}"
    fi
done

if [ "${publishers:-0}" -ge 1 ]; then
    pass "Топик $TOPIC: издателей $publishers"
else
    fail "Топик $TOPIC: есть издатель" "издателей: ${publishers:-0}"
fi

if [ "${subscribers:-0}" -ge 1 ]; then
    pass "Топик $TOPIC: подписчиков $subscribers"
else
    fail "Топик $TOPIC: есть подписчик" "подписчиков: ${subscribers:-0}"
fi

if [ "${messages:-0}" -ge "$MIN_MESSAGES" ]; then
    pass "Обмен сообщениями между контейнерами: получено $messages, пример: $sample"
else
    fail "Обмен сообщениями между контейнерами" "получено сообщений: ${messages:-0}, пример: ${sample:-нет}"
fi

finish
