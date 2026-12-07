FROM nginx:latest

# Don't log missing files as errors (404s remain in the access log)
COPY nginx/log_not_found.conf /etc/nginx/conf.d/log_not_found.conf

# Remove existing index.html and copy our static content
RUN rm /usr/share/nginx/html/index.html
COPY html /usr/share/nginx/html
