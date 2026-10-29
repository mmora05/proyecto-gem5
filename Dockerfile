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

# Directorio de trabajo en el contenedor
WORKDIR /workspace

# Clonar gem5 (puedes fijar una versión estable o la recomendada por el curso)
RUN git clone https://gem.googlesource.com/public/gem5 gem5

# Entrar al directorio de gem5 y compilar los binarios requeridos para el proyecto (ARM)
# Nota: Compilar ambos protocolos puede tomar tiempo, por lo que se recomienda 
# hacer este proceso una sola vez y construir la imagen Docker del equipo.
WORKDIR /workspace/gem5
RUN scons build/ARM_MESI/gem5.opt -j$(nproc) --default=ARM PROTOCOL=MESI_Two_Level
RUN scons build/ARM_MOESI/gem5.opt -j$(nproc) --default=ARM PROTOCOL=MOESI_CMP_directory

WORKDIR /workspace