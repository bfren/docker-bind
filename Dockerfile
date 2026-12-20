FROM quay.io/bfren/alpine-s6:alpine3.25-7.1.1

LABEL org.opencontainers.image.source="https://github.com/bfren/docker-bind"

ARG BF_IMAGE
ARG BF_PUBLISHING
ARG BF_VERSION

EXPOSE 53/tcp
EXPOSE 53/udp

COPY ./overlay /

RUN bf-install

VOLUME [ "/var/lib/bind" ]
