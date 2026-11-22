FROM ubuntu:22.04

# Evitar prompts interactivos durante la instalación
ENV DEBIAN_FRONTEND=noninteractive

# Instalar dependencias del sistema y herramientas de compilación para gem5
RUN apt-get update && apt-get install -y \
    build-essential \
    git \
    m4 \
    scons \
    zlib1g \
    zlib1g-dev \
    libprotobuf-dev \
    protobuf-compiler \
    libprotoc-dev \
    libgoogle-perftools-dev \
    python3-dev \
    python3-pip \
    doxygen \
    libboost-all-dev \
    libhdf5-serial-dev \
    python3-pydot \
    libpng-dev \
    libelf-dev \
    pkg-config \
    gcc-aarch64-linux-gnu \
    g++-aarch64-linux-gnu \
    && rm -rf /var/lib/apt/lists/*

# Clonar gem5 en un directorio interno seguro (/opt) para que no se sobrescriba con los volúmenes
WORKDIR /opt
RUN git clone https://github.com/gem5/gem5.git gem5

# Compilar gem5 con los protocolos requeridos dentro de /opt/gem5
WORKDIR /opt/gem5
# RUN scons build/ARM/gem5.opt -j$(nproc) PROTOCOL=MESI_Two_Level
# RUN scons build/ARM/gem5.opt -j$(nproc) PROTOCOL=MOESI_CMP_directory
# Crear una configuración ARM y habilitar MESI para este ejecutable.
RUN scons defconfig build/ARM_MESI build_opts/ARM \
    && scons setconfig build/ARM_MESI RUBY_PROTOCOL_MESI_Two_Level=y \
    && scons -j1"${E5_BUILD_JOBS}" build/ARM_MESI/gem5.opt

# Crear una configuración ARM independiente para MOESI.
RUN scons defconfig build/ARM_MOESI build_opts/ARM \
    && scons setconfig build/ARM_MOESI RUBY_PROTOCOL_MOESI_CMP_directory=y \
    && scons -j1"${E5_BUILD_JOBS}" build/ARM_MOESI/gem5.opt

# Directorio de trabajo final para cuando se monte el volumen del proyecto
WORKDIR /workspace