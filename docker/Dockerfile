# Imagem que compila o alado-ue4ss.
#
# Por que manylinux_2_28: um .so só roda em sistemas com glibc IGUAL OU MAIS NOVA que a do sistema onde foi
# compilado. Esta imagem é AlmaLinux 8 (glibc 2.28), então o resultado sobe em praticamente qualquer
# hospedagem de Palworld. Os binários prontos do porte original pedem glibc 2.38.
# Presa pelo digest: a tag "latest" muda toda semana.
FROM quay.io/pypa/manylinux_2_28_x86_64@sha256:277f0f39fe27975b3e40beaab66f459089f574bd0429b84baa319052a9fada8a

# gcc-toolset-14: o UE4SS usa C++23. O CMake já vem na imagem.
RUN dnf install -y gcc-toolset-14 gcc-toolset-14-libstdc++-devel ninja-build git which patchelf \
    && dnf clean all

# Rust: usado pelo patternsleuth, o buscador de assinaturas do UE4SS. Versão fixa pelo mesmo motivo.
ARG RUST=1.101.0
ENV RUSTUP_HOME=/opt/rust CARGO_HOME=/opt/cargo PATH=/opt/cargo/bin:$PATH
RUN curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain "$RUST" \
    && chmod -R a+rwX /opt/rust /opt/cargo

ENV CC=/opt/rh/gcc-toolset-14/root/usr/bin/gcc \
    CXX=/opt/rh/gcc-toolset-14/root/usr/bin/g++ \
    PATH=/opt/rh/gcc-toolset-14/root/usr/bin:/opt/cargo/bin:$PATH

WORKDIR /src
