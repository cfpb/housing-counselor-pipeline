FROM python:3.13-alpine

ENV LANG=en_US.UTF-8
ENV PIP_NO_CACHE_DIR=true
ENV PYTHONUNBUFFERED=1
ENV HOME=/usr/home

WORKDIR ${HOME}

# Add Zscaler Root CA certificate and rebuild CA certificates
ADD https://raw.githubusercontent.com/cfpb/zscaler-cert/3982ebd9edf9de9267df8d1732ff5a6f88e38375/zscaler_root_ca.pem ${HOME}/zscaler-root-public.cert
RUN cp ${HOME}/zscaler-root-public.cert /usr/local/share/ca-certificates/zscaler-root-public.cert && \
    apk add ca-certificates --no-cache --no-check-certificate && \
    update-ca-certificates

COPY . .
COPY --from=surnet/alpine-wkhtmltopdf:3.22.0-024b2b2-small /bin/wkhtmltopdf /usr/local/bin/wkhtmltopdf

# Runtime dependencies for wkhtmltopdf, per
# https://github.com/Surnet/docker-wkhtmltopdf#other-images.
RUN apk update --no-cache && \
    apk upgrade --no-cache && \
    apk add --no-cache \
        ca-certificates \
        fontconfig \
        freetype \
        libssl3 \
        libstdc++ \
        libx11 \
        libxext \
        libxrender \
        ttf-dejavu

RUN pip install --upgrade pip setuptools && \
    pip install -r ./requirements.txt

RUN mkdir -p .cache/fontconfig

# Don't run as the root user.
ARG USER=base
RUN adduser -g ${USER} --disabled-password ${USER}
RUN chown -R ${USER}:${USER} ${HOME}

USER ${USER}
