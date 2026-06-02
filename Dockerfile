FROM php:8.4-alpine AS base

ARG USERID
ARG GROUPID
ARG APP_DOMAIN
ARG APP_PORT

ENV USERID=${USERID:-1000} \
    GROUPID=${USERID:-1000} \
    APP_DOMAIN=${APP_DOMAIN:-0.0.0.0} \
    APP_PORT=${APP_PORT:-8080}

RUN apk add --no-cache \
    git curl curl-dev zip unzip nodejs npm nano vim \
    oniguruma-dev libpng-dev libxml2-dev libzip-dev

RUN docker-php-ext-install mbstring zip bcmath pdo_mysql curl opcache

COPY --from=composer:latest /usr/bin/composer /usr/bin/composer
RUN chmod +rx /usr/bin/composer

WORKDIR /app

COPY . .

RUN chmod +x ./docker_entrypoint.sh

RUN addgroup -g ${USERID} app && adduser -u ${GROUPID} -G app -s /bin/sh -D app
RUN chown -R app:app /app

EXPOSE ${APP_PORT}

FROM base AS prod

USER app

RUN composer install --no-dev --optimize-autoload

# (TODO) Temporary solution. Production alternative is not implemented.
ENTRYPOINT [ "./docker_entrypoint.sh" ]

FROM base AS dev

# 1. Install build tools, compile Xdebug, and clean up
RUN apk add --no-cache --virtual .build-deps ${PHPIZE_DEPS} linux-headers \
    && pecl install xdebug \
    && docker-php-ext-enable xdebug \
    && apk del -f .build-deps

# 2. Basic Xdebug configuration for Docker
RUN echo "xdebug.mode=debug" >> /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini \
    && echo "xdebug.client_host=host.docker.internal" >> /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini \
    && echo "xdebug.start_with_request=yes" >> /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini

USER app

RUN composer install

ENTRYPOINT [ "./docker_entrypoint.sh" ]
