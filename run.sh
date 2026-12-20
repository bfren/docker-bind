#!/bin/sh

IMAGE=`cat VERSION`

docker buildx build \
    --load \
    --progress plain \
    --build-arg BF_IMAGE=bind \
    --build-arg BF_VERSION=${IMAGE} \
    -f Dockerfile \
    -t bind-dev \
    . \
    && \
    docker run -it -e BF_DEBUG=1 -p "127.0.0.1:5353:53/udp" bind-dev sh
