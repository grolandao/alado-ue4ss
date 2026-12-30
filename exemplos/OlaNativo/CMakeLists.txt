# O nome do alvo tem de ser igual ao nome da pasta: scripts/compilar.sh procura por ele.
cmake_minimum_required(VERSION 3.22)
project(OlaNativo)

add_library(OlaNativo SHARED src/main.cpp)
target_link_libraries(OlaNativo PUBLIC UE4SS)
