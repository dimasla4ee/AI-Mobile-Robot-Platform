# Технический обзор платформы AI Mobile Robot Platform
## 1. Цель работы
Разработка контейнеризированной программной инфраструктуры интеллектуального мобильного робота на базе NVIDIA Jetson.

Цель: создать воспроизводимую среду развёртывания, сборки, запуска и обслуживания программного обеспечения робота на NVIDIA Jetson Orin NX 16GB.

## 2. Jetson, JetPack, Ubuntu ARM64
NVIDIA Jetson — это линейка компактных вычислительных микрокомпьютеров и вычислительных модулей для задач искусcтвенного интеллекта. NVIDIA Jetson выполняют ИИ-вычисления локально благодаря технологии edge-ИИ.

Модель NVIDIA Jetson Orin NX 16GB является самой мощной моделью линейки в форм-факторе SO-DIMM, превосходя Nano и Xavier моделям, но уступая по производительности флагманским линейкам AGX Orin и AGX Thor.

Для разработки программ для NVIDIA Jetson существует комплект для разработки программного обеспечения (SDK) — NVIDIA JetPack. Он включает в себя набор инструментов и библиотек для создания приложений на основе искусcтвенного интеллекта.

В NVIDIA JetPack входит Jetson Linux — пакет поддержки платы (BSP), включающий: ядро Linux, загрузчик UEFI, драйвера NVIDIA и базовую файловую систему на основе Ubuntu.

## 3. ROS 2 и DDS
ROS 2 Jazzy — это набор инструментов для создания, развёртывания, запуска и поддержки приложений для роботов, работающий поверх базовой операционной системы. В данном случае поверх Ubuntu.

Data Distribution Service (DDS) — это стандарт обмена данными, построенный на модели "издатель – подписчик", когда издатель отправляет данные по темам, а подписчики получают только нужные им потоки.

В ROS 2 для обмена данными внутри одного и между несколькими контейнерами используется Fast DDS — реализация DDS на языке C++, которая работает как связующее ПО для быстрой передачи сообщений между устройствами и программами в реальном времени. 

Для сопряжения издателей и подписчиков используется DDS Discovery — механизм автоматического обнаружения участников в сети DDS. Он позволяет издателям и подписчикам находить друг друга без ручного прописывания адресов каждого узла.


## 4. Docker и Compose
Контейнер — это изолированная среда, в которой работает приложение. 

Docker Engine — это технология контейнеризации для создания и упаковки приложений со всеми их зависимостями в контейнеры. Docker позволяет создать единый и воспроизводимый способ запуска приложений. Это нужно для того чтобы избежать нестабильную работу программного кода на разных машинах, в разных окружениях.

Docker Compose — это инструмент для запуска приложений, состоящих из нескольких контейнеров. Крупное приложение можно разбить на несколько отдельных контейнеров и удобно конфигурировать их при помощи `docker-compose.yml`. Без Docker Compose контейнеры придётся запускать и конфигурировать отдельно и вручную.

## 5. ARM64-контейнеризация
NVIDIA Jetson Orin NX работает на архитектуре ARM64 (aarch64), поэтому образы платформы должны быть собраны под `linux/arm64`. Контейнеры используют ядро хоста, поэтому образ одной архитектуры не запускается на хосте другой архитектуры без эмуляции.

Docker Buildx собирает мультиплатформенный образ одной командой с флагом `--platform linux/amd64,linux/arm64`. Такой образ содержит список манифестов для разных архитектур, и Docker выбирает вариант под архитектуру хоста.

Сборку и запуск под чужую архитектуру можно выполнить через эмуляцию QEMU. Эмуляция медленнее нативной сборки и подтверждает только архитектуру образа, но не работу драйверов, GPU и периферии.

## 6. NVIDIA Container Runtime
NVIDIA Container Toolkit — набор библиотек и утилит, который позволяет собирать и запускать контейнеры с ускорением на GPU. В него входят NVIDIA Container Runtime, утилита `nvidia-ctk`, хуки и библиотека `libnvidia-container`.

NVIDIA Container Runtime — обёртка над низкоуровневым OCI-рантаймом, например runc. При создании контейнера он изменяет спецификацию OCI, добавляя доступ к GPU, и передаёт команду низкоуровневому рантайму. Чтобы Docker использовал этот рантайм, его регистрируют в `/etc/docker/daemon.json` командой `nvidia-ctk runtime configure --runtime=docker`.

На Jetson NVIDIA Container Toolkit входит в состав JetPack. Флаг `--gpus` совместим только с режимом `legacy` рантайма, в остальных режимах рантайм указывается явно. Поэтому в платформе используется `runtime: nvidia`.

## 7. Источники
1. Docker Engine | Docker Docs URL: https://docs.docker.com/engine/ (дата обращения: 2026-12-04)
2. Docker Compose | Docker Docs URL: https://docs.docker.com/compose/ (дата обращения: 2026-12-04)
3. kirakirap, Docker для начинающих: что это такое и как пользоваться / Хабр URL: https://habr.com/ru/companies/netologyru/articles/967546/ (дата обращения: 2026-12-04)
4. About ROS — ROS 2 Documentation: Jazzy documentation URL: https://docs.ros.org/en/jazzy/About-ROS.html (дата обращения: 2026-12-04)
5. What is Fast DDS? - 3.6.3 / 3.8.0.1 Pro URL: https://fast-dds.docs.eprosima.com/en/latest/02-formalia/titlepage.html (дата обращения: 2026-12-04)
6. JetPack Stack for NVIDIA Jetson | NVIDIA Developer URL: https://developer.nvidia.com/embedded/jetpack (дата обращения: 2026-12-04)
7. Jetson Linux | NVIDIA Developer URL: https://developer.nvidia.com/embedded/jetson-linux-r3643 (дата обращения: 2026-12-04)
8. Multi-platform builds | Docker Docs URL: https://docs.docker.com/build/building/multi-platform/ (дата обращения: 2026-12-10)
9. Overview — NVIDIA Container Toolkit URL: https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/index.html (дата обращения: 2026-12-10)
10. Installing the NVIDIA Container Toolkit URL: https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html (дата обращения: 2026-12-10)
11. nvidia-container-runtime command — NVIDIA/nvidia-container-toolkit URL: https://pkg.go.dev/github.com/NVIDIA/nvidia-container-toolkit/cmd/nvidia-container-runtime (дата обращения: 2026-12-10)
