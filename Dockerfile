#Harvester + Store run in the same container as the store is merely a thin layer on top of the former
ARG BASETAG=latest
FROM proycon/codemeta-harvester:$BASETAG

ENV GIT_TERMINAL_PROMPT=0
# The uploader is disabled by default, if you enable it, you must also set a different password AT IMAGE BUILD-TIME
ENV UPLOADER=0
#nginx level auth
ARG nginx_user='user'
ARG nginx_pass='SET-THIS-IF-YOU-USE-THE-UPLOADER'
#you may set this to something like: git+https://github.com/proycon/codemeta-server.git@master  if you want to use a development version of codemetapy instead of the latest release
ARG CODEMETASERVER_VERSION="stable"
ARG CODEMETA2HTML_VERSION="stable"

#Install webserver and build dependencies
#Install codemeta-server, this also pulls in rdflib-endpoint and uvicorn (for which we need the build dependencies)
#remove build dependencies
RUN apk add nginx ca-certificates runit cronie rsync py3-dotenv apache2-utils gcc libc-dev make python3-dev ; \
    if [ "$CODEMETA2HTML_VERSION" = "stable" ]; then \
        python3 -m pip install  --no-cache-dir --prefix /usr codemeta2html; \
    else \
        python3 -m pip install  --no-cache-dir --prefix /usr $CODEMETA2HTML_VERSION; \
    fi &&\
    if [ "$CODEMETASERVER_VERSION" = "stable" ]; then \
        python3 -m pip install  --no-cache-dir --prefix /usr codemeta-server codemeta2mp flask waitress; \
    else \
        python3 -m pip install  --no-cache-dir --prefix /usr $CODEMETASERVER_VERSION codemeta2mp flask waitress; \
    fi &&\
    mkdir -p /var/www/static && cp /usr/lib/python3.*/site-packages/codemeta2html/style/* /var/www/static/ &&\
    apk del gcc libc-dev make python3-dev ; rm -Rf /root/.cache /usr/src
#what build tools are still needed ?

# Patch to set proper mimetype for logs
RUN sed -i 's/txt;/txt log;/' /etc/nginx/mime.types
RUN htpasswd -c -b /etc/nginx/.htpasswd $nginx_user $nginx_pass
#copy additional static resources
COPY static/* /var/www/static/
#SHACL validation schema (opt-in with CODEMETA_VALIDATE=true)
COPY schemas/shacl/software.ttl /etc/software.ttl

ADD etc /etc
ADD bin /usr/bin/
RUN chmod +x /usr/bin/*.sh
ADD uploader.py /usr/bin/uploader.py
RUN chmod +x /usr/bin/uploader.py

#VOLUME ["/tool-store-data/codemeta.json"]
#EXPOSE nginx port

WORKDIR /
#Runs everything under /etc/service dir: i.e. nginx, cron, codemeta-server and harv/st batch
ENTRYPOINT ["runsvdir","-P","/etc/service"]
