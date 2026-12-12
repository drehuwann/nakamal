FROM php:8.3.37-fpm@sha256:f4156d29d5d5926242b563ae311a493b2718154d3030335564a3078638a9793c
RUN docker-php-ext-install pdo_mysql
COPY php/hardening.ini /usr/local/etc/php/conf.d/99-hardening.ini
COPY src/ /var/www/html/
