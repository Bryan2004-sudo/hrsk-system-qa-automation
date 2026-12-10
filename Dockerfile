FROM php:8.4.28-apache-trixie AS build
RUN apt-get update && apt-get install -y --no-install-recommends unzip && docker-php-ext-install pdo_mysql && rm -rf /var/lib/apt/lists/*
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
WORKDIR /opt/hrsk
COPY composer.json composer.lock ./
RUN COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --no-interaction --prefer-dist --no-progress
FROM php:8.4.28-apache-trixie
RUN apt-get update && apt-get upgrade -y && apt-get purge -y --auto-remove $PHPIZE_DEPS linux-libc-dev && rm -rf /var/lib/apt/lists/*
COPY --from=build /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=build /usr/local/etc/php/conf.d/docker-php-ext-pdo_mysql.ini /usr/local/etc/php/conf.d/
COPY --from=build /usr/local/bin/composer /usr/local/bin/composer
COPY --from=build /opt/hrsk /opt/hrsk
RUN php --ri pdo_mysql && COMPOSER_ALLOW_SUPERUSER=1 composer --working-dir=/opt/hrsk check-platform-reqs --no-dev
COPY api/ /var/www/html/hrsk_api/
RUN mkdir -p /var/www/html/hrsk_api/uploads && chown www-data:www-data /var/www/html/hrsk_api/uploads \
 && printf '%s\n' 'expose_php=Off' 'display_errors=Off' 'log_errors=On' 'upload_max_filesize=5M' 'post_max_size=6M' > /usr/local/etc/php/conf.d/hrsk.ini \
 && printf '%s\n' '<Directory /var/www/html/hrsk_api/uploads>' 'Options -ExecCGI -Indexes' 'AllowOverride None' '<FilesMatch "\.(php[0-9]*|phtml|phar|cgi|pl|sh)$">' 'Require all denied' '</FilesMatch>' '</Directory>' '<Directory /var/www/html/hrsk_api>' 'CGIPassAuth On' 'Options -Indexes' '</Directory>' > /etc/apache2/conf-available/hrsk.conf && a2enconf hrsk
COPY security/apache-hardening.conf /etc/apache2/conf-available/zz-hrsk-hardening.conf
RUN a2enmod headers && a2enconf zz-hrsk-hardening && apache2ctl configtest
WORKDIR /var/www/html
